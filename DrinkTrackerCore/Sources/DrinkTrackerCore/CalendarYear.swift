import Foundation

/// A year of the reader's calendar, as the calendar's Year page draws it
/// (ADR-0064): from its first instant to the next year's, whatever era its
/// months belong to.
///
/// Never a bare number. Under the Japanese calendar, which iOS offers in
/// Settings, a year number counts within an era, and the same number names a
/// year in every era (31 was 1956 and 2019). A number rebuilt into a date
/// with no era lands in whichever era Foundation supplies, which put April
/// 2019 in 2049 and drew the Year page for 2026 titled "8". An interval has
/// no era to lose: Foundation's year interval runs January to January in every
/// calendar iOS offers, 2019 and 1989 included, the years an era began.
public struct CalendarYear: Hashable, Sendable {
  /// January 1, at its first instant, up to the next January 1's.
  public let interval: DateInterval

  /// The year holding `date`, in `calendar` and its time zone.
  public init(containing date: Date, calendar: Calendar = .current) {
    interval = calendar.dateInterval(of: .year, for: date)
      ?? DateInterval(start: calendar.startOfDay(for: date), duration: 0)
  }

  /// The first instant of each of its months, January first: twelve in every
  /// calendar iOS offers, walked as month intervals, so a month that begins
  /// in one era and ends in the next (January 1989) is one month.
  public func monthStarts(calendar: Calendar = .current) -> [Date] {
    var starts: [Date] = []
    var current = interval.start
    while current < interval.end, let month = calendar.dateInterval(of: .month, for: current) {
      starts.append(month.start)
      guard month.end > current else { break }
      current = month.end
    }
    return starts
  }

  /// What the reader's calendar calls it, in Foundation's own interval style
  /// over its first and last days: "2026", "2569 BE", "Reiwa 8", and for a year
  /// in which an era began, both eras ("31 Heisei – 1 Reiwa").
  ///
  /// Text, never a number: a numeric placeholder is resolved through
  /// `String(format:locale:)`, which groups the digits and prints "2,026".
  public func name(calendar: Calendar = .current, locale: Locale = .current) -> String {
    let lastInstant = max(interval.start, interval.end.addingTimeInterval(-1))
    let style = Date.IntervalFormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).year()
    return (interval.start..<lastInstant).formatted(style)
  }

  /// Whether every day of it lies before `today`: the year-in-review's gate
  /// (ADR-0029). A year in progress is never reviewed.
  public func hasEnded(by today: Date) -> Bool {
    interval.end <= today
  }
}
