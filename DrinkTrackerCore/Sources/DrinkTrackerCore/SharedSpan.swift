import Foundation

/// How far back the readings behind one card go.
///
/// iOS 27 lets a reader share only the past 30 days of a kind of reading, and
/// everything after, so a card for the last 13 weeks may hold a month. Each
/// kind is limited by itself, and one line under the card speaks for them all.
public struct SharedSpan: Hashable, Sendable {
  /// The first day any kind goes back to, or nil where one covers the whole
  /// range. The range is named then, because that much of the card is true of it.
  public let since: Date?
  /// Whether some kinds go back less far than others, which the note says.
  public let differs: Bool

  /// - Parameters:
  ///   - limits: for each kind on the card, the moment before which the app may
  ///     read none of it, or nil where there is no such moment.
  ///   - window: the range's days. A limit before them changes nothing.
  public init(limits: [Date?], window: DateInterval, calendar: Calendar) {
    let firstDays: [Date] = limits.map { limit in
      guard let limit else { return window.start }
      return max(window.start, calendar.startOfDay(for: limit))
    }
    let earliest: Date = firstDays.min() ?? window.start
    since = earliest > window.start ? earliest : nil
    differs = Set(firstDays).count > 1
  }
}
