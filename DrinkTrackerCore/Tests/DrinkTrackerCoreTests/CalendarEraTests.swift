import Foundation
import Testing

@testable import DrinkTrackerCore

/// The calendar page under the Japanese calendar, which iOS offers in
/// Settings. Its year numbers count within an era (2019 was Heisei 31 until
/// April 30 and Reiwa 1 from May 1), so a month or a year rebuilt from its
/// numbers with no era landed in whichever era Foundation supplied: April 2019
/// came back as April 2049, and the Year page for 2026 was titled "8".
@Suite("The calendar across Japanese eras")
struct CalendarEraTests {

  private static let tokyo = TimeZone(identifier: "Asia/Tokyo")!

  private static func calendar(_ identifier: Calendar.Identifier) -> Calendar {
    var calendar = Calendar(identifier: identifier)
    calendar.timeZone = tokyo
    calendar.firstWeekday = 1
    return calendar
  }

  private let japanese = Self.calendar(.japanese)
  private let gregorian = Self.calendar(.gregorian)
  private let buddhist = Self.calendar(.buddhist)

  private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
    gregorian.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
  }

  private func grid(_ year: Int, _ month: Int, in calendar: Calendar) -> MonthGrid {
    TrendSummary.monthGrid(
      containing: date(year, month, 15, 12), totalsByDay: [:], alcoholFreeDays: [], calendar: calendar
    )
  }

  private func year(_ number: Int, in calendar: Calendar) -> CalendarYear {
    CalendarYear(containing: date(number, 6, 15, 12), calendar: calendar)
  }

  // MARK: - Months

  @Test("A month before Reiwa is drawn in its own year")
  func monthBeforeReiwa() {
    let thirty = 30
    let april = grid(2019, 4, in: japanese)
    #expect(april.month == date(2019, 4, 1))
    #expect(april.days.count == thirty)
    #expect(april.days.first?.date == date(2019, 4, 1))

    // January 1989 began in Shōwa 64 and ended in Heisei 1: one month.
    let thirtyOne = 31
    let january = grid(1989, 1, in: japanese)
    #expect(january.month == date(1989, 1, 1))
    #expect(january.days.count == thirtyOne)
    #expect(january.days.last?.date == date(1989, 1, 31))

    #expect(grid(2018, 6, in: japanese).month == date(2018, 6, 1))
  }

  /// The Japanese and Buddhist calendars name years their own way, but their
  /// months and days are the Gregorian calendar's: every grid must match.
  @Test("Every month from 1985 to 2030 is the Gregorian calendar's month")
  func everyMonthMatchesGregorian() {
    for number in 1985...2030 {
      for month in 1...12 {
        let expected = grid(number, month, in: gregorian)
        #expect(grid(number, month, in: japanese) == expected, "\(number)-\(month)")
        #expect(grid(number, month, in: buddhist) == expected, "\(number)-\(month) Buddhist")
      }
    }
  }

  // MARK: - Years

  @Test("A year holds its own twelve months, the years an era began included")
  func yearsHoldTheirOwnMonths() {
    let twelve = 12
    for number in [1988, 1989, 2018, 2019, 2026] {
      let months = TrendSummary.yearGrids(
        year(number, in: japanese), totalsByDay: [:], alcoholFreeDays: [], calendar: japanese
      )
      #expect(months.count == twelve, "\(number)")
      #expect(months.first?.month == date(number, 1, 1), "\(number)")
      #expect(months.last?.month == date(number, 12, 1), "\(number)")
      let expected = TrendSummary.yearGrids(
        year(number, in: gregorian), totalsByDay: [:], alcoholFreeDays: [], calendar: gregorian
      )
      #expect(months == expected, "\(number)")
    }
  }

  @Test("A year has ended by instants, never by its number")
  func yearHasEnded() {
    let today = date(2026, 12, 14, 21)
    // Heisei 30 is not "after" Reiwa 8 because 30 > 8.
    #expect(TrendSummary.isComplete(year(2018, in: japanese), today: today))
    #expect(TrendSummary.isComplete(year(2019, in: japanese), today: today))
    #expect(TrendSummary.isComplete(year(1988, in: japanese), today: today))
    #expect(TrendSummary.isComplete(year(2025, in: japanese), today: today))
    #expect(!TrendSummary.isComplete(year(2026, in: japanese), today: today))
    #expect(TrendSummary.isComplete(year(2026, in: japanese), today: date(2027, 1, 1)))
  }

  @Test("The Year page's forward button follows the year, never its number")
  func forwardButton() {
    let today = date(2026, 12, 14, 21)
    for (number, month) in [(1996, 1), (2018, 6), (2019, 4), (2019, 6), (2025, 12)] {
      #expect(
        !CalendarNavigation.isCurrentYear(date(number, month, 1), today: today, calendar: japanese),
        "\(number)-\(month)"
      )
    }
    #expect(CalendarNavigation.isCurrentYear(date(2026, 1, 1), today: today, calendar: japanese))
    #expect(CalendarNavigation.isCurrentYear(date(2026, 12, 1), today: today, calendar: japanese))
  }

  // MARK: - Names

  @Test("A year is named the way its calendar names it")
  func yearNames() {
    let english = Locale(identifier: "en_US")
    #expect(year(2026, in: gregorian).name(calendar: gregorian, locale: english) == "2026")

    let reiwa = year(2026, in: japanese).name(calendar: japanese, locale: english)
    #expect(reiwa.contains("Reiwa") && reiwa.contains("8") && !reiwa.contains("2026"), "\(reiwa)")

    // The years an era began name both eras.
    let both = year(2019, in: japanese).name(calendar: japanese, locale: english)
    #expect(both.contains("Heisei") && both.contains("31") && both.contains("Reiwa"), "\(both)")
    let heisei = year(1989, in: japanese).name(calendar: japanese, locale: english)
    #expect(heisei.contains("64") && heisei.contains("Heisei"), "\(heisei)")

    let buddhistYear = year(2026, in: buddhist).name(calendar: buddhist, locale: english)
    #expect(buddhistYear.contains("2569"), "\(buddhistYear)")
  }
}
