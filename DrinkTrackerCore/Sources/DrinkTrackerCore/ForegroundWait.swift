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
/// (`BackgroundTime`).
public struct ForegroundWait: Equatable, Sendable {
  /// No longer than this. Core Data imports when the app is launched, and when a push
  /// has said that there is something: a second or two. A push can be lost, and then it
  /// asks by itself, ten seconds after the app began to come to the front (read in iOS
  /// 26.5's and 27.2's own Core Data).
  public static let limit: Duration = .seconds(15)

  private var cameToFront: ContinuousClock.Instant
  private var lastImport: ContinuousClock.Instant?

  public init(launchedAt moment: ContinuousClock.Instant) {
    cameToFront = moment
  }

  /// What iCloud brought before then can be hours old.
  public mutating func comeToFront(at moment: ContinuousClock.Instant) {
    cameToFront = moment
  }

  /// An import has ended, and what iCloud had is in the log. One that failed brought
  /// nothing.
  public mutating func hearFromICloud(at moment: ContinuousClock.Instant) {
    lastImport = moment
  }

  public func isOver(at now: ContinuousClock.Instant) -> Bool {
    if let lastImport, lastImport >= cameToFront { return true }
    return now - cameToFront >= Self.limit
  }
}
