import Foundation
import Testing

@testable import DrinkTrackerCore

/// The save's decision about Health, every branch (ADR-0016's second
/// amendment). The HealthKit half — what `retireSample` answers for a real
/// sample — cannot be reached here and is tier 4.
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
    for outcome in [HealthSampleRetirement.Outcome.retired, .notOurs, .kept] {
      #expect(decision.resolution(after: outcome) == .writeFresh)
    }
  }

  // MARK: - What the row keeps

  @Test("Retired frees the slot: write a replacement sample")
  func retiredWritesFresh() {
    let decision = HealthSampleRetirement(existingSampleID: rowSample, incomingSampleID: nil)
    #expect(decision.resolution(after: .retired) == .writeFresh)
  }

  /// The other app's sample, visible or hidden by a read permission that is
  /// off: Health gives the app the same answer, and so must this.
  @Test("With no sample of ours in Health, the row keeps its id and nothing is written")
  func notOursKeepsID() {
    let decision = HealthSampleRetirement(existingSampleID: rowSample, incomingSampleID: nil)
    #expect(decision.resolution(after: .notOurs) == .keep(rowSample))
  }

  @Test("Kept (unauthorized, or the delete failed) keeps the id and writes nothing")
  func keptKeepsID() {
    let decision = HealthSampleRetirement(existingSampleID: rowSample, incomingSampleID: nil)
    #expect(decision.resolution(after: .kept) == .keep(rowSample))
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
    #expect(decision.resolution(after: .notOurs) == .keep(valueSample))
  }

  /// The undo used to carry the dead id and rely on "not there" meaning
  /// `retired`, which is the reading a hidden sample made false.
  @Test("Undoing a Tallyist-owned drink writes a fresh sample, since the removal retired the old one")
  func undoneOwnDrinkWritesFresh() {
    let carried = HealthSampleRetirement.sampleIDForUndo(valueSample, after: .retired)
    #expect(carried == nil)
    let decision = HealthSampleRetirement(existingSampleID: nil, incomingSampleID: carried)
    #expect(decision.sampleToRetire == nil)
    #expect(decision.resolution(after: .notOurs) == .writeFresh)
  }

  @Test("Undoing while Health is unavailable keeps pointing at the sample that is still there")
  func undoneWhileUnauthorizedKeepsID() {
    // The delete could not retire the sample (`.kept`), so it is still in
    // Health; the undo must not queue the row for a second sample.
    let carried = HealthSampleRetirement.sampleIDForUndo(valueSample, after: .kept)
    #expect(carried == valueSample)
    let decision = HealthSampleRetirement(existingSampleID: nil, incomingSampleID: carried)
    #expect(decision.resolution(after: .kept) == .keep(valueSample))
  }

  @Test("A removed drink that had no sample carries none, whatever Health answered")
  func removalWithoutASample() {
    for outcome in [HealthSampleRetirement.Outcome.retired, .notOurs, .kept] {
      #expect(HealthSampleRetirement.sampleIDForUndo(nil, after: outcome) == nil)
    }
  }
}
