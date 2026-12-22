import Foundation

/// The number Health keeps beside each sample of this app's
/// (`HKMetadataKeySyncVersion`), and what it tells another device.
///
/// Of two samples for one drink Health keeps the one with the higher number, so it
/// is when the sample was written, in milliseconds.
///
/// **It is even for a sample that only mirrors a drink as the log had it, and odd for one
/// written because somebody changed the drink or put it back.** Health and iCloud each
/// bring what another device did in their own time. A device that finds a sample its row
/// does not name has to know whether a row is on its way as well: it is after an edit,
/// and not when two devices each mirrored the same drink (`HealthDeletions`). Nothing
/// else of the sample says so, since what it counts and when can both be as they were.
public struct HealthSampleVersion: Hashable, Comparable, Sendable {
  public let number: Int

  public init(_ number: Int) {
    self.number = number
  }

  /// The last of those written up to `moment`.
  public init(upTo moment: Date) {
    number = Int((moment.timeIntervalSince1970 * 1000).rounded())
  }

  /// For a sample about to be written: above all of `standing`, in case a clock was
  /// ahead when those were.
  public static func next(after standing: [HealthSampleVersion], isFirst: Bool, at moment: Date) -> Self {
    let least = max(Self(upTo: moment).number, (standing.max()?.number ?? 0) + 1)
    return Self(least.isMultiple(of: 2) == isFirst ? least : least + 1)
  }

  /// Whether the sample only mirrored the drink, as far as the device that wrote it knew.
  /// An edit made where Tallyist might not write to Health yet is not known to it.
  public var isFirst: Bool { number.isMultiple(of: 2) }

  public static func < (one: Self, other: Self) -> Bool { one.number < other.number }
}
