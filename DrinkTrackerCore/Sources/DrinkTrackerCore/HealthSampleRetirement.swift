import Foundation

/// The one decision a save makes about Apple Health, as a value (ADR-0016 and
/// its amendments): which sample, if any, a new one is to take the place of —
/// and, once Health has said whose that is, whether the row keeps the id it had
/// or takes a fresh sample's.
///
/// Two inputs, because a save can arrive with the row still in the store
/// (an edit) or with the row already gone (Remove → Undo re-saves the
/// `LoggedDrink` value *after* the hard delete). The stored row's sample id is
/// the truth when there is a row; when there is none, the value's own id is
/// the only record of which sample the entry mirrors. Deciding from the row
/// alone was the fault: an undone adopted import had no row to read, so the
/// save took the fresh-sample path, wrote a Tallyist sample beside the other
/// app's, and overwrote the foreign id that dedups a re-delivered sample —
/// a doubled drink in Health, and a duplicate row on the next re-walk.
///
/// Pure so it can be pinned at tier 1. The HealthKit half — what Health
/// actually answers for a given sample — is tier 4 by nature.
public struct HealthSampleRetirement: Equatable, Sendable {

  /// Whose the sample is that a row names.
  public enum Owner: Equatable, Sendable {
    /// This app's. Health holds one of ours for the entry, or had one until a
    /// moment ago.
    case ours
    /// Another app's, and Health shows it: an adopted import (ADR-0016), whose
    /// record it is and whose id is the row's dedup key.
    case notOurs
    /// Health holds no sample of this app's for the entry, and does not show the
    /// one its row names. That is another app's, kept from the app by the reader;
    /// or it is not in this Health, deleted there or still on its way from another
    /// device.
    ///
    /// One answer for all of them, because the app cannot tell them apart: with
    /// read access off, Health shows it nothing but its own samples, and does not
    /// say that it is hiding any. "Not there" used to be read as gone and ours, so
    /// editing an adopted drink with read access off wrote a second sample
    /// beside the other app's.
    case unseen
    /// Not authorized right now, or Health did not answer. What it holds stays
    /// and the row should keep pointing at it.
    case unknown
  }

  /// What became of a sample the app asked Health to delete.
  public enum Outcome: Equatable, Sendable {
    /// This app's sample was there and is gone.
    case retired
    /// Health holds no sample of this app's for the entry (`Owner.notOurs` and
    /// `Owner.unseen`).
    case notOurs
    /// Not authorized right now, or the delete failed. The sample is still
    /// there and the row should keep pointing at it.
    case kept
  }

  /// What the row's sample id becomes after the save.
  public enum Resolution: Equatable, Sendable {
    /// Write a new sample for the drink; the row takes its id (nil if Health
    /// declines, which queues the row for backfill).
    case writeFresh
    /// Write nothing; the row keeps pointing at this sample.
    case keep(UUID)
  }

  /// The sample a new one is to take the place of, if any.
  ///
  /// The stored row's id when there is a row, else the incoming value's own.
  /// Nil means the row names none — a new drink, or one the widget logged that
  /// backfill has not reached yet — so the save writes, whatever Health says.
  public let sampleToRetire: UUID?

  /// - Parameters:
  ///   - existingSampleID: the sample id on the stored row with the drink's id,
  ///     or nil when no such row exists.
  ///   - incomingSampleID: the sample id carried by the `LoggedDrink` value
  ///     being saved. A draft's `makeLoggedDrink` never sets one; only a value
  ///     read from the store — the undo bar's — can.
  public init(existingSampleID: UUID?, incomingSampleID: UUID?) {
    sampleToRetire = existingSampleID ?? incomingSampleID
  }

  /// What the save does once it knows whose `sampleToRetire` is.
  ///
  /// The app replaces only a sample Health has shown to be its own. With any
  /// other the row keeps the id it had and nothing is written. With nothing to
  /// replace the answer is `.writeFresh` whoever `owner` is, since the row names
  /// no other app's sample to write beside.
  public func resolution(for owner: Owner) -> Resolution {
    guard let sampleToRetire else { return .writeFresh }
    switch owner {
    case .ours:
      return .writeFresh
    case .notOurs, .unseen, .unknown:
      return .keep(sampleToRetire)
    }
  }

  /// Whether a sample of this app's, standing for a drink the log removed at some time,
  /// is only a leftover and is to go.
  ///
  /// One from before the removal is. So is a drink's first, whenever it was written: a
  /// device that had not heard of the removal mirrored the drink. Any other written since
  /// says that somebody has changed the drink there or put it back, and iCloud has a week
  /// to bring the row that goes with it.
  ///
  /// - Parameter version: none for a sample from before 1.9, which is found only by the
  ///   name the removed row had for it.
  public static func isLeftBehind(_ version: HealthSampleVersion?, by removal: Date, asOf now: Date) -> Bool {
    guard let version else { return true }
    return version.isFirst || version <= HealthSampleVersion(upTo: max(removal, now.addingTimeInterval(-aWeek)))
  }

  /// See `isLeftBehind`.
  public static let aWeek: TimeInterval = 7 * 24 * 60 * 60

  /// The sample id a removed drink carries into its Undo.
  ///
  /// None once Health has removed this app's sample, so putting the drink back
  /// writes a fresh one. Otherwise the id it had, so an undone adopted import
  /// still names the other app's sample and nothing is written beside it.
  public static func sampleIDForUndo(_ sampleID: UUID?, after outcome: Outcome) -> UUID? {
    outcome == .retired ? nil : sampleID
  }
}
