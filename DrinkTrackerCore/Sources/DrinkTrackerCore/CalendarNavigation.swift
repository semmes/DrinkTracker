import Foundation

/// Where the calendar can move (ADR-0064).
///
/// The calendar shows one month at a time, or that month's year. Both modes
/// read one anchor, the month shown, so paging a year and switching back to
/// Month lands on the same month of the year just read, and tapping a month in
/// the year opens exactly that month. Every move lands on the first of a
/// month, and nothing moves past the month holding today: there is nothing to
/// see in the future, and a page that scrolls into it invites logging drinks
/// that haven't happened.
///
/// Callers pass the clock in; nothing here reads it.
public enum CalendarNavigation {

  /// The first instant of the month containing `date`. Through
  /// `dateInterval(of:for:)`, so a month whose first midnight is skipped or
  /// repeated (Havana's autumn change falls on November 1) still starts at
  /// the month's own first instant.
  public static func startOfMonth(containing date: Date, calendar: Calendar = .current) -> Date {
    calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
  }

  /// The month `months` after `anchor`'s (before it, when negative), never
  /// later than the month holding `today`.
  public static func month(
    _ anchor: Date,
    shiftedBy months: Int,
    today: Date,
    calendar: Calendar = .current
  ) -> Date {
    let start = startOfMonth(containing: anchor, calendar: calendar)
    guard let shifted = calendar.date(byAdding: .month, value: months, to: start) else { return start }
    return clamped(startOfMonth(containing: shifted, calendar: calendar), today: today, calendar: calendar)
  }

  /// The same month `years` away, or today's month when that would be later:
  /// paging a year forward from last November in March lands on March, not on
  /// a November that has not happened.
  public static func month(
    _ anchor: Date,
    shiftedByYears years: Int,
    today: Date,
    calendar: Calendar = .current
  ) -> Date {
    month(anchor, shiftedBy: years * 12, today: today, calendar: calendar)
  }

  /// Whether `anchor` is in the month holding `today`: the month view's
  /// forward button is off there.
  public static func isCurrentMonth(_ anchor: Date, today: Date, calendar: Calendar = .current) -> Bool {
    calendar.isDate(anchor, equalTo: today, toGranularity: .month)
  }

  /// Whether `anchor` is in the year holding `today`: the year view's forward
  /// button is off there.
  ///
  /// Compared as the years' first instants, never as year numbers: under the
  /// Japanese calendar 2018 is Heisei 30 and 2026 is Reiwa 8, and 30 ≥ 8 kept
  /// the forward button off for every month from 1996 to April 2019.
  public static func isCurrentYear(_ anchor: Date, today: Date, calendar: Calendar = .current) -> Bool {
    CalendarYear(containing: anchor, calendar: calendar).interval.start
      >= CalendarYear(containing: today, calendar: calendar).interval.start
  }

  private static func clamped(_ monthStart: Date, today: Date, calendar: Calendar) -> Date {
    let current = startOfMonth(containing: today, calendar: calendar)
    return monthStart > current ? current : monthStart
  }
}

/// The year view's twelve months (ADR-0064): three columns of four rows, each
/// month a seven-column grid of square cells sized from the width the page
/// gives it.
///
/// The year page this replaces drew two columns of 11pt cells. Three columns
/// fill a phone's width at 12.5 to 14pt, so a month reads at a glance and the
/// whole year is one screen tall, and each month is a target of more than
/// 100pt a side. On an iPad's width the cells stop at `maximumCellSide`
/// rather than growing into a second month view.
public enum YearGridLayout {
  public static let columns = 3
  /// Between the months across a row.
  public static let columnGap: Double = 16
  /// Between the rows of months.
  public static let rowGap: Double = 18
  /// Between the cells of one month: the year page's own.
  public static let cellSpacing: Double = 2
  /// The cells never draw smaller than the year page this replaces.
  public static let minimumCellSide: Double = 11
  /// Nor larger than this, whatever the width.
  public static let maximumCellSide: Double = 20

  /// The cell side for a grid `width` points wide: a month's share of the
  /// width, less its six gaps, over seven, floored to a half point so every
  /// month draws on the same pixel grid.
  public static func cellSide(forWidth width: Double) -> Double {
    guard width.isFinite, width > 0 else { return minimumCellSide }
    let monthWidth = (width - Double(columns - 1) * columnGap) / Double(columns)
    let raw = (monthWidth - 6 * cellSpacing) / 7
    let floored = (raw * 2).rounded(.down) / 2
    return min(max(floored, minimumCellSide), maximumCellSide)
  }

  /// How wide one month draws at `cellSide`.
  public static func monthWidth(cellSide: Double) -> Double {
    7 * cellSide + 6 * cellSpacing
  }
}
