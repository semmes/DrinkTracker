import Foundation

/// The one decision a save makes about Apple Health, as a value (ADR-0016 and
/// its amendments): which sample, if any, to retire before writing a
/// replacement — and, once Health has answered, whether the row keeps the id
/// it had or takes a fresh sample's.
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
/// Pure so it can be pinned at tier 1. The HealthKit half — what
/// `retireSample` actually answers for a given sample — is tier 4 by nature.
public struct HealthSampleRetirement: Equatable, Sendable {

  /// What became of a sample the app asked Health to retire.
  public enum Outcome: Equatable, Sendable {
    /// This app's sample was there and is gone — the slot is free for a new one.
    case retired
    /// Health holds no sample of this app's for the entry. The one its row names
    /// is another app's (an adopted import, ADR-0016), whose record it is and
    /// whose id is the row's dedup key; or it is not in Health at all, deleted
    /// there or never on this device.
    ///
    /// One answer for both, because the app cannot tell them apart: with read
    /// access off, Health shows it nothing but its own samples, and does not say
    /// that it is hiding any. "Not there" used to be read as `retired`, so
    /// editing an adopted drink with read access off wrote a second sample
    /// beside the other app's.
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

  /// The sample to ask Health to retire before writing, if any.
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

  /// The row's sample id after Health has answered about `sampleToRetire`.
  ///
  /// `.retired` frees the slot, so the save writes a replacement: the app
  /// replaces only a sample Health has shown to be its own. After `.notOurs` and
  /// `.kept` the row keeps the id it had and nothing is written. With nothing to
  /// retire the answer is `.writeFresh` whatever `outcome` says, since the row
  /// names no other app's sample to write beside.
  public func resolution(after outcome: Outcome) -> Resolution {
    guard let sampleToRetire else { return .writeFresh }
    switch outcome {
    case .retired:
      return .writeFresh
    case .notOurs, .kept:
      return .keep(sampleToRetire)
    }
  }

  /// The sample id a removed drink carries into its Undo.
  ///
  /// None once Health has removed this app's sample, so putting the drink back
  /// writes a fresh one. Otherwise the id it had, so an undone adopted import
  /// still names the other app's sample and nothing is written beside it.
  public static func sampleIDForUndo(_ sampleID: UUID?, after outcome: Outcome) -> UUID? {
    outcome == .retired ? nil : sampleID
  }
}
