import DrinkTrackerCore
import SwiftData
import WidgetKit

// The counter's timeline, shared by the two hosts that draw it: the watch
// complication (`CounterComplication`, watch Phase 6; ADR-0046) and the
// iPhone's Lock Screen widget (`LockScreenCounter`; ADR-0061). Compiled into
// those two extensions and nothing else (`scripts/verify-watch-setup.py`,
// `SHARED_EXTRAS`).
//
// One difference between the hosts lives here, behind `#if os(watchOS)`: the
// sitting. The watch reads its own "Show session pace" switch and draws the
// sitting as dots on the card; the Lock Screen draws no sitting at all (the
// Lock Screen plan's decision 5), so on iOS the session is never read — and
// the phone's own `showsSessionPace` key, which shares the watch's name, is
// never consulted here.

struct CounterEntry: TimelineEntry {
  let date: Date
  /// Drinks logged today — the headline, matching Today and the home-screen
  /// widget (ADR-0046).
  let drinkCount: Int
  /// The same day in the region's units, for the band.
  let total: Double
  let region: Region
  let isMarkedAlcoholFree: Bool
  /// The active sitting, if any and if the watch's switch shows it — drawn
  /// as dots on the rectangular card and never as a number on the face.
  /// Always nil on the Lock Screen.
  let session: DrinkSession?
  /// The rolling window's band for those dots at `date`, nil for rings.
  let sessionBand: DayIntensity?
  /// The store could not be opened: the face shows the glyph and the words
  /// and no figure, rather than a zero it cannot back, and offers no ＋.
  let isUnavailable: Bool
  /// Whether today's newest drink is one the Lock Screen's − may remove
  /// (`LoggedDrink.removableNewest`, ADR-0043): read when the timeline is
  /// built, for the drawing only — the − is dimmed when it is false. The tap
  /// decides again from the store (`DrinkRepository.removeRemovableNewest`,
  /// ADR-0062). The watch's card has no −, so it never reads this.
  var canRemove = false

  /// The same fold as the counter's tile and the calendar cell (ADR-0034).
  var band: DayIntensity {
    DayIntensity.bucket(
      standardDrinks: total, isMarkedAlcoholFree: isMarkedAlcoholFree, hasEntries: drinkCount > 0
    )
  }

  static let placeholder = CounterEntry(
    date: Date(timeIntervalSince1970: 0), drinkCount: 2, total: 2, region: .unitedStates,
    isMarkedAlcoholFree: false, session: nil, sessionBand: nil, isUnavailable: false,
    canRemove: true
  )

  static func unavailable(at date: Date, region: Region) -> CounterEntry {
    CounterEntry(
      date: date, drinkCount: 0, total: 0, region: region,
      isMarkedAlcoholFree: false, session: nil, sessionBand: nil, isUnavailable: true
    )
  }
}

struct CounterProvider: TimelineProvider {
  /// One read of the store, from which every entry in a timeline is derived
  /// at its own date — the session and its band are functions of the drinks
  /// and the clock, so later entries need no second read.
  struct Snapshot {
    let recent: [LoggedDrink]
    let todaysCount: Int
    let total: Double
    let region: Region
    let isMarkedAlcoholFree: Bool
    let showsSession: Bool
    var canRemove = false

    func entry(at date: Date) -> CounterEntry {
      let session = showsSession ? SessionPace.currentSession(in: recent, now: date) : nil
      return CounterEntry(
        date: date, drinkCount: todaysCount, total: total, region: region,
        isMarkedAlcoholFree: isMarkedAlcoholFree,
        session: session,
        sessionBand: session == nil ? nil : Self.sessionBand(in: recent, now: date, region: region),
        isUnavailable: false,
        canRemove: canRemove
      )
    }

    /// The dots' band. `SessionDots` is compiled into the two watch targets
    /// only; on iOS there is never a session to colour.
    private static func sessionBand(in recent: [LoggedDrink], now: Date, region: Region) -> DayIntensity? {
      #if os(watchOS)
      return SessionDots.band(in: recent, now: now, region: region)
      #else
      return nil
      #endif
    }
  }

  func placeholder(in context: Context) -> CounterEntry {
    .placeholder
  }

  func getSnapshot(in context: Context, completion: @escaping (CounterEntry) -> Void) {
    if context.isPreview {
      completion(.placeholder)
      return
    }
    let now = Date()
    completion(Self.load(at: now)?.entry(at: now) ?? .unavailable(at: now, region: AppSettings.storedRegion()))
  }

  /// While a sitting runs, an entry at each moment the face would change on
  /// its own: when a drink leaves the two-hour window (the dots' band drains
  /// — the counter recomputes it every minute, and the face must not lag it
  /// by up to two hours) and at the session's end, `lastDrinkAt +
  /// gapThreshold`, carrying the post-session state — nothing else wakes a
  /// complication when a session ends, and without that entry a dead
  /// sitting's dots would sit on the face. The refresh is the earlier of the
  /// session's end and the next midnight, when the count resets with the
  /// day. Logging on the watch, and a change arriving from the phone's store
  /// by CloudKit, reload the timeline directly (`DrinkTrackerWatchApp`).
  ///
  /// On the Lock Screen there is no session, so the timeline is one entry
  /// and a refresh at midnight; the ＋ reloads it when it logs, and the
  /// phone app's `WidgetReloads` reloads every timeline on its own writes, on
  /// a CloudKit import and on leaving the foreground (ADR-0047).
  func getTimeline(in context: Context, completion: @escaping (Timeline<CounterEntry>) -> Void) {
    let now = Date()
    let nextMidnight = Calendar.current.nextDate(
      after: now,
      matching: DateComponents(hour: 0, minute: 0),
      matchingPolicy: .nextTime
    ) ?? now.addingTimeInterval(3600)
    #if os(iOS)
    // As the Home Screen widget's build does: after midnight, the control's
    // count belongs to yesterday until it is asked again (ADR-0063's
    // amendment).
    CounterSurfaces.reloadControlIfStale(now: now)
    #endif

    guard let snapshot = Self.load(at: now) else {
      completion(Timeline(
        entries: [.unavailable(at: now, region: AppSettings.storedRegion())],
        policy: .after(min(nextMidnight, now.addingTimeInterval(15 * 60)))
      ))
      return
    }

    let first = snapshot.entry(at: now)
    var entries = [first]
    var refresh = nextMidnight
    if let session = first.session {
      let end = session.lastDrinkAt.addingTimeInterval(SessionPace.gapThreshold)
      let horizon = min(end, nextMidnight)
      // A second past each exit and the end, so the recomputation sees the
      // drink outside the window rather than on its edge.
      // Capped: a long sitting has an exit per drink, and a timeline is not
      // the place to spend them. The earliest ones are the ones that change
      // the band; the refresh at the horizon rebuilds from there.
      let exits = snapshot.recent
        .map { min($0.loggedAt, now).addingTimeInterval(SessionPace.rollingWindow + 1) }
        .filter { $0 > now && $0 < horizon }
      for exit in Set(exits).sorted().prefix(12) {
        entries.append(snapshot.entry(at: exit))
      }
      if end < nextMidnight {
        entries.append(snapshot.entry(at: end.addingTimeInterval(1)))
      }
      refresh = horizon
    }
    completion(Timeline(entries: entries, policy: .after(refresh)))
  }

  /// Timeline callbacks run off the main actor, so this builds its own
  /// `ModelContext` rather than touching the container's `mainContext` —
  /// the home-screen widget's pattern.
  ///
  /// Neither host holds an iCloud container — the watch complication since
  /// ADR-0055, the iOS widget extension since ADR-0047 — so `open()` opens
  /// the shared store without mirroring: a timeline build reads and starts no
  /// CloudKit work. Before 1.4 each watch build started a mirroring delegate
  /// of its own beside the watch app's (seen in that process's log, set up and
  /// torn down within the build), the two-process collision TN3164 describes.
  ///
  /// Nil when the store cannot be *read*, not only when it cannot be opened:
  /// a failed fetch used to draw a confident empty day, no dots, and — through
  /// the marker read — a count and a band on a day recorded as no alcohol.
  /// Every read on this path now throws into the unavailable entry instead
  /// (ADR-0046, ADR-0047). And without the App Group, `make()` opens a private
  /// store of this extension's own and returns normally, so that is checked
  /// first.
  static func load(at now: Date) -> Snapshot? {
    guard AppGroup.isAvailable else { return nil }
    let region = AppSettings.storedRegion()
    do {
      let opened = try SharedModelContainer.open()
      let context = ModelContext(opened.container)
      let repository = DrinkRepository(context: context)
      let todays = try repository.drinksOrThrow(on: now)
      let total = todays.reduce(0) { $0 + $1.standardDrinks(in: region) }

      #if os(watchOS)
      // The sitting's raw material reaches back a day, as the counter's does,
      // so a session that began before midnight is one session (ADR-0044).
      let calendar = Calendar.current
      let floor = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) ?? now
      let recent = try context.fetch(FetchDescriptor<DrinkEntry>.since(floor)).loggedDrinks
      // The card's dots follow the same switch as the counter's row: the
      // sitting is a surface the wrist opts into (ADR-0044, ADR-0017).
      let showsSession = AppSettings.storedShowsSessionPace()
      #else
      // The Lock Screen draws no sitting (decision 5), so it reads none.
      let recent: [LoggedDrink] = []
      let showsSession = false
      #endif

      let snapshot = try Snapshot(
        recent: recent,
        todaysCount: todays.count,
        total: total,
        region: region,
        isMarkedAlcoholFree: repository.isMarkedAlcoholFreeOrThrow(now),
        showsSession: showsSession,
        canRemove: LoggedDrink.removableNewest(in: todays, on: now) != nil
      )
      note("read \(todays.count) · \(opened.mode)")
      return snapshot
    } catch {
      note("read failed — \(error)")
      return nil
    }
  }

  /// The Lock Screen's builds leave a line in Settings' widget timeline, as
  /// the Home Screen widget's do ("widget: read 2 · …"), under their own
  /// prefix so a stale count on one surface can be told from the other (the
  /// Lock Screen plan, "Diagnostics"). Collapsed: one reload wrote four to
  /// eight identical lines in a second, which would push the intents' out of
  /// a twenty-line timeline (`Breadcrumb.repeatsRecent`).
  /// The watch writes none, as before.
  private static func note(_ event: String) {
    #if os(iOS)
    Diagnostics.appendTimelineCollapsingRepeats("lock: \(event)")
    #endif
  }
}
