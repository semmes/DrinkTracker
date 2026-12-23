import DrinkTrackerCore
import Foundation
import SwiftData
import Testing

/// Tier 2 (docs/PRD.md §4) — spending's rows (ADR-0066, ADR-0067, ADR-0068):
/// what the repository writes, what it reads back and in what order, and what
/// it leaves alone. The arithmetic is tier 1's (`SpendingTests` in the core
/// package); this is the store.
@Suite("Spending repository")
struct SpendingRepositoryTests {

  let context: ModelContext
  let repository: DrinkRepository

  /// A fresh in-memory store per test, built from the shared schema, so a
  /// model missing from it fails here.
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

  // MARK: - Writes and reads

  @Test("A date's entries read back exactly, in the order they were recorded")
  func dayReadsInRecordedOrder() throws {
    let thirteenth = try date(2026, 12, 13)
    let first = try entry(thirteenth, 2_400, place: .out)
    let second = try entry(thirteenth, 1_299, code: "EUR", place: .home)
    let third = try entry(thirteenth, 500)
    let elsewhere = try entry(try date(2026, 12, 12), 800)
    // Saved out of order: the order read is when each was recorded.
    try repository.saveSpendingOrThrow(third, recordedAt: instant(3))
    try repository.saveSpendingOrThrow(first, recordedAt: instant(1))
    try repository.saveSpendingOrThrow(elsewhere, recordedAt: instant(0))
    try repository.saveSpendingOrThrow(second, recordedAt: instant(2))

    let expected: [SpendingRecord] = [first, second, third]
    #expect(try repository.spendingOrThrow(on: thirteenth) == expected)
    #expect(try repository.spendingOrThrow(on: try date(2026, 12, 14)).isEmpty)
  }

  @Test("Every entry reads by date, then in the order each day's were recorded")
  func allReadsInDateOrder() throws {
    let late = try entry(try date(2027, 1, 1), 100)
    let earlyFirst = try entry(try date(2026, 12, 31), 200)
    let earlySecond = try entry(try date(2026, 12, 31), 300)
    try repository.saveSpendingOrThrow(late, recordedAt: instant(0))
    try repository.saveSpendingOrThrow(earlySecond, recordedAt: instant(2))
    try repository.saveSpendingOrThrow(earlyFirst, recordedAt: instant(1))

    let expected: [SpendingRecord] = [earlyFirst, earlySecond, late]
    #expect(try repository.spendingOrThrow() == expected)
  }

  /// The currency list's "Used before" (ADR-0067's amendment of 2026-12-14):
  /// by when each entry was written, so dollars recorded last for an earlier
  /// date still come first.
  @Test("The log's currencies read once each, the most recently recorded first")
  func currenciesByRecency() throws {
    #expect(try repository.spendingCurrencyCodesOrThrow().isEmpty)
    let day = try date(2026, 12, 13)
    try repository.saveSpendingOrThrow(try entry(day, 2_400), recordedAt: instant(1))
    try repository.saveSpendingOrThrow(try entry(day, 3_000, code: "JPY", scale: 0), recordedAt: instant(2))
    try repository.saveSpendingOrThrow(try entry(day, 1_200, code: "GBP"), recordedAt: instant(3))
    try repository.saveSpendingOrThrow(try entry(try date(2026, 11, 1), 500), recordedAt: instant(4))

    let expected = ["USD", "GBP", "JPY"]
    #expect(try repository.spendingCurrencyCodesOrThrow() == expected)
  }

  /// The window compares the stored `YYYY-MM-DD` strings, so its bounds are
  /// checked where a string comparison could go wrong: across a month, a
  /// year and a century, and at both ends.
  @Test("A window holds its first and last dates and nothing outside them")
  func windowIncludesBothEnds() throws {
    let dates = [
      try date(1999, 12, 31), try date(2000, 1, 1), try date(2026, 9, 30),
      try date(2026, 10, 1), try date(2026, 10, 31), try date(2026, 11, 1),
      try date(2026, 12, 31), try date(2027, 1, 1),
    ]
    var records: [SpendingRecord] = []
    for (index, day) in dates.enumerated() {
      let record = try entry(day, Int64(100 + index))
      try repository.saveSpendingOrThrow(record, recordedAt: instant(Double(index)))
      records.append(record)
    }

    let autumn = try repository.spendingOrThrow(from: try date(2026, 10, 1), through: try date(2026, 12, 31))
    let autumnExpected: [SpendingRecord] = Array(records[3...6])
    #expect(autumn == autumnExpected)

    let millennium = try repository.spendingOrThrow(from: try date(1999, 12, 31), through: try date(2000, 1, 1))
    let millenniumExpected: [SpendingRecord] = Array(records[0...1])
    #expect(millennium == millenniumExpected)

    let oneDay = try repository.spendingOrThrow(from: try date(2026, 10, 31), through: try date(2026, 10, 31))
    #expect(oneDay == [records[4]])
    #expect(try repository.spendingOrThrow(from: try date(2026, 12, 31), through: try date(2026, 10, 1)).isEmpty)
  }

  @Test("An edit overwrites the entry in place and keeps when it was first recorded")
  func editKeepsIdAndRecordedAt() throws {
    let original = try entry(try date(2026, 12, 13), 2_400, place: .out)
    try repository.saveSpendingOrThrow(original, recordedAt: instant(1))

    let amount = try #require(MoneyAmount(minorUnits: 1_850, scale: 2, currencyCode: "GBP"))
    let edited = SpendingRecord(id: original.id, date: try date(2026, 12, 12), amount: amount)
    try repository.saveSpendingOrThrow(edited, recordedAt: instant(9))

    let rows = try context.fetch(FetchDescriptor<SpendingEntry>())
    #expect(rows.count == 1)
    #expect(rows.first?.record == edited)
    #expect(rows.first?.recordedAt == instant(1))
    #expect(try repository.spendingOrThrow(on: try date(2026, 12, 13)).isEmpty)
    #expect(try repository.spendingOrThrow(on: try date(2026, 12, 12)) == [edited])
  }

  @Test("A removal returns the entry as stored, and Undo puts it back in its place")
  func removalAndUndo() throws {
    let thirteenth = try date(2026, 12, 13)
    let first = try entry(thirteenth, 100)
    let middle = try entry(thirteenth, 200, place: .home)
    let last = try entry(thirteenth, 300)
    try repository.saveSpendingOrThrow(first, recordedAt: instant(1))
    try repository.saveSpendingOrThrow(middle, recordedAt: instant(2))
    try repository.saveSpendingOrThrow(last, recordedAt: instant(3))

    let removed = try #require(try repository.deleteSpendingOrThrow(id: middle.id))
    #expect(removed == RemovedSpending(record: middle, recordedAt: instant(2)))
    #expect(try repository.spendingOrThrow(on: thirteenth) == [first, last])
    #expect(try repository.deleteSpendingOrThrow(id: middle.id) == nil)

    try repository.saveSpendingOrThrow(removed.record, recordedAt: removed.recordedAt)
    let restored: [SpendingRecord] = [first, middle, last]
    #expect(try repository.spendingOrThrow(on: thirteenth) == restored)
  }

  @Test("Amounts read back exact to the largest 64-bit count, at every scale")
  func amountsAreExact() throws {
    let thirteenth = try date(2026, 12, 13)
    let largest = try entry(thirteenth, .max, code: "CLF", scale: 4)
    let yen = try entry(thirteenth, 9_007_199_254_740_993, code: "JPY", scale: 0)
    let fils = try entry(thirteenth, 1_250, code: "KWD", scale: 3)
    try repository.saveSpendingOrThrow(largest, recordedAt: instant(1))
    try repository.saveSpendingOrThrow(yen, recordedAt: instant(2))
    try repository.saveSpendingOrThrow(fils, recordedAt: instant(3))

    let expected: [SpendingRecord] = [largest, yen, fils]
    #expect(try repository.spendingOrThrow(on: thirteenth) == expected)
  }

  // MARK: - What a spending write leaves alone (ADR-0066)

  @Test("Spending on a day recorded as no alcohol leaves the record in place, saved or removed")
  func markerSurvivesSpending() throws {
    let noon = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 12)))
    let day = try #require(CalendarDate(containing: noon, calendar: .current))
    #expect(try repository.markAlcoholFreeOrThrow(noon))

    let bottle = try entry(day, 2_400, place: .home)
    try repository.saveSpendingOrThrow(bottle)
    #expect(try repository.isMarkedAlcoholFreeOrThrow(noon))

    try repository.deleteSpendingOrThrow(id: bottle.id)
    #expect(try repository.isMarkedAlcoholFreeOrThrow(noon))
  }

  @Test("A drink saved or removed on a day with spending leaves the spending")
  func drinksLeaveSpending() throws {
    let noon = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 12)))
    let day = try #require(CalendarDate(containing: noon, calendar: .current))
    let round = try entry(day, 3_600, place: .out)
    try repository.saveSpendingOrThrow(round)

    let beer = LoggedDrink(loggedAt: noon, type: .beer, volumeOunces: 12, abvPercent: 5)
    try repository.saveOrThrow(beer)
    #expect(try repository.spendingOrThrow(on: day) == [round])
    try repository.deleteOrThrow(id: beer.id)
    #expect(try repository.spendingOrThrow(on: day) == [round])
  }

  // MARK: - Rows that make no entry

  /// Nothing in the app writes these; a later build, or a damaged row, could.
  /// They are left out of every read rather than guessed at, and the valid
  /// entry beside them still reads.
  @Test("A row whose stored facts make no entry is left out of every read")
  func unreadableRowsAreLeftOut() throws {
    let thirteenth = try date(2026, 12, 13)
    let valid = try entry(thirteenth, 2_400)
    try repository.saveSpendingOrThrow(valid, recordedAt: instant(1))

    let broken: [(date: String, units: Int64, scale: Int, code: String)] = [
      ("2026-02-30", 100, 2, "USD"),  // no such date
      ("26-12-13", 100, 2, "USD"),    // not the stored form
      ("2026-12-13", 0, 2, "EUR"),    // no amount, in a currency no entry has
      ("2026-12-13", -5, 2, "USD"),   // not money spent
      ("2026-12-13", 100, 5, "USD"),  // a scale no currency has
      ("2026-12-13", 100, 2, "US"),   // no currency
    ]
    for row in broken {
      let stored = SpendingEntry(valid, recordedAt: instant(0))
      stored.entryID = UUID()
      stored.date = row.date
      stored.amountMinorUnits = row.units
      stored.minorUnitScale = row.scale
      stored.currencyCode = row.code
      context.insert(stored)
    }
    try context.save()

    #expect(try repository.spendingOrThrow(on: thirteenth) == [valid])
    #expect(try repository.spendingOrThrow() == [valid])
    #expect(try repository.spendingOrThrow(from: try date(2026, 1, 1), through: try date(2026, 12, 31)) == [valid])
    let currencies = ["USD"]
    #expect(try repository.spendingCurrencyCodesOrThrow() == currencies)
  }

  /// A place a later version adds reads as none here, so the money still
  /// counts in its currency's total (ADR-0068 has no "Other").
  @Test("A place this build does not know reads as none, with the amount intact")
  func unknownPlaceReadsAsNone() throws {
    let record = try entry(try date(2026, 12, 13), 1_500, place: .out)
    let stored = SpendingEntry(record)
    stored.tagRawValue = "work"
    context.insert(stored)
    try context.save()

    let read = try #require(try repository.spendingOrThrow().first)
    #expect(read.place == nil)
    #expect(read.amount == record.amount)
    #expect(read.date == record.date)
  }

  /// This build reads a later version's place as none, so the sheet shows
  /// none and the reader cannot clear it; an edit or an Undo here must not
  /// erase it either, or it is gone on every device for good (the Phase 2
  /// review). Out or Home is still cleared, and replaced, as asked.
  @Test("An edit or an Undo keeps a place this build does not know")
  func unknownPlaceSurvivesEditAndUndo() throws {
    let original = try entry(try date(2026, 12, 13), 1_500)
    let stored = SpendingEntry(original, recordedAt: instant(1))
    stored.tagRawValue = "work"
    context.insert(stored)
    try context.save()

    func storedTag() throws -> String? {
      try context.fetch(FetchDescriptor<SpendingEntry>()).first?.tagRawValue
    }

    let amount = try #require(MoneyAmount(minorUnits: 1_800, scale: 2, currencyCode: "USD"))
    let edited = SpendingRecord(id: original.id, date: original.date, amount: amount)
    try repository.saveSpendingOrThrow(edited)
    #expect(try storedTag() == "work")

    let removed = try #require(try repository.deleteSpendingOrThrow(id: original.id))
    #expect(removed.unknownPlace == "work")
    #expect(removed.record.place == nil)
    try repository.saveSpendingOrThrow(
      removed.record, recordedAt: removed.recordedAt, unknownPlace: removed.unknownPlace)
    #expect(try storedTag() == "work")
    #expect(try repository.spendingOrThrow() == [edited])

    // A place the reader picks replaces it, and then clears as any place does.
    let tagged = SpendingRecord(id: original.id, date: original.date, amount: amount, place: .home)
    try repository.saveSpendingOrThrow(tagged)
    #expect(try storedTag() == "home")
    try repository.saveSpendingOrThrow(edited)
    #expect(try storedTag() == nil)
  }

  @Test("The stored form is the ISO date and the amount's three facts")
  func storedForm() throws {
    let record = try entry(try date(2026, 1, 5), 1_250, code: "eur", place: .home)
    try repository.saveSpendingOrThrow(record, recordedAt: instant(4))

    let row = try #require(try context.fetch(FetchDescriptor<SpendingEntry>()).first)
    #expect(row.entryID == record.id)
    #expect(row.date == "2026-01-05")
    #expect(row.amountMinorUnits == 1_250)
    #expect(row.minorUnitScale == 2)
    #expect(row.currencyCode == "EUR")
    #expect(row.tagRawValue == "home")
    #expect(row.recordedAt == instant(4))

    let untagged = try entry(try date(2026, 1, 6), 300)
    try repository.saveSpendingOrThrow(untagged)
    let plain = try #require(try context.fetch(FetchDescriptor<SpendingEntry>()).first { $0.entryID == untagged.id })
    #expect(plain.tagRawValue == nil)
  }

  // MARK: - Helpers

  private func date(_ year: Int, _ month: Int, _ day: Int) throws -> CalendarDate {
    try #require(CalendarDate(year: year, month: month, day: day))
  }

  private func entry(
    _ date: CalendarDate, _ minorUnits: Int64, code: String = "USD", scale: Int = 2,
    place: SpendingPlace? = nil
  ) throws -> SpendingRecord {
    let amount = try #require(MoneyAmount(minorUnits: minorUnits, scale: scale, currencyCode: code))
    return SpendingRecord(date: date, amount: amount, place: place)
  }

  /// Fixed instants a second apart, so the order recorded is the test's.
  private func instant(_ seconds: Double) -> Date {
    Date(timeIntervalSinceReferenceDate: 818_800_000 + seconds)
  }
}

/// Spending's writes and reads against a store that fails, by
/// `DamageableStore` (see `FailedReadTests`): a read that cannot answer
/// throws and is never an empty day, and a write that fails leaves nothing
/// behind for a later save to write (ADR-0004).
@Suite("Spending repository, a store that fails")
struct SpendingFailureTests {

  @Test("Every spending read throws on a store it cannot read, and answers once it recovers")
  func readsThrow() throws {
    let store = try DamageableStore()
    let repository = DrinkRepository(context: ModelContext(store.container))
    let record = try entry(2_400)
    try repository.saveSpendingOrThrow(record)

    try store.damage()
    #expect(throws: (any Error).self) { try repository.spendingOrThrow() }
    #expect(throws: (any Error).self) { try repository.spendingOrThrow(on: record.date) }
    #expect(throws: (any Error).self) {
      try repository.spendingOrThrow(from: record.date, through: record.date)
    }
    #expect(throws: (any Error).self) { try repository.spendingCurrencyCodesOrThrow() }

    try store.restore()
    let fresh = DrinkRepository(context: ModelContext(store.container))
    #expect(try fresh.spendingOrThrow(on: record.date) == [record])
  }

  @Test("A spending entry whose save fails is not written later")
  func failedSaveLeavesNothing() throws {
    let store = try DamageableStore()
    let context = ModelContext(store.container)
    let repository = DrinkRepository(context: context)
    let record = try entry(2_400)

    store.damageOnNextSave(of: context)
    #expect(throws: (any Error).self) { try repository.saveSpendingOrThrow(record) }
    #expect(!context.hasChanges)

    try store.restore()
    try context.save()
    #expect(try DrinkRepository(context: ModelContext(store.container)).spendingOrThrow().isEmpty)

    // The control: the same context writes the same entry once the store works.
    try repository.saveSpendingOrThrow(record)
    #expect(try DrinkRepository(context: ModelContext(store.container)).spendingOrThrow() == [record])
  }

  @Test("An edit whose save fails leaves the entry as it was")
  func failedEditKeepsTheOriginal() throws {
    let store = try DamageableStore()
    let context = ModelContext(store.container)
    let repository = DrinkRepository(context: context)
    let original = try entry(2_400)
    try repository.saveSpendingOrThrow(original)

    let amount = try #require(MoneyAmount(minorUnits: 99, scale: 2, currencyCode: "USD"))
    let edited = SpendingRecord(id: original.id, date: original.date, amount: amount)
    store.damageOnNextSave(of: context)
    #expect(throws: (any Error).self) { try repository.saveSpendingOrThrow(edited) }
    #expect(!context.hasChanges)

    try store.restore()
    try context.save()
    #expect(try DrinkRepository(context: ModelContext(store.container)).spendingOrThrow() == [original])
  }

  @Test("An edit whose entry cannot be read does not become a second entry with the same id")
  func editRefusesAnUnreadableEntry() throws {
    let store = try DamageableStore()
    let context = ModelContext(store.container)
    let repository = DrinkRepository(context: context)
    let original = try entry(2_400)
    try repository.saveSpendingOrThrow(original)

    let amount = try #require(MoneyAmount(minorUnits: 99, scale: 2, currencyCode: "USD"))
    let edited = SpendingRecord(id: original.id, date: original.date, amount: amount)
    try store.damage()
    #expect(throws: (any Error).self) { try repository.saveSpendingOrThrow(edited) }
    #expect(!context.hasChanges)

    try store.restore()
    try context.save()
    let rows = try ModelContext(store.container).fetch(FetchDescriptor<SpendingEntry>())
    #expect(rows.count == 1)
    #expect(rows.first?.record == original)
  }

  /// A removal must not read "could not look" as "no such entry": it throws
  /// and removes nothing (the Phase 2 review's M14).
  @Test("A removal whose entry cannot be read throws, and the entry is there once the store recovers")
  func removalOfAnUnreadableEntryThrows() throws {
    let store = try DamageableStore()
    let repository = DrinkRepository(context: ModelContext(store.container))
    let record = try entry(2_400)
    try repository.saveSpendingOrThrow(record)

    try store.damage()
    #expect(throws: (any Error).self) { try repository.deleteSpendingOrThrow(id: record.id) }
    try store.restore()
    #expect(try DrinkRepository(context: ModelContext(store.container)).spendingOrThrow() == [record])
  }

  /// The edit's lookup fails, and the store is put back the moment a save
  /// starts, so a save would work: the edit must never reach it. Without this
  /// a lookup that swallowed its error passed the other edit test only because
  /// its save failed too (the Phase 2 review's M14).
  @Test("An edit whose lookup fails never reaches a save, even one that would work")
  func editWithFailedLookupWritesNothing() throws {
    let store = try DamageableStore()
    let context = ModelContext(store.container)
    let repository = DrinkRepository(context: context)
    let original = try entry(2_400)
    try repository.saveSpendingOrThrow(original)
    let amount = try #require(MoneyAmount(minorUnits: 99, scale: 2, currencyCode: "USD"))
    let edited = SpendingRecord(id: original.id, date: original.date, amount: amount)

    try store.damage()
    final class Fired: @unchecked Sendable { var value = false }
    let fired = Fired()
    var observer: NSObjectProtocol?
    observer = NotificationCenter.default.addObserver(
      forName: ModelContext.willSave, object: context, queue: nil
    ) { _ in
      if let observer { NotificationCenter.default.removeObserver(observer) }
      fired.value = true
      try? store.restore()
    }
    defer { if let observer { NotificationCenter.default.removeObserver(observer) } }
    #expect(throws: (any Error).self) { try repository.saveSpendingOrThrow(edited) }
    #expect(!fired.value, "the edit reached a save after its lookup failed")
    if !fired.value { try store.restore() }

    let rows = try ModelContext(store.container).fetch(FetchDescriptor<SpendingEntry>())
    #expect(rows.count == 1)
    #expect(rows.first?.record == original)
  }

  @Test("A removal whose save fails leaves the entry in place")
  func failedRemovalKeepsTheEntry() throws {
    let store = try DamageableStore()
    let context = ModelContext(store.container)
    let repository = DrinkRepository(context: context)
    let record = try entry(2_400)
    try repository.saveSpendingOrThrow(record)

    store.damageOnNextSave(of: context)
    #expect(throws: (any Error).self) { try repository.deleteSpendingOrThrow(id: record.id) }
    #expect(!context.hasChanges)

    try store.restore()
    try context.save()
    #expect(try DrinkRepository(context: ModelContext(store.container)).spendingOrThrow() == [record])
  }

  private func entry(_ minorUnits: Int64) throws -> SpendingRecord {
    let day = try #require(CalendarDate(year: 2026, month: 12, day: 13))
    let amount = try #require(MoneyAmount(minorUnits: minorUnits, scale: 2, currencyCode: "USD"))
    return SpendingRecord(date: day, amount: amount, place: .out)
  }
}
