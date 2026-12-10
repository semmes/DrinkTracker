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
  /// The highest count the badge prints; above it the badge reads "9+". Each
  /// count is a symbol of its own, so the set has to end somewhere: up to
  /// nine the figure fits the round badge, and every larger count would need
  /// the wider capsule "9+" already uses, a symbol apiece.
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
  /// asks at midnight, so a widget's timeline build, which does run then when
  /// a widget is placed, uses this to ask (ADR-0063's amendment). Never read
  /// means no control to refresh.
  public static func isStale(lastRead: Date?, now: Date, calendar: Calendar = .current) -> Bool {
    guard let lastRead else { return false }
    return !calendar.isDate(lastRead, inSameDayAs: now)
  }

  /// How long a timeline build waits before asking again while the count
  /// stays stale. A reload is a request, not a read: the system can defer
  /// or merge it, so one that went unanswered is asked again, but not at
  /// every build, because with the control removed nothing ever answers.
  public static let staleRetryInterval: TimeInterval = 60 * 60

  /// Whether a widget's timeline build should ask the control to read again:
  /// the count it holds is stale, and no build has asked today, or the last
  /// ask is `staleRetryInterval` old and still unanswered. An ask dated in
  /// the future, after a clock change, counts as none.
  public static func needsReload(
    lastRead: Date?, lastAsked: Date?, now: Date, calendar: Calendar = .current
  ) -> Bool {
    guard isStale(lastRead: lastRead, now: now, calendar: calendar) else { return false }
    guard let lastAsked, lastAsked <= now else { return true }
    if !calendar.isDate(lastAsked, inSameDayAs: now) { return true }
    return now.timeIntervalSince(lastAsked) >= staleRetryInterval
  }
}
