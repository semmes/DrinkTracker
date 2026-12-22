import Foundation

/// The run of days picked on the calendar's month by pressing and dragging
/// (ADR-0011): the one under the finger while it is down, and then the one it
/// left, until that is acted on or dismissed.
///
/// A drag can also be taken away, by a call or a swipe home, and then nothing
/// says it ended. The anchor used to stay behind: the action bar went on showing
/// a run no finger was making, with buttons that acted on the empty one beneath
/// it, and the next drag ran from the old press. `cancelDrag` is that end.
public struct DaySelection: Equatable, Sendable {
  /// Where the press landed, and where the finger is, as indexes into the
  /// month's days. The anchor is set once in a drag.
  private var anchor: Int?
  public private(set) var current: Int?
  /// The run a finished drag left.
  private var parked: [CalendarDay] = []

  public init() {}

  /// The finger, pressed at `start` and now at `index`. Either is nil off the
  /// month's days. A finger past an edge keeps the run it built.
  public mutating func drag(from start: Int?, to index: Int?) {
    if anchor == nil { anchor = start }
    if let index { current = index }
  }

  /// The run as it stands, oldest first and never a day after `now`. A drag that
  /// began on a blank before the 1st has no anchor, and changes nothing.
  public func days(in month: MonthGrid, through now: Date) -> [CalendarDay] {
    guard let anchor else { return parked }
    return month.days(between: anchor, and: current ?? anchor).filter { $0.date <= now }
  }

  /// Whether nothing is picked and nothing is being. Asked before a run is
  /// written to: the bar that offers to is still on its way out for a moment
  /// after the run it was drawn for has gone.
  public var isEmpty: Bool { anchor == nil && parked.isEmpty }

  /// The finger lifted: releasing is not yet a decision, so the run stays. One
  /// that picked nothing leaves whatever was there before it.
  public mutating func release(in month: MonthGrid, through now: Date) {
    let run = days(in: month, through: now)
    cancelDrag()
    if !run.isEmpty { parked = run }
  }

  /// The drag is over with nothing chosen: taken away, or already released.
  public mutating func cancelDrag() {
    anchor = nil
    current = nil
  }

  /// Nothing picked, whatever was happening.
  public mutating func clear() { self = DaySelection() }
}
