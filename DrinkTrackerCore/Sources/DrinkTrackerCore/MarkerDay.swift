import Foundation

/// The date a no-alcohol record is about, read back from the one instant it
/// stores (ADR-0070).
///
/// A record keeps the first moment of its day, where it was made, and nothing
/// that says where that was. Read as an instant, one made in New York for the
/// 3rd was no day's first moment in London: the calendar, the counter and the
/// export all showed the 3rd as blank until its reader flew home.
///
/// The instant still says which date it was. A date's first moment comes, in one
/// zone or another, from 14 hours before UTC's own to 12 hours after it, and
/// nearly every zone keeps to the same 24 of those 26. So the date is read there
/// and named again on the reader's calendar, as a spending entry's is
/// (`CalendarDate`).
public enum MarkerDay {
  /// How far a record's instant can lie from the first moment of its day here:
  /// the zones at either end of the map are 26 hours apart.
  public static let reach: TimeInterval = 26 * 60 * 60

  /// The first moment, in `calendar`, of the date that a record storing
  /// `instant` is about.
  ///
  /// An instant that starts a day here is that day, before anything is worked
  /// out. Every record made here is one, and in four zones nothing else would be
  /// right: Kiribati's Line Islands share their midnight with Honolulu's, a date
  /// behind, and Midway, Niue and Pago Pago share theirs with Auckland's in
  /// summer, a date ahead. A record made in one of those four and read anywhere
  /// else is still a day out.
  public static func start(of instant: Date, in calendar: Calendar) -> Date {
    let here = calendar.startOfDay(for: instant)
    if here == instant { return instant }
    // 13 hours and 59 minutes on, UTC is on the date whose first moment this was,
    // from ten hours behind it to just under fourteen ahead.
    let date = CalendarDate(containing: instant.addingTimeInterval(13 * 3600 + 59 * 60), calendar: utc)
    return date?.dayKey(in: calendar) ?? here
  }

  private static let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
  }()
}
