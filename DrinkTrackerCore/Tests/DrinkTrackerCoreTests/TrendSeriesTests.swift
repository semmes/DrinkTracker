import Foundation
import Testing

@testable import DrinkTrackerCore

/// Trends' chart with spending on (ADR-0069): which bar is still in progress,
/// and spending's average over the finished bars with something recorded.
@Suite("Trends series")
struct TrendSeriesTests {

  // MARK: - Fixtures

  private var utc: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    cal.firstWeekday = 1
    return cal
  }

  private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
  }

  private func record(_ year: Int, _ month: Int, _ day: Int, _ minorUnits: Int64, code: String = "USD") -> SpendingRecord {
    SpendingRecord(
      date: CalendarDate(year: year, month: month, day: day)!,
      amount: MoneyAmount(minorUnits: minorUnits, scale: 2, currencyCode: code)!,
      place: nil
    )
  }

  /// A decimal read in the POSIX locale, whatever the Mac running the tests
  /// is set to.
  private func dec(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
  }

  // MARK: - The bar still in progress

  @Test("The bar in progress is the chart's last bar, the one holding today, at every range and grain")
  func inProgressIsTheLastBar() throws {
    let today = at(2026, 12, 16)
    for range in TrendRange.allCases {
      for grain in range.grains {
        let start = try #require(TrendSummary.inProgressStart(range: range, grain: grain, endingOn: today, calendar: utc))
        let bars = TrendSummary.bucketStarts(range: range, grain: grain, endingOn: today, calendar: utc)
        #expect(start == bars.last, "\(range) by \(grain)")
        let period = try #require(utc.dateInterval(of: grain.component, for: start))
        #expect(period.contains(today), "\(range) by \(grain)")
      }
    }
  }

  @Test("Today's bar on a daily chart, this week's or this month's otherwise")
  func inProgressStarts() {
    let today = at(2026, 12, 16)
    let day: Date = at(2026, 12, 16, 0)
    let week: Date = at(2026, 12, 13, 0)  // the Sunday the week starts on
    let month: Date = at(2026, 12, 1, 0)
    #expect(TrendSummary.inProgressStart(range: .week, endingOn: today, calendar: utc) == day)
    #expect(TrendSummary.inProgressStart(range: .month, endingOn: today, calendar: utc) == day)
    #expect(TrendSummary.inProgressStart(range: .quarter, endingOn: today, calendar: utc) == week)
    #expect(TrendSummary.inProgressStart(range: .year, endingOn: today, calendar: utc) == month)
    #expect(TrendSummary.inProgressStart(range: .year, grain: .week, endingOn: today, calendar: utc) == week)
    #expect(TrendSummary.inProgressStart(range: .year, grain: .day, endingOn: today, calendar: utc) == day)
  }

  @Test("On a month's last day the month is still in progress: its total can still change")
  func lastDayOfTheMonthIsInProgress() {
    let lastDay = at(2026, 12, 31, 23)
    let month: Date = at(2026, 12, 1, 0)
    #expect(TrendSummary.inProgressStart(range: .year, endingOn: lastDay, calendar: utc) == month)
  }

  // MARK: - Spending's average

  /// The design's year (the board "D, corrected: Spending"): spending from
  /// 3 March, nothing in August, December in progress.
  private var designYear: [SpendingRecord] {
    [
      record(2026, 3, 3, 15_000),
      record(2026, 4, 10, 18_000),
      record(2026, 5, 5, 12_000),
      record(2026, 6, 20, 21_000),
      record(2026, 7, 4, 16_000),
      record(2026, 9, 12, 14_000),
      record(2026, 10, 2, 13_000),
      record(2026, 11, 27, 12_800),
      record(2026, 12, 5, 6_400),
    ]
  }

  @Test("The average is over the finished months with spending: eight, with August empty and December in progress")
  func averageOverFinishedMonths() throws {
    let fold = SpendingSummary.fold(designYear, range: .year, endingOn: at(2026, 12, 16), calendar: utc)
    let average = try #require(fold.average(currencyCode: "USD"))
    let expected: Decimal = dec("152.25")
    let total: Decimal = dec("1282")
    #expect(average.amount == expected)
    #expect(average.periodCount == 8)
    #expect(average.currencyCode == "USD")
    // The tile's total keeps December: the average leaves out only what is
    // not final.
    #expect(fold.totals.first?.total == total)
  }

  @Test("One finished bar with spending is no average; two are")
  func averageNeedsTwoFinishedBars() throws {
    let today = at(2026, 12, 16)
    let one = [record(2026, 11, 27, 12_800), record(2026, 12, 5, 6_400)]
    #expect(SpendingSummary.fold(one, range: .year, endingOn: today, calendar: utc).average(currencyCode: "USD") == nil)
    // Only the bar in progress: nothing finished at all.
    let current = [record(2026, 12, 5, 6_400), record(2026, 12, 9, 1_000)]
    #expect(SpendingSummary.fold(current, range: .year, endingOn: today, calendar: utc).average(currencyCode: "USD") == nil)
    let two = one + [record(2026, 10, 2, 13_000)]
    let average = try #require(SpendingSummary.fold(two, range: .year, endingOn: today, calendar: utc).average(currencyCode: "USD"))
    let expected: Decimal = dec("129")
    #expect(average.amount == expected)
    #expect(average.periodCount == 2)
  }

  @Test("On the month's last day its spending is still left out of the average")
  func averageLeavesOutTheMonthInProgressOnItsLastDay() throws {
    let records = [record(2026, 10, 2, 13_000), record(2026, 11, 27, 12_800), record(2026, 12, 31, 50_000)]
    let fold = SpendingSummary.fold(records, range: .year, endingOn: at(2026, 12, 31, 20), calendar: utc)
    let average = try #require(fold.average(currencyCode: "USD"))
    let expected: Decimal = dec("129")
    #expect(average.amount == expected)
    #expect(average.periodCount == 2)
  }

  @Test("Each currency has its own average, and none is mixed into another")
  func averageIsPerCurrency() throws {
    let records = [
      record(2026, 10, 2, 13_000), record(2026, 11, 27, 12_800),
      record(2026, 9, 1, 1_000, code: "EUR"), record(2026, 10, 1, 2_000, code: "EUR"),
      record(2026, 11, 1, 3_000, code: "EUR"),
    ]
    let fold = SpendingSummary.fold(records, range: .year, endingOn: at(2026, 12, 16), calendar: utc)
    let dollars = try #require(fold.average(currencyCode: "USD"))
    let euros = try #require(fold.average(currencyCode: "EUR"))
    let expectedDollars: Decimal = dec("129")
    let expectedEuros: Decimal = dec("20")
    #expect(dollars.amount == expectedDollars)
    #expect(dollars.periodCount == 2)
    #expect(euros.amount == expectedEuros)
    #expect(euros.periodCount == 3)
    // The code is normalized, as the bars' is.
    #expect(fold.average(currencyCode: "usd") == dollars)
    #expect(fold.average(currencyCode: "GBP") == nil)
  }

  @Test("By day, today is the bar in progress and is left out")
  func averageAtTheDailyGrain() throws {
    let records = [record(2026, 12, 10, 1_250), record(2026, 12, 12, 750), record(2026, 12, 16, 4_000)]
    let fold = SpendingSummary.fold(records, range: .week, endingOn: at(2026, 12, 16), calendar: utc)
    let average = try #require(fold.average(currencyCode: "USD"))
    let expected: Decimal = dec("10")
    #expect(average.amount == expected)
    #expect(average.periodCount == 2)
  }

  @Test("By week, the finished weeks with spending, a week's entries summed first")
  func averageAtTheWeeklyGrain() throws {
    let records = [
      record(2026, 11, 25, 3_000),
      record(2026, 12, 1, 2_000), record(2026, 12, 3, 1_000),
      record(2026, 12, 8, 6_000),
      record(2026, 12, 14, 9_900),  // the week in progress
    ]
    let fold = SpendingSummary.fold(records, range: .quarter, endingOn: at(2026, 12, 16), calendar: utc)
    let average = try #require(fold.average(currencyCode: "USD"))
    let expected: Decimal = dec("40")
    #expect(average.amount == expected)
    #expect(average.periodCount == 3)
    // Read by day instead, the same records average per day with spending:
    // five finished days, the 14th among them, since only today is in
    // progress at that grain.
    let daily = try #require(fold.average(currencyCode: "USD", grain: .day))
    let expectedDaily: Decimal = dec("43.8")
    #expect(daily.amount == expectedDaily)
    #expect(daily.periodCount == 5)
  }
}
