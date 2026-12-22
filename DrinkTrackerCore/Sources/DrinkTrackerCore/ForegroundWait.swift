import Foundation

/// How long the app, once it has come to the front, holds back what nobody asked it to
/// write, so that iCloud can first bring what the reader did on another device
/// (ADR-0071).
///
/// A row goes to iCloud whole. Giving a drink the name of its Health sample is such a
/// write. On a device that has not heard of an edit made on another, it goes out as the
/// newer word, and the edit is undone everywhere.
///
/// Leaving the app does not end it. One left after a second has heard no more from
/// iCloud than one still in front, and finishes on the time iOS gives it
/// (`BackgroundTime`). When that is up, it is over only for the next time in front
/// (`cutShort()`).
public struct ForegroundWait: Equatable, Sendable {
  /// No longer than this, which is for a slow connection. Core Data imports when the app
  /// is launched, when a push has said that there is something, and by itself one second
  /// after the app comes to the front (timed on iOS 26.5 and 27.2). So as a rule it is
  /// over within a few.
  public static let limit: Duration = .seconds(15)

  private var cameToFront: ContinuousClock.Instant
  private var lastImport: ContinuousClock.Instant?
  /// iOS was about to suspend the app, which has not come to the front since.
  public private(set) var isCutShort = false

  public init(launchedAt moment: ContinuousClock.Instant) {
    cameToFront = moment
  }

  /// What iCloud brought before then can be hours old.
  public mutating func comeToFront(at moment: ContinuousClock.Instant) {
    cameToFront = moment
    isCutShort = false
  }

  /// iOS is about to suspend the app. What was under way goes on when the app next runs,
  /// which can be hours later, and before it is told that it is in front, or with it
  /// still away and only a push to run it. The hours were no wait for iCloud.
  public mutating func cutShort() {
    isCutShort = true
  }

  /// An import has ended, and what iCloud had is in the log. One that failed brought
  /// nothing.
  public mutating func hearFromICloud(at moment: ContinuousClock.Instant) {
    lastImport = moment
  }

  public func isOver(at now: ContinuousClock.Instant) -> Bool {
    if isCutShort { return false }
    if let lastImport, lastImport >= cameToFront { return true }
    return now - cameToFront >= Self.limit
  }
}
