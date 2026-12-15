import SwiftUI

/// What the summary card's title names (ADR-0026). Presentational, so it
/// lives in the app and its strings in the app catalog (ADR-0020). The window
/// itself is the caller's knowledge; the card only prints it.
///
/// A month or a year, never the rolling "Last 30 days" since ADR-0064: the
/// calendar's card covers the period on screen, and the trailing 30 days are
/// Trends' Month range.
enum SummaryHeading: Hashable {
  /// A calendar month. `isClipped` when today cut it short — derived from the
  /// data (`summary.dayCount < grid.days.count`), never from "is it the
  /// current month": on the last day of a month nothing was clipped and the
  /// plain name is exactly right.
  case month(Date, isClipped: Bool)
  /// A calendar year, on the same rule, by the name its calendar gives it
  /// (`CalendarYear.name`): "2026", or "Reiwa 8" under the Japanese calendar.
  case year(String, isClipped: Bool)

  /// The title as it is drawn. A clipped period takes ", through today" — a
  /// statement of where the record stops, not of where it is going.
  var titleText: Text {
    switch self {
    case .month(let date, let isClipped):
      let name = date.formatted(.dateTime.month(.wide).year())
      return isClipped ? Text("\(name), through today") : Text(verbatim: name)
    case .year(let name, let isClipped):
      // The year goes in as text, not as a number: a numeric placeholder is
      // resolved through String(format:locale:), which groups the digits and
      // prints "2,026" under a navigation title still reading "2026".
      return isClipped ? Text("\(name), through today") : Text(verbatim: name)
    }
  }
}
