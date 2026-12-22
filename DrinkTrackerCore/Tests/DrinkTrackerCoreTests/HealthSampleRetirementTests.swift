import Foundation
import Testing

@testable import DrinkTrackerCore

/// The save's decision about Health, every branch (ADR-0016's second
/// amendment). The HealthKit half — what Health answers for a real sample —
/// cannot be reached here and is tier 4.
@Suite("Health sample retirement")
struct HealthSampleRetirementTests {

  private let rowSample = UUID()
  private let valueSample = UUID()

  // MARK: - Which sample to retire

  @Test("With a stored row, the row's sample is the one to retire")
  func rowSampleWins() {
    let decision = HealthSampleRetirement(existingSampleID: rowSample, incomingSampleID: valueSample)
    #expect(decision.sampleToRetire == rowSample)
  }

  @Test("An edit's draft carries no sample; the row's is still retired")
  func rowSampleWhenValueHasNone() {
    let decision = HealthSampleRetirement(existingSampleID: rowSample, incomingSampleID: nil)
    #expect(decision.sampleToRetire == rowSample)
  }

  @Test("Remove then Undo: the row is gone, so the value's own sample is the one to retire")
  func valueSampleWhenRowIsGone() {
    let decision = HealthSampleRetirement(existingSampleID: nil, incomingSampleID: valueSample)
    #expect(decision.sampleToRetire == valueSample)
  }

  @Test("A new drink, or a widget row backfill has not reached, has nothing to retire")
  func nothingToRetire() {
    let decision = HealthSampleRetirement(existingSampleID: nil, incomingSampleID: nil)
    #expect(decision.sampleToRetire == nil)
    // Nothing was asked, so every answer resolves the same way.
    for owner in [HealthSampleRetirement.Owner.ours, .notOurs, .unseen, .unknown] {
      #expect(decision.resolution(for: owner) == .writeFresh)
    }
  }

  // MARK: - What the row keeps

  @Test("A sample of ours is replaced")
  func oursIsReplaced() {
    let decision = HealthSampleRetirement(existingSampleID: rowSample, incomingSampleID: nil)
    #expect(decision.resolution(for: .ours) == .writeFresh)
  }

  /// The other app's sample, whether Health shows it or a read permission that is
  /// off hides it.
  @Test("With no sample of ours in Health, the row keeps its id and nothing is written")
  func notOursKeepsID() {
    let decision = HealthSampleRetirement(existingSampleID: rowSample, incomingSampleID: nil)
    #expect(decision.resolution(for: .notOurs) == .keep(rowSample))
    #expect(decision.resolution(for: .unseen) == .keep(rowSample))
  }

  @Test("Unknown (unauthorized, or Health did not answer) keeps the id and writes nothing")
  func unknownKeepsID() {
    let decision = HealthSampleRetirement(existingSampleID: rowSample, incomingSampleID: nil)
    #expect(decision.resolution(for: .unknown) == .keep(rowSample))
  }

  // MARK: - What a removed drink left behind

  private let removal = Date(timeIntervalSince1970: 1_700_000_000)
  private let day: TimeInterval = 24 * 60 * 60

  /// Whether a sample written so many days after the removal goes, so many days after it.
  private func goes(written: Double, isFirst: Bool, asOf now: Double) -> Bool {
    let version = HealthSampleVersion.next(after: [], isFirst: isFirst, at: removal.addingTimeInterval(written * day))
    return HealthSampleRetirement.isLeftBehind(version, by: removal, asOf: removal.addingTimeInterval(now * day))
  }

  @Test("A sample from before the removal is only a leftover", arguments: [true, false])
  func olderGoes(_ isFirst: Bool) {
    #expect(goes(written: -1, isFirst: isFirst, asOf: 0))
    #expect(goes(written: -400, isFirst: isFirst, asOf: 20))
    // From before 1.9, found by the name the removed row had for it.
    #expect(HealthSampleRetirement.isLeftBehind(nil, by: removal, asOf: removal))
  }

  /// Nobody puts a drink back with a first sample, nor edits one.
  @Test("A drink's first sample goes too, written by a device that had not heard")
  func lateFirstGoes() {
    #expect(goes(written: 0.5, isFirst: true, asOf: 0.6))
    #expect(goes(written: 20, isFirst: true, asOf: 20))
  }

  /// Deleted there, a drink put back on another device left its log as well.
  @Test("An edit's, or an Undo's, written since is left alone for a week")
  func laterEditWaits() {
    #expect(!goes(written: 0.001, isFirst: false, asOf: 0.002))
    #expect(!goes(written: 1, isFirst: false, asOf: 7.9))
    #expect(goes(written: 1, isFirst: false, asOf: 8.1))
  }

  // MARK: - The two undo scenarios end to end

  @Test("Undoing an adopted import keeps its foreign id: Health is untouched, the dedup key survives")
  func undoneAdoptionKeepsForeignID() {
    // The row was hard-deleted; the undo bar holds the value, still with the
    // other app's sample id, because the removal retired nothing.
    let carried = HealthSampleRetirement.sampleIDForUndo(valueSample, after: .notOurs)
    #expect(carried == valueSample)
    let decision = HealthSampleRetirement(existingSampleID: nil, incomingSampleID: carried)
    #expect(decision.sampleToRetire == valueSample)
    #expect(decision.resolution(for: .notOurs) == .keep(valueSample))
  }

  /// The undo used to carry the dead id and rely on "not there" meaning ours
  /// and gone, which is the reading a hidden sample made false.
  @Test("Undoing a Tallyist-owned drink writes a fresh sample, since the removal retired the old one")
  func undoneOwnDrinkWritesFresh() {
    let carried = HealthSampleRetirement.sampleIDForUndo(valueSample, after: .retired)
    #expect(carried == nil)
    let decision = HealthSampleRetirement(existingSampleID: nil, incomingSampleID: carried)
    #expect(decision.sampleToRetire == nil)
    #expect(decision.resolution(for: .notOurs) == .writeFresh)
  }

  @Test("Undoing while Health is unavailable keeps pointing at the sample that is still there")
  func undoneWhileUnauthorizedKeepsID() {
    // The delete could not retire the sample (`.kept`), so it is still in
    // Health; the undo must not queue the row for a second sample.
    let carried = HealthSampleRetirement.sampleIDForUndo(valueSample, after: .kept)
    #expect(carried == valueSample)
    let decision = HealthSampleRetirement(existingSampleID: nil, incomingSampleID: carried)
    #expect(decision.resolution(for: .unknown) == .keep(valueSample))
  }

  @Test("A removed drink that had no sample carries none, whatever Health answered")
  func removalWithoutASample() {
    for outcome in [HealthSampleRetirement.Outcome.retired, .notOurs, .kept] {
      #expect(HealthSampleRetirement.sampleIDForUndo(nil, after: outcome) == nil)
    }
  }
}
