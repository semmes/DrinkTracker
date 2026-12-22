import Combine
import ComponentsKit
import DrinkTrackerCore
import SwiftData
import SwiftUI

/// Screen 4 — Today. Home surface and the entry point for every log.
///
/// The first of the five tabs (ADR-0040): the other surfaces sit beside it in
/// the tab bar, so this screen carries no chrome of its own — no toolbar, and
/// no sheet for Settings, which is a tab like the rest. The stack this sits in
/// belongs to `AppTabs`.
///
/// One tap of ＋ logs a drink. Everything else on the screen exists to say what
/// that tap just did: the band behind the number is the day's own amount on the
/// calendar's scale, the pill says which drink ＋ is following, and the list
/// below is the same data the number counts (ADR-0034).
struct TodayView: View {
  @Environment(AppSettings.self) private var settings
  @Environment(HealthKitService.self) private var health
  @Environment(\.modelContext) private var context

  /// Everything since the start of the day this view was built, newest first;
  /// the trend screens run their own wider query. The lower bound only ever
  /// grows older relative to now, so the window keeps covering today —
  /// `todaysEntries` cuts it down to the current calendar day.
  @Query private var recentEntries: [DrinkEntry]
  @Query private var alcoholFreeDays: [AlcoholFreeDay]
  /// Spending dated on or after the day this view was built (ADR-0066), cut
  /// to today by `todaysSpending` the way `todaysEntries` cuts the drinks.
  /// Drawn only while Track spending is on.
  @Query private var recentSpending: [SpendingEntry]

  /// Bumped when the calendar day changes, so `todaysEntries` re-evaluates.
  @State private var dayChanged = Date()

  /// Today's entries, decided by the calendar day *now* rather than the day
  /// the view was built.
  ///
  /// The query's lower bound is fixed at init and nothing rebuilt the view
  /// across midnight, so an app suspended overnight and resumed showed
  /// yesterday's rows as today — while ＋, − and the day template, which read
  /// the clock, already acted on the new day. Filtering the wider query by
  /// the current day, and re-running that on the day-change notification and
  /// on every foregrounding, keeps the number, the list, and the controls on
  /// the same day.
  private var todaysEntries: [DrinkEntry] {
    _ = dayChanged
    return recentEntries.filter { Calendar.current.isDateInToday($0.loggedAt) }
  }

  /// Whether today's last read failed — as distinct from a day with nothing in
  /// it, which is what a failed query otherwise looks like here: the first
  /// fetch that fails hands back no rows, and the hero drew a confident 0 over
  /// them (ADR-0004's 2026-09-16 amendment). A refetch that fails keeps the
  /// last rows it had, which is a count from before whatever change asked for
  /// the refetch, so it is treated the same.
  ///
  /// The two values are read first, and that order is load-bearing: a query
  /// fetches when its value is read, and `fetchError` read before that answers
  /// for the fetch before — nil, on the first pass over a store that cannot be
  /// read (measured). The error clears when a later fetch succeeds, and a
  /// query fetches again only when the store changes: a write from this app,
  /// the widget, Health's sweep or a CloudKit import, or a relaunch.
  private var isTodayUnreadable: Bool {
    _ = recentEntries
    _ = alcoholFreeDays
    return _recentEntries.fetchError != nil || _alcoholFreeDays.fetchError != nil
  }

  /// Whether this screen's log is memory standing in for a store that could not
  /// be opened, so nothing logged here is being saved (ADR-0004). Read from the
  /// container this view was given: when the store opens later, the whole page
  /// is rebuilt on it (`StoreSession`).
  private var isStoreInMemory: Bool { store.repository.isInMemory }

  @State private var draft: DrinkDraft?
  /// The imported entry being given typed details, if any (ADR-0016).
  @State private var adopting: LoggedDrink?
  /// The entry this session's last save produced — set on every save, never
  /// cleared. Read through `currentLastLogged`, which is what decides whether
  /// the screen still shows it.
  @State private var lastLogged: LoggedDrink?
  @State private var deletion = DeletionCoordinator()
  /// A spending entry removed in today's day sheet, recoverable after it
  /// closes, as the calendar keeps its own (Phase 3's review).
  @State private var spendingRemoval = SpendingRemoval()
  /// A spending entry to add from Today's "Add spending".
  @State private var spendingRequest: SpendingSheetRequest?
  /// The day sheet for today, which "Spent today" opens.
  @State private var showsTodaySheet = false
  /// What that sheet's caption says ＋ logs under the usual-drink seed, read
  /// once when the sheet opens (`openTodaySheet`): that seed needs the whole
  /// log, and Today reads the whole log on no render (see `counterSeed`). Nil
  /// when the read failed, and the sheet then shows no caption, since ＋ logs
  /// nothing then (ADR-0042's 2026-09-16 amendment).
  @State private var todaySheetUsualSeed: LoggedDrink?

  /// The tail of the counter's ± operations. Each new one awaits the previous,
  /// so mutations run strictly in order and each resolves its target from the
  /// store at execution time — two minus taps remove two drinks even when the
  /// first is still mid-write, and a minus queued behind a plus removes the
  /// drink that plus created. Same serialization as the calendar's day sheet
  /// (ADR-0013).
  @State private var counterOps: Task<Void, Never>?

  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  init() {
    let startOfDay = Calendar.current.startOfDay(for: Date())
    _recentEntries = Query(FetchDescriptor<DrinkEntry>.since(startOfDay))
    // The stored date is `YYYY-MM-DD`, so a string comparison is a date
    // comparison (`DrinkRepository.spendingOrThrow(from:through:)`).
    let since = CalendarDate(containing: Date(), calendar: .current)?.isoString ?? ""
    _recentSpending = Query(filter: #Predicate<SpendingEntry> { $0.date >= since })
  }

  /// Today's spending, by the calendar day now, like `todaysEntries`. Empty
  /// when the read failed, which `isTodaysSpendingUnreadable` reports, so the
  /// Spent line says so rather than showing a figure from a read that did not
  /// answer.
  private var todaysSpending: [SpendingRecord] {
    _ = dayChanged
    let entries = recentSpending
    guard _recentSpending.fetchError == nil,
      let today = CalendarDate(containing: Date(), calendar: .current)
    else { return [] }
    let key = today.isoString
    return entries.filter { $0.date == key }.compactMap(\.record)
  }

  /// Whether today's spending read failed: value first, then `fetchError`
  /// (`isTodayUnreadable` says why). With no line at all, a failed read looked
  /// like a day with nothing spent (Phase 3's review, 2026-12-14).
  private var isTodaysSpendingUnreadable: Bool {
    _ = recentSpending
    return _recentSpending.fetchError != nil
  }

  var body: some View {
    // The counter beside today's drinks on a window wider than tall — iPhone
    // Duo open or half open, iPad in landscape — so a half-open Duo's fold runs
    // between them rather than through the count (ADR-0065). Everywhere else,
    // every iPhone included, it is the one list it always was.
    SideBySidePage { isSideBySide in
      todayList(includesDrinks: !isSideBySide)
    } secondary: {
      drinksList
    }
    .navigationTitle("Today")
    .tabRootTitle()
    .safeAreaInset(edge: .bottom) {
      // Not while today cannot be read: Undo writes the drink back, and this
      // screen offers nothing that acts on a day it could not read.
      // Built only while there is something to undo, so an empty stack's
      // padding never takes room from the list (History's lesson).
      if !isTodayUnreadable, spendingRemoval.recentlyRemoved != nil || deletion.recentlyDeleted != nil {
        VStack(spacing: GlassTokens.Spacing.tight) {
          if !showsTodaySheet, let removed = spendingRemoval.recentlyRemoved {
            UndoSpendingBar(removed: removed) {
              spendingRemoval.undo(using: DrinkRepository(context: context))
            }
            .screenMargin()
          }
          if let drink = deletion.recentlyDeleted {
            UndoDeleteBar(drink: drink) {
              Task { await deletion.undo(using: store) }
            }
          }
        }
        .padding(.bottom, GlassTokens.Spacing.tight)
      }
    }
    .animation(.smooth(duration: 0.25), value: deletion.recentlyDeleted)
    .animation(.smooth(duration: 0.25), value: spendingRemoval.recentlyRemoved)
    .sheet(item: $draft) { current in
      DrinkDetailSheet(draft: current) { saved in
        lastLogged = saved
        draft = nil
      } onCancel: {
        draft = nil
      }
    }
    .sheet(item: $adopting) { imported in
      // The adopted row updates in place a few points below, so this does not
      // also claim the "last logged" line — adoption fills in a drink that was
      // already in the log, it does not add one.
      DrinkDetailSheet(adopting: imported) { _ in
        adopting = nil
      } onCancel: {
        adopting = nil
      }
    }
    .sheet(item: $spendingRequest) { request in
      switch request {
      case .new(let date):
        SpendingSheet(newOn: date)
      case .edit(let record):
        // Today opens no entry to edit; the day sheet does, with its Undo. Kept
        // so the request type stays one, and without Remove, so nothing here
        // can remove an entry with no Undo (Phase 3's review).
        SpendingSheet(editing: record)
      }
    }
    .sheet(isPresented: $showsTodaySheet) {
      todaySheet
    }
    // As the calendar closes its day sheet when its read fails: drawn from
    // today's rows, the sheet would show a count nobody read, with controls
    // that act on it (Phase 3's review).
    .onChange(of: isTodayUnreadable) { _, unreadable in
      if unreadable { showsTodaySheet = false }
    }
    .task {
      runForegroundSweep()
    }
    .onChange(of: scenePhase) { _, phase in
      // Anything logged from the widget while the app was away lands without a
      // Health sample; sweep those up on return. Drinks other apps put into
      // Health flow in on the same sweep, and the iCloud check rides along,
      // since the user can sign in while the app is backgrounded and nothing
      // else would notice.
      if phase == .active {
        dayChanged = Date()
        runForegroundSweep()
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
      dayChanged = Date()
    }
  }

  /// The page: the counter, then today's entries beneath it unless they have a
  /// pane of their own beside it (ADR-0065).
  ///
  /// A List rather than a ScrollView so today's entries get native
  /// swipe-to-delete. The counter sits in a chrome-less first section so the
  /// screen still reads as one surface rather than a form.
  private func todayList(includesDrinks: Bool) -> some View {
    List {
      // Lowered only where the page is one list: the phone in one hand. Side by
      // side, the counter keeps the place ADR-0065 measured at the Duo's fold.
      counterSection(lowered: includesDrinks)

      if includesDrinks && !isTodayUnreadable {
        todaysDrinksSection
      }
    }
    .modifier(TodayListChrome(failedRemovals: deletion.failedRemovals))
  }

  /// Today's entries in the pane beside the counter, on a wide window
  /// (ADR-0065). The same section as under the counter, in a list of its own,
  /// so its rows keep their swipes, taps and Undo exactly as they are there.
  ///
  /// A list takes its 20pt margin only at a window's edge, and this pane's
  /// leading edge is the middle of the window: its rows started 0.3pt from it
  /// (iPhone Duo simulator, 2026-12-10), where the calendar's and Trends'
  /// panes, padded by `screenMargin`, start 20pt in. The padding gives it the
  /// margin the window edge would.
  private var drinksList: some View {
    List {
      if !isTodayUnreadable {
        todaysDrinksSection
      }
    }
    .modifier(TodayListChrome(failedRemovals: deletion.failedRemovals))
    .safeAreaPadding(.leading, GlassTokens.Spacing.screenMargin)
  }

  private func counterSection(lowered: Bool) -> some View {
    Section {
      VStack(spacing: GlassTokens.Spacing.block) {
        // Above whichever hero is drawn: on memory the count below is only what
        // this launch has logged.
        if isStoreInMemory { StorageWarningStrip() }
        if isTodayUnreadable {
          unreadableHero
        } else {
          counterHero
          SessionPaceCard()
        }
      }
      // The unreadable state is lowered too, so the page does not jump when a
      // read recovers. The strip stands in that room when it shows, so ＋ and −
      // stay about where they are.
      .padding(
        .top,
        GlassTokens.Spacing.tight + (lowered && !isStoreInMemory ? TodayCounterPosition.lowering : 0)
      )
    }
    .listRowBackground(Color.clear)
    .listRowSeparator(.hidden)
    .listRowInsets(EdgeInsets(
      top: 0,
      leading: GlassTokens.Spacing.screenMargin,
      bottom: GlassTokens.Spacing.section,
      trailing: GlassTokens.Spacing.screenMargin
    ))
  }

  /// The foreground sweep — authorization refresh, what Health has and is owed
  /// (`DrinkStore.sweep`), iCloud probe — chained so two triggers never run it at once.
  ///
  /// `.task` and the scene-phase change both fire on a cold launch. Unchained,
  /// the second sweep fetched the same sample-less rows while the first was
  /// suspended on the HealthKit save, and every widget- or Siri-logged drink
  /// got two samples in Health, one of them orphaned for good. Same shape as
  /// `counterOps`: each sweep awaits the previous, so a tap that lands
  /// mid-sweep is picked up by the next, and a sweep that finds nothing to do
  /// costs one fetch.
  ///
  /// The chain is the service's, not this view's. A store that opens after a
  /// launch on memory rebuilds every screen (`StoreRoot`), and for a moment there
  /// were two Todays, each with a chain of its own: both backfilled the drinks
  /// just carried in.
  private func runForegroundSweep() {
    let store = store
    let health = health
    // The app may be left while a sweep waits for iCloud (`CloudArrival`), and what it
    // waits to do is then done before iOS suspends the app.
    let time = BackgroundTime(for: "Health sweep") { CloudArrival.shared.timeIsUp() }
    Task { @MainActor in
      await health.sweeps.take {
        // Refresh first: the guards below read the authorization state, and
        // the system's remembered answer can change while the app is away.
        health.refreshAuthorization()
        await store.sweep()
        await CloudKitStatusProbe.refresh()
      }
      time.end()
    }
  }

  private var store: DrinkStore {
    DrinkStore(context: context, health: health)
  }

  // MARK: - The counter

  /// One number, and it is the log itself.
  ///
  /// The first cut of this screen showed two numbers — the day's total on top and
  /// a batch counter below — which asked the user to hold a distinction the design
  /// had invented. Now the counter *is* today: plus logs a drink the moment it is
  /// tapped, minus removes the most recent one through the same path as a
  /// swipe-delete (undo bar included), and the number can never disagree with the
  /// list below because they are the same data.
  ///
  /// Standard drinks demote to a caption. The count is the number people think in;
  /// the region-lensed figure stays one line away for when the two diverge.
  private var counterHero: some View {
    VStack(spacing: GlassTokens.Spacing.tight) {
      // Upper bound keeps one tap of headroom past the count, so the thirteenth
      // drink of a heavy night is still recordable (12 is a soft floor, not a cap).
      CountStepper(
        value: liveCount,
        range: 0...max(12, todaysEntries.count + 1),
        style: .hero,
        unitLabel: "Drinks today",
        band: todayIntensity
      )

      Text(todaysEntries.count == 1 ? "drink today" : "drinks today")
        .font(.subheadline)
        .foregroundStyle(.secondaryInk)
        .accessibilityHidden(true)

      // The precise figure, one line down. Reads "≈ 2.6 standard drinks" — or
      // "≈ 4.5 units" under the UK lens, where count and measure diverge most.
      //
      // It also names the quantity the band above is keyed to, which is what
      // makes the colour checkable rather than atmospheric (ADR-0034).
      if total > 0 {
        Text(verbatim: StandardDrink.liveEstimate(total, region: settings.effectiveRegion))
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
          // Its own element in this stack, so the label is what VoiceOver
          // speaks — "Approximately 2.6 standard drinks" rather than the "≈"
          // symbol, which has no reading. Composed verbatim because the
          // package already translated it (same as `DrinkDetailSheet`).
          .accessibilityLabel(
            Text(verbatim: StandardDrink.accessibleEstimate(total, region: settings.effectiveRegion))
          )
      }

      HeroBandLegend(active: todayIntensity)
        .padding(.top, 2)

      if let template = typedDayTemplate {
        PlusModePill(
          template: template,
          seed: counterSeed,
          onRecordStandardDrink: recordStandardDrink,
          onRepeatTemplate: { repeatDrink(template) }
        )
        .padding(.top, GlassTokens.Spacing.tight)
      }

      lastLoggedLine

      if todaysEntries.isEmpty {
        VStack(spacing: GlassTokens.Spacing.tight) {
          if isTodayMarkedAlcoholFree {
            markedTodayState
          } else {
            // No caption under the button (owner's review, 2026-09-08 —
            // ADR-0034 amendment): the empty day used to explain what ＋ logs
            // here, and the owner ruled the sentence unnecessary. The rule it
            // stated is unchanged — ＋ writes `counterSeed` — and the pill
            // still says it once a described drink exists, as does the day
            // sheet.
            SUButton(model: .primary("Record no alcohol today")) {
              store.markAlcoholFree(Date())
            }
          }

          // The typed path has to exist on an empty day too — it is the day
          // with the least to go on. The Logged-today heading that normally
          // carries it does not render until there is a row. While Track
          // spending is on it is the first of the two adds instead.
          if settings.tracksSpending {
            // More room than the text link takes, 24pt in all: the two adds are
            // glyphs over words, and 8pt under the filled button sat too close
            // (the owner's phone test, 2026-12-14). Switch off, the link keeps
            // its 8pt, so the page is as it was.
            spendingAdds
              .padding(.top, GlassTokens.Spacing.section - GlassTokens.Spacing.tight)
          } else {
            addDrinkTypeButton
          }
        }
        .padding(.top, GlassTokens.Spacing.regular)
      } else if settings.tracksSpending {
        spendingAdds
          .padding(.top, GlassTokens.Spacing.tight)
      }
    }
    .frame(maxWidth: .infinity)
  }

  /// The two adds under the counter while Track spending is on, the design's
  /// option B (approved 2026-12-13), and the quiet "Spent today" line under
  /// them once today has an entry.
  private var spendingAdds: some View {
    let spent = todaysSpending
    return VStack(spacing: 0) {
      SpendingAddsPair(
        hasSpending: !spent.isEmpty,
        onAddDrinkType: { draft = DrinkDraft.standardDrink(region: settings.effectiveRegion) },
        onAddSpending: {
          if let today = CalendarDate(containing: Date(), calendar: .current) {
            spendingRequest = .new(today)
          }
        }
      )
      if isTodaysSpendingUnreadable {
        // Said, not left blank: no line reads as nothing spent today.
        Text("Today's spending couldn't be read.")
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
          .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
      } else if !spent.isEmpty {
        SpentTodayLine(totals: SpendingSummary.totals(of: spent)) {
          openTodaySheet()
        }
      }
    }
  }

  /// The day sheet for today, as the calendar opens it for any day (the
  /// owner's answer of 2026-12-13: "Spent today" opens the day sheet). Its
  /// counter is Today's own: the same ＋, − and Undo, so the two cannot
  /// disagree.
  private var todaySheet: some View {
    let usesStandardSeed = settings.counterSeed == .standardDrink
    return DayLogSheet(
      day: Date(),
      existingDrinks: todaysEntries.loggedDrinks.sorted { $0.loggedAt > $1.loggedAt },
      isMarkedAlcoholFree: isTodayMarkedAlcoholFree,
      markerIsFromHealth: isTodayMarkedFromHealth,
      // What ＋ would log, by the write path's own rule: under the standard-
      // drink seed `counterSeed`, live from today's rows as Today's own pill
      // reads it; under the usual-drink seed, read once when the sheet opened.
      // The first cut read the whole log on every render of Today while the
      // sheet was up (Phase 3's review).
      seed: usesStandardSeed ? counterSeed : todaySheetUsualSeed,
      deletion: deletion,
      spendingRemoval: spendingRemoval,
      onAddDrink: addOneDrink,
      onAddStandardDrink: recordStandardDrink,
      onRemoveMostRecent: removeMostRecent,
      onRemoveDrink: removeDrink,
      onUndoDelete: { Task { await deletion.undo(using: store) } },
      onMarkAlcoholFree: { store.markAlcoholFree(Date()) },
      onClearAlcoholFree: { store.unmarkAlcoholFree(Date()) },
      onEditDrink: { drink in
        showsTodaySheet = false
        draft = DrinkDraft(editing: drink)
      },
      opensAtSpending: true,
      showsSeedCaption: usesStandardSeed || todaySheetUsualSeed != nil
    )
  }

  /// Opens today's day sheet, reading the usual-drink seed for its caption
  /// once here rather than on every render while the sheet is open.
  private func openTodaySheet() {
    todaySheetUsualSeed = settings.counterSeed == .usualDrink
      ? try? store.repository.nextQuickDrink(seed: .usualDrink, region: settings.effectiveRegion)
      : nil
    showsTodaySheet = true
  }

  /// The counter when today could not be read (ADR-0004's 2026-09-16
  /// amendment): the drop glyph where the figure goes and the words, as the
  /// home-screen widget and the watch complication draw the same state
  /// (ADR-0047) — no figure, no band, and none of the controls.
  ///
  /// No ＋ or −, no pill, no "Record no alcohol today", no "Add drink type", and
  /// no rows beneath: each of them acts on, or states, a day this screen has
  /// just failed to read. A ＋ beside no figure logs blind, and a tap whose
  /// effect cannot be seen invites the second tap that logs a duplicate; the
  /// no-alcohol button is offered on a day that *looks* empty, which is the
  /// one thing a failed read cannot say. The sentence is the one thing added
  /// over the widget's drawing: this is a screen someone came to act on, and
  /// a glyph with its controls gone and no word reads as a broken app.
  private var unreadableHero: some View {
    VStack(spacing: GlassTokens.Spacing.tight) {
      // The band tile's own 126pt, so the screen does not jump when a read
      // recovers; the glyph at three quarters of the bare numeral, the
      // widget's proportion.
      Image(decorative: DrinkType.Symbol.standard)
        .font(.system(size: 63, weight: .semibold))
        .foregroundStyle(.primary)
        .frame(minHeight: 126)

      Text("drinks today")
        .font(.subheadline)
        .foregroundStyle(.secondaryInk)

      Text("Today's drinks couldn't be read.")
        .font(.footnote)
        .foregroundStyle(.secondaryInk)
        .multilineTextAlignment(.center)
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
  }

  /// Today's own band — the same fold and the same palette as the calendar
  /// cell for this day, so the two can never disagree about one day (ADR-0034).
  ///
  /// `total` is already region-lensed, so a UK reader's tile re-expresses along
  /// with every other figure (invariant 3).
  private var todayIntensity: DayIntensity {
    DayIntensity.bucket(
      standardDrinks: total,
      isMarkedAlcoholFree: isTodayMarkedAlcoholFree,
      hasEntries: !todaysEntries.isEmpty
    )
  }

  /// The drink ＋ would log right now, under the standard-drink seed. Built by
  /// the write path's own function, so a caption describing it cannot drift
  /// from what the button does.
  ///
  /// Today's entries are the whole input, and that is exact rather than a
  /// shortcut: `quickCount`'s standard-drink branch reads only `dayTemplate`,
  /// which filters to the day. The usual-drink seed would need the whole log,
  /// and since the owner's 2026-09-08 review nothing on Today describes it —
  /// the empty day's caption, the one site that did (through a wrapper that
  /// owned that fetch), is gone — so Today never runs an unbounded query for
  /// a caption.
  private var counterSeed: LoggedDrink {
    DrinkDraft.countSeedPreview(
      from: todaysEntries.loggedDrinks,
      seed: .standardDrink,
      region: settings.effectiveRegion
    )
  }

  /// The counter's binding writes straight to the log: an increment saves a
  /// seeded drink, a decrement deletes today's most recent entry. The getter
  /// re-reads the query, so the displayed number is always the stored truth —
  /// there is no separate counter state to fall out of sync.
  private var liveCount: Binding<Int> {
    Binding(
      get: { todaysEntries.count },
      set: { newValue in
        let current = todaysEntries.count
        if newValue > current {
          addOneDrink()
        } else if newValue < current {
          removeMostRecent()
        }
      }
    )
  }

  /// Chains a ± operation behind whatever is already running (see `counterOps`).
  private func enqueueCounterOp(_ op: @escaping @MainActor () async -> Void) {
    let previous = counterOps
    counterOps = Task { @MainActor in
      await previous?.value
      await op()
    }
  }

  /// One drink, logged now, by whichever seed the user chose (ADR-0023, and
  /// its day-memory revision): under the default, a day starts at one
  /// standard drink and the count follows the most recent drink the user
  /// described *today*; under the usual-drink seed, the type they log most.
  /// The same rule as the widget's ＋ and the watch's, through the one
  /// implementation — `DrinkRepository.nextQuickDrink` (ADR-0042) — and the
  /// calendar's day sheet (see `DrinkDraft.quickCount`).
  ///
  /// History is fetched inside the op, after any pending write has committed —
  /// which is also what makes rapid taps follow a just-described drink; this
  /// view otherwise only queries today.
  ///
  /// A history that cannot be read logs nothing (ADR-0042's 2026-09-16
  /// amendment) — the count simply does not move, as it does not for a save
  /// that fails, and the timeline says why. A failed save is written nowhere,
  /// Health included (`DrinkStore.save` records it on the timeline).
  private func addOneDrink() {
    let store = store
    let region = settings.effectiveRegion
    let seed = settings.counterSeed
    enqueueCounterOp {
      let drink: LoggedDrink
      do {
        drink = try store.repository.nextQuickDrink(seed: seed, region: region)
      } catch {
        Diagnostics.appendTimeline("Today ＋ not saved — history unreadable: \(error)")
        return
      }
      if let saved = try? await store.save(drink) { lastLogged = saved }
    }
  }

  /// The way back to plain standard drinks after describing a typed one
  /// (ADR-0023 revision): logs one untyped standard drink now, which both
  /// records this drink and — being the day's newest entry — is what the ＋
  /// repeats from here on. No stored mode to reset; the log is the memory.
  private func recordStandardDrink() {
    let store = store
    let region = settings.effectiveRegion
    enqueueCounterOp {
      let drink = DrinkDraft.standardDrink(region: region).makeLoggedDrink(region: region)
      if let saved = try? await store.save(drink) { lastLogged = saved }
    }
  }

  /// The drink today's ＋ will repeat, when that is a typed one the user
  /// described — the condition for offering the way back. Nil under the
  /// usual-drink seed (that mode has no day memory) and while the day is
  /// already on standard drinks.
  private var typedDayTemplate: LoggedDrink? {
    guard settings.counterSeed == .standardDrink else { return nil }
    guard let template = DrinkDraft.dayTemplate(
      on: Date(), in: todaysEntries.loggedDrinks, calendar: .current
    ), !template.isTypeUnspecified else { return nil }
    return template
  }

  /// Removes today's most recent entry through the same path as a swipe-delete,
  /// so the Health sample is retired and the undo bar appears. The victim is
  /// fetched fresh inside the op — after the previous ± has fully committed —
  /// so rapid taps each remove a different drink.
  private func removeMostRecent() {
    let store = store
    let deletion = deletion
    enqueueCounterOp {
      // Most recent entry the app owns: imported Health entries are read-only
      // mirrors of another app's data, so minus skips past them to the newest
      // drink logged here (ADR-0014). A day that cannot be read removes
      // nothing, rather than reading as a day with nothing to remove.
      let today: [LoggedDrink]
      do {
        today = try store.repository.drinksOrThrow(on: Date())
      } catch {
        Diagnostics.appendTimeline("Today − not saved — day unreadable: \(error)")
        return
      }
      guard let recent = today.first(where: { !$0.isImportedFromHealth }) else { return }
      await deletion.delete(recent, using: store)
    }
  }

  /// A drink the day sheet's swipe removes: that drink, by the swipe-delete's
  /// path, chained behind any ± still writing, as the sheet's minus is.
  private func removeDrink(_ drink: LoggedDrink) {
    let store = store
    let deletion = deletion
    enqueueCounterOp {
      await deletion.delete(drink, using: store)
    }
  }

  private var isTodayMarkedAlcoholFree: Bool {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: Date())
    return alcoholFreeDays.contains { $0.marks(today, in: calendar) }
  }

  /// Whether another app's Health zero is what marked today (ADR-0025).
  private var isTodayMarkedFromHealth: Bool {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: Date())
    return alcoholFreeDays.contains { $0.isImportedFromHealth && $0.marks(today, in: calendar) }
  }

  /// Factual in both directions: states what was recorded, awards nothing.
  private var markedTodayState: some View {
    VStack(spacing: GlassTokens.Spacing.tight) {
      Label("Recorded as no alcohol today", image: DrinkType.Symbol.alcoholFree)
        .font(.subheadline)
        .foregroundStyle(.secondaryInk)
      if isTodayMarkedFromHealth {
        // Mirrored from another app, so read-only here — same as the day
        // sheet, same reason as an imported drink (ADR-0014). Logging a
        // drink still clears it.
        Text("From Apple Health")
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
      } else {
        // No "Remove that record" here (owner's review, 2026-09-08 —
        // ADR-0034 amendment): ＋ is the way back. A logged drink clears the
        // marker (`DrinkRepository.saveOrThrow`), and − then removes that
        // drink if the tap was only a correction, leaving the day blank. The
        // sentence says so rather than offering a second control; the day
        // sheet keeps its link.
        Text("Tap the plus sign to change that.")
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
      }
    }
    .frame(maxWidth: .infinity)
  }

  // MARK: - Repeat

  /// Logs an identical drink at the current time — a new entry, not an edit, so the
  /// original stays exactly where it was.
  private func repeatDrink(_ drink: LoggedDrink) {
    let store = store
    let region = settings.effectiveRegion
    let copy = DrinkDraft.repeating(drink, region: region).makeLoggedDrink(region: region)
    // Enqueued like every other ± now that this is the pill's right segment,
    // a thumb's width from −. `DrinkStore.save` used to await the HealthKit
    // write *before* the row reached the store, so an unchained repeat left a
    // window in which − fetched the log, could not see the new drink, and
    // deleted the previous one instead — right count, wrong entry, and a
    // retired Health sample the user never asked to remove. The row now lands
    // first, but its sample id is still recorded after an await, and a −
    // interleaved there would make the save retract the sample it just wrote;
    // chained, ± stays in the order it was tapped. `copy.loggedAt` is fixed at tap
    // time, so waiting its turn does not move the drink.
    enqueueCounterOp {
      if let saved = try? await store.save(copy) { lastLogged = saved }
    }
  }

  // MARK: - Today's drinks

  /// Today's entries, newest first, each removable and editable in place.
  ///
  /// Logging by accident is a one-tap mistake — from the quick-add row or the
  /// widget — so undoing it should be visible on the same screen rather than
  /// buried in History.
  @ViewBuilder
  private var todaysDrinksSection: some View {
    // Newest first, like History and the day sheet. The drink you just logged
    // is the one you look for, the one − takes back, and the one most likely to
    // need correcting — so it belongs where the eye lands, not at the end of a
    // list that grows all evening (ADR-0013's amendment, reverted on the
    // owner's review).
    //
    // `recentEntries` is already reverse-sorted by the query descriptor, and
    // `todaysEntries` only filters it, so this is stating the order rather than
    // establishing it — kept explicit so the screen does not silently change
    // direction if that descriptor ever does.
    let drinks = todaysEntries.loggedDrinks.sorted { $0.loggedAt > $1.loggedAt }
    if !drinks.isEmpty {
      Section {
        // Deliberately a row rather than a `header:`. A plain list pins its
        // headers and draws them on nothing, so at accessibility sizes the
        // first row scrolled underneath the typed-drink link and the two overlapped.
        // The heading has nothing to gain from following the scroll — it
        // labels a list that is a handful of rows long.
        listHeader
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)

        ForEach(drinks) { drink in
          // Imported Health entries are read-only mirrors, exactly as they are
          // in History (ADR-0014): no edit, because there is no size or strength
          // to correct, and no remove, because the delete path retracts the
          // sample from Health — and that sample belongs to the app that wrote
          // it. Adoption is the one door out (ADR-0016).
          if drink.isImportedFromHealth {
            if drink.isAdoptable {
              row(drink)
                .contentShape(.rect)
                .onTapGesture { adopting = drink }
                .swipeActions(edge: .leading) {
                  Button {
                    adopting = drink
                  } label: {
                    Label("Add details", systemImage: "square.and.pencil")
                  }
                  .tint(.accentColor)
                }
            } else {
              // No tap, no chevron, no swipe: Remove would reach
              // `health.retireSample` on another app's UUID.
              row(drink, isTappable: false)
            }
          } else {
            row(drink)
              .contentShape(.rect)
              .onTapGesture { draft = DrinkDraft(editing: drink) }
              .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                  Task { await deletion.delete(drink, using: store) }
                } label: {
                  Label("Remove", systemImage: "trash")
                }
              }
              .swipeActions(edge: .leading) {
                Button {
                  draft = DrinkDraft(editing: drink)
                } label: {
                  // An untyped drink borrows adoption's vocabulary (ADR-0016):
                  // there is nothing recorded to correct, only facts to add.
                  // Same destination either way — the sheet asks for a type
                  // when the entry has none (ADR-0023).
                  drink.isTypeUnspecified
                    ? Label("Add details", systemImage: "square.and.pencil")
                    : Label("Edit", systemImage: "pencil")
                }
                .tint(.accentColor)
              }
          }
        }

        // Under the rows rather than over them: it describes what tapping one
        // does, and a hint above a list is read before there is anything to
        // apply it to.
        //
        // The condition is `isTypeUnspecified`, not the broader
        // `!recordsSizeAndStrength` — that one is also false for a Health
        // import, and an import is not a drink whose type the reader declined
        // to give. Promising "left alone it counts as one standard drink"
        // over a day of imported rows would describe a choice nobody made,
        // and a multi-count import cannot be tapped at all.
        //
        // And only while there is a row a tap can reach. A day whose only
        // rows are multi-count imports renders them read-only (`isTappable:
        // false` above), and "Tap a drink to change what it was" over those
        // answers no tap. The prototype's ternary chose between the two
        // sentences and never considered the third case (ADR-0034's
        // deviation list).
        if drinks.contains(where: { !$0.isImportedFromHealth || $0.isAdoptable }) {
          Text(drinks.contains(where: \.isTypeUnspecified)
            ? "Tap a drink to say what it was — left alone it counts as one standard drink."
            : "Tap a drink to change what it was.")
            .font(.caption)
            .foregroundStyle(.secondaryInk)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
      }
    }
  }

  /// "Logged today" and the way into the typed path.
  @ViewBuilder
  private var listHeader: some View {
    let stack = dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: GlassTokens.Spacing.tight))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline))

    stack {
      Text("Logged today")
        .font(.caption)
        .foregroundStyle(.secondaryInk)
        // Explicit, because this is a row rather than a `header:` — see the
        // note where it is placed. A plain `Text` in a list carries no header
        // trait, so rotor navigation would lose the only landmark on Today.
        .accessibilityAddTraits(.isHeader)

      if !dynamicTypeSize.isAccessibilitySize { Spacer() }

      // The typed path, now one always-available link rather than a persisted
      // disclosure holding four buttons (ADR-0009's own reopen clause). The
      // sheet opens on an untyped standard drink, so it asks "what was it?"
      // first and only then offers size and strength — and with no time
      // control, because this is a new entry, not a retroactive one
      // (invariant 2). While Track spending is on, it is the first of the two
      // adds under the counter instead, so it is not here twice.
      if !settings.tracksSpending {
        addDrinkTypeButton
      }
    }
  }

  /// The way into the typed path, rendered in the Logged-today heading and —
  /// on an empty day, which has no heading — under the counter.
  ///
  /// The 44pt floor and the hit shape are inside the label, not on the Button:
  /// a `Button`'s tap gesture is attached to its label, so a frame applied
  /// outside it grows the layout without growing the target. Same shape as
  /// `SizePill` and the Settings rows.
  private var addDrinkTypeButton: some View {
    Button {
      draft = DrinkDraft.standardDrink(region: settings.effectiveRegion)
    } label: {
      Text("Add drink type")
        .font(.footnote.weight(.medium))
        .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .foregroundStyle(Color.accentColor)
  }

  /// One row, with the entry this session just logged marked.
  ///
  /// `lastLogged`, not "whatever − would remove": the tint answers "where did
  /// the thing I just tapped go", which is why it is `@State` that a relaunch
  /// clears rather than something derived from the log. On a newest-first list
  /// the two are usually the same row anyway — the top one.
  private func row(_ drink: LoggedDrink, isTappable: Bool = true) -> some View {
    TodayDrinkRow(
      drink: drink,
      region: settings.effectiveRegion,
      isTappable: isTappable,
      isMostRecent: drink.id == currentLastLogged?.id
    )
  }

  // MARK: - Supporting figures

  /// Today's total in the current region's units — the caption under the counter.
  private var total: Double {
    todaysEntries.loggedDrinks.reduce(0) {
      $0 + $1.standardDrinks(in: settings.effectiveRegion)
    }
  }

  /// `lastLogged` while its row is still on today's list; nil otherwise.
  ///
  /// The state is set on every save and never cleared, and both readers — the
  /// line under the counter and the row tint — go through this rather than
  /// the raw state. Cleared state would be the wrong fix: the tint answers
  /// "where did my tap land" (see `row`), so the line must not be derived
  /// from `todaysEntries.first` — a widget or Health row is not something
  /// this session logged — but a line naming a drink that is no longer in
  /// the log is a claim about nothing, and its Edit re-inserted the removed
  /// entry through `DrinkStore.save`'s insert-on-missing-id path. Reading
  /// presence off the query also gives the right answer without new state
  /// in every case that used to be wrong: − or swipe-Remove hides the line,
  /// Undo brings it back, and midnight clears it with the rest of the day.
  private var currentLastLogged: LoggedDrink? {
    guard let lastLogged,
          todaysEntries.contains(where: { $0.entryID == lastLogged.id }) else { return nil }
    return lastLogged
  }

  /// The "last logged" line only appears once something has been logged this
  /// session, and carries the Edit affordance for the edit-after pattern.
  @ViewBuilder
  private var lastLoggedLine: some View {
    if let current = currentLastLogged {
      HStack(spacing: GlassTokens.Spacing.tight) {
        Text(current.summaryLine)
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
        Button("Edit") {
          draft = DrinkDraft(editing: current)
        }
        .font(.footnote.weight(.medium))
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
      }
      .padding(.top, GlassTokens.Spacing.tight)
      .transition(.opacity.combined(with: .move(edge: .top)))
      .animation(.smooth, value: current)
    }
  }

}

/// What Today's lists share, so the counter's list and the drinks' pane beside
/// it on a wide window (ADR-0065) cannot drift apart.
private struct TodayListChrome: ViewModifier {
  let failedRemovals: Int

  func body(content: Content) -> some View {
    content
      .listStyle(.plain)
      // Rebuilt from the data after a removal that wrote nothing, whose swipe
      // had already animated its row away (`DeletionCoordinator.failedRemovals`).
      .id(failedRemovals)
      .scrollContentBackground(.hidden)
      .scrollBounceBehavior(.basedOnSize)
  }
}

// `DrinkDraft`'s `Identifiable` conformance (which `.sheet(item:)` relies on)
// lives in DrinkTrackerCore with the type — a conformance declared here on an
// imported type was retroactive, and Xcode rightly warned about it.

/// Where Today's counter sits on its page (the owner, 2026-12-13).
///
/// 1.6 moved the five tabs' titles into the navigation bar's own row (ADR-0040's
/// 2026-12-10 amendment), which gave every page the 52pt a large title had taken
/// below that row, and on Today raised ＋ and − by the same 52pt: on an iPhone 15
/// Pro their centres sat 184pt from the top of an 852pt screen, a fifth of the way
/// down, where a thumb on a phone held in one hand reaches least well. After days
/// of use the owner found them harder to tap. Today alone takes space back below
/// its title, so the other pages keep what 1.6 gave them.
///
/// The owner tried 0, 52, 104 and 156pt on their own phone in Debug builds and
/// kept 52 (2026-12-13), so the trial's menu is gone.
enum TodayCounterPosition {
  /// Points added above the counter on a page that is one list. 52 puts ＋ and −
  /// where 1.5 drew them.
  static let lowering: CGFloat = 52
}
