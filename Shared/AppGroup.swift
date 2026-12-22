import CoreData
import DrinkTrackerCore
import Foundation
import Observation
import SwiftData

/// The App Group that lets the app, its widget, the watch app and its
/// complication see the same drink log and the same region setting — one group
/// per device, since a group container is per-device.
///
/// Every target carries this identifier in its entitlements. Everything shared
/// between them — the SwiftData store and `AppSettings` — is anchored here rather
/// than in each target's private container.
enum AppGroup {
  /// Derived from the running bundle rather than hardcoded.
  ///
  /// The entitlements declare `group.$(BUNDLE_ID_PREFIX).DrinkTracker`, which is
  /// built from the same prefix as the bundle identifiers in `Signing.xcconfig`.
  /// Computing it here keeps a literal from drifting out of step with that value
  /// — a mismatch wouldn't fail to build, it would just silently give two
  /// processes two different stores.
  ///
  /// Each embedded target's bundle id is its host's plus a suffix (`.Widget`,
  /// `.watchkitapp`, `.watchkitapp.Widget`), so every process strips those to
  /// arrive at the same group as the app. The stripping is `BundleIdentity` in
  /// the core package, pinned at tier 1 for all four identifiers.
  static let identifier: String = BundleIdentity.appGroupIdentifier(hostBundleID: hostBundleID)

  /// The iCloud container, derived the same way the App Group is.
  ///
  /// The entitlement declares `iCloud.$(BUNDLE_ID_PREFIX).DrinkTracker`, which is
  /// the host app's bundle identifier with an `iCloud.` prefix — so this computes
  /// it rather than repeating the literal, for the same reason `identifier` does.
  static var iCloudContainerIdentifier: String {
    BundleIdentity.iCloudContainerIdentifier(hostBundleID: hostBundleID)
  }

  /// The host app's bundle identifier, whichever of its processes is running.
  private static var hostBundleID: String {
    BundleIdentity.hostBundleID(from: Bundle.main.bundleIdentifier ?? "")
  }

  /// Defaults visible to both targets.
  ///
  /// Falls back to `.standard` if the group is unavailable, which happens when the
  /// entitlement isn't provisioned. The app still runs in that case; the widget
  /// just won't observe a region change until signing is set up properly.
  static var defaults: UserDefaults {
    UserDefaults(suiteName: identifier) ?? .standard
  }

  /// Whether the shared container is actually reachable.
  ///
  /// Useful as a diagnostic: if this is false, the app and widget are silently
  /// reading different stores.
  static var isAvailable: Bool {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) != nil
  }
}

// MARK: - Diagnostics

/// A breadcrumb the widget extension can leave for the app to read.
///
/// The extension is a separate, short-lived process whose console output is
/// effectively unreadable from the simulator, so this is the practical way to see
/// whether a widget button actually ran. Read it with
/// `AppGroup.defaults.string(forKey: Diagnostics.lastWidgetLogKey)`.
enum Diagnostics {
  static let lastWidgetLogKey = "lastWidgetLog"

  /// The process a breadcrumb is being written from — `app`, `Widget`,
  /// `watchkitapp`, `watchkitapp.Widget`.
  static var processLabel: String {
    BundleIdentity.processLabel(bundleID: Bundle.main.bundleIdentifier ?? "unknown")
  }

  /// Stamped with the process, the date and the time. Without them, a later
  /// tap that ran would overwrite the evidence of an earlier one that did not,
  /// and no reading could say which was which — the 2026-09-16 device run.
  ///
  /// Also appended to the timeline, so an intent that ran shows *where it ran
  /// in order* — beside the app activations and widget builds around it —
  /// rather than only as the last value of one key.
  static func record(_ step: String) {
    AppGroup.defaults.set(
      Breadcrumb.stamped(step, process: processLabel, at: .now),
      forKey: lastWidgetLogKey
    )
    appendTimeline("intent: \(step)")
  }

  /// The last step any widget intent took, if one has ever run: the Home
  /// Screen widget's ＋ and −, the Lock Screen's ＋ and −, the "Log a drink"
  /// control, the watch card's ＋ (on the watch's own App Group), and the
  /// phone's App Shortcut. The tag in the step says which (ADR-0062,
  /// ADR-0063), the process label where it ran.
  static var lastWidgetLog: String? {
    AppGroup.defaults.string(forKey: lastWidgetLogKey)
  }

  static let intentBuildKey = "lastIntentBuild"

  /// Records that the widget's `LogOneDrinkIntent` was *constructed*, and by
  /// which process.
  ///
  /// Separate key from `lastWidgetLog` on purpose: construction and execution are
  /// different events, and one overwriting the other is what made the last round of
  /// this inconclusive. Together they bisect the remaining possibilities —
  ///
  /// - build absent → the widget never rendered its buttons at all
  /// - build present, `lastWidgetLog` absent → the tap never reached `perform()`,
  ///   which is dispatch or parameter resolution
  /// - both present → the intent ran, and the fault is in what it did
  ///
  /// Written by `LogOneDrinkIntent` alone: the Home Screen widget's ＋, and the
  /// phone's App Shortcut, whose value names the app's bundle. The Lock
  /// Screen's ＋, both −s and the "Log a drink" control are types of their own
  /// that never write it (ADR-0062, ADR-0063), so it stays the Home Screen
  /// ＋'s evidence. The Lock Screen's
  /// equivalent of "build present" is a `lock: read N` line in the timeline,
  /// which each of its timeline builds writes.
  ///
  /// Diagnostic scaffolding. It writes on every timeline render, which is why it
  /// records something cheap.
  static func recordIntentBuild(_ description: String) {
    AppGroup.defaults.set(
      Breadcrumb.stamped(description, process: processLabel, at: .now),
      forKey: intentBuildKey
    )
  }

  static let timelineKey = "diagnosticTimeline"

  /// How many lines the timeline keeps.
  static let timelineLimit = 20

  /// A short, ordered record of the events that decide what the home-screen
  /// widget shows: each intent step (`record`), each widget build and what it
  /// read, each reload the app asks for and why, each CloudKit import that
  /// fails, and each time the app comes to the front.
  ///
  /// A list rather than a value, because the act of reading a single value
  /// overwrites it — opening the app to look is an app activation.
  ///
  /// **How to read a ＋ or − tap that seemed to do nothing** (ADR-0047). A tap
  /// that ran shows `intent: entered (<tag>) · Widget` at the time of the tap:
  /// `one-drink` and `remove-one` for the Home Screen widget, `lock one-drink`
  /// and `lock remove-one` for the Lock Screen (ADR-0062), and `control
  /// one-drink` for the "Log a drink" control, which runs on a locked phone
  /// too (ADR-0063). A tap on a dimmed −, which is disabled, runs no intent
  /// and opens the app.
  /// A tap that landed outside the ＋ and opened the app shows `app active`
  /// at that time and no `intent:` line — and *not* the absence of a widget
  /// build, because the app asks the widget to redraw for several reasons of
  /// its own around an activation. A tap that shows neither never reached the
  /// app or the intent. The timeline cannot tell a missed tap from opening the
  /// app on purpose; the time of the tap is what separates them.
  ///
  /// What it cannot show: a widget whose App Group does not resolve writes to
  /// its own private defaults, which this list is not — so that failure is the
  /// glyph on the widget with no widget lines here at all. And it is written
  /// from two processes with no lock, so two writes in the same instant can
  /// drop a line. Diagnostics, not a record.
  static func appendTimeline(_ event: String) {
    let line = Breadcrumb.stamped(event, process: processLabel, at: .now)
    let lines = AppGroup.defaults.stringArray(forKey: timelineKey) ?? []
    AppGroup.defaults.set(
      Breadcrumb.appending(line, to: lines, limit: timelineLimit),
      forKey: timelineKey
    )
  }

  /// `appendTimeline`, except that a line which only repeats a recent one —
  /// the same event from the same process in the same minute, among the last
  /// eight — is not written again (`Breadcrumb.repeatsRecent`). For writers
  /// that fire in bursts, every widget timeline build among them: one Lock
  /// Screen reload wrote four to eight identical read lines in a second, and
  /// one Home Screen widget reload four (`WidgetIntentTests` holds the widget
  /// extension to this writer).
  static func appendTimelineCollapsingRepeats(_ event: String) {
    let line = Breadcrumb.stamped(event, process: processLabel, at: .now)
    let lines = AppGroup.defaults.stringArray(forKey: timelineKey) ?? []
    guard !Breadcrumb.repeatsRecent(line, in: lines) else { return }
    AppGroup.defaults.set(
      Breadcrumb.appending(line, to: lines, limit: timelineLimit),
      forKey: timelineKey
    )
  }

  static var timeline: [String] {
    AppGroup.defaults.stringArray(forKey: timelineKey) ?? []
  }

  static var lastIntentBuild: String? {
    AppGroup.defaults.string(forKey: intentBuildKey)
  }

  static let storeModeKey = "storeMode"

  /// Which configuration the shared store was last opened with.
  ///
  /// "requested" is doing real work in that string. Opening with CloudKit enabled
  /// says nothing about whether mirroring then succeeded — see `cloudKitStatus`.
  ///
  /// Both degraded modes are invisible from the UI otherwise: losing CloudKit
  /// looks exactly like "nothing has synced yet", and losing the store entirely
  /// looks like an empty log. Recording the mode is what makes them
  /// distinguishable after the fact.
  ///
  /// **Only the two apps' `StoreSession` writes it**: at launch, with the mode
  /// `SharedModelContainer.open()` hands back, and again if a launch that ran
  /// on memory opens the store later. The key is last-writer-wins across every
  /// process in the group, and `isStoreInMemory` — the one release-visible
  /// degraded state (ADR-0004) — reads it, so it has to mean *what this app
  /// runs on*. When `open()` itself wrote it, any later open overwrote that: an
  /// extension a second after the app fell back to memory, or a Siri intent
  /// running in the app's own process, would erase the warning while the app
  /// kept writing to memory (ADR-0047).
  static func recordStoreMode(_ mode: String) {
    AppGroup.defaults.set(mode, forKey: storeModeKey)
  }

  static var storeMode: String? {
    AppGroup.defaults.string(forKey: storeModeKey)
  }

  static let cloudKitStatusKey = "cloudKitStatus"

  /// Whether CloudKit mirroring is *actually* working, as opposed to requested.
  ///
  /// These are different questions, which a device run made obvious. Opening the
  /// container with `cloudKitDatabase: .automatic` succeeds even with no iCloud
  /// account: `ModelContainer(…)` returns normally and `NSCloudKitMirroringDelegate`
  /// fails afterwards, asynchronously, with `CKAccountStatusNoAccount`. So
  /// `storeMode` can only ever report what was asked for — it is written before
  /// the answer exists.
  ///
  /// This is the answer, and it has to be fetched separately.
  static func recordCloudKitStatus(_ status: String) {
    AppGroup.defaults.set(status, forKey: cloudKitStatusKey)
  }

  static var cloudKitStatus: String? {
    AppGroup.defaults.string(forKey: cloudKitStatusKey)
  }

  static let cloudKitStatusCodeKey = "cloudKitStatusCode"

  /// Machine-readable form of the same answer, for the release-facing Settings
  /// row — UI copy maps from this rather than parsing the diagnostic string.
  static func recordCloudKitStatusCode(_ code: String) {
    AppGroup.defaults.set(code, forKey: cloudKitStatusCodeKey)
  }

  static var cloudKitStatusCode: String? {
    AppGroup.defaults.string(forKey: cloudKitStatusCodeKey)
  }

  static let watchContextSentKey = "lastWatchContextSent"

  /// On the phone: the last publish of the settings bridge (watch Phase 2,
  /// ADR-0041) — what was sent and when, or what went wrong. The bridge is a
  /// silent channel by design (latest value wins, delivered whenever the watch
  /// is next reachable), so this is the only way to see it did anything.
  static func recordWatchContextSent(_ description: String) {
    AppGroup.defaults.set(description, forKey: watchContextSentKey)
  }

  static var lastWatchContextSent: String? {
    AppGroup.defaults.string(forKey: watchContextSentKey)
  }

  static let watchContextReceivedKey = "lastWatchContextReceived"

  /// On the watch: when the phone built the last context the watch applied.
  /// `nil` means no context has ever arrived, which is how the counter (Phase
  /// 3) tells "the region has not been set yet" from "the US, by choice" —
  /// `AppSettings.storedRegion()` alone cannot, since it falls back to the US.
  static func recordWatchContextReceived(sentAt: Date) {
    AppGroup.defaults.set(sentAt.timeIntervalSince1970, forKey: watchContextReceivedKey)
  }

  static var lastWatchContextReceived: Date? {
    (AppGroup.defaults.object(forKey: watchContextReceivedKey) as? Double)
      .map(Date.init(timeIntervalSince1970:))
  }

  static let controlReadKey = "lastControlCountRead"
  static let controlStaleReloadKey = "lastControlStaleReload"

  /// When the "Log a drink" control last read today's count (ADR-0063's
  /// amendment). A control keeps the value it last read until it is asked
  /// again, so this is how a widget's timeline build, which runs at midnight,
  /// tells that the number on the Lock Screen belongs to an earlier day.
  static var lastControlRead: Date? {
    (AppGroup.defaults.object(forKey: controlReadKey) as? Double)
      .map(Date.init(timeIntervalSince1970:))
  }

  static func recordControlRead(at date: Date) {
    AppGroup.defaults.set(date.timeIntervalSince1970, forKey: controlReadKey)
  }

  /// When a stale count last asked the control to read again, so a timeline
  /// build asks again only an hour later (`ControlCount.staleRetryInterval`),
  /// not at every build while no control is placed to answer it.
  static var lastControlStaleReload: Date? {
    (AppGroup.defaults.object(forKey: controlStaleReloadKey) as? Double)
      .map(Date.init(timeIntervalSince1970:))
  }

  static func recordControlStaleReload(at date: Date) {
    AppGroup.defaults.set(date.timeIntervalSince1970, forKey: controlStaleReloadKey)
  }

  static let syncSucceededKey = "lastSyncSucceededAt"
  static let syncFailureKey = "lastSyncFailure"

  /// When CloudKit mirroring last moved data on this device, either way.
  ///
  /// The third question, and the only one that is actually about *syncing*.
  /// `storeMode` says what was asked for; `cloudKitStatus` says whether the
  /// account exists. Neither says whether a byte ever moved, and the owner's
  /// evening of 2026-09-15 is what that gap looks like from outside: two
  /// devices drifting apart while the Settings row said "Syncing with
  /// iCloud", which it printed from the account status alone.
  ///
  /// Written from `NSPersistentCloudKitContainer`'s own event notification,
  /// which reports each import and export with an end date and a result.
  static func recordSyncSuccess(at date: Date) {
    AppGroup.defaults.set(date.timeIntervalSince1970, forKey: syncSucceededKey)
    AppGroup.defaults.removeObject(forKey: syncFailureKey)
  }

  static var lastSyncSucceededAt: Date? {
    (AppGroup.defaults.object(forKey: syncSucceededKey) as? Double)
      .map(Date.init(timeIntervalSince1970:))
  }

  /// The last mirroring failure, kept until something succeeds. A transient
  /// failure that the next retry clears leaves nothing behind, which is what
  /// makes a value here worth reading.
  static func recordSyncFailure(_ description: String) {
    AppGroup.defaults.set(description, forKey: syncFailureKey)
  }

  static var lastSyncFailure: String? {
    AppGroup.defaults.string(forKey: syncFailureKey)
  }

  /// Whether anything has ever synced on this device. The difference between
  /// "your log follows your iCloud account" as a promise and as a fact.
  static var hasEverSynced: Bool { lastSyncSucceededAt != nil }

  static let healthPairingReadsKey = "lastHealthPairingReads"
  /// Phase 3's single line, superseded by the per-metric table above it and
  /// removed on the next read so the plist carries one shape.
  private static let healthPairingReadLegacyKey = "lastHealthPairingRead"

  /// The last read the health pairing made of Apple Health, per metric:
  /// which metric, how many calendar days were asked for, and how long the
  /// store took (ADR-0049). The owner's answer to Phase 0's open question on
  /// query cost — measured by the code that ships, read off Settings'
  /// Diagnostics on a real phone — rather than by a probe. One line per
  /// metric, because a render that shows two rows makes two reads, and a
  /// single line would keep only whichever finished last.
  ///
  /// Everything this key can hold passes through `Breadcrumb.healthRead`,
  /// whose three arguments are a name, a day count and a duration; the
  /// dictionary's keys are those same names. No sample, no value, no count
  /// of days that had one: this is the App Group, and the pairing's rule is
  /// that nothing read from Health is written anywhere (plan decision 5). A
  /// duration is a fact about the store, not the person.
  static func recordHealthPairingRead(_ metric: String, days: Int, seconds: Double) {
    var lines = AppGroup.defaults.dictionary(forKey: healthPairingReadsKey) as? [String: String] ?? [:]
    lines[metric] = Breadcrumb.stamped(
      Breadcrumb.healthRead(metric, days: days, seconds: seconds), process: processLabel, at: .now)
    AppGroup.defaults.set(lines, forKey: healthPairingReadsKey)
    AppGroup.defaults.removeObject(forKey: healthPairingReadLegacyKey)
  }

  /// Each metric's last read, by the metric's name. Empty until a read has
  /// been made on this device.
  static var lastHealthPairingReads: [(metric: String, line: String)] {
    let lines = AppGroup.defaults.dictionary(forKey: healthPairingReadsKey) as? [String: String] ?? [:]
    return lines.keys.sorted().compactMap { key in lines[key].map { (key, $0) } }
  }

  /// Whether the store fell back to memory — the one state where nothing at all
  /// is being saved. Surfaced in release builds, not just diagnostics.
  static var isStoreInMemory: Bool {
    storeMode?.hasPrefix("IN MEMORY") == true
  }

  /// Whether the diagnostics UI should be shown.
  ///
  /// Debug builds always. **TestFlight builds too**, which is the point: the widget
  /// dispatch question can only be answered on a real device, and a tester holding a
  /// Release build has no way to read the breadcrumb — so the only report they can
  /// make is "nothing happened", which is precisely the answer that distinguishes
  /// nothing. A build that can't be diagnosed can't be tested.
  ///
  /// App Store builds never. TestFlight is identified by its sandbox receipt, which
  /// is the standard signal and the only one that separates TestFlight from a
  /// production install — both are Release, so `#if DEBUG` cannot tell them apart.
  static var isVisible: Bool {
    #if DEBUG
    return true
    #else
    return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
    #endif
  }
}

// MARK: - Shared store

enum SharedModelContainer {
  /// Built from the versioned schema so this and `CurrentSchema` cannot name
  /// different model sets — see `SchemaVersions.swift` for the version story.
  static let schema = Schema(versionedSchema: CurrentSchema.self)

  /// Where the store lives.
  ///
  /// Identical for every configuration below. The App Group is what makes the app
  /// and the widget one app, so it is never the thing a fallback gives up.
  private static var groupContainer: ModelConfiguration.GroupContainer {
    AppGroup.isAvailable ? .identifier(AppGroup.identifier) : .automatic
  }

  private static func configuration(
    cloudKit: ModelConfiguration.CloudKitDatabase
  ) -> ModelConfiguration {
    ModelConfiguration(schema: schema, groupContainer: groupContainer, cloudKitDatabase: cloudKit)
  }

  /// Builds the container every process opens.
  ///
  /// Deliberately takes no options, so every process opens the store with
  /// *identical* configuration (PRD invariant 5) and no call site can drift.
  ///
  /// **What happens in a process with no iCloud container entitlement** — the
  /// home-screen widget, and from 1.4 the watch complication (ADR-0055):
  /// `.automatic` opens on the first rung *without mirroring*, and its writes
  /// land and persist. On
  /// 2026-09-16 the simulator's widget extension wrote three `DrinkEntry` rows
  /// whose persistent-history transactions name
  /// `com.shawnsemmes.DrinkTracker.Widget`, and the app displayed them. The app's
  /// own mirroring is expected to export such rows from persistent history:
  /// TN3163 names a context save, or a remote-change notification the running
  /// app observes, as what schedules an export. When the app exports them after
  /// an extension's write is not documented. On the owner's watch, on an Xcode
  /// build (CloudKit Development), the watch app sent the complication's writes
  /// only once it was opened, one after 21 minutes 46 seconds (ADR-0055,
  /// "Measured on the owner's devices"); on the phone it has not been observed.
  /// An earlier comment here (6f759f6) said writes from such a
  /// process "fail silently". That was never observed: it was written while the
  /// widget's one-tap log was failing for a different reason, which 17853f3
  /// found four days later — a non-optional `@Parameter` with no default, which
  /// abandoned the tap during resolution, before `perform()` was entered. It is
  /// retracted (ADR-0004, 2026-09-16 amendment). The argument that still points
  /// the same way is TN3164's: one process manages sync, so on each device the
  /// app mirrors and neither extension holds the entitlement (ADR-0047 for the
  /// widget, ADR-0055 for the complication).
  ///
  /// That is also why the CloudKit fallback lives *here* rather than at the call
  /// site. The app used to carry its own fallback that dropped the group container
  /// as well as CloudKit, while the widget had no fallback at all — so one iCloud
  /// failure sent the app to a private store and left the widget with no store,
  /// which is precisely the silent split this type exists to prevent. One ladder,
  /// every process.
  ///
  /// Losing sync is a degradation; losing the widget is a broken feature. So the
  /// fallback keeps the App Group and gives up only the mirroring.
  ///
  /// **Unverified (Tier 4, see docs/PRD.md §4):** whether a store that *was*
  /// mirrored reopens cleanly without CloudKit. Both processes now run the same
  /// ladder, so they agree at any given moment, but two processes opening the
  /// store while iCloud availability is changing could still land on different
  /// rungs. Confirming that needs a device. So does the rest of ADR-0055's
  /// check, on a TestFlight build before 1.4 ships: when a write by an extension
  /// that does not mirror, into a store its app is actively mirroring, reaches
  /// CloudKit through the app. Seen once on the watch, after 21 minutes 46
  /// seconds, with no bound documented; not yet on the phone.
  static func make() throws -> ModelContainer {
    try open().container
  }

  /// `make()`, plus which rung the store opened on. Records nothing: the two
  /// apps' `StoreSession` writes `Diagnostics.storeMode` with the mode this
  /// returns, and every other caller only reads it (see `recordStoreMode`).
  static func open() throws -> (container: ModelContainer, mode: String) {
    do {
      let container = try ModelContainer(
        for: schema,
        migrationPlan: DrinkTrackerMigrationPlan.self,
        configurations: configuration(cloudKit: .automatic)
      )
      return (container, "shared, CloudKit requested")
    } catch {
      let container = try ModelContainer(
        for: schema,
        migrationPlan: DrinkTrackerMigrationPlan.self,
        configurations: configuration(cloudKit: .none)
      )
      return (container, "shared, no CloudKit — \(error)")
    }
  }

  /// What an app runs on when the store cannot be opened at all: the same
  /// schema in memory, so it launches and says so rather than crash-looping a
  /// reader who then has no way to their log (ADR-0004). Nothing in it outlives
  /// the process. `StoreSession` is its one caller.
  ///
  /// **Never mirrored to iCloud, which has to be said.** A configuration that
  /// names no CloudKit database takes the app's own, for memory as for a file.
  /// `StoreSession` carries what memory holds into the store once that opens, and
  /// the store sends it from there. Sent from both, each drink would be two in
  /// iCloud, and count twice on every device.
  static func inMemory() -> ModelContainer {
    try! ModelContainer(
      for: schema,
      migrationPlan: DrinkTrackerMigrationPlan.self,
      configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    )
  }
}

/// The store one launch of an app runs on, and its way back when that store
/// could not be opened (ADR-0004's 2026-12-21 amendment).
///
/// Both apps used to open the store once, in `init`, and a process that started
/// while it was out of reach stayed on memory for the rest of its life, however
/// often it was brought to the front: started before the first unlock after a
/// restart, say, or with the disk full. `retryIfInMemory()` asks again, and each
/// app calls it whenever it becomes active.
///
/// **What was logged meanwhile goes into the store before the app moves to
/// it**, all of it or none. Moving first would make those drinks vanish from
/// the screen at the moment things got better. If the store opens but cannot
/// take them, the app stays on memory, where they still are, and asks again
/// next time.
///
/// Observable, so the view that hands `container` to the screens is rebuilt when
/// it changes. The opener and the breadcrumb are passed in for the tests.
@MainActor
@Observable
final class StoreSession {
  /// What the app's screens read and write.
  private(set) var container: ModelContainer
  /// Whether that is memory standing in for the store, so nothing is saved.
  private(set) var isInMemory: Bool

  /// The memory the app has moved on from. A `ModelContext` does not keep its
  /// container alive, and asking one whose container has gone for anything is a
  /// crash. A foreground sweep that was waiting its turn when the store opened
  /// still holds the old context, so its container is kept as long as the app.
  @ObservationIgnored private var outgrown: ModelContainer?

  @ObservationIgnored private let open: () throws -> (container: ModelContainer, mode: String)
  @ObservationIgnored private let recordMode: (String) -> Void

  /// What asking again did.
  enum Retry {
    /// The store is open already, as on every ordinary launch.
    case notNeeded
    /// The store opened and holds what memory held; the app runs on it now.
    case reopened
    /// Still on memory: the store would not open, or would not take the rows.
    case failed(any Error)
  }

  init(
    open: @escaping () throws -> (container: ModelContainer, mode: String) = SharedModelContainer.open,
    recordMode: @escaping (String) -> Void = Diagnostics.recordStoreMode
  ) {
    self.open = open
    self.recordMode = recordMode
    do {
      let opened = try open()
      container = opened.container
      isInMemory = false
      recordMode(opened.mode)
    } catch {
      container = SharedModelContainer.inMemory()
      isInMemory = true
      // The prefix is what `Diagnostics.isStoreInMemory` looks for.
      recordMode("IN MEMORY — nothing will be saved — \(error)")
    }
  }

  /// Opens the store if this launch could not, carries what memory holds into
  /// it, and only then moves the app to it.
  func retryIfInMemory() -> Retry {
    guard isInMemory else { return .notNeeded }
    do {
      let opened = try open()
      try DrinkRepository(context: opened.container.mainContext)
        .takeIn(DrinkRepository(context: container.mainContext))
      outgrown = container
      container = opened.container
      isInMemory = false
      recordMode(opened.mode)
      return .reopened
    } catch {
      return .failed(error)
    }
  }
}

/// Watches what CloudKit mirroring actually does, and records it through
/// `Diagnostics`.
///
/// SwiftData mirrors through `NSPersistentCloudKitContainer`, which posts an
/// event for every setup, import and export — twice each, once when it starts
/// and once when it ends, the ending one carrying a result. Observing it needs
/// no container handle, no new entitlement and no polling: it is the same
/// plain `NotificationCenter` observation the watch app already runs for
/// `.NSPersistentStoreRemoteChange`.
///
/// This exists because the app had no way to tell a working sync from a
/// stalled one. Three questions were being conflated: what the store was
/// opened with (`Diagnostics.storeMode`), whether an iCloud account exists
/// (`cloudKitStatus`, one round trip against the local daemon), and whether
/// data has actually moved. Only the third is syncing, and nothing measured
/// it — so Settings printed "Syncing with iCloud" on the strength of the
/// second, which is how two devices could drift apart for an evening while
/// the app said they were in step.
///
/// It records and does not act. Nothing here retries, forces or schedules
/// anything: the transfers are the system's to schedule, this project sets no
/// networking policy at all, and a record that pretended otherwise would be
/// the same kind of claim it exists to retire.
enum CloudKitSyncMonitor {
  nonisolated(unsafe) private static var observer: NSObjectProtocol?

  /// Idempotent, so an app may call it from `init` without guarding.
  static func start() {
    guard observer == nil else { return }
    observer = NotificationCenter.default.addObserver(
      forName: NSPersistentCloudKitContainer.eventChangedNotification,
      object: nil,
      queue: .main
    ) { note in
      guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
        as? NSPersistentCloudKitContainer.Event else { return }
      // Only the ending half of each pair carries a result.
      guard let endDate = event.endDate else { return }
      record(event, endedAt: endDate)
    }
  }

  private static func record(_ event: NSPersistentCloudKitContainer.Event, endedAt: Date) {
    guard event.succeeded else {
      // A setup failure is the "no account" shape and is worth keeping; so is
      // a failed transfer. Either way the description names the kind, because
      // "export failed" and "import failed" send a reader to different places.
      Diagnostics.recordSyncFailure("\(name(of: event.type)) failed — \(event.error?.localizedDescription ?? "no reason given")")
      return
    }
    // A successful *setup* is not a byte moved: it means the mirroring
    // delegate started, which `storeMode` already claims. Only a transfer
    // counts as having synced.
    switch event.type {
    case .import, .export:
      Diagnostics.recordSyncSuccess(at: endedAt)
    default:
      break
    }
  }

  private static func name(of type: NSPersistentCloudKitContainer.EventType) -> String {
    switch type {
    case .setup: "setup"
    case .import: "import"
    case .export: "export"
    @unknown default: "sync"
    }
  }
}
