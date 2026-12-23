import DrinkTrackerCore
import Foundation
import SwiftData
import Testing

/// Tier 2 (docs/PRD.md §4) — the marker that lets the calendar tell "no alcohol"
/// apart from "nothing logged".
@Suite("Alcohol-free days")
struct AlcoholFreeDayTests {

  let context: ModelContext
  let repository: DrinkRepository

  /// Fixed to UTC so start-of-day arithmetic doesn't depend on where this runs.
  let calendar: Calendar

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

    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    self.calendar = cal
  }

  private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
  }

  // MARK: - Marking

  @Test("Marking a day records it")
  func markRecords() {
    let day = date(2026, 8, 3)
    #expect(repository.markAlcoholFree(day, calendar: calendar))
    #expect(repository.isMarkedAlcoholFree(day, calendar: calendar))
  }

  @Test("Marking is idempotent — twice is still one marker")
  func markIsIdempotent() {
    let day = date(2026, 8, 3)
    repository.markAlcoholFree(day, calendar: calendar)
    repository.markAlcoholFree(day, calendar: calendar)
    #expect(repository.allAlcoholFreeDays().count == 1)
  }

  /// Any time of day has to land on the same marker, or an evening tap and a
  /// morning tap would record the same date twice.
  @Test("Any time of day normalises to the same marker")
  func timeOfDayIsNormalised() {
    repository.markAlcoholFree(date(2026, 8, 3, hour: 9), calendar: calendar)
    repository.markAlcoholFree(date(2026, 8, 3, hour: 22), calendar: calendar)

    #expect(repository.allAlcoholFreeDays().count == 1)
    #expect(repository.isMarkedAlcoholFree(date(2026, 8, 3, hour: 15), calendar: calendar))
  }

  @Test("Unmarking removes it, and unmarking nothing is harmless")
  func unmark() {
    let day = date(2026, 8, 3)
    repository.markAlcoholFree(day, calendar: calendar)
    repository.unmarkAlcoholFree(day, calendar: calendar)
    #expect(repository.isMarkedAlcoholFree(day, calendar: calendar) == false)

    repository.unmarkAlcoholFree(date(2026, 8, 4), calendar: calendar)
    #expect(repository.allAlcoholFreeDays().isEmpty)
  }

  @Test("Days are independent of each other")
  func daysAreIndependent() {
    repository.markAlcoholFree(date(2026, 8, 3), calendar: calendar)
    repository.markAlcoholFree(date(2026, 8, 5), calendar: calendar)

    #expect(repository.isMarkedAlcoholFree(date(2026, 8, 3), calendar: calendar))
    #expect(repository.isMarkedAlcoholFree(date(2026, 8, 4), calendar: calendar) == false)
    #expect(repository.isMarkedAlcoholFree(date(2026, 8, 5), calendar: calendar))
  }

  // MARK: - Contradiction with entries

  /// The important one. A marker on a day that has drinks is a contradiction, and
  /// keeping it dormant would be worse than refusing: it would reassert itself the
  /// moment those entries were removed, claiming abstinence the user never stated.
  @Test("A day with entries can't be marked alcohol-free")
  func refusesToMarkADayWithDrinks() {
    let day = date(2026, 8, 3, hour: 20)
    repository.save(LoggedDrink(loggedAt: day, type: .beer, volumeOunces: 12, abvPercent: 5))

    #expect(repository.markAlcoholFree(day, calendar: calendar) == false)
    #expect(repository.isMarkedAlcoholFree(day, calendar: calendar) == false)
    #expect(repository.allAlcoholFreeDays().isEmpty)
  }

  @Test("Removing the drinks makes the day markable")
  func markableOnceCleared() {
    let day = date(2026, 8, 3, hour: 20)
    let drink = LoggedDrink(loggedAt: day, type: .beer, volumeOunces: 12, abvPercent: 5)
    repository.save(drink)
    #expect(repository.markAlcoholFree(day, calendar: calendar) == false)

    repository.delete(id: drink.id)
    #expect(repository.markAlcoholFree(day, calendar: calendar))
  }

  /// The rule lives in `saveOrThrow`, so every write path gets it — the app, the
  /// calendar backfill, and the widget's intent alike.
  @Test("Saving a drink on a marked day removes the marker")
  func savingClearsTheMarker() throws {
    let day = date(2026, 8, 3)
    repository.markAlcoholFree(day, calendar: calendar)

    let drink = LoggedDrink(
      loggedAt: date(2026, 8, 3, hour: 21), type: .beer, volumeOunces: 12, abvPercent: 5
    )
    try repository.saveOrThrow(drink, calendar: calendar)

    #expect(repository.isMarkedAlcoholFree(day, calendar: calendar) == false)
  }

  /// The dormant-marker problem this exists to prevent: delete the evidence and
  /// the assertion must NOT come back, because the user never re-stated it.
  @Test("A cleared marker does not resurrect when the drinks are deleted")
  func clearedMarkerStaysCleared() throws {
    let day = date(2026, 8, 3)
    repository.markAlcoholFree(day, calendar: calendar)

    let drink = LoggedDrink(
      loggedAt: date(2026, 8, 3, hour: 21), type: .beer, volumeOunces: 12, abvPercent: 5
    )
    try repository.saveOrThrow(drink, calendar: calendar)
    repository.delete(id: drink.id)

    #expect(repository.isMarkedAlcoholFree(day, calendar: calendar) == false)
    #expect(repository.drinks(on: day, calendar: calendar).isEmpty)
  }

  @Test("Saving on one day leaves another day's marker alone")
  func otherMarkersSurvive() throws {
    repository.markAlcoholFree(date(2026, 8, 2), calendar: calendar)
    try repository.saveOrThrow(
      LoggedDrink(loggedAt: date(2026, 8, 3, hour: 20), type: .beer, volumeOunces: 12, abvPercent: 5),
      calendar: calendar
    )
    #expect(repository.isMarkedAlcoholFree(date(2026, 8, 2), calendar: calendar))
  }

  // MARK: - Reading back

  @Test("allAlcoholFreeDays returns start-of-day dates the grid can match on")
  func allDaysAreStartOfDay() {
    repository.markAlcoholFree(date(2026, 8, 3, hour: 17), calendar: calendar)
    let days = repository.allAlcoholFreeDays(calendar: calendar)

    #expect(days.count == 1)
    #expect(days.contains(date(2026, 8, 3)))
  }

  /// End to end: the marker reaches the grid and shows up as its own bucket rather
  /// than as an unlogged day.
  @Test("A marked day reaches the calendar as alcoholFree")
  func markerReachesTheGrid() {
    let day = date(2026, 8, 4)
    repository.markAlcoholFree(day, calendar: calendar)

    let grid = TrendSummary.monthGrid(
      containing: day,
      totalsByDay: [:],
      alcoholFreeDays: repository.allAlcoholFreeDays(calendar: calendar),
      calendar: calendar
    )

    #expect(grid.days.first { $0.date == day }?.intensity == .alcoholFree)
    #expect(grid.days.first { $0.date == date(2026, 8, 5) }?.intensity == .unlogged)
  }

  // MARK: - Read in another time zone (ADR-0070)

  private let home = AlcoholFreeDayTests.calendar("America/New_York")

  private static func calendar(_ zone: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    return calendar
  }

  /// The first moment of a day of August 2026 in `calendar`.
  private func august(_ day: Int, in calendar: Calendar) throws -> Date {
    try #require(CalendarDate(year: 2026, month: 8, day: day)?.dayKey(in: calendar))
  }

  /// The fault: a day recorded at home was blank on the calendar, the counter and
  /// in the export for as long as its reader was away.
  @Test("A day recorded in one time zone is that date in another, and no other date", arguments: [
    "America/Los_Angeles", "Europe/London", "Asia/Tokyo", "Pacific/Auckland",
  ])
  func dateSurvivesTravel(_ zone: String) throws {
    let away = Self.calendar(zone)
    #expect(try repository.markAlcoholFreeOrThrow(august(3, in: home), calendar: home))

    let afternoon = try august(3, in: away).addingTimeInterval(15 * 3600)
    #expect(try repository.isMarkedAlcoholFreeOrThrow(afternoon, calendar: away))
    #expect(try !repository.isMarkedAlcoholFreeOrThrow(august(2, in: away), calendar: away))
    #expect(try !repository.isMarkedAlcoholFreeOrThrow(august(4, in: away), calendar: away))
    #expect(repository.allAlcoholFreeDays(calendar: away) == [try august(3, in: away)])
  }

  @Test("Away from where it was made, a record is not made twice, not filled over, and can be taken back")
  func sameRecordAway() throws {
    let away = Self.calendar("Asia/Tokyo")
    let there = try august(3, in: away)
    try repository.markAlcoholFreeOrThrow(august(3, in: home), calendar: home)

    #expect(try repository.markAlcoholFreeOrThrow(there, calendar: away))
    #expect(try context.fetchCount(FetchDescriptor<AlcoholFreeDay>()) == 1)
    #expect(try repository.bulkFillDrinks(
      1, on: there, from: [], seed: .standardDrink, region: .unitedStates, calendar: away
    ).isEmpty)

    try repository.unmarkAlcoholFreeOrThrow(there, calendar: away)
    #expect(try !repository.isMarkedAlcoholFreeOrThrow(august(3, in: home), calendar: home))
  }

  @Test("A drink logged away clears the record of its date there, and leaves the days beside it")
  func drinkAwayClearsItsDate() throws {
    let away = Self.calendar("Asia/Tokyo")
    for day in 2...4 { try repository.markAlcoholFreeOrThrow(august(day, in: home), calendar: home) }

    let evening = try august(3, in: away).addingTimeInterval(20 * 3600)
    try repository.saveOrThrow(
      LoggedDrink(loggedAt: evening, type: .beer, volumeOunces: 12, abvPercent: 5), calendar: away
    )
    #expect(repository.allAlcoholFreeDays(calendar: home) == [try august(2, in: home), try august(4, in: home)])
  }

  @Test("What Health brings in away from home meets the records made there")
  func healthMeetsRecordsAway() throws {
    let away = Self.calendar("Asia/Tokyo")
    for day in 3...4 { try repository.markAlcoholFreeOrThrow(august(day, in: home), calendar: home) }

    // A zero on a day already recorded adds nothing, and a drink clears its day.
    let noon = try august(3, in: away).addingTimeInterval(12 * 3600)
    let evening = try august(4, in: away).addingTimeInterval(20 * 3600)
    try repository.importExternalSamples([
      ExternalBeverageSample(id: UUID(), count: 0, loggedAt: noon),
      ExternalBeverageSample(id: UUID(), count: 1, loggedAt: evening),
    ], calendar: away)
    let left = try context.fetch(FetchDescriptor<AlcoholFreeDay>())
    #expect(left.map { $0.start(in: home) } == [try august(3, in: home)])
    #expect(left.allSatisfy { !$0.isImportedFromHealth })
  }

  /// No test compiles the screens, so what each asks is read from its source.
  @Test("Every screen asks a record for its date, and none reads its instant as a day", arguments: [
    "DrinkTracker/Features/Today/TodayView.swift", "DrinkTracker/Features/Calendar/CalendarView.swift",
    "DrinkTracker/Features/Trends/TrendsView.swift", "DrinkTracker/Features/Settings/LogExportFile.swift",
    "DrinkTrackerWatch/CounterView.swift",
  ])
  func screensAskForTheDate(_ path: String) throws {
    let code = try SourceScan.code(path)
    #expect(code.contains(".start(in: calendar)") || code.contains(".marks(today, in: calendar)"))
    for instant in [#"\b(alcoholFreeDays|markers)\b[^\n]*\.day\b"#, #"\$0\.day\b"#] {
      // The default boundary reads "alcoholFreeDays.first" as one word.
      let pattern = try Regex(instant).wordBoundaryKind(.simple)
      let reads = code.matches(of: pattern).map { String(code[$0.range]) }
      #expect(reads.isEmpty, "\(path): \(reads)")
    }
  }

  /// ADR-0019: an intent speaks a claim about the record and then leaves, so
  /// the write it reports has to be the write that happened. The Bool still
  /// answers "was it refused?"; a save failure now throws instead of being
  /// swallowed into a spoken "Recorded today as no alcohol."
  @Test("The throwing marker reports refusal and persists what it claims")
  func throwingMarkerMatchesTheSpokenClaim() throws {
    let day = Date()

    let recorded = try repository.markAlcoholFreeOrThrow(day)
    #expect(recorded)
    #expect(repository.isMarkedAlcoholFree(day))

    // Idempotent: marking again is still "not refused", still one marker.
    #expect(try repository.markAlcoholFreeOrThrow(day))
    #expect(repository.allAlcoholFreeDays().count == 1)

    // A day with drinks refuses, and says so without throwing — nothing
    // failed, the record simply already says something else.
    repository.save(
      LoggedDrink(loggedAt: day, type: .beer, volumeOunces: 12, abvPercent: 5)
    )
    #expect(try repository.markAlcoholFreeOrThrow(day) == false)
    #expect(!repository.isMarkedAlcoholFree(day))
  }
}
