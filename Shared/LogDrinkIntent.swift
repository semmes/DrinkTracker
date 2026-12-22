import AppIntents
import DrinkTrackerCore
import Foundation
import SwiftData
import WidgetKit

// MARK: - Intent-facing drink type

/// Mirrors `DrinkType` for App Intents.
///
/// This exists only because the AppIntents metadata processor refuses to build an
/// `AppEnum` whose cases live in an imported framework — `DrinkType` ships in
/// DrinkTrackerCore, so it can't conform directly.
///
/// The two are mapped with exhaustive switches rather than `rawValue` lookups, so
/// adding a case to `DrinkType` fails to compile here instead of silently falling
/// through to `.other` at runtime.
enum QuickLogDrinkType: String, AppEnum, CaseIterable {
  case beer
  case wine
  case spirit
  case cocktail
  case other
  /// One standard drink, no type — the spoken form of the counter's ＋
  /// (ADR-0023). Makes "Log a standard drink in Tallyist" work through the
  /// existing typed phrase rather than needing a fifth shortcut.
  case standardDrink

  static var typeDisplayRepresentation: TypeDisplayRepresentation {
    TypeDisplayRepresentation(name: "Drink Type")
  }

  static var caseDisplayRepresentations: [QuickLogDrinkType: DisplayRepresentation] {
    [
      .beer: DisplayRepresentation(title: "Beer"),
      .wine: DisplayRepresentation(title: "Wine"),
      .spirit: DisplayRepresentation(title: "Spirit"),
      .cocktail: DisplayRepresentation(title: "Cocktail"),
      .other: DisplayRepresentation(title: "Other"),
      .standardDrink: DisplayRepresentation(title: "Standard drink")
    ]
  }

  init(_ type: DrinkType) {
    switch type {
    case .beer: self = .beer
    case .wine: self = .wine
    case .spirit: self = .spirit
    case .cocktail: self = .cocktail
    case .other: self = .other
    case .unspecified: self = .standardDrink
    }
  }

  var drinkType: DrinkType {
    switch self {
    case .beer: .beer
    case .wine: .wine
    case .spirit: .spirit
    case .cocktail: .cocktail
    case .other: .other
    case .standardDrink: .unspecified
    }
  }
}

// MARK: - Intent

/// Logs one drink at its default size and ABV.
///
/// This is the widget's whole point: the brief's two-tap fast path collapses to a
/// single tap from the home screen. Anything the user wants to correct afterwards
/// is still editable in the app — edit-after, not gate-before.
struct LogDrinkIntent: AppIntent {
  static var title: LocalizedStringResource { "Log a Drink" }
  static var description: IntentDescription {
    IntentDescription("Logs a drink using its default size and strength.")
  }

  /// Keeps the tap in the background — opening the app would defeat the purpose.
  static var openAppWhenRun: Bool { false }

  /// **The default is load-bearing, not tidiness.**
  ///
  /// A non-optional `@Parameter` with no default is a parameter the system may need
  /// to *ask* for. When it can't resolve one, AppIntents' normal move is to prompt —
  /// which Shortcuts can do and a home-screen widget cannot. The tap is then
  /// abandoned before `perform()` is ever entered: no crash, no log, nothing.
  ///
  /// That is exactly the observed failure — the `Diagnostics.record("entered")`
  /// breadcrumb on the first line of `perform()` never appeared, at any widget size,
  /// while the intent was correctly present in the extension's metadata. Registration
  /// was never the problem; resolution was.
  ///
  /// With a default, resolution cannot fail, so there is nothing to prompt for. The
  /// value the button encodes still wins whenever it arrives — the default is only
  /// what makes the parameter answerable without a human.
  @Parameter(title: "Drink", default: .beer)
  var drinkType: QuickLogDrinkType

  /// Optional refinements for Shortcuts and Siri (ADR-0019). **Optional is
  /// load-bearing for the same reason the default above is**: an optional
  /// parameter resolves to nil without prompting, so the widget's tap still
  /// cannot be abandoned. Unspecified means the type's defaults — the same
  /// entry a widget tap produces.
  @Parameter(title: "Size (ounces)")
  var volumeOunces: Double?

  @Parameter(title: "Strength (% ABV)")
  var abvPercent: Double?

  /// Each drink is saved as its own entry (never a count on one — the log's
  /// standing rule), capped at the counter's ceiling of 12.
  @Parameter(title: "How many", default: 1)
  var quantity: Int

  /// Shown when the intent is configured in Shortcuts.
  static var parameterSummary: some ParameterSummary {
    Summary("Log \(\.$quantity) \(\.$drinkType)") {
      \.$volumeOunces
      \.$abvPercent
    }
  }

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    // Breadcrumb: a widget button that does nothing is indistinguishable from a
    // missed tap, and the extension's own logs are largely unreadable from the
    // simulator. If `Diagnostics.lastWidgetLog` is absent after a tap, the intent
    // was never dispatched; if it holds an error, the write itself failed.
    Diagnostics.record("entered")
    do {
      let container = try SharedModelContainer.make()
      Diagnostics.record("container-opened")
      let repository = DrinkRepository(context: container.mainContext)

      // Same defaults the sheet opens with, so a widget tap, a Siri phrase,
      // and a two-tap in-app log all produce identical entries; specified
      // values get the app's own bounds (DrinkDraft.forIntent). A request for
      // zero drinks writes nothing and says so — see forIntent.
      guard let draft = DrinkDraft.forIntent(
        type: drinkType.drinkType,
        volumeOunces: volumeOunces,
        abvPercent: abvPercent,
        quantity: quantity,
        region: AppSettings.storedRegion()
      ) else {
        Diagnostics.record("nothing to log")
        return .result(dialog: IntentDialog(Self.nothingLoggedLine))
      }

      let saved = try Self.write(
        draft.makeLoggedDrinks(region: AppSettings.storedRegion()),
        to: repository
      )
      Diagnostics.record("saved")

      CounterSurfaces.reload()
      // The widget ignores dialogs; Siri speaks them. Factual, like all copy.
      return .result(dialog: IntentDialog(Self.loggedLine(saved)))
    } catch {
      Diagnostics.record("failed: \(error)")
      throw error
    }
  }

  /// Writes each drink as its own entry (invariant 7) and returns exactly
  /// what landed.
  ///
  /// Every `saveOrThrow` is its own transaction, so a failure partway through
  /// leaves the earlier drinks durably written. Rethrowing there would tell
  /// the user the whole thing failed while some of it did not — and the
  /// natural response, saying the phrase again, would write those drinks a
  /// second time. So a partial write reports the true count instead; only a
  /// total failure throws, because then "it failed" is accurate. The error is
  /// still recorded as a breadcrumb either way.
  @MainActor
  static func write(_ drinks: [LoggedDrink], to repository: DrinkRepository) throws -> [LoggedDrink] {
    var saved: [LoggedDrink] = []
    for drink in drinks {
      do {
        try repository.saveOrThrow(drink)
        saved.append(drink)
      } catch {
        Diagnostics.record("partial: \(saved.count) of \(drinks.count) — \(error)")
        if saved.isEmpty { throw error }
        return saved
      }
    }
    return saved
  }

  /// "Logged: Beer, 12oz, 5% ABV." — built on `summaryLine` so every surface
  /// renders a drink identically. Never celebratory, never a total.
  ///
  /// `LocalizedStringResource`, not `String`: these are spoken, and a reply
  /// Siri reads aloud is as user-visible as anything on screen. The drink
  /// itself arrives already localized from the package (ADR-0020) and is
  /// interpolated through. The count picks between two forms by English's
  /// rule; the catalog carries the real plural variations.
  static func loggedLine(_ drinks: [LoggedDrink]) -> LocalizedStringResource {
    guard let first = drinks.first else { return nothingLoggedLine }
    let summary = first.summaryLine
    return drinks.count == 1
      ? "Logged: \(summary)."
      : "Logged \(drinks.count): \(summary) each."
  }

  static let nothingLoggedLine: LocalizedStringResource = "Nothing was logged."
}

// MARK: - Count-first intent

/// Logs one drink, seeded the same way as Today's counter — no parameter at all.
///
/// What that seed *is* became a setting in 1.2 (ADR-0023): one standard drink
/// with no type by default, or the user's usual drink. This intent follows
/// whichever is set rather than carrying its own rule, which is the whole
/// point of it being the counter's mirror.
///
/// This is the widget's mirror of the app's primary control. Parameterless on
/// purpose, twice over: it matches the count-first model (the user states *one
/// more*, not a type), and it structurally cannot repeat the resolution failure
/// that silently broke the typed intent — there is nothing to resolve.
///
/// Where it runs: in the extension that places it (the phone's Home Screen
/// widget, the watch's complication card), and neither extension mirrors the
/// store (ADR-0047, ADR-0055). The drink lands in the App Group store, and the
/// app on that device exports it from persistent history through its own
/// mirroring. From the phone's App Shortcut it runs inside the app's own
/// process instead. The Lock Screen's ＋ is `LockScreenLogOneDrinkIntent`, the
/// same write under a type of its own, so its breadcrumbs say which surface
/// ran (ADR-0062), and the "Log a drink" control's is
/// `ControlLogOneDrinkIntent`, which also runs on a locked phone (ADR-0063).
///
/// Adding is safe from an extension because `backfillHealthKit` sweeps up
/// unsampled entries on the app's next foreground. Removing is not, in
/// general: a drink the app has already mirrored to Health carries a sample
/// only the app can retire. So the widgets' −s (`RemoveOneDrinkIntent` on the
/// Home Screen, `LockScreenRemoveOneDrinkIntent` on the Lock Screen) remove
/// only what Health does not own — the watch's rule, ADR-0043 — and are
/// dimmed for the rest (ADR-0062).
struct LogOneDrinkIntent: AppIntent {
  static var title: LocalizedStringResource { "Log One Drink" }
  static var description: IntentDescription {
    IntentDescription("Logs one drink, the same way the app's counter does.")
  }

  static var openAppWhenRun: Bool { false }

  init() {
    // Which process built the widget's ＋. The typed intent used to record
    // this, until the widget stopped placing it (ADR-0023) and the Settings
    // row read "never built" forever — the exact state its bisect table says
    // means the widget never rendered its buttons.
    Diagnostics.recordIntentBuild(
      "one-drink · \(Bundle.main.bundleIdentifier ?? "unknown bundle")"
    )
  }

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let drink = try CounterIntent.logOne(tag: CounterIntent.Tag.homeScreenPlus)
    return .result(dialog: IntentDialog(LogDrinkIntent.loggedLine([drink])))
  }
}

// MARK: - The counter's ＋ and −, as the widgets run them

/// What the phone's widgets and the watch's card do when their ＋ or − is
/// tapped, written once and run by each surface's own intent type.
///
/// **The tag is a type, never a parameter.** The Lock Screen's ＋ and the Home
/// Screen widget's run in the same extension, so a breadcrumb's process label
/// cannot tell them apart (ADR-0061, Consequences). An `@Parameter` naming
/// the surface would — and would put a parameter on the one intent that is
/// parameterless so that a widget tap has nothing to resolve, and show a
/// "surface" field in Shortcuts, where `LogOneDrinkIntent` is an App Shortcut.
/// So each surface places its own parameterless type, and the type passes its
/// tag here (ADR-0062).
enum CounterIntent {
  /// What each surface's intent writes into its breadcrumbs. The Home Screen
  /// widget's ＋ keeps the tag it has always written, which the phone's App
  /// Shortcut and the watch's card share; their process labels (`app`,
  /// `watchkitapp.Widget`) tell those apart.
  enum Tag {
    static let homeScreenPlus = "one-drink"
    static let homeScreenMinus = "remove-one"
    static let lockScreenPlus = "lock one-drink"
    static let lockScreenMinus = "lock remove-one"
    static let controlPlus = "control one-drink"
  }

  /// One drink by the counter's seed: `entered (tag)`, then `saved (tag)` or
  /// `failed (tag): …`.
  @MainActor
  static func logOne(tag: String) throws -> LoggedDrink {
    Diagnostics.record("entered (\(tag))")
    do {
      let container = try SharedModelContainer.make()
      let repository = DrinkRepository(context: container.mainContext)

      // The same rule as Today's ＋ and the watch's, through the one
      // implementation (ADR-0042): the preference the user chose (ADR-0023),
      // including the default's day memory, which needs the log to find
      // today's most recently described drink.
      let drink = try repository.logOneDrink(
        seed: AppSettings.storedCounterSeed(),
        region: AppSettings.storedRegion()
      )
      Diagnostics.record("saved (\(tag))")

      CounterSurfaces.reload()
      return drink
    } catch {
      Diagnostics.record("failed (\(tag)): \(error)")
      throw error
    }
  }

  /// Today's newest drink removed, when Health does not own it (ADR-0043,
  /// ADR-0062): `entered (tag)`, then `removed (tag)`, `kept (tag) · health`,
  /// `nothing to remove (tag)` or `failed (tag): …`.
  ///
  /// Decided from the store now, never from the entry the button was drawn
  /// with: a widget drawn before the app mirrored the drink to Health still
  /// shows a live −, and the tap must still refuse it. Every outcome but a
  /// failure reloads the timelines, so a − drawn live over a drink Health now
  /// owns is redrawn dimmed. No toast and no dialog: a widget has neither, so
  /// the count is the receipt and the dimmed disc the refusal.
  @MainActor
  static func removeOne(tag: String) throws {
    Diagnostics.record("entered (\(tag))")
    do {
      let container = try SharedModelContainer.make()
      let repository = DrinkRepository(context: container.mainContext)
      switch try repository.removeRemovableNewest(on: Date()) {
      case .removed:
        Diagnostics.record("removed (\(tag))")
      case .keptByHealth:
        Diagnostics.record("kept (\(tag)) · health")
      case .nothingToday:
        Diagnostics.record("nothing to remove (\(tag))")
      }
      CounterSurfaces.reload()
    } catch {
      Diagnostics.record("failed (\(tag)): \(error)")
      throw error
    }
  }
}

/// Every surface that shows today's count, told to read it again: the
/// widgets' timelines and, on the phone, the "Log a drink" control, which
/// keeps the count it last read until it is asked (ADR-0063's amendment).
/// Every write that changes today's count ends here, in the app process
/// (through `WidgetReloads`, and the Siri intents directly) and in the
/// extensions alike. A reload is a request, not a read: the system can merge
/// requests that come close together.
enum CounterSurfaces {
  static func reload() {
    WidgetCenter.shared.reloadAllTimelines()
    #if os(iOS)
    ControlCenter.shared.reloadAllControls()
    #endif
  }

  #if os(iOS)
  /// Asks the control to read again when the count it holds was read on an
  /// earlier day, and again an hour later while that ask goes unanswered.
  /// Called from the widgets' timeline builds, which run after midnight when
  /// nothing else does; with no widget placed, the count stays stale until
  /// the app next leaves the foreground, something writes, or the control is
  /// pressed (ADR-0063's amendment).
  static func reloadControlIfStale(now: Date = Date()) {
    guard ControlCount.needsReload(
      lastRead: Diagnostics.lastControlRead,
      lastAsked: Diagnostics.lastControlStaleReload,
      now: now
    ) else { return }
    Diagnostics.recordControlStaleReload(at: now)
    Diagnostics.appendTimeline("reload control — a new day")
    ControlCenter.shared.reloadAllControls()
  }
  #endif
}

#if os(iOS)
// The phone's widgets' and control's own intents (ADR-0062, ADR-0063). iOS
// only: the watch's card places `LogOneDrinkIntent` and has no −, the watch's
// counter removes through the repository directly, and the watch has no
// control (watchOS 26 offers them; none was asked for).
//
// None of the four writes `lastIntentBuild`. That key is the Home Screen
// widget's ＋'s bisect evidence (ADR-0047), and a second writer in the same
// extension would overwrite it. The Lock Screen's builds leave their own
// trace, the `lock: read N` lines a timeline build writes, and every tap
// leaves its tagged `intent:` lines.
//
// None declares an `authenticationPolicy` but the control's. Apple documents
// the default as `.alwaysAllowed`; for a widget's button the platform's own
// rule governs instead, keeping it inactive on a locked phone whatever the
// intent says (ADR-0063).

/// The Home Screen widget's −: today's newest drink, when Health does not own
/// it. Parameterless for the reason `LogOneDrinkIntent` is — a widget tap can
/// answer no question — and not discoverable: it is the widget's, and a
/// Shortcuts action that removes a drink was not asked for.
struct RemoveOneDrinkIntent: AppIntent {
  static var title: LocalizedStringResource { "Remove One Drink" }
  static var openAppWhenRun: Bool { false }
  static var isDiscoverable: Bool { false }

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult {
    try CounterIntent.removeOne(tag: CounterIntent.Tag.homeScreenMinus)
    return .result()
  }
}

/// The Lock Screen's ＋: `LogOneDrinkIntent`'s write under a type of its own,
/// so its breadcrumbs read `(lock one-drink)` and a tap on one surface is not
/// taken for a tap on the other.
struct LockScreenLogOneDrinkIntent: AppIntent {
  static var title: LocalizedStringResource { "Log One Drink" }
  static var openAppWhenRun: Bool { false }
  static var isDiscoverable: Bool { false }

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult {
    _ = try CounterIntent.logOne(tag: CounterIntent.Tag.lockScreenPlus)
    return .result()
  }
}

/// The Lock Screen's −: `RemoveOneDrinkIntent`'s rule under a type of its own,
/// breadcrumbs `(lock remove-one)`.
struct LockScreenRemoveOneDrinkIntent: AppIntent {
  static var title: LocalizedStringResource { "Remove One Drink" }
  static var openAppWhenRun: Bool { false }
  static var isDiscoverable: Bool { false }

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult {
    try CounterIntent.removeOne(tag: CounterIntent.Tag.lockScreenMinus)
    return .result()
  }
}

/// The "Log a drink" control's action (ADR-0063): `LogOneDrinkIntent`'s
/// write, the counter's seed rule, under a type of its own, breadcrumbs
/// `(control one-drink)`.
///
/// **It runs on a locked phone**, by the owner's decision: the one route that
/// logs a drink without unlocking. A widget's button cannot, because the
/// platform keeps it inactive until the phone is unlocked; a control's intent
/// runs under its own `authenticationPolicy`. `.alwaysAllowed` is Apple's
/// documented default, and it is declared anyway, so the decision is written
/// here rather than inherited. A press-and-hold is what runs it from the Lock
/// Screen (a short tap does nothing; Phase 0, on the simulator), and the
/// Action button is a press-and-hold too.
///
/// Its own type rather than `LogOneDrinkIntent`: a control builds its action
/// every time the system loads it, and `LogOneDrinkIntent`'s initializer
/// writes `lastIntentBuild`, the Home Screen ＋'s evidence (ADR-0047). Parameterless,
/// because a press can answer no question, and not discoverable: it is the
/// control's, and Shortcuts already has `LogOneDrinkIntent`.
///
/// Before the first unlock after a restart the store is not readable, so the
/// open throws and nothing is written (inferred from the default file
/// protection, which this project does not change; the owner's device check).
struct ControlLogOneDrinkIntent: AppIntent {
  static var title: LocalizedStringResource { "Log One Drink" }
  static var openAppWhenRun: Bool { false }
  static var isDiscoverable: Bool { false }
  static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult {
    _ = try CounterIntent.logOne(tag: CounterIntent.Tag.controlPlus)
    return .result()
  }
}
#endif

// MARK: - Conversational logging (Siri)

/// The Siri-facing "log drinks" — where prompting is the point (ADR-0019).
///
/// `LogDrinkIntent`'s parameters must never prompt, because a widget tap
/// cannot answer a question. This intent inverts that on purpose: type and
/// count have **no defaults**, so Siri collects them by voice — "Which
/// drink?", "How many?" — which is what makes hands-free logging with
/// specifics possible. Size and strength stay optional (defaults per type);
/// requiring them would turn a two-answer exchange into a form read aloud.
///
/// Never placed on a widget. The no-default parameters that make it
/// conversational are exactly what would silently break a widget button.
struct LogDrinksIntent: AppIntent {
  static var title: LocalizedStringResource { "Log Drinks" }
  static var description: IntentDescription {
    IntentDescription("Logs one or more drinks, asking for the type and how many.")
  }

  static var openAppWhenRun: Bool { false }

  @Parameter(title: "Drink", requestValueDialog: "Which drink?")
  var drinkType: QuickLogDrinkType

  @Parameter(title: "How many", requestValueDialog: "How many?")
  var quantity: Int

  @Parameter(title: "Size (ounces)")
  var volumeOunces: Double?

  @Parameter(title: "Strength (% ABV)")
  var abvPercent: Double?

  static var parameterSummary: some ParameterSummary {
    Summary("Log \(\.$quantity) \(\.$drinkType)") {
      \.$volumeOunces
      \.$abvPercent
    }
  }

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let container = try SharedModelContainer.make()
    let repository = DrinkRepository(context: container.mainContext)

    // "None" is an answer, not a miscount: it writes nothing (see forIntent).
    guard let draft = DrinkDraft.forIntent(
      type: drinkType.drinkType,
      volumeOunces: volumeOunces,
      abvPercent: abvPercent,
      quantity: quantity,
      region: AppSettings.storedRegion()
    ) else {
      return .result(dialog: IntentDialog(LogDrinkIntent.nothingLoggedLine))
    }

    let saved = try LogDrinkIntent.write(
      draft.makeLoggedDrinks(region: AppSettings.storedRegion()),
      to: repository
    )

    CounterSurfaces.reload()
    return .result(dialog: IntentDialog(LogDrinkIntent.loggedLine(saved)))
  }
}

// MARK: - No alcohol today

/// Records today as alcohol-free, by voice or Shortcuts (ADR-0019).
///
/// The repository's standing rule holds here exactly as in the app: a day
/// with entries refuses the marker (evidence beats assertion), and the
/// refusal is spoken as a fact, not an error — nothing failed, the record
/// simply already says something else.
struct RecordNoAlcoholIntent: AppIntent {
  static var title: LocalizedStringResource { "Record No Alcohol Today" }
  static var description: IntentDescription {
    IntentDescription("Records today as a day with no alcohol.")
  }

  static var openAppWhenRun: Bool { false }

  init() {}

  @MainActor
  func perform() async throws -> some IntentResult & ProvidesDialog {
    let container = try SharedModelContainer.make()
    let repository = DrinkRepository(context: container.mainContext)

    // markAlcoholFreeOrThrow, not markAlcoholFree: the plain call swallows a
    // save failure and its Bool means "not refused", never "written". In the
    // app that self-corrects — the marker is re-read from a live query — but
    // a spoken "Recorded today as no alcohol." would be a claim about the
    // record that nothing backs. A throw here surfaces honestly instead.
    let recorded = try repository.markAlcoholFreeOrThrow(Date())
    // The Lock Screen and the watch's face say "No alcohol" on such a day.
    // Siri runs this with the app closed, so nothing else would tell them.
    if recorded { CounterSurfaces.reload() }
    let dialog: LocalizedStringResource = recorded
      ? "Recorded today as no alcohol."
      : "Today already has drinks logged, so it wasn't recorded as no alcohol."
    return .result(dialog: IntentDialog(dialog))
  }
}
