import Foundation
import Testing

@testable import DrinkTrackerCore

/// The calendar's moves and its year grid (ADR-0064).
///
/// Expected values are typed constants, never literal arithmetic inside
/// `#expect`: CI's Swift 6.3 times out type-checking the latter.
@Suite("Calendar navigation")
struct CalendarNavigationTests {

  private func zoned(_ identifier: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: identifier)!
    return calendar
  }

  private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, in calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
  }

  private func monthStart(_ year: Int, _ month: Int, in calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: 1))!
  }

  // MARK: - Months

  @Test("A month back lands on the first of the month before")
  func monthBack() {
    let cal = zoned("America/New_York")
    let today = date(2026, 12, 10, in: cal)
    let moved = CalendarNavigation.month(today, shiftedBy: -1, today: today, calendar: cal)
    let expected = monthStart(2026, 11, in: cal)
    #expect(moved == expected)
  }

  @Test("No move goes past the month holding today")
  func monthForwardStopsAtToday() {
    let cal = zoned("America/New_York")
    let today = date(2026, 12, 10, in: cal)
    let expected = monthStart(2026, 12, in: cal)
    let fromCurrent = CalendarNavigation.month(today, shiftedBy: 1, today: today, calendar: cal)
    let fromEarlier = CalendarNavigation.month(date(2026, 10, 20, in: cal), shiftedBy: 5, today: today, calendar: cal)
    #expect(fromCurrent == expected)
    #expect(fromEarlier == expected)
  }

  @Test("A zero move is the first of the anchor's month")
  func zeroMove() {
    let cal = zoned("Europe/London")
    let today = date(2026, 12, 10, in: cal)
    let moved = CalendarNavigation.month(date(2026, 3, 29, hour: 23, in: cal), shiftedBy: 0, today: today, calendar: cal)
    let expected = monthStart(2026, 3, in: cal)
    #expect(moved == expected)
  }

  /// Havana repeats its midnight hour on 2026-11-01 (ADR-0026's finding): the
  /// month still starts at its first 00:00, so the grid and the card agree.
  @Test("A month whose first midnight repeats starts at its own first instant")
  func havanaNovember() {
    let cal = zoned("America/Havana")
    let today = date(2026, 12, 10, in: cal)
    let moved = CalendarNavigation.month(date(2026, 10, 15, in: cal), shiftedBy: 1, today: today, calendar: cal)
    let expected = cal.dateInterval(of: .month, for: date(2026, 11, 15, in: cal))!.start
    let startOfDay = cal.startOfDay(for: date(2026, 11, 1, in: cal))
    #expect(moved == expected)
    #expect(moved == startOfDay)
    #expect(cal.component(.month, from: moved) == 11)
  }

  // MARK: - Years

  @Test("A year back keeps the month")
  func yearBack() {
    let cal = zoned("America/New_York")
    let today = date(2026, 12, 10, in: cal)
    let moved = CalendarNavigation.month(today, shiftedByYears: -1, today: today, calendar: cal)
    let expected = monthStart(2025, 12, in: cal)
    #expect(moved == expected)
  }

  @Test("A year forward that would pass today lands on today's month")
  func yearForwardClamps() {
    let cal = zoned("America/New_York")
    let today = date(2026, 3, 10, in: cal)
    let moved = CalendarNavigation.month(date(2025, 11, 4, in: cal), shiftedByYears: 1, today: today, calendar: cal)
    let expected = monthStart(2026, 3, in: cal)
    #expect(moved == expected)
  }

  @Test("A year forward that stays in the past keeps the month")
  func yearForwardKeepsMonth() {
    let cal = zoned("America/New_York")
    let today = date(2026, 12, 10, in: cal)
    let moved = CalendarNavigation.month(date(2025, 2, 28, in: cal), shiftedByYears: 1, today: today, calendar: cal)
    let expected = monthStart(2026, 2, in: cal)
    #expect(moved == expected)
  }

  @Test("A leap day moves by a year to the first of February")
  func leapDay() {
    let cal = zoned("America/New_York")
    let today = date(2026, 12, 10, in: cal)
    let moved = CalendarNavigation.month(date(2024, 2, 29, in: cal), shiftedByYears: 1, today: today, calendar: cal)
    let expected = monthStart(2025, 2, in: cal)
    #expect(moved == expected)
  }

  @Test("The forward buttons know the current month and year")
  func currentMonthAndYear() {
    let cal = zoned("America/New_York")
    let today = date(2026, 12, 10, in: cal)
    #expect(CalendarNavigation.isCurrentMonth(date(2026, 12, 1, hour: 0, in: cal), today: today, calendar: cal))
    #expect(CalendarNavigation.isCurrentMonth(date(2026, 11, 30, in: cal), today: today, calendar: cal) == false)
    #expect(CalendarNavigation.isCurrentYear(date(2026, 1, 1, hour: 0, in: cal), today: today, calendar: cal))
    #expect(CalendarNavigation.isCurrentYear(date(2025, 12, 31, hour: 23, in: cal), today: today, calendar: cal) == false)
  }

  // MARK: - The year grid

  /// The content widths of the iPhones iOS 26 supports, from the SE (375pt
  /// less two 20pt margins) to the Pro Max (440pt).
  private static let phoneWidths: [Double] = [335, 353, 362, 390, 400]

  @Test("Every phone draws the year at least as large as the old year page")
  func phonesNeverShrink() {
    for width in Self.phoneWidths {
      let side = YearGridLayout.cellSide(forWidth: width)
      #expect(side >= YearGridLayout.minimumCellSide, "width \(width)")
      #expect(side <= YearGridLayout.maximumCellSide, "width \(width)")
    }
  }

  @Test("The cell side is a month's share of the width, floored to a half point")
  func knownSides() {
    let se: Double = 12.5    // (335 − 32) / 3 = 101; (101 − 12) / 7 = 12.71
    let seventeenPro: Double = 14  // (362 − 32) / 3 = 110; (110 − 12) / 7 = 14
    let proMax: Double = 15.5  // (400 − 32) / 3 = 122.67; 15.81
    #expect(YearGridLayout.cellSide(forWidth: 335) == se)
    #expect(YearGridLayout.cellSide(forWidth: 362) == seventeenPro)
    #expect(YearGridLayout.cellSide(forWidth: 400) == proMax)
  }

  @Test("Three months and their gaps fit the width they were sized from")
  func monthsFit() {
    for width in Self.phoneWidths {
      let side = YearGridLayout.cellSide(forWidth: width)
      let month = YearGridLayout.monthWidth(cellSide: side)
      let row = 3 * month + 2 * YearGridLayout.columnGap
      #expect(row <= width, "width \(width)")
    }
  }

  @Test("A wide or broken width stops at the bounds")
  func bounds() {
    let maximum = YearGridLayout.maximumCellSide
    let minimum = YearGridLayout.minimumCellSide
    #expect(YearGridLayout.cellSide(forWidth: 1000) == maximum)
    #expect(YearGridLayout.cellSide(forWidth: 0) == minimum)
    #expect(YearGridLayout.cellSide(forWidth: .nan) == minimum)
    #expect(YearGridLayout.cellSide(forWidth: 120) == minimum)
  }
}
