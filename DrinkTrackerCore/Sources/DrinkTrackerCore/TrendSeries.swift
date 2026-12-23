import Foundation

// Trends' chart, drinks or spending (ADR-0069, the owner's option D of
// 2026-12-16).
//
// Two things here, both read by the chart card:
//
// - **The bar still in progress.** The bar holding today: today's on a daily
//   chart, this week's or this month's otherwise. Its total can still go up or
//   down until the period ends, so the chart outlines it and fills every other
//   bar, a fill being a final total (the owner's rule, ADR-0028's amendment of
//   2026-12-16). At every range, spending on or off.
// - **Spending's average.** The mean of the finished bars that hold something
//   recorded, in one currency, never across currencies (ADR-0067): a bar with
//   nothing recorded is not a zero (ADR-0066), so it is not in the average
//   either, and the bar in progress is not final, so it is left out too. Shown
//   as a sentence under the chart, never as a line across it, which on money
//   could read as a limit (ADR-0066 refuses a budget, a limit and a target).

extension TrendSummary {
  /// The start of the bar still in progress on a chart of `range` at `grain`
  /// ending on `endDate`: the bar holding the end date. The last of the
  /// chart's own bar keys, so it is the same `Date` a bar carries, on a
  /// midnight-DST day included. Nil only for a range with no days, which no
  /// chart has.
  public static func inProgressStart(
    range: TrendRange,
    grain: TrendGrain? = nil,
    endingOn endDate: Date,
    calendar: Calendar = .current
  ) -> Date? {
    bucketStarts(range: range, grain: grain, endingOn: endDate, calendar: calendar).last
  }
}

/// One currency's average per bar on a Trends chart of spending (ADR-0069):
/// the mean of the finished bars with something recorded, and how many bars
/// that is, which the sentence names ("from 8 months with spending").
public struct SpendingAverage: Hashable, Sendable {
  public let currencyCode: String
  /// The mean, unrounded. `shown(digits:)` is what the sentence prints.
  public let amount: Decimal
  /// The finished bars with something recorded that `amount` is the mean of.
  public let periodCount: Int

  /// The mean to `digits` fraction digits, the currency's own, with a half
  /// rounded up, as the contract's `average_cases` have it. Here rather than in
  /// the view, so the cases run through the rounding the app prints.
  public func shown(digits: Int) -> Decimal {
    var source = amount
    var rounded = Decimal()
    NSDecimalRound(&rounded, &source, digits, .plain)
    return rounded
  }
}

extension SpendingFold {
  /// The fewest finished bars with spending an average is printed over. The
  /// mean of one bar is that bar, which its own readout already says.
  public static let averageMinimumPeriods = 2

  /// `currencyCode`'s average per bar at `grain` (the range's own by default):
  /// the bars before the one in progress, the ones with something recorded,
  /// their mean. Nil under `averageMinimumPeriods` such bars.
  ///
  /// The window's own records only, like the bars, so a bar before spending's
  /// first entry has nothing in it and is not counted, and a first bar that
  /// starts before the range counts only the range's days.
  public func average(currencyCode: String, grain: TrendGrain? = nil) -> SpendingAverage? {
    guard let code = MoneyAmount.normalizedCode(currencyCode) else { return nil }
    // The last bar is the one in progress: `bars` ends with the bar holding
    // the fold's end date, as every Trends chart does.
    let finished: [Decimal] = bars(currencyCode: code, grain: grain).dropLast().compactMap(\.total)
    guard finished.count >= Self.averageMinimumPeriods else { return nil }
    let sum: Decimal = finished.reduce(Decimal(0), +)
    return SpendingAverage(currencyCode: code, amount: sum / Decimal(finished.count), periodCount: finished.count)
  }
}
