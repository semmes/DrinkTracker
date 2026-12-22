import DrinkTrackerCore
import Foundation
import SwiftData

/// Why a day could not be read — distinct from a day with nothing in it.
enum DayReadError: Error {
  /// The calendar could not produce the end of the day asked for.
  case unrepresentableDay
}

/// SwiftData writes, with no HealthKit involvement.
///
/// Shared by the app and the widget. The widget deliberately stops here: writing to
/// Health from a short-lived extension process is unreliable, so anything it logs
/// lands with `healthKitSampleID == nil` and the app mirrors it to Health on next
/// launch (see `DrinkStore.backfillHealthKit`).
struct DrinkRepository {
  let context: ModelContext

  init(context: ModelContext) {
    self.context = context
  }

  // MARK: - A store that could not be opened (ADR-0004)

  /// Whether this log is memory standing in for a store that could not be
  /// opened, so nothing in it outlives the process.
  ///
  /// Asked of the container itself rather than of `Diagnostics.storeMode`, which
  /// any process in the App Group can write. While it is true the app writes
  /// nothing to Health and takes nothing from it (`DrinkStore`), and Today says
  /// that nothing is being saved.
  var isInMemory: Bool {
    context.container.configurations.contains(where: \.isStoredInMemoryOnly)
  }

  /// Writes everything `other` holds into this store: what an app logged on
  /// memory, once the store it could not open does open (`StoreSession`).
  ///
  /// By the rules a tap's write keeps, so they hold between a day's drinks and
  /// its marker across the two stores: a drink logged on memory clears a stored
  /// marker on its day, and a day recorded as no alcohol on memory is refused if
  /// the store has drinks on it.
  ///
  /// All of it in one save, or none of it. A store that took some rows and
  /// refused the rest left the reader on memory, where a drink removed from the
  /// screen may already have landed; the next try had no way to know, and the
  /// drink came back.
  func takeIn(_ other: DrinkRepository, calendar: Calendar = .current) throws {
    let drinks = try other.historyOrThrow().sorted { $0.loggedAt < $1.loggedAt }
    let markers = try other.read(FetchDescriptor<AlcoholFreeDay>())
    let spending = try other.read(FetchDescriptor<SpendingEntry>())
    try commit {
      for drink in drinks {
        try place(drink, calendar: calendar)
      }
      for marker in markers {
        try placeMarker(on: marker.start(in: calendar), calendar: calendar)
      }
      for entry in spending {
        guard let record = entry.record else { continue }
        try place(record, recordedAt: entry.recordedAt, unknownPlace: entry.unknownPlace)
      }
    }
  }

  // MARK: - Drinks

  /// Inserts, or overwrites in place when an entry with this id already exists.
  ///
  /// The overwrite is what makes edit-after replace the original's contribution to
  /// the daily total rather than adding a duplicate.
  func save(_ drink: LoggedDrink) {
    try? saveOrThrow(drink)
  }

  /// Same as `save`, but surfaces the failure.
  ///
  /// Used by the widget's intent, where a swallowed error looks exactly like a
  /// missed tap and there is no UI to notice the missing entry — and by every
  /// other write that must be able to say it did not happen.
  ///
  /// **Both reads answer before anything changes, and a save that fails
  /// leaves nothing behind** (ADR-0004's third 2026-09-16 amendment). The
  /// reads used to run after the insert and through `try?`: on a store that
  /// could not be read the day's markers read as none, so nothing was
  /// deleted, the save failed, and the insert stayed pending in the context —
  /// where the next save that worked wrote a drink onto a day still marked
  /// no alcohol, the contradiction ADR-0011 forbids. An edit whose id read
  /// failed inserted a second row with the same id the same way.
  func saveOrThrow(_ drink: LoggedDrink, calendar: Calendar = .current) throws {
    try commit { try place(drink, calendar: calendar) }
  }

  /// `saveOrThrow`'s changes, made and not saved.
  private func place(_ drink: LoggedDrink, calendar: Calendar) throws {
    let existing = try entryOrThrow(with: drink.id)
    // Evidence beats assertion: a drink landing on a day marked alcohol-free
    // removes the marker. Leaving it dormant would be worse than a visible
    // contradiction — it would resurrect the moment the entries were deleted,
    // claiming abstinence for a day the user just said had drinks. Sitting here
    // rather than in the UI means every write path gets it: the app, the
    // calendar backfill, and the widget's intent alike.
    // Every marker on the day, not the first: two can land on one day when
    // two devices act before CloudKit merges, and each contradicts the drink.
    let markers = try alcoholFreeDaysOrThrow(on: drink.loggedAt, calendar: calendar)

    if let existing {
      existing.apply(drink)
    } else {
      context.insert(DrinkEntry(drink))
    }
    for marker in markers {
      context.delete(marker)
    }
  }

  /// Makes changes and saves them, or puts the context back as it was and throws.
  ///
  /// Every write in this type ends here. A failed `ModelContext.save()` keeps
  /// its changes pending, and the context writes them on the next save that
  /// works — a drink the reader was never told had landed, arriving later
  /// beside the retry they made meanwhile. Rolling back makes a thrown error
  /// mean what it says: nothing changed. It discards every pending change in
  /// the context, not only this write's, which is safe because no write here
  /// leaves a change unsaved — the rule `DrinkStore.backfillHealthKit` keeps
  /// too, by recording each sample id as its own save.
  ///
  /// The rollback is then settled, for whatever reads this context next, if the
  /// store still answers reads (`settle`).
  private func commit(_ changes: () throws -> Void = {}) throws {
    do {
      try changes()
      try context.save()
    } catch {
      context.rollback()
      try? settle()
      throw error
    }
  }

  /// Every read in this type, made on a context that is settled.
  private func read<Model: PersistentModel>(_ descriptor: FetchDescriptor<Model>) throws -> [Model] {
    try settle()
    return try context.fetch(descriptor)
  }

  /// Finishes a rollback, by having the store answer something.
  ///
  /// On iOS 26 a context rolled back after a failed save goes on answering as
  /// if the write had landed until the store has answered it once (measured on
  /// 26.5; 27.2 settles by itself). The first read of the same write made again
  /// was that once: a removal found nothing to remove and said so, and a Health
  /// sweep took the drink it had failed to save for one it had, and let the
  /// anchor pass it. A count is the cheapest answer there is, and one that fails
  /// settles nothing, so each read asks for its own.
  private func settle() throws {
    _ = try context.fetchCount(FetchDescriptor<AlcoholFreeDay>())
  }

  // MARK: - The counter's ＋

  /// The drink the counter's ＋ logs next: one, by whichever seed the user
  /// chose (ADR-0023 and its day-memory revision) — under the default, a day
  /// starts at one standard drink and the count follows the most recent drink
  /// described *that day*; under the usual-drink seed, the type they log
  /// most. The history is fetched here, at execution time, so a tap that
  /// lands behind a just-described drink repeats it.
  ///
  /// The one implementation of the rule (ADR-0042): Today's ＋, the widget's
  /// `LogOneDrinkIntent` and the watch's ＋ all call this, and none of them
  /// builds the drink itself — a second copy is how the rule drifts, which is
  /// the bug the day sheet's `countSeedPreview` exists to prevent.
  ///
  /// **Throws when the history cannot be read, rather than seeding from an
  /// empty one** (ADR-0042's 2026-09-16 amendment). An empty history is a
  /// real answer — a day with nothing described starts at a standard drink —
  /// so a failed read passed off as one logs a drink the user did not
  /// describe: an untyped standard drink after they described a beer, which
  /// then becomes the day's newest entry and turns every later ＋ that day
  /// into standard drinks too; or, under the usual-drink seed, a beer at
  /// beer's defaults. The tap is reported as not saved instead.
  func nextQuickDrink(
    seed: DrinkDraft.CountSeed,
    region: Region,
    at date: Date = Date(),
    calendar: Calendar = .current
  ) throws -> LoggedDrink {
    DrinkDraft
      .quickCount(1, from: try historyOrThrow(), seed: seed, region: region, at: date, calendar: calendar)
      .makeLoggedDrink(region: region)
  }

  /// The whole log, for a seed — never an empty one standing in for a read
  /// that failed.
  func historyOrThrow() throws -> [LoggedDrink] {
    try read(FetchDescriptor<DrinkEntry>()).loggedDrinks
  }

  /// When the day sheet's ＋ dates a drink on `day`: now for today, else
  /// noon or one second after the day's latest drink
  /// (`TrendSummary.backfillTimestamp`), so the new drink is the day's newest
  /// and ＋ then − gives back exactly what was there.
  ///
  /// Throws rather than reading the day as empty: an empty day is noon, so a
  /// failed read stamped a past day's drink *before* drinks it already had,
  /// and − then removed one of those instead of the drink just logged.
  func backfillTimestampOrThrow(on day: Date, calendar: Calendar = .current) throws -> Date {
    TrendSummary.backfillTimestamp(
      on: day,
      existing: try drinksOrThrow(on: day, calendar: calendar),
      calendar: calendar
    )
  }

  // MARK: - Bulk fill (ADR-0011)

  /// The drinks bulk fill writes on one day: `count` of the drink `history`
  /// seeds, at noon — or none, when the day already has a record.
  ///
  /// The sheet filters recorded days out before offering them, but it filters
  /// the calendar's query, and a query that failed its first fetch hands back
  /// no rows: every day in the run looked blank and every one was offered.
  /// So the rule ADR-0011 states — a day with any record is skipped, always —
  /// is also kept here, at write time, through reads that throw. `history`
  /// is read once by the caller before its loop (`historyOrThrow`), so every
  /// day gets the same drink rather than a seed that drifts as the loop's own
  /// writes change what is most recent.
  func bulkFillDrinks(
    _ count: Int,
    on day: Date,
    from history: [LoggedDrink],
    seed: DrinkDraft.CountSeed,
    region: Region,
    calendar: Calendar = .current
  ) throws -> [LoggedDrink] {
    guard count > 0 else { return [] }
    guard try drinksOrThrow(on: day, calendar: calendar).isEmpty,
          try !isMarkedAlcoholFreeOrThrow(day, calendar: calendar) else { return [] }
    let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    return DrinkDraft
      .quickCount(count, from: history, seed: seed, region: region, at: noon, calendar: calendar)
      .makeLoggedDrinks(region: region, calendar: calendar)
  }

  /// `nextQuickDrink`, saved — for the surfaces with no HealthKit of their
  /// own, the widget's intent and the watch. The phone's Today goes through
  /// `DrinkStore.save` instead, which also writes the Health sample; an entry
  /// saved here lands with no sample id and the app mirrors it on its next
  /// foreground (`DrinkStore.backfillHealthKit`).
  @discardableResult
  func logOneDrink(seed: DrinkDraft.CountSeed, region: Region) throws -> LoggedDrink {
    let drink = try nextQuickDrink(seed: seed, region: region)
    try saveOrThrow(drink)
    return drink
  }

  func delete(id: UUID) {
    _ = try? deleteOrThrow(id: id)
  }

  /// Removes the entry with this id and returns it as it was stored, or nil
  /// when there is no such entry. Throws when the entry cannot be read or the
  /// removal cannot be saved, having changed nothing.
  ///
  /// The stored value is what the caller retires from Health: the row's own
  /// sample id, not whatever a screen's snapshot of the drink carried.
  @discardableResult
  func deleteOrThrow(id: UUID) throws -> LoggedDrink? {
    guard let existing = try entryOrThrow(with: id) else { return nil }
    let removed = existing.logged
    context.delete(existing)
    try commit()
    return removed
  }

  // MARK: - The counter's − (ADR-0043, ADR-0062)

  /// What a − did, read from the store at the moment it ran.
  enum RemovalOutcome: Equatable {
    /// Today's newest drink, removed; the value is the row as it was stored.
    case removed(LoggedDrink)
    /// Nothing was removed: the day has no drink — or the newest vanished
    /// between the read and the removal, another process having removed it,
    /// and nothing older is taken in its place.
    case nothingToday
    /// Nothing was removed: today's newest drink is one Health owns — it
    /// carries the sample the phone app wrote for it, or it mirrors another
    /// app's Health record. The value is that drink.
    case keptByHealth(LoggedDrink)
  }

  /// Removes today's newest drink when it is one the caller may remove
  /// cleanly, and otherwise removes nothing — never an older drink in its
  /// place (ADR-0043).
  ///
  /// The one implementation of the counter's − for the surfaces with no
  /// HealthKit of their own: the watch's counter, and the phone's two widgets
  /// through `CounterIntent.removeOne` — `RemoveOneDrinkIntent` on the Home
  /// Screen, `LockScreenRemoveOneDrinkIntent` on the Lock Screen (ADR-0062).
  /// None of them decides from the drinks it was drawn with; the day is read
  /// here, at the moment of the tap, so a widget drawn before the app wrote a
  /// drink's Health sample still refuses it. The phone's Today goes through
  /// `DrinkStore.delete` instead, which retires the sample.
  ///
  /// Throws when the day cannot be read or the removal cannot be saved,
  /// having changed nothing: a day that could not be read is never taken for
  /// an empty one.
  func removeRemovableNewest(on day: Date = Date(), calendar: Calendar = .current) throws -> RemovalOutcome {
    let todays = try drinksOrThrow(on: day, calendar: calendar)
    guard let newest = todays.max(by: { $0.loggedAt < $1.loggedAt }) else { return .nothingToday }
    guard let target = LoggedDrink.removableNewest(in: todays, on: day, calendar: calendar) else {
      return .keptByHealth(newest)
    }
    guard let removed = try deleteOrThrow(id: target.id) else { return .nothingToday }
    return .removed(removed)
  }

  func entry(with id: UUID) -> DrinkEntry? {
    try? entryOrThrow(with: id)
  }

  /// `entry(with:)`, for a write that must not read "could not look" as "no
  /// such entry" — which is an insert of a second row with the same id.
  func entryOrThrow(with id: UUID) throws -> DrinkEntry? {
    var descriptor = FetchDescriptor<DrinkEntry>(
      predicate: #Predicate { $0.entryID == id }
    )
    descriptor.fetchLimit = 1
    return try read(descriptor).first
  }

  // MARK: - The Health sample a row points at

  /// What became of a sample id offered to a row.
  enum SampleRecord: Equatable {
    /// The row names it.
    case recorded
    /// The row holds the drink the sample was written from and names another
    /// sample, this one, which a second writer recorded first. The app's own
    /// writers take turns, so that writer is another device, whose row iCloud
    /// brought while Health answered.
    case alreadyMirrored(UUID)
    /// The row is gone, or an edit has changed its facts. The sample mirrors a
    /// drink the log does not hold, and what becomes of it is the caller's job.
    case stale
  }

  /// Points the entry at the Health sample that now mirrors it — only if the
  /// entry still points where the caller last saw it, and still holds the
  /// facts the sample was written from.
  ///
  /// `DrinkStore.mirror` writes a sample to Health *before* it records it,
  /// across an await, and the row can change in that window: another device's
  /// sample id can come in, and an edit has new facts, so a sample written from
  /// the old ones would mirror a drink the log no longer holds. The comparison
  /// and the save run with no suspension between them, so on the main actor they
  /// cannot interleave.
  ///
  /// A row left without a sample meanwhile takes the one offered: that is the
  /// state backfill exists to finish.
  ///
  /// - Parameter drink: the drink as it was when its sample was written. Only
  ///   its facts and id are read; its own sample id is ignored.
  @discardableResult
  func recordHealthSample(_ sampleID: UUID?, for drink: LoggedDrink, replacing expected: UUID?) throws -> SampleRecord {
    guard let entry = try entryOrThrow(with: drink.id), Self.sameFacts(entry.logged, drink) else {
      return .stale
    }
    if let named = entry.healthKitSampleID, named != expected { return .alreadyMirrored(named) }
    guard entry.healthKitSampleID != sampleID else { return .recorded }
    entry.healthKitSampleID = sampleID
    try commit()
    return .recorded
  }

  /// Whether two values describe the same drink, whichever sample mirrors it.
  private static func sameFacts(_ lhs: LoggedDrink, _ rhs: LoggedDrink) -> Bool {
    var lhs = lhs
    var rhs = rhs
    lhs.healthKitSampleID = nil
    rhs.healthKitSampleID = nil
    return lhs == rhs
  }

  /// Everything logged on the given calendar day.
  func drinks(on day: Date, calendar: Calendar = .current) -> [LoggedDrink] {
    (try? drinksOrThrow(on: day, calendar: calendar)) ?? []
  }

  /// `drinks(on:)`, for a caller that must tell *nothing logged* from *could
  /// not read* — a surface that would otherwise draw a confident zero from a
  /// failed fetch. ADR-0004 names exactly that as the real defect: losing the
  /// store looks like an empty log. The home-screen widget and the watch
  /// complication read through this (ADR-0047), and so does every refusal
  /// that asks "does this day have drinks?" — the no-alcohol marker's, in
  /// both its user and its Health forms — because there a failed read passed
  /// off as an empty day *is* the answer that lets the write through.
  ///
  /// The day ends where the next one starts (`DayBounds`), so a day whose clocks
  /// changed at midnight does not take in the first hour of the day after.
  func drinksOrThrow(on day: Date, calendar: Calendar = .current) throws -> [LoggedDrink] {
    guard let bounds = DayBounds(containing: day, calendar: calendar) else {
      throw DayReadError.unrepresentableDay
    }
    let start = bounds.start
    let end = bounds.end
    let descriptor = FetchDescriptor<DrinkEntry>(
      predicate: #Predicate { $0.loggedAt >= start && $0.loggedAt < end },
      sortBy: [SortDescriptor(\.loggedAt, order: .reverse)]
    )
    return try read(descriptor).map(\.logged)
  }

  /// Total for the given day, expressed in `region`'s units.
  func total(on day: Date, region: Region, calendar: Calendar = .current) -> Double {
    drinks(on: day, calendar: calendar).reduce(0) { $0 + $1.standardDrinks(in: region) }
  }

  // MARK: - Alcohol-free days

  /// Records that a day had no alcohol. Idempotent — marking twice is one marker.
  ///
  /// Refuses to mark a day that already has entries. The two would contradict each
  /// other, and silently keeping both leaves a dormant marker that reappears the
  /// moment those entries are removed — asserting abstinence for a day the user
  /// never said that about. Remove the entries first; the caller checks.
  @discardableResult
  func markAlcoholFree(_ day: Date, calendar: Calendar = .current) -> Bool {
    (try? markAlcoholFreeOrThrow(day, calendar: calendar)) ?? false
  }

  /// Same as `markAlcoholFree`, but surfaces the failure.
  ///
  /// The returned Bool answers "was it refused?", never "did it persist" —
  /// so a swallowed save error would let a caller claim a day was recorded
  /// when nothing was written. In the app that self-corrects (the calendar
  /// and Today both re-read the marker from a live query, so the button
  /// simply stays unmarked). Out of the app it does not: an intent speaks a
  /// claim about the record and then leaves, which is the same reason
  /// `saveOrThrow` exists for drinks.
  ///
  /// **A day that cannot be read throws; it is never read as empty.** The
  /// refusal above is ADR-0011's backstop — the one check that holds whatever
  /// the view asked — and it used to read the day through `drinks(on:)`,
  /// which turns a failed fetch into no drinks. So a failed read let a day
  /// *with* drinks be marked; and when the save then failed too, the marker
  /// stayed inserted in the context, where the next save that worked wrote it
  /// (measured: a store damaged under an open connection, then restored).
  /// Nothing is inserted until both reads have answered.
  @discardableResult
  func markAlcoholFreeOrThrow(_ day: Date, calendar: Calendar = .current) throws -> Bool {
    var isMarked = false
    try commit { isMarked = try placeMarker(on: day, calendar: calendar) }
    return isMarked
  }

  /// `markAlcoholFreeOrThrow`'s change, made and not saved.
  @discardableResult
  private func placeMarker(on day: Date, calendar: Calendar) throws -> Bool {
    let startOfDay = calendar.startOfDay(for: day)
    guard try drinksOrThrow(on: startOfDay, calendar: calendar).isEmpty else { return false }
    guard try !isMarkedAlcoholFreeOrThrow(startOfDay, calendar: calendar) else { return true }
    context.insert(AlcoholFreeDay(day: startOfDay))
    return true
  }

  /// Removes the user's own marker. A marker mirrored from another app's
  /// Health zero (ADR-0025) is left alone: HealthKit will not let this app
  /// delete that sample, so removing the mirror here would leave the two
  /// stores disagreeing for good — the same reason imported drinks are
  /// read-only (ADR-0014). Logging a drink on the day still clears it, via
  /// `saveOrThrow`: evidence beats assertion, whoever asserted.
  func unmarkAlcoholFree(_ day: Date, calendar: Calendar = .current) {
    try? unmarkAlcoholFreeOrThrow(day, calendar: calendar)
  }

  /// `unmarkAlcoholFree`, throwing when the day's markers cannot be read or
  /// their removal cannot be saved — having removed nothing.
  func unmarkAlcoholFreeOrThrow(_ day: Date, calendar: Calendar = .current) throws {
    let own = try alcoholFreeDaysOrThrow(on: day, calendar: calendar).filter { !$0.isImportedFromHealth }
    guard !own.isEmpty else { return }
    for marker in own {
      context.delete(marker)
    }
    try commit()
  }

  func isMarkedAlcoholFree(_ day: Date, calendar: Calendar = .current) -> Bool {
    (try? isMarkedAlcoholFreeOrThrow(day, calendar: calendar)) ?? false
  }

  /// `isMarkedAlcoholFree(_:)`, throwing where that answers `false` — so a
  /// face cannot draw a count and a band on a day recorded as no alcohol
  /// because the marker read failed.
  func isMarkedAlcoholFreeOrThrow(_ day: Date, calendar: Calendar = .current) throws -> Bool {
    try !alcoholFreeDaysOrThrow(on: day, calendar: calendar).isEmpty
  }

  /// Every marker on the day that holds `day`, wherever each was made
  /// (ADR-0070). One is the rule; the repository enforces it on a single device,
  /// but two devices writing before CloudKit merges can leave two, and anything
  /// that clears a day must clear them all.
  ///
  /// It throws because a write that clears a day asks it: read as none, a failed
  /// fetch clears nothing and the drink lands beside the marker.
  func alcoholFreeDaysOrThrow(on day: Date, calendar: Calendar = .current) throws -> [AlcoholFreeDay] {
    let start = calendar.startOfDay(for: day)
    return try alcoholFreeDays(from: start, through: start).filter { $0.marks(start, in: calendar) }
  }

  /// Every marked day, as start-of-day dates.
  ///
  /// A `Set` because the calendar asks "is this day marked" once per cell — 365
  /// times for a year grid — and a linear scan per cell would be quadratic.
  func allAlcoholFreeDays(calendar: Calendar = .current) -> Set<Date> {
    let entries = (try? read(FetchDescriptor<AlcoholFreeDay>())) ?? []
    return Set(entries.map { $0.start(in: calendar) })
  }

  // MARK: - Imported Health entries (ADR-0014)

  /// Applies one sweep's worth of changes from Health, in the only order
  /// that is right for all of them: **deletions first, then additions.**
  ///
  /// A HealthKit sample cannot be edited, so any correction in another app —
  /// re-saving a zero, changing a day from one drink to none — is a delete
  /// plus a save, and both land in the same anchored delta whenever they
  /// happened between two sweeps, which is the ordinary case. Markers are
  /// one per day, so with additions first the new zero would find the stale
  /// marker (or the stale drink) still there, be refused, and then watch the
  /// stale record go — leaving the day blank for good, since the anchor has
  /// passed the new sample. Deletions first is correct for every transition
  /// (drink→drink, drink→zero, zero→drink, zero→zero) and costs nothing: a
  /// sample added and deleted between sweeps is never offered as an addition.
  ///
  /// **Throws at the first read or save that fails, and the caller then
  /// withholds the anchor** (ADR-0025's second 2026-09-16 amendment). The
  /// anchor used to advance whatever happened here, and every read here went
  /// through `try?` — so a deletion made in the other app while this store
  /// could not be read left its mirror, a drink or a marker Tallyist offers
  /// no way to remove, behind for good. Withheld, the next sweep offers the
  /// whole delta again, and applying it twice is harmless in all but one
  /// case: what already landed dedups by sample id, and a deletion finds
  /// nothing left to delete. The exception is a zero whose marker landed and
  /// was then cleared by a drink the reader logged and removed before the
  /// replay — nothing carries that sample's id any more, so the replay marks
  /// the day again, where a committed anchor would have left it blank
  /// (recorded in ADR-0025's second 2026-09-16 amendment).
  ///
  /// The app applies the same steps itself and yields between them
  /// (`DrinkStore.syncFromHealth`); this is all of them at once.
  func applyExternalChanges(
    added: [ExternalBeverageSample],
    deletedIDs: [UUID],
    calendar: Calendar = .current
  ) throws {
    var sweep = ExternalSweep(added: added, deletedIDs: deletedIDs)
    while !sweep.isFinished {
      try applyNextStep(of: &sweep, calendar: calendar)
    }
  }

  /// Applies the sweep's next step — up to `ExternalSweep.step` of its
  /// deletions, or once they are all applied, of its additions — and saves it.
  ///
  /// Nothing is left unsaved when this returns, so the caller may suspend
  /// between steps: `commit` rolls the whole context back when a save fails,
  /// and would take an unsaved change of anyone's with it. A step that throws
  /// is still the sweep's next, and running it again writes nothing twice.
  func applyNextStep(of sweep: inout ExternalSweep, calendar: Calendar = .current) throws {
    if !sweep.deletedIDs.isEmpty {
      let ids = Array(sweep.deletedIDs.prefix(ExternalSweep.step))
      try removeImportedEntries(sampleIDs: ids)
      try removeImportedMarkers(sampleIDs: ids)
      sweep.deletedIDs = sweep.deletedIDs.dropFirst(ids.count)
    } else if !sweep.added.isEmpty {
      let samples = Array(sweep.added.prefix(ExternalSweep.step))
      try importExternalSamples(samples, calendar: calendar)
      sweep.added = sweep.added.dropFirst(samples.count)
    }
  }

  /// Mirrors one external Health sample, exactly once.
  func importExternalSample(id: UUID, count: Double, loggedAt: Date, calendar: Calendar = .current) throws {
    try importExternalSamples(
      [ExternalBeverageSample(id: id, count: count, loggedAt: loggedAt)], calendar: calendar
    )
  }

  /// Mirrors external Health samples, each exactly once, in the order given and
  /// in one save.
  ///
  /// The sample's value decides what it is. **A positive count is drinks**: a
  /// count-based entry (ADR-0014). **Zero is a recorded no-alcohol day**
  /// (ADR-0025): the other app's user said "I was here and there was nothing
  /// to log", which is the claim `AlcoholFreeDay` exists to hold. Anything
  /// else — negative, non-finite — is nothing Health can actually store and
  /// is dropped. The rule lives here rather than in `HealthKitService` so a
  /// tier-2 test can hold it, and so no caller can turn a zero into a
  /// zero-count row (which an older build would read as an empty "Other" —
  /// the ADR-0022 bug's exact shape).
  ///
  /// Dedup is by the external sample's UUID (stored in `healthKitSampleID`), so
  /// re-running an import inserts nothing new. It is this store's rows that are
  /// asked: a second device importing the same sample before iCloud has brought
  /// it the first one's row writes a second, which `removeDuplicateImports`
  /// settles once they meet.
  ///
  /// **A drink clears every marker on its day**, exactly like a logged one
  /// (`saveOrThrow`): evidence beats assertion, whichever app recorded the
  /// evidence.
  ///
  /// **A zero marks a day that has neither drinks nor a marker**, and attaches
  /// to nothing otherwise. Once the sweep is over a refusal is final for that
  /// sample — the anchor has passed it — which is the same
  /// deletion-over-dormancy trade `saveOrThrow` makes: a marker that came back
  /// the moment the entries were removed would assert abstinence for a day
  /// whose record was just "drinks, then none". Within a sweep, deletions go
  /// first (`applyExternalChanges`), so a correction made in the other app
  /// lands. A day already marked is left as it is, whoever marked it. The
  /// user's own marker stays theirs (no sample id, so a later deletion of the
  /// sample does not touch it), and a second zero sample on the same day — two
  /// apps, or one app twice — is not recorded.
  ///
  /// Throws when a read or the save fails, having changed nothing, rather than
  /// dropping a sample: one dropped here is one the sweep's anchor would pass
  /// for good. That includes a day whose drinks cannot be read, which is never
  /// taken for a day without any.
  ///
  /// Every read is made once for the whole batch, before anything changes. One
  /// at a time, each sample cost up to four fetches and a save on the main
  /// actor, and a first import runs to thousands.
  func importExternalSamples(_ samples: [ExternalBeverageSample], calendar: Calendar = .current) throws {
    let samples = samples.filter { $0.count.isFinite && $0.count >= 0 }
    let drinks = samples.filter { $0.count > 0 }
    let zeros = samples.filter { $0.count == 0 }
    guard !samples.isEmpty else { return }

    var known = Set(try entries(mirroring: drinks.map(\.id)).compactMap(\.healthKitSampleID))
    let markersKnown = Set(try alcoholFreeDays(mirroring: zeros.map(\.id)).compactMap(\.healthKitSampleID))
    let days = samples.map { calendar.startOfDay(for: $0.loggedAt) }
    var markers = Dictionary(grouping: try alcoholFreeDays(from: days.min()!, through: days.max()!)) {
      $0.start(in: calendar)
    }
    var daysWithDrinks = try daysWithDrinks(among: zeros.map(\.loggedAt), calendar: calendar)

    var newDrinks: [ExternalBeverageSample] = []
    var newMarkers: [Date: ExternalBeverageSample] = [:]
    var cleared: [AlcoholFreeDay] = []
    for (sample, day) in zip(samples, days) {
      if sample.count > 0 {
        guard known.insert(sample.id).inserted else { continue }
        newDrinks.append(sample)
        daysWithDrinks.insert(day)
        cleared += markers.removeValue(forKey: day) ?? []
        newMarkers[day] = nil
      } else {
        guard !markersKnown.contains(sample.id), !daysWithDrinks.contains(day),
              markers[day] == nil, newMarkers[day] == nil else { continue }
        newMarkers[day] = sample
      }
    }
    guard !newDrinks.isEmpty || !newMarkers.isEmpty else { return }

    for sample in newDrinks {
      context.insert(DrinkEntry(
        .importedFromHealth(sampleID: sample.id, count: sample.count, loggedAt: sample.loggedAt)
      ))
    }
    for marker in cleared {
      context.delete(marker)
    }
    for (day, sample) in newMarkers {
      context.insert(AlcoholFreeDay(day: day, recordedAt: sample.loggedAt, healthKitSampleID: sample.id))
    }
    try commit()
  }

  /// The days among those of `instants` that hold a drink, by start of day.
  private func daysWithDrinks(among instants: [Date], calendar: Calendar) throws -> Set<Date> {
    guard let first = instants.min(), let last = instants.max() else { return [] }
    guard let end = DayBounds(containing: last, calendar: calendar)?.end else {
      throw DayReadError.unrepresentableDay
    }
    let start = calendar.startOfDay(for: first)
    let entries = try read(FetchDescriptor<DrinkEntry>(
      predicate: #Predicate { $0.loggedAt >= start && $0.loggedAt < end }
    ))
    return Set(entries.map { calendar.startOfDay(for: $0.loggedAt) })
  }

  /// Every marker of the days from `first` through `last`, two starts of day,
  /// and some of the days beside them: one made elsewhere stores another instant
  /// for its day, so whose day each is of is for the caller to ask (`start(in:)`).
  private func alcoholFreeDays(from first: Date, through last: Date) throws -> [AlcoholFreeDay] {
    let earliest = first.addingTimeInterval(-MarkerDay.reach)
    let latest = last.addingTimeInterval(MarkerDay.reach)
    return try read(FetchDescriptor<AlcoholFreeDay>(
      predicate: #Predicate { $0.day >= earliest && $0.day <= latest }
    ))
  }

  /// Every entry that names one of these Health samples, typed or mirrored.
  private func entries(mirroring sampleIDs: [UUID]) throws -> [DrinkEntry] {
    guard !sampleIDs.isEmpty else { return [] }
    let ids: [UUID?] = sampleIDs
    return try read(FetchDescriptor<DrinkEntry>(
      predicate: #Predicate { ids.contains($0.healthKitSampleID) }
    ))
  }

  /// Every marker that names one of these Health samples.
  private func alcoholFreeDays(mirroring sampleIDs: [UUID]) throws -> [AlcoholFreeDay] {
    guard !sampleIDs.isEmpty else { return [] }
    let ids: [UUID?] = sampleIDs
    return try read(FetchDescriptor<AlcoholFreeDay>(
      predicate: #Predicate { ids.contains($0.healthKitSampleID) }
    ))
  }

  /// Removes mirrored entries whose external samples were deleted from Health.
  ///
  /// Touches only count-based rows. A typed one goes too, but not on the report
  /// alone: every edit is reported the same way (`removeDeletedInHealth`).
  ///
  /// Every id is read before anything is deleted, so a read that fails
  /// leaves no deletion pending. And every match, as for markers: two devices
  /// can each mirror the same sample before CloudKit merges, and this removed
  /// only the first, leaving a read-only drink nothing could remove.
  func removeImportedEntries(sampleIDs: [UUID]) throws {
    let mirrors = try entries(mirroring: sampleIDs).filter { $0.countedDrinks != nil }
    guard !mirrors.isEmpty else { return }
    for entry in mirrors {
      context.delete(entry)
    }
    try commit()
  }

  /// Removes no-alcohol markers whose zero-count samples were deleted from
  /// Health (ADR-0025). The user's own markers carry no sample id and can
  /// never match; deletions are reported for every source, and only the
  /// mirror follows.
  func removeImportedMarkers(sampleIDs: [UUID]) throws {
    // Every match: two devices can each mirror the same zero before CloudKit
    // merges, and a survivor would be a Health marker nothing can remove.
    let mirrors = try alcoholFreeDays(mirroring: sampleIDs)
    guard !mirrors.isEmpty else { return }
    for marker in mirrors {
      context.delete(marker)
    }
    try commit()
  }

  /// The typed drinks that name one of these Health samples (ADR-0071).
  ///
  /// By name while there are some hundreds of them. After a clearing in Health
  /// there can be thousands, and then one read of every drink that names a sample
  /// is the quicker way.
  func drinks(naming sampleIDs: Set<UUID>) throws -> [LoggedDrink] {
    let found = sampleIDs.count <= 500
      ? try entries(mirroring: Array(sampleIDs))
      : try read(FetchDescriptor<DrinkEntry>(predicate: #Predicate { $0.healthKitSampleID != nil }))
    return found.map(\.logged).filter { drink in
      !drink.isImportedFromHealth && drink.healthKitSampleID.map(sampleIDs.contains) == true
    }
  }

  /// Which of these samples an entry of the log names, typed or mirrored.
  func samplesNamed(among sampleIDs: [UUID]) throws -> Set<UUID> {
    Set(try entries(mirroring: sampleIDs).compactMap(\.healthKitSampleID))
  }

  /// Removes drinks somebody deleted in Health, in one save, and says how many
  /// went. `HealthDeletions` decides which, and `DrinkStore` when.
  ///
  /// Only one that still reads as it did when that was decided. Health was asked
  /// in between, and what iCloud or a widget did to a row meanwhile was not in the
  /// question.
  @discardableResult
  func removeDeletedInHealth(_ drinks: [LoggedDrink]) throws -> Int {
    guard !drinks.isEmpty else { return 0 }
    let ids = drinks.map(\.id)
    let decided = Set(drinks)
    let doomed = try read(FetchDescriptor<DrinkEntry>(predicate: #Predicate { ids.contains($0.entryID) }))
      .filter { decided.contains($0.logged) }
    guard !doomed.isEmpty else { return 0 }
    for entry in doomed {
      context.delete(entry)
    }
    try commit()
    return doomed.count
  }

  /// Leaves one entry for each Health sample that several mirror, and says how
  /// many went (ADR-0014's 2026-12-22 amendment). `HealthMirrors.merge` has the
  /// rule, which every device answers the same way.
  ///
  /// Two devices that import one sample before iCloud has brought either one the
  /// other's row each write it, and once the rows meet the drink counts twice in
  /// entries the reader cannot remove. The likeliest time is a new device's
  /// first launch: Health already holds everything, and the log arrives behind
  /// it.
  ///
  /// Markers are left alone. Two on one day read as one (`allAlcoholFreeDays` is
  /// a set), and whatever clears a day clears them all.
  ///
  /// It runs on the main actor after every iCloud import, so it reads what it
  /// can do with: the imports, of which most logs have few or none, and then
  /// the entries that name one of their samples. Past some hundreds of imports
  /// asking for them by name is the slower way, and it reads every entry that
  /// names a sample.
  @discardableResult
  func removeDuplicateImports() throws -> Int {
    let mirrors = try read(FetchDescriptor<DrinkEntry>(predicate: #Predicate { $0.countedDrinks != nil }))
    guard !mirrors.isEmpty else { return 0 }
    let mirrored = mirrors.count <= 500
      ? try entries(mirroring: mirrors.compactMap(\.healthKitSampleID))
      : try read(FetchDescriptor<DrinkEntry>(predicate: #Predicate { $0.healthKitSampleID != nil }))
    let shared = Dictionary(grouping: mirrored, by: \.healthKitSampleID).values.filter { $0.count > 1 }.joined()
    guard !shared.isEmpty else { return 0 }
    let merge = HealthMirrors.merge(shared.map(\.logged))
    guard !merge.isEmpty else { return 0 }
    let imports = shared.filter { $0.countedDrinks != nil }
    let doomed = imports.filter { merge.imports.contains($0.entryID) }
      + shared.filter { $0.countedDrinks == nil && merge.takenOver.contains($0.entryID) }
    for drink in merge.described {
      imports.first { $0.entryID == drink.id }?.apply(drink)
    }
    for entry in doomed {
      context.delete(entry)
    }
    try commit()
    return doomed.count
  }

  // MARK: - HealthKit backfill

  /// Entries that never made it into Health, oldest first.
  ///
  /// Imported entries can never appear here: their `healthKitSampleID` is the
  /// external sample they mirror, so the nil-filter excludes them — which is
  /// what keeps an import from echoing back into Health as a duplicate sample.
  func awaitingHealthKitSync() -> [DrinkEntry] {
    let descriptor = FetchDescriptor<DrinkEntry>(
      predicate: #Predicate { $0.healthKitSampleID == nil },
      sortBy: [SortDescriptor(\.loggedAt, order: .forward)]
    )
    return (try? read(descriptor)) ?? []
  }
}

// MARK: - Spending (ADR-0066, ADR-0067, ADR-0068)

/// A spending entry as removal found it: the record, and when it was first
/// recorded, so Undo can put it back in its place among the day's entries.
struct RemovedSpending: Equatable, Sendable {
  let record: SpendingRecord
  let recordedAt: Date
  /// A place this build does not know, written by a later version, which the
  /// record cannot carry; Undo puts it back with the entry.
  var unknownPlace: String? = nil
}

extension DrinkRepository {
  /// Inserts a spending entry, or overwrites the one with this id in place.
  ///
  /// An edit keeps the entry's id and when it was first recorded, so it keeps
  /// its place in the day's order; `recordedAt` is used only for a new entry.
  /// Undo passes the removed entry's own, and the place a later version wrote
  /// if it had one (`unknownPlace`). An edit keeps such a place by itself
  /// (`SpendingEntry.apply`).
  ///
  /// **Touches nothing else.** Money spent on a day recorded as no alcohol is
  /// a fact beside the marker, not evidence against it (ADR-0066), so unlike
  /// a drink's save this clears no marker; and it moves no drink. Reads
  /// before it changes anything, and throws having changed nothing.
  func saveSpendingOrThrow(
    _ record: SpendingRecord, recordedAt: Date = Date(), unknownPlace: String? = nil
  ) throws {
    try commit { try place(record, recordedAt: recordedAt, unknownPlace: unknownPlace) }
  }

  /// `saveSpendingOrThrow`'s change, made and not saved.
  private func place(_ record: SpendingRecord, recordedAt: Date, unknownPlace: String?) throws {
    if let existing = try spendingEntryOrThrow(with: record.id) {
      existing.apply(record)
    } else {
      context.insert(SpendingEntry(record, recordedAt: recordedAt, unknownPlace: unknownPlace))
    }
  }

  /// Removes the spending entry with this id and returns it as it was stored,
  /// or nil when there is no such entry (or the row held no entry, which no
  /// screen shows). Throws when the entry cannot be read or the removal
  /// cannot be saved, having changed nothing.
  @discardableResult
  func deleteSpendingOrThrow(id: UUID) throws -> RemovedSpending? {
    guard let existing = try spendingEntryOrThrow(with: id) else { return nil }
    let removed = existing.record.map {
      RemovedSpending(record: $0, recordedAt: existing.recordedAt, unknownPlace: existing.unknownPlace)
    }
    context.delete(existing)
    try commit()
    return removed
  }

  /// Every spending entry, by date and then in the order each day's were
  /// recorded: what the fold reads, for a window and for spending's first day.
  ///
  /// Each read here throws rather than answering with nothing, because none
  /// recorded is a figure's absence and a failed read must never look like it
  /// (ADR-0004). A row whose stored facts make no entry is left out
  /// (`SpendingEntry.record`).
  func spendingOrThrow() throws -> [SpendingRecord] {
    let descriptor = FetchDescriptor<SpendingEntry>(
      sortBy: [SortDescriptor(\.date), SortDescriptor(\.recordedAt)]
    )
    return try read(descriptor).compactMap(\.record)
  }

  /// A date's entries, in the order they were recorded.
  ///
  /// By the stored date, never by an instant, so the answer is the same in
  /// every zone (ADR-0066).
  func spendingOrThrow(on date: CalendarDate) throws -> [SpendingRecord] {
    let key = date.isoString
    let descriptor = FetchDescriptor<SpendingEntry>(
      predicate: #Predicate { $0.date == key },
      sortBy: [SortDescriptor(\.recordedAt)]
    )
    return try read(descriptor).compactMap(\.record)
  }

  /// The entries from `first` through `last`, both included, by date and
  /// then by when each was recorded.
  ///
  /// The stored date is `YYYY-MM-DD` with a four-digit year, so comparing the
  /// strings compares the dates, and the store does the filtering.
  func spendingOrThrow(from first: CalendarDate, through last: CalendarDate) throws -> [SpendingRecord] {
    let lower = first.isoString
    let upper = last.isoString
    let descriptor = FetchDescriptor<SpendingEntry>(
      predicate: #Predicate { $0.date >= lower && $0.date <= upper },
      sortBy: [SortDescriptor(\.date), SortDescriptor(\.recordedAt)]
    )
    return try read(descriptor).compactMap(\.record)
  }

  /// The currencies spending has been recorded in, each once, the most
  /// recently recorded first: the currency list's "Used before" (ADR-0067's
  /// amendment of 2026-12-14). By when each entry was written, not its date,
  /// so the last trip's currency comes first.
  func spendingCurrencyCodesOrThrow() throws -> [String] {
    let descriptor = FetchDescriptor<SpendingEntry>(
      sortBy: [SortDescriptor(\.recordedAt, order: .reverse)]
    )
    var seen = Set<String>()
    return try read(descriptor)
      .compactMap(\.record)
      .map(\.amount.currencyCode)
      .filter { seen.insert($0).inserted }
  }

  /// The row with this id, for a write that must not read "could not look"
  /// as "no such entry", which is an insert of a second row with the same id.
  private func spendingEntryOrThrow(with id: UUID) throws -> SpendingEntry? {
    var descriptor = FetchDescriptor<SpendingEntry>(
      predicate: #Predicate { $0.entryID == id }
    )
    descriptor.fetchLimit = 1
    return try read(descriptor).first
  }
}

// MARK: - Query helpers

extension FetchDescriptor where T == DrinkEntry {
  /// Everything logged on or after `startDate`, newest first. Used by `@Query` in
  /// the views, which drive their own updates rather than going through the
  /// repository.
  static func since(_ startDate: Date) -> FetchDescriptor<DrinkEntry> {
    FetchDescriptor<DrinkEntry>(
      predicate: #Predicate { $0.loggedAt >= startDate },
      sortBy: [SortDescriptor(\.loggedAt, order: .reverse)]
    )
  }
}

// MARK: - External samples

/// One external Health sample, reduced to the facts Health actually has.
///
/// Lives here rather than in `HealthKitService` because the repository — and
/// so the widget and the tests — must be able to take a sweep's worth of
/// them without importing HealthKit.
struct ExternalBeverageSample: Sendable, Equatable {
  let id: UUID
  let count: Double
  let loggedAt: Date

  init(id: UUID, count: Double, loggedAt: Date) {
    self.id = id
    self.count = count
    self.loggedAt = loggedAt
  }
}

/// One sweep's changes, and how far it has got (`DrinkRepository.applyNextStep`).
struct ExternalSweep {
  /// How many deletions or additions one step takes: enough that a step's fetches
  /// and save are shared by many samples, few enough that one step fits between
  /// two taps (ADR-0014's 2026-12-22 amendment has the timings).
  static let step = 100

  fileprivate(set) var deletedIDs: ArraySlice<UUID>
  fileprivate(set) var added: ArraySlice<ExternalBeverageSample>

  init(added: [ExternalBeverageSample], deletedIDs: [UUID]) {
    self.added = added[...]
    self.deletedIDs = deletedIDs[...]
  }

  var isFinished: Bool { deletedIDs.isEmpty && added.isEmpty }
}
