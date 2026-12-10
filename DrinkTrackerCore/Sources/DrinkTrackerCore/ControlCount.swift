import Foundation

/// The "Log a drink" control's numbered drop (ADR-0063's amendment): the drop
/// with today's count in a badge at its top right, so a press on the Lock
/// Screen shows the number change.
///
/// The Lock Screen draws a control as its symbol and nothing else, and it
/// takes only symbols: a number laid over the drop was dropped, and an image
/// drawn at run time was refused (a scratch build, 2026-12-10). So each count
/// is a symbol of its own, `tally.control.<n>`, drawn by
/// `scripts/make-drink-symbols.py`, which reads `maximumShown` from this file.
public enum ControlCount {
  /// The highest count the badge prints. Above it the badge reads "9+", so a
  /// two-figure count never has to fit the corner of a symbol drawn at the
  /// Lock Screen's size.
  public static let maximumShown = 9

  /// The symbol for today's count. The plain drop for a day with nothing on
  /// it, and for a count that could not be read: never a figure the control
  /// did not read (ADR-0047).
  public static func symbolName(for count: Int?) -> String {
    guard let count, count > 0 else { return DrinkType.Symbol.standard }
    if count > maximumShown { return "tally.control.\(maximumShown)plus" }
    return "tally.control.\(count)"
  }

  /// Every numbered symbol the catalog must hold, in order.
  public static var allSymbols: [String] {
    (1...maximumShown).map { "tally.control.\($0)" } + ["tally.control.\(maximumShown)plus"]
  }

  /// Whether the count the control last read belongs to an earlier day than
  /// `now`. A control keeps its value until it is asked again, and nothing
  /// asks at midnight, so a widget's timeline build, which does run then,
  /// uses this to ask (ADR-0063's amendment). Never read means no control to
  /// refresh.
  public static func isStale(lastRead: Date?, now: Date, calendar: Calendar = .current) -> Bool {
    guard let lastRead else { return false }
    return !calendar.isDate(lastRead, inSameDayAs: now)
  }

  /// Whether a widget's timeline build should ask the control to read again:
  /// the count it holds is stale, and no build has asked yet today. Once a
  /// day, because with the control removed nothing answers, the read stays
  /// stale, and every build until midnight would ask again for nothing.
  public static func needsReload(
    lastRead: Date?, lastAsked: Date?, now: Date, calendar: Calendar = .current
  ) -> Bool {
    guard isStale(lastRead: lastRead, now: now, calendar: calendar) else { return false }
    guard let lastAsked else { return true }
    return !calendar.isDate(lastAsked, inSameDayAs: now)
  }
}
