import Foundation

/// How long the app, once it is in front, holds back what nobody asked it to write, so
/// that iCloud can first bring what the reader did on another device (ADR-0071).
///
/// A row goes to iCloud whole. Giving a drink the name of its Health sample is such a
/// write. On a device that has not heard of an edit made on another, it goes out as the
/// newer word, and the edit is undone everywhere.
public struct ForegroundWait: Equatable, Sendable {
  /// No longer than this. Core Data imports when the app is launched, and when a push
  /// has said that there is something: a second or two. With neither it asks ten seconds
  /// after the app came to the front, and has nothing to bring (read in iOS 26.5's and
  /// 27.2's own Core Data).
  public static let limit: TimeInterval = 5

  private var cameToFront: Date
  private var isInFront = true
  private var lastImport: Date?

  public init(launchedAt moment: Date) {
    cameToFront = moment
  }

  public mutating func comeToFront(at moment: Date) {
    cameToFront = moment
    isInFront = true
  }

  /// Nothing is held back once the app is left: it may not run again for days.
  public mutating func leave() {
    isInFront = false
  }

  /// An import has ended. One that failed counts too, since iCloud had nothing else to
  /// say.
  public mutating func hearFromICloud(at moment: Date) {
    lastImport = moment
  }

  public func isOver(at now: Date) -> Bool {
    if let lastImport, lastImport >= cameToFront { return true }
    return !isInFront || now.timeIntervalSince(cameToFront) >= Self.limit
  }
}
