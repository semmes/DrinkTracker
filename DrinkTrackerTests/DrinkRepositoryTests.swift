import DrinkTrackerCore
import Foundation
import SwiftData
import Testing

/// Tier 2 (docs/PRD.md §4) — the persistence layer, against an in-memory store.
///
/// These are the behaviours the domain tests can't reach: `DrinkTrackerCore` is
/// deliberately free of SwiftData, so anything about *rows* has to be tested here.
@Suite("Drink repository")
struct DrinkRepositoryTests {

  let context: ModelContext
  let repository: DrinkRepository

  /// Swift Testing builds a fresh instance per test, so each one gets its own
  /// empty store without any teardown.
  init() throws {
    // Built from the shared schema rather than a hand-listed model, so a model
    // added to the store but forgotten here fails loudly instead of quietly going
    // untested.
    let container = try oneStoreAtATime {
      try ModelContainer(
        for: SharedModelContainer.schema,
        configurations: ModelConfiguration(
          schema: SharedModelContainer.schema,
          isStoredInMemoryOnly: true
        )
      )
    }
    self.context = ModelContext(container)
    self.repository = DrinkRepository(context: context)
  }

  private func drink(
    id: UUID = UUID(),
    at date: Date = Date(),
    type: DrinkType = .beer,
    ounces: Double = 12,
    abv: Double = 5,
    region: Region = .unitedStates,
    sample: UUID? = nil
  ) -> LoggedDrink {
    LoggedDrink(
      id: id,
      loggedAt: date,
      type: type,
      volumeOunces: ounces,
      abvPercent: abv,
      region: region,
      healthKitSampleID: sample
    )
  }

  private func allEntries() throws -> [DrinkEntry] {
    try context.fetch(FetchDescriptor<DrinkEntry>())
  }

  // MARK: - The counter's − (ADR-0043, ADR-0062)

  // `removeRemovableNewest` is the one implementation of the − for the watch's
  // counter and the phone's two widgets. Noon today, so no case sits near a
  // day boundary.
  private var noon: Date {
    Calendar.current.startOfDay(for: Date()).addingTimeInterval(12 * 60 * 60)
  }

  @Test("− on a day with no drink removes nothing, and leaves other days alone")
  func removalOnAnEmptyDay() throws {
    let yesterday = drink(at: noon.addingTimeInterval(-24 * 60 * 60))
    try repository.saveOrThrow(yesterday)

    #expect(try repository.removeRemovableNewest(on: noon) == .nothingToday)
    #expect(try allEntries().map(\.logged.id) == [yesterday.id])
  }

  @Test("− keeps a newest drink that carries a Health sample, and the drink before it")
  func removalKeepsASampledNewest() throws {
    let older = drink(at: noon.addingTimeInterval(-60))
    let newest = drink(at: noon, sample: UUID())
    try repository.saveOrThrow(older)
    try repository.saveOrThrow(newest)

    #expect(try repository.removeRemovableNewest(on: noon) == .keptByHealth(newest))
    #expect(Set(try allEntries().map(\.logged.id)) == [older.id, newest.id])
  }

  @Test("− keeps a newest drink that mirrors another app's Health record")
  func removalKeepsAnImportedNewest() throws {
    let older = drink(at: noon.addingTimeInterval(-60))
    let imported = LoggedDrink.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: noon)
    try repository.saveOrThrow(older)
    try repository.saveOrThrow(imported)

    #expect(try repository.removeRemovableNewest(on: noon) == .keptByHealth(imported))
    #expect(Set(try allEntries().map(\.logged.id)) == [older.id, imported.id])
  }

  @Test("− removes a removable newest drink and leaves the older sampled one, whatever the order they were saved in")
  func removalTakesTheNewestOnly() throws {
    for newestFirst in [false, true] {
      for entry in try allEntries() { context.delete(entry) }
      try context.save()
      let sampled = drink(at: noon.addingTimeInterval(-60), sample: UUID())
      let newest = drink(at: noon)
      for item in newestFirst ? [newest, sampled] : [sampled, newest] {
        try repository.saveOrThrow(item)
      }

      #expect(try repository.removeRemovableNewest(on: noon) == .removed(newest), "newest first: \(newestFirst)")
      #expect(try allEntries().map(\.logged.id) == [sampled.id], "newest first: \(newestFirst)")
    }
  }

  @Test("A second − stops at the sampled drink rather than reaching past it")
  func removalNeverSkips() throws {
    let oldest = drink(at: noon.addingTimeInterval(-120))
    let sampled = drink(at: noon.addingTimeInterval(-60), sample: UUID())
    let newest = drink(at: noon)
    for item in [oldest, sampled, newest] { try repository.saveOrThrow(item) }

    #expect(try repository.removeRemovableNewest(on: noon) == .removed(newest))
    #expect(try repository.removeRemovableNewest(on: noon) == .keptByHealth(sampled))
    #expect(Set(try allEntries().map(\.logged.id)) == [oldest.id, sampled.id])
  }

  @Test("− answers with the drink as it was stored")
  func removalReturnsTheStoredDrink() throws {
    let stored = drink(at: noon, type: .wine, ounces: 5, abv: 12)
    try repository.saveOrThrow(stored)

    #expect(try repository.removeRemovableNewest(on: noon) == .removed(stored))
    #expect(try allEntries().isEmpty)
  }

  // MARK: - Overwrite by id

  @Test("Saving a new drink inserts one entry")
  func savingInserts() throws {
    repository.save(drink())
    #expect(try allEntries().count == 1)
  }

  /// The single most load-bearing line in this type. `DrinkStore.save` routes every
  /// edit through here, so if this ever inserted instead of overwriting, correcting
  /// a drink would silently *double* its contribution to the daily total rather
  /// than replacing it.
  @Test("Saving the same id twice overwrites rather than duplicating")
  func savingSameIDOverwrites() throws {
    let id = UUID()
    repository.save(drink(id: id, ounces: 12))
    repository.save(drink(id: id, ounces: 16))

    let entries = try allEntries()
    #expect(entries.count == 1)
    #expect(entries.first?.volumeOunces == 16)
  }

  @Test("Overwriting replaces every field, not just the one that changed")
  func overwriteReplacesAllFields() throws {
    let id = UUID()
    let original = Date(timeIntervalSince1970: 1_000_000)
    let corrected = Date(timeIntervalSince1970: 2_000_000)

    repository.save(drink(id: id, at: original, type: .beer, ounces: 12, abv: 5))
    repository.save(drink(id: id, at: corrected, type: .wine, ounces: 5, abv: 12))

    let entry = try #require(try allEntries().first)
    #expect(entry.loggedAt == corrected)
    #expect(entry.typeRawValue == DrinkType.wine.rawValue)
    #expect(entry.volumeOunces == 5)
    #expect(entry.abvPercent == 12)
  }

  /// The store keeps the type as its raw string so a case added later cannot
  /// fail to decode (`DrinkEntry`'s own note). Cocktail is the first case
  /// added since the store shipped (ADR-0035), so this is the first time the
  /// promise is exercised in both directions: the new value round-trips, and
  /// a value this build does not know — what a *newer* build will one day
  /// write — still reads back as a drink rather than a crash, as `.other`
  /// with its real volume and strength intact, which is the degradation
  /// ADR-0022 and ADR-0023 chose on purpose.
  @Test("A cocktail round-trips, and an unknown type reads back as Other")
  func cocktailRoundTripsAndUnknownTypeDegradesToOther() throws {
    // The whole drink's facts (ADR-0037): 4 oz at a mixed 15%.
    repository.save(drink(type: .cocktail, ounces: 4, abv: 15))
    let entry = try #require(try allEntries().first)
    #expect(entry.typeRawValue == "cocktail")
    #expect(entry.logged.type == .cocktail)
    #expect(entry.logged.volumeOunces == 4)

    entry.typeRawValue = "mead"
    let unknown = entry.logged
    #expect(unknown.type == .other)
    #expect(unknown.volumeOunces == 4)
    #expect(unknown.abvPercent == 15)
    #expect(unknown.isRepeatable)
  }

  @Test("Different ids produce separate entries")
  func differentIDsInsertSeparately() throws {
    repository.save(drink())
    repository.save(drink())
    #expect(try allEntries().count == 2)
  }

  @Test("saveOrThrow surfaces success where save swallows it")
  func saveOrThrowSucceeds() throws {
    // The widget's intent uses the throwing form, because there a swallowed
    // failure looks exactly like a missed tap.
    try repository.saveOrThrow(drink())
    #expect(try allEntries().count == 1)
  }

  // MARK: - Deletion and undo

  @Test("Deleting by id removes only that entry")
  func deleteRemovesOne() throws {
    let keep = drink()
    let remove = drink()
    repository.save(keep)
    repository.save(remove)

    repository.delete(id: remove.id)

    let entries = try allEntries()
    #expect(entries.count == 1)
    #expect(entries.first?.entryID == keep.id)
  }

  @Test("Deleting an id that isn't there is a no-op")
  func deleteMissingIsNoOp() throws {
    repository.save(drink())
    repository.delete(id: UUID())
    #expect(try allEntries().count == 1)
  }

  /// The undo path. `DeletionCoordinator` re-saves the same `LoggedDrink`, and
  /// because save overwrites by id the entry comes back where it was — rather
  /// than reappearing as a new drink logged at the moment you hit undo.
  @Test("Re-saving a deleted drink restores its original id and timestamp")
  func undoRestoresInPlace() throws {
    let original = Date(timeIntervalSince1970: 1_700_000_000)
    let removed = drink(at: original, type: .wine, ounces: 5, abv: 12)

    repository.save(removed)
    repository.delete(id: removed.id)
    #expect(try allEntries().isEmpty)

    repository.save(removed)

    let entry = try #require(try allEntries().first)
    #expect(entry.entryID == removed.id)
    #expect(entry.loggedAt == original)
    #expect(entry.typeRawValue == DrinkType.wine.rawValue)
  }

  // MARK: - Day scoping

  @Test("Only the requested day's drinks come back")
  func drinksOnDayFiltersByDay() throws {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: Date()).addingTimeInterval(60 * 60 * 12)
    let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))

    repository.save(drink(at: today))
    repository.save(drink(at: today))
    repository.save(drink(at: yesterday))

    #expect(repository.drinks(on: today).count == 2)
    #expect(repository.drinks(on: yesterday).count == 1)
  }

  @Test("A drink at the very start of the day counts as that day")
  func startOfDayIsInclusive() throws {
    let start = Calendar.current.startOfDay(for: Date())
    repository.save(drink(at: start))
    #expect(repository.drinks(on: start).count == 1)
  }

  /// Santiago's clocks went forward at midnight on 2025-09-07, so that day
  /// starts at 01:00. It used to end a day after that, at 01:00 on the 8th, and
  /// the day sheet's − on the 7th took a drink logged at 00:30 the next morning.
  @Test("A day whose clocks changed at midnight ends at the next midnight")
  func changeDayEndsAtMidnight() throws {
    var santiago = Calendar(identifier: .gregorian)
    santiago.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
      try #require(santiago.date(
        from: DateComponents(year: 2025, month: 9, day: day, hour: hour, minute: minute)
      ))
    }
    let first = drink(at: try at(7, 1))
    let last = drink(at: try at(7, 23, 59))
    let nextMorning = drink(at: try at(8, 0, 30))
    for item in [first, last, nextMorning] {
      try repository.saveOrThrow(item, calendar: santiago)
    }
    let changeDay = try at(7, 12)

    #expect(try repository.drinksOrThrow(on: changeDay, calendar: santiago).map(\.id) == [last.id, first.id])
    #expect(try repository.drinksOrThrow(on: try at(8, 12), calendar: santiago).map(\.id) == [nextMorning.id])

    // Emptied, the day can be recorded as no alcohol: the drink that refused it
    // was the next day's.
    try repository.deleteOrThrow(id: last.id)
    try repository.deleteOrThrow(id: first.id)
    #expect(try repository.markAlcoholFreeOrThrow(changeDay, calendar: santiago))
    #expect(try allEntries().map(\.logged.id) == [nextMorning.id])
  }

  // MARK: - Reads that can say they failed (ADR-0047)

  /// The widget and the complication read through `drinksOrThrow` so a failed
  /// fetch cannot draw as an empty day. It must answer exactly what
  /// `drinks(on:)` answers whenever the read works, or switching them over
  /// would change what the two faces show.
  @Test("The throwing day read returns what drinks(on:) returns, at both edges of the day")
  func throwingDayReadMatches() throws {
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: Date())
    let nextStart = try #require(calendar.date(byAdding: .day, value: 1, to: start))

    let before = drink(at: start.addingTimeInterval(-1))
    let atStart = drink(at: start)
    let midday = drink(at: start.addingTimeInterval(12 * 60 * 60))
    let lastSecond = drink(at: nextStart.addingTimeInterval(-1))
    let nextDay = drink(at: nextStart)
    for entry in [before, atStart, midday, lastSecond, nextDay] { repository.save(entry) }

    let throwing = try repository.drinksOrThrow(on: midday.loggedAt, calendar: calendar)
    let plain = repository.drinks(on: midday.loggedAt, calendar: calendar)

    #expect(throwing.map(\.id) == [lastSecond.id, midday.id, atStart.id])
    #expect(throwing.map(\.id) == plain.map(\.id))
  }

  @Test("An empty day is an empty array from the throwing read, not an error")
  func throwingDayReadEmptyDay() throws {
    #expect(try repository.drinksOrThrow(on: Date()).isEmpty)
  }

  /// Checked on both sides of the marked day, in a time zone chosen to be
  /// unlike any machine's: a predicate that matched every later day (`<=`), or
  /// every earlier one, or a read that ignored the calendar it was handed,
  /// would each report a day as marked that is not — and the complication
  /// would draw "recorded as no alcohol" over a day with drinks.
  @Test("The throwing marker read agrees with isMarkedAlcoholFree, on the day and either side of it")
  func throwingMarkerReadMatches() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))  // UTC+14
    let day = calendar.startOfDay(for: Date()).addingTimeInterval(9 * 60 * 60)
    let earlier = try #require(calendar.date(byAdding: .day, value: -2, to: day))
    let later = try #require(calendar.date(byAdding: .day, value: 2, to: day))

    #expect(try repository.isMarkedAlcoholFreeOrThrow(day, calendar: calendar) == false)

    #expect(repository.markAlcoholFree(day, calendar: calendar))
    #expect(try repository.isMarkedAlcoholFreeOrThrow(day, calendar: calendar))
    #expect(repository.isMarkedAlcoholFree(day, calendar: calendar))

    for unmarked in [earlier, later] {
      #expect(try repository.isMarkedAlcoholFreeOrThrow(unmarked, calendar: calendar) == false)
      #expect(repository.isMarkedAlcoholFree(unmarked, calendar: calendar) == false)
    }
  }

  // MARK: - Totals

  /// Guards PRD invariant 3: region is a display lens. These entries were logged
  /// under UK units; the total still has to come back in whatever the caller asks
  /// for, or history stops being addable across a settings change.
  @Test("Totals use the caller's region, not the region stored on the entry")
  func totalIgnoresStoredRegion() throws {
    let day = Date()
    repository.save(drink(at: day, ounces: 12, abv: 5, region: .unitedKingdom))

    let asUS = repository.total(on: day, region: .unitedStates)
    let asUK = repository.total(on: day, region: .unitedKingdom)

    #expect(asUS != asUK)
    #expect(abs(asUS - StandardDrink.count(
      volumeOunces: 12, abvPercent: 5, region: .unitedStates
    )) < 0.0001)
  }

  @Test("An empty day totals zero rather than failing")
  func emptyDayTotalsZero() {
    #expect(repository.total(on: Date(), region: .unitedStates) == 0)
  }

  // MARK: - HealthKit backfill queue

  /// Backs `DrinkStore.backfillHealthKit`. The widget writes to SwiftData only, so
  /// its entries land with no sample id and get swept up on next foreground.
  @Test("Only entries without a HealthKit sample are queued, oldest first")
  func awaitingSyncReturnsUnsyncedOldestFirst() throws {
    let older = Date(timeIntervalSince1970: 1_000)
    let newer = Date(timeIntervalSince1970: 2_000)

    repository.save(drink(at: newer, sample: nil))
    repository.save(drink(at: older, sample: nil))
    repository.save(drink(at: Date(), sample: UUID()))

    let queued = repository.awaitingHealthKitSync()
    #expect(queued.count == 2)
    #expect(queued.first?.loggedAt == older)
    #expect(queued.last?.loggedAt == newer)
  }

  @Test("Nothing is queued once every entry carries a sample")
  func awaitingSyncEmptyWhenAllSynced() {
    repository.save(drink(sample: UUID()))
    #expect(repository.awaitingHealthKitSync().isEmpty)
  }

  // MARK: - Lookup

  @Test("entry(with:) finds the row and returns nil for an unknown id")
  func entryLookup() {
    let saved = drink()
    repository.save(saved)

    #expect(repository.entry(with: saved.id)?.entryID == saved.id)
    #expect(repository.entry(with: UUID()) == nil)
  }
}

/// Tier 2 — mirroring other apps' Health data into the log (ADR-0014).
@Suite("Health import")
struct HealthImportTests {

  let context: ModelContext
  let repository: DrinkRepository

  init() throws {
    let container = try oneStoreAtATime {
      try ModelContainer(
        for: SharedModelContainer.schema,
        configurations: ModelConfiguration(
          schema: SharedModelContainer.schema,
          isStoredInMemoryOnly: true
        )
      )
    }
    self.context = ModelContext(container)
    self.repository = DrinkRepository(context: context)
  }

  private func allEntries() -> [DrinkEntry] {
    (try? context.fetch(FetchDescriptor<DrinkEntry>())) ?? []
  }

  @Test("An external sample imports once, however often it is offered")
  func importIsIdempotent() throws {
    let sampleID = UUID()
    try repository.importExternalSample(id: sampleID, count: 2, loggedAt: Date())
    try repository.importExternalSample(id: sampleID, count: 2, loggedAt: Date())
    try repository.importExternalSample(id: sampleID, count: 2, loggedAt: Date())

    let entries = allEntries()
    #expect(entries.count == 1)
    #expect(entries.first?.countedDrinks == 2)
    #expect(entries.first?.healthKitSampleID == sampleID)
  }

  @Test("Imported entries never enter the HealthKit backfill queue")
  func importedNeverBackfills() throws {
    try repository.importExternalSample(id: UUID(), count: 1, loggedAt: Date())
    // A widget-logged drink (no sample yet) still queues; the import doesn't.
    repository.save(LoggedDrink(type: .beer, volumeOunces: 12, abvPercent: 5))

    let queued = repository.awaitingHealthKitSync()
    #expect(queued.count == 1)
    #expect(queued.first?.countedDrinks == nil)
  }

  @Test("Importing onto a day marked alcohol-free removes the marker")
  func importClearsMarker() throws {
    let day = Date()
    #expect(repository.markAlcoholFree(day))
    try repository.importExternalSample(id: UUID(), count: 1, loggedAt: day)
    #expect(!repository.isMarkedAlcoholFree(day))
  }

  @Test("Source deletions remove only the mirrored entry")
  func deletionRemovesOnlyMirrors() throws {
    let externalID = UUID()
    let ownSampleID = UUID()
    try repository.importExternalSample(id: externalID, count: 1, loggedAt: Date())
    let own = LoggedDrink(
      loggedAt: Date(),
      type: .beer,
      volumeOunces: 12,
      abvPercent: 5,
      healthKitSampleID: ownSampleID
    )
    repository.save(own)

    // The delta reports both UUIDs deleted, as Health does when somebody
    // deletes samples there, and just the same when the app replaces its own
    // for an edit. So only the mirror goes here; the drink of the log's own
    // leaves by `removeDeletedInHealth`, once Health has been asked about it.
    try repository.removeImportedEntries(sampleIDs: [externalID, ownSampleID])

    let remaining = allEntries()
    #expect(remaining.count == 1)
    #expect(remaining.first?.entryID == own.id)
  }

  @Test("An imported entry round-trips its count through the store")
  func importedRoundTrips() throws {
    try repository.importExternalSample(id: UUID(), count: 4, loggedAt: Date())
    let logged = allEntries().first?.logged
    #expect(logged?.isImportedFromHealth == true)
    #expect(logged?.standardDrinks(in: .unitedKingdom) == 4)
    #expect(logged?.standardDrinks(in: .unitedStates) == 4)
  }

  // MARK: - Zero-count samples (ADR-0025)

  private func allMarkers() -> [AlcoholFreeDay] {
    (try? context.fetch(FetchDescriptor<AlcoholFreeDay>())) ?? []
  }

  private func days(from day: Date, offset: Int) -> Date {
    Calendar.current.date(byAdding: .day, value: offset, to: day)!
  }

  /// The decision itself: a zero is another app's record of a no-alcohol day,
  /// and it lands as a marker carrying the sample's id — never as a row.
  @Test("A zero-count sample on a blank day records it as no alcohol, from Health")
  func zeroMarksABlankDay() throws {
    let sampleID = UUID()
    let day = Date()
    try repository.importExternalSample(id: sampleID, count: 0, loggedAt: day)

    #expect(allEntries().isEmpty)
    #expect(repository.isMarkedAlcoholFree(day))
    let marker = allMarkers().first
    #expect(marker?.healthKitSampleID == sampleID)
    #expect(marker?.isImportedFromHealth == true)
    #expect(marker?.day == Calendar.current.startOfDay(for: day))
    #expect(marker?.recordedAt == day)
  }

  @Test("A zero sample imports once, however often it is offered")
  func zeroIsIdempotent() throws {
    let sampleID = UUID()
    try repository.importExternalSample(id: sampleID, count: 0, loggedAt: Date())
    try repository.importExternalSample(id: sampleID, count: 0, loggedAt: Date())
    try repository.importExternalSample(id: sampleID, count: 0, loggedAt: Date())
    #expect(allMarkers().count == 1)
  }

  /// The standing rule, unchanged by who is asserting: evidence beats
  /// assertion, and a day with drinks refuses the marker.
  @Test("A zero sample on a day with a logged drink is refused")
  func zeroRefusedByLoggedDrink() throws {
    let day = Date()
    repository.save(LoggedDrink(loggedAt: day, type: .beer, volumeOunces: 12, abvPercent: 5))
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)
    #expect(!repository.isMarkedAlcoholFree(day))
    #expect(allMarkers().isEmpty)
  }

  @Test("A zero sample on a day with an imported drink is refused too")
  func zeroRefusedByImportedDrink() throws {
    let day = Date()
    try repository.importExternalSample(id: UUID(), count: 2, loggedAt: day)
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)
    #expect(!repository.isMarkedAlcoholFree(day))
    #expect(allEntries().count == 1)
  }

  @Test("A drink imported after a zero clears the marker, like any logged drink")
  func drinkAfterZeroClearsMarker() throws {
    let day = Date()
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)
    #expect(repository.isMarkedAlcoholFree(day))
    try repository.importExternalSample(id: UUID(), count: 1, loggedAt: day)
    #expect(!repository.isMarkedAlcoholFree(day))
    #expect(allEntries().count == 1)
  }

  /// The user's own claim stays the user's: no sample id is attached, so a
  /// later deletion of the sample cannot take their marker with it.
  @Test("A zero sample leaves the user's own marker as the user's")
  func zeroKeepsUserMarker() throws {
    let day = Date()
    #expect(repository.markAlcoholFree(day))
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)

    let markers = allMarkers()
    #expect(markers.count == 1)
    #expect(markers.first?.healthKitSampleID == nil)
  }

  @Test("A second zero sample on the same day attaches to nothing")
  func secondZeroIsIgnored() throws {
    let first = UUID()
    let day = Date()
    try repository.importExternalSample(id: first, count: 0, loggedAt: day)
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)

    let markers = allMarkers()
    #expect(markers.count == 1)
    #expect(markers.first?.healthKitSampleID == first)
  }

  @Test("Marking a Health-marked day by hand changes nothing")
  func userMarkOnHealthMarkedDay() throws {
    let sampleID = UUID()
    let day = Date()
    try repository.importExternalSample(id: sampleID, count: 0, loggedAt: day)
    #expect(repository.markAlcoholFree(day))

    let markers = allMarkers()
    #expect(markers.count == 1)
    #expect(markers.first?.healthKitSampleID == sampleID)
  }

  /// Deletion sync for markers, mirroring `deletionRemovesOnlyMirrors`: the
  /// delta reports every deleted UUID, and only the matching mirror follows.
  @Test("Deleting the zero sample at the source removes only its marker")
  func zeroDeletionFollows() throws {
    let sampleID = UUID()
    let today = Date()
    let yesterday = days(from: today, offset: -1)
    try repository.importExternalSample(id: sampleID, count: 0, loggedAt: today)
    #expect(repository.markAlcoholFree(yesterday))

    try repository.removeImportedMarkers(sampleIDs: [sampleID, UUID()])

    #expect(!repository.isMarkedAlcoholFree(today))
    #expect(repository.isMarkedAlcoholFree(yesterday))
  }

  @Test("Deleting a drink sample never touches a marker, and the reverse")
  func deletionPathsStayApart() throws {
    let drinkID = UUID()
    let zeroID = UUID()
    let today = Date()
    let yesterday = days(from: today, offset: -1)
    try repository.importExternalSample(id: drinkID, count: 1, loggedAt: today)
    try repository.importExternalSample(id: zeroID, count: 0, loggedAt: yesterday)

    try repository.removeImportedMarkers(sampleIDs: [drinkID])
    #expect(allEntries().count == 1)
    #expect(repository.isMarkedAlcoholFree(yesterday))

    try repository.removeImportedEntries(sampleIDs: [zeroID])
    #expect(allEntries().count == 1)
    #expect(repository.isMarkedAlcoholFree(yesterday))
  }

  /// Read-only, for ADR-0014's reason: HealthKit will not let this app delete
  /// another app's sample, so a removal here could never propagate.
  @Test("A marker from Health cannot be removed in the app; the user's own still can")
  func healthMarkerIsReadOnly() throws {
    let day = Date()
    let other = days(from: day, offset: -3)
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)
    #expect(repository.markAlcoholFree(other))

    repository.unmarkAlcoholFree(day)
    repository.unmarkAlcoholFree(other)

    #expect(repository.isMarkedAlcoholFree(day))
    #expect(!repository.isMarkedAlcoholFree(other))
  }

  @Test("Logging a drink still clears a marker from Health")
  func loggedDrinkClearsHealthMarker() throws {
    let day = Date()
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)
    repository.save(LoggedDrink(loggedAt: day, type: .wine, volumeOunces: 5, abvPercent: 12))
    #expect(!repository.isMarkedAlcoholFree(day))
    #expect(allMarkers().isEmpty)
  }

  /// A marker from Health is a marker: it reaches the grid as the same bucket
  /// the user's own would, and the export names its source.
  @Test("A marker from Health reaches the calendar as alcoholFree")
  func healthMarkerReachesTheGrid() throws {
    let day = Calendar.current.startOfDay(for: Date())
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)

    let grid = TrendSummary.monthGrid(
      containing: day,
      totalsByDay: [:],
      alcoholFreeDays: repository.allAlcoholFreeDays(),
      calendar: .current
    )
    #expect(grid.days.first { $0.date == day }?.intensity == .alcoholFree)
  }

  @Test("Values Health cannot hold import as nothing at all")
  func impossibleValuesAreDropped() throws {
    try repository.importExternalSample(id: UUID(), count: -1, loggedAt: Date())
    try repository.importExternalSample(id: UUID(), count: .nan, loggedAt: Date())
    try repository.importExternalSample(id: UUID(), count: .infinity, loggedAt: Date())
    #expect(allEntries().isEmpty)
    #expect(allMarkers().isEmpty)
  }

  /// ADR-0025's deletion-over-dormancy trade, stated: a refused zero inserts
  /// nothing, so removing the drink later leaves the day blank, not marked.
  @Test("A refused zero does not come back when the drink is removed")
  func refusedZeroStaysGone() throws {
    let day = Date()
    let drink = LoggedDrink(loggedAt: day, type: .beer, volumeOunces: 12, abvPercent: 5)
    repository.save(drink)
    try repository.importExternalSample(id: UUID(), count: 0, loggedAt: day)
    repository.delete(id: drink.id)
    #expect(allEntries().isEmpty)
    #expect(!repository.isMarkedAlcoholFree(day))
  }

  /// The same trade for the user's own marker: an import cleared it, and the
  /// import's later deletion at the source does not bring it back.
  @Test("A user marker cleared by an import is not restored when the import is deleted")
  func clearedUserMarkerStaysCleared() throws {
    let day = Date()
    let sampleID = UUID()
    #expect(repository.markAlcoholFree(day))
    try repository.importExternalSample(id: sampleID, count: 1, loggedAt: day)
    #expect(!repository.isMarkedAlcoholFree(day))
    try repository.removeImportedEntries(sampleIDs: [sampleID])
    #expect(allEntries().isEmpty)
    #expect(!repository.isMarkedAlcoholFree(day))
  }

  // MARK: - One sweep's delta, in order

  private func sample(_ id: UUID, count: Double, at date: Date) -> ExternalBeverageSample {
    ExternalBeverageSample(id: id, count: count, loggedAt: date)
  }

  /// The blocker the review caught: a correction in the other app is a delete
  /// plus a save in one delta, and a marker is one per day, so the stale
  /// record has to be gone before the replacement is offered.
  @Test("A zero re-saved in the other app replaces its marker within one sweep")
  func resavedZeroReplacesMarker() throws {
    let day = Date()
    let first = UUID()
    let second = UUID()
    try repository.applyExternalChanges(added: [sample(first, count: 0, at: day)], deletedIDs: [])
    try repository.applyExternalChanges(added: [sample(second, count: 0, at: day)], deletedIDs: [first])

    let markers = allMarkers()
    #expect(markers.count == 1)
    #expect(markers.first?.healthKitSampleID == second)
  }

  @Test("A day corrected from one drink to none becomes a no-alcohol day within one sweep")
  func drinkCorrectedToZero() throws {
    let day = Date()
    let drink = UUID()
    let zero = UUID()
    try repository.applyExternalChanges(added: [sample(drink, count: 1, at: day)], deletedIDs: [])
    try repository.applyExternalChanges(added: [sample(zero, count: 0, at: day)], deletedIDs: [drink])

    #expect(allEntries().isEmpty)
    #expect(repository.isMarkedAlcoholFree(day))
    #expect(allMarkers().first?.healthKitSampleID == zero)
  }

  @Test("A day corrected from none to one drink becomes a drink within one sweep")
  func zeroCorrectedToDrink() throws {
    let day = Date()
    let zero = UUID()
    let drink = UUID()
    try repository.applyExternalChanges(added: [sample(zero, count: 0, at: day)], deletedIDs: [])
    try repository.applyExternalChanges(added: [sample(drink, count: 1, at: day)], deletedIDs: [zero])

    #expect(allMarkers().isEmpty)
    #expect(allEntries().count == 1)
    #expect(allEntries().first?.healthKitSampleID == drink)
  }

  @Test("A drink re-saved in the other app is one entry afterwards, and unknown deletions are ignored")
  func resavedDrinkReplacesEntry() throws {
    let day = Date()
    let first = UUID()
    let second = UUID()
    try repository.applyExternalChanges(added: [sample(first, count: 2, at: day)], deletedIDs: [])
    try repository.applyExternalChanges(added: [sample(second, count: 3, at: day)], deletedIDs: [first, UUID()])

    let entries = allEntries()
    #expect(entries.count == 1)
    #expect(entries.first?.healthKitSampleID == second)
    #expect(entries.first?.countedDrinks == 3)
  }

  // MARK: - Two markers on one day (two devices before CloudKit merges)

  @Test("Deleting a zero sample removes every marker that carries it")
  func deletionRemovesDuplicateMarkers() throws {
    let sampleID = UUID()
    let day = Calendar.current.startOfDay(for: Date())
    context.insert(AlcoholFreeDay(day: day, healthKitSampleID: sampleID))
    context.insert(AlcoholFreeDay(day: day, healthKitSampleID: sampleID))
    try? context.save()

    try repository.removeImportedMarkers(sampleIDs: [sampleID])
    #expect(allMarkers().isEmpty)
  }

  /// The same shape for drinks, which removed only the first match: two
  /// devices each import one sample before CloudKit merges, the sample is
  /// deleted in the other app, and a read-only drink survived that nothing in
  /// Tallyist could remove.
  @Test("Deleting a drink sample removes every entry that mirrors it")
  func deletionRemovesDuplicateEntries() throws {
    let sampleID = UUID()
    try repository.saveOrThrow(.importedFromHealth(sampleID: sampleID, count: 1, loggedAt: Date()))
    try repository.saveOrThrow(.importedFromHealth(sampleID: sampleID, count: 1, loggedAt: Date()))
    #expect(allEntries().count == 2)

    try repository.removeImportedEntries(sampleIDs: [sampleID])
    #expect(allEntries().isEmpty)
  }

  @Test("A logged drink clears every marker on its day")
  func drinkClearsDuplicateMarkers() {
    let day = Calendar.current.startOfDay(for: Date())
    context.insert(AlcoholFreeDay(day: day))
    context.insert(AlcoholFreeDay(day: day, healthKitSampleID: UUID()))
    try? context.save()

    repository.save(LoggedDrink(loggedAt: day, type: .beer, volumeOunces: 12, abvPercent: 5))
    #expect(allMarkers().isEmpty)
  }

  @Test("Unmarking removes the user's own marker beside a Health one, and leaves the Health one")
  func unmarkBesideHealthMarker() throws {
    let day = Calendar.current.startOfDay(for: Date())
    let sampleID = UUID()
    context.insert(AlcoholFreeDay(day: day))
    context.insert(AlcoholFreeDay(day: day, healthKitSampleID: sampleID))
    try? context.save()

    repository.unmarkAlcoholFree(day)
    let markers = allMarkers()
    #expect(markers.count == 1)
    #expect(markers.first?.healthKitSampleID == sampleID)
  }
}

/// Tier 2 (docs/PRD.md §4) — adoption's persistence guarantees (ADR-0016).
///
/// The pure transformation is tier 1's job; what belongs here is what the
/// *rows* do afterwards: the overwrite lands in place, a re-import can't
/// resurrect the count, deletion sync no longer treats the entry as a mirror,
/// and the backfill never queues it for a second Health sample.
@Suite("Import adoption rows")
struct ImportAdoptionRepositoryTests {

  let context: ModelContext
  let repository: DrinkRepository

  init() throws {
    let container = try oneStoreAtATime {
      try ModelContainer(
        for: SharedModelContainer.schema,
        configurations: ModelConfiguration(
          schema: SharedModelContainer.schema,
          isStoredInMemoryOnly: true
        )
      )
    }
    self.context = ModelContext(container)
    self.repository = DrinkRepository(context: context)
  }

  private func importAndAdopt() throws -> (sampleID: UUID, adopted: LoggedDrink) {
    let sampleID = UUID()
    let loggedAt = Date(timeIntervalSince1970: 1_700_000_000)
    try repository.importExternalSample(id: sampleID, count: 1, loggedAt: loggedAt)
    let imported = repository.entry(with: repositoryImportedID(sampleID))!.logged
    let adopted = imported.adopting(
      type: .wine, volumeOunces: 5, abvPercent: 12, region: .unitedStates
    )
    repository.save(adopted)
    return (sampleID, adopted)
  }

  private func repositoryImportedID(_ sampleID: UUID) -> UUID {
    let all = (try? context.fetch(FetchDescriptor<DrinkEntry>())) ?? []
    return all.first { $0.healthKitSampleID == sampleID }!.entryID
  }

  @Test("Adoption overwrites the mirror in place — one entry, typed facts")
  func adoptionOverwritesInPlace() throws {
    let (sampleID, adopted) = try importAndAdopt()

    let entries = try context.fetch(FetchDescriptor<DrinkEntry>())
    #expect(entries.count == 1)
    let row = try #require(entries.first)
    #expect(row.entryID == adopted.id)
    #expect(row.countedDrinks == nil)
    #expect(row.typeRawValue == DrinkType.wine.rawValue)
    #expect(row.volumeOunces == 5)
    #expect(row.abvPercent == 12)
    #expect(row.healthKitSampleID == sampleID)
  }

  @Test("A re-import of the same sample cannot resurrect the count")
  func reimportStaysDeduped() throws {
    let (sampleID, adopted) = try importAndAdopt()

    // The anchored query re-delivering the sample — a reset anchor, a second
    // device — must find the adopted entry by sample id and insert nothing.
    try repository.importExternalSample(
      id: sampleID, count: 1, loggedAt: adopted.loggedAt
    )

    let entries = try context.fetch(FetchDescriptor<DrinkEntry>())
    #expect(entries.count == 1)
    #expect(entries.first?.countedDrinks == nil)
    #expect(entries.first?.typeRawValue == DrinkType.wine.rawValue)
  }

  @Test("A deleted source sample does not take the adopted entry with it on the report alone")
  func deletionSyncSparesAdopted() throws {
    let (sampleID, _) = try importAndAdopt()

    // The user typed these facts in, so the entry goes by the rule for the
    // log's own drinks (`removeDeletedInHealth`, ADR-0071): the other app may
    // only have written its record again.
    try repository.removeImportedEntries(sampleIDs: [sampleID])

    let entries = try context.fetch(FetchDescriptor<DrinkEntry>())
    #expect(entries.count == 1)
  }

  @Test("An edited adoption that keeps its foreign sample id stays deduplicated")
  func editedAdoptionKeepsDedup() throws {
    let (sampleID, adopted) = try importAndAdopt()

    // The edit path re-saves the row. `DrinkStore.save` keeps the foreign id
    // when Health will not retire the sample; this pins what that preserves:
    // the same key, so a re-delivered sample still finds the row.
    var edited = adopted
    edited.loggedAt = adopted.loggedAt.addingTimeInterval(600)
    repository.save(edited)
    try repository.importExternalSample(id: sampleID, count: 1, loggedAt: adopted.loggedAt)

    let entries = try context.fetch(FetchDescriptor<DrinkEntry>())
    #expect(entries.count == 1)
    #expect(entries.first?.healthKitSampleID == sampleID)
    #expect(entries.first?.loggedAt == edited.loggedAt)
    #expect(repository.awaitingHealthKitSync().isEmpty)
  }

  @Test("Adopted entries never enter the HealthKit backfill queue")
  func adoptedNeverBackfills() throws {
    _ = try importAndAdopt()
    // The external sample id fills the slot the backfill keys on, so no
    // second sample can ever be written for this drink.
    #expect(repository.awaitingHealthKitSync().isEmpty)
  }

  @Test("An unadopted multi-count mirror still follows source deletion")
  func multiCountMirrorStillFollows() throws {
    let sampleID = UUID()
    try repository.importExternalSample(id: sampleID, count: 3, loggedAt: Date())
    try repository.removeImportedEntries(sampleIDs: [sampleID])
    let entries = try context.fetch(FetchDescriptor<DrinkEntry>())
    #expect(entries.isEmpty)
  }
}
