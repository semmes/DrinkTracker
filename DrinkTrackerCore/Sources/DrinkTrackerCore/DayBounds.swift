import Foundation

/// One calendar day as instants: from its first up to, and not including, the
/// next day's first.
///
/// The end is the *start of the next day*, asked of the calendar, never this
/// day's start plus a day. Where the clocks change at midnight (Santiago,
/// Havana, Cairo, Beirut) the day of the change has no 00:00 and starts at
/// 01:00; a day added to that is 01:00 the next morning, so the window held an
/// hour of tomorrow. A drink at 00:30 was read as the day before's, and that
/// day's − could remove it. `TrendSummary.dayKeys` steps its keys this way, for
/// the same reason.
public struct DayBounds: Equatable, Sendable {
  public let start: Date
  /// The next day's first instant, which is not in this day.
  public let end: Date

  /// The day that holds `instant`, or nil if the calendar cannot place the
  /// next one.
  public init?(containing instant: Date, calendar: Calendar) {
    let start = calendar.startOfDay(for: instant)
    guard let added = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
    let end = calendar.startOfDay(for: added)
    guard end > start else { return nil }
    self.start = start
    self.end = end
  }

  /// The day's last whole second: where a stamp that must stay inside the day
  /// is clamped.
  public var lastSecond: Date { end.addingTimeInterval(-1) }
}
