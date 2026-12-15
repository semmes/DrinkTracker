import Foundation
import Testing
@testable import DrinkTrackerCore

/// The calendar's month grid with drinks and spending at once (the owner's
/// pick of the design's "The calendar month, both at once", 2026-12-14): each
/// day's totals, keyed by the grid's own days.
@Suite("Spending on the calendar's days")
struct SpendingCalendarTests {
  private func calendar(_ zone: String) throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: zone))
    return calendar
  }

  private func record(_ d: Int, _ units: Int64, _ code: String = "USD", _ place: SpendingPlace? = nil) throws -> SpendingRecord {
    let date = try #require(CalendarDate(year: 2026, month: 12, day: d))
    let amount = try #require(MoneyAmount(minorUnits: units, scale: 2, currencyCode: code))
    return SpendingRecord(date: date, amount: amount, place: place)
  }

  /// December 2026's grid in `calendar`, as the calendar page builds it.
  private func december(_ calendar: Calendar) throws -> MonthGrid {
    let mid = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 12)))
    return TrendSummary.monthGrid(containing: mid, totalsByDay: [:], alcoholFreeDays: [], calendar: calendar)
  }

  @Test("Each day's totals: one key per day with something recorded, per currency, none for the rest")
  func dailyTotals() throws {
    let utc = try calendar("UTC")
    let grid = try december(utc)
    let records = [
      try record(4, 1_800, "USD", .out),
      try record(4, 600, "USD", .home),
      try record(5, 2_400),
      try record(5, 1_000, "GBP"),
    ]
    let daily = SpendingSummary.dailyTotals(of: records, on: Set(grid.days.map(\.date)), calendar: utc)

    let fourth = grid.days[3].date
    let fifth = grid.days[4].date
    let keys = Set(daily.keys)
    let expectedKeys: Set<Date> = [fourth, fifth]
    #expect(keys == expectedKeys)
    let fourthTotals = try #require(daily[fourth])
    #expect(fourthTotals.count == 1)
    #expect(fourthTotals.first?.total == Decimal(24))
    #expect(fourthTotals.first?.entryCount == 2)
    let fifthCodes = try #require(daily[fifth]).map(\.currencyCode)
    let byCode = ["GBP", "USD"]
    #expect(fifthCodes == byCode)
    #expect(daily[grid.days[5].date] == nil)
  }

  @Test("A day outside the days asked for has no key")
  func outsideDays() throws {
    let utc = try calendar("UTC")
    let grid = try december(utc)
    let firstWeek = Set(grid.days.prefix(7).map(\.date))
    let daily = SpendingSummary.dailyTotals(
      of: [try record(3, 500), try record(20, 5_000)], on: firstWeek, calendar: utc)
    let keys = Set(daily.keys)
    let third: Set<Date> = [grid.days[2].date]
    #expect(keys == third)
  }

  /// The key is the grid's own day in every zone, the two furthest from UTC
  /// included: a key built in UTC would miss the grid by a day there, and pass
  /// on a machine in UTC, which is where CI runs.
  @Test(
    "Keys land on the grid's own days, east and west of UTC",
    arguments: ["Pacific/Kiritimati", "Pacific/Pago_Pago", "America/Santiago"])
  func keysMatchTheGrid(zone: String) throws {
    let local = try calendar(zone)
    let grid = try december(local)
    let records = try [1, 15, 31].map { try record($0, 1_000) }
    let daily = SpendingSummary.dailyTotals(of: records, on: Set(grid.days.map(\.date)), calendar: local)
    let keys = Set(daily.keys)
    let expected: Set<Date> = [grid.days[0].date, grid.days[14].date, grid.days[30].date]
    #expect(keys == expected)
  }
}
