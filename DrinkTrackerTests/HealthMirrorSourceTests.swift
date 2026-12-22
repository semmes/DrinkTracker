import Foundation
import Testing

/// What the app must keep doing with Health, read from its source: the service
/// and the store that use HealthKit are app code, which no test compiles. What
/// Health answers was checked on a simulator (ADR-0004's second
/// 2026-12-22 amendment, and ADR-0016's).
@Suite("Mirroring to Health, from its source")
struct HealthMirrorSourceTests {
  private let service = "DrinkTracker/Services/HealthKitService.swift"
  private let store = "DrinkTracker/Persistence/DrinkStore.swift"

  /// Without the pair, two devices' backfills leave two samples for one drink.
  /// HealthKit refuses the identifier alone, and ignores a version that does
  /// not rise.
  @Test("Every sample the app writes carries its entry's id and the time it was written")
  func samplesCarryTheirEntry() throws {
    let code = try SourceScan.code(service)
    let written: Int = code.components(separatedBy: "HKQuantitySample(").count - 1
    #expect(written == 1, "A second place writes samples")
    let save = try SourceScan.body(of: "func save(_ drink:", in: service)
    #expect(save.contains("HKMetadataKeySyncIdentifier: drink.id.uuidString"))
    #expect(save.contains("HKMetadataKeySyncVersion: Int((Date().timeIntervalSince1970 * 1000)"))
  }

  /// A query leaves other apps' samples out when read access is off, and does
  /// not say so. What Health deleted is the one answer that never depends on it.
  @Test("Whether a sample was ours is Health's answer to a deletion, not what a query finds")
  func ownershipNeedsNoRead() throws {
    let retire = try SourceScan.body(of: "func retireSample(", in: service)
    #expect(retire.contains("store.deleteObjects("))
    #expect(retire.contains("HKMetadataKeySyncIdentifier"))
    #expect(!retire.contains("QueryDescriptor"))
    #expect(!retire.contains("sourceRevision"))
  }

  /// Two edits of one drink that overlapped left Health without it for good, and
  /// a save that overlapped the backfill left the row naming a sample Health had
  /// replaced. `Turns` is tier 1; that everything takes one is here.
  @Test("Whatever the app does in Health for a drink, it does in a turn, after the log has the change")
  func healthTakesTurns() throws {
    let code = try SourceScan.code(store)
    func calls(_ call: String) -> Int { code.components(separatedBy: call).count - 1 }

    let save = try SourceScan.block("func save(_ drink:", in: code)
    let written = try #require(save.range(of: "try repository.saveOrThrow(drink)"))
    let turn = try #require(save.range(of: "await health.turns.take({ await mirror("))
    #expect(written.lowerBound < turn.lowerBound)

    let delete = try SourceScan.block("func delete(_ drink:", in: code)
    let removed = try #require(delete.range(of: "try repository.deleteOrThrow("))
    let retired = try #require(delete.range(of: "await health.turns.take { await health.retireSample("))
    #expect(removed.lowerBound < retired.lowerBound)

    // One for each drink, so a tap waits for one of them and not for all.
    let each = try SourceScan.block("for id in repository.awaitingHealthKitSync()", in: code)
    let step = try SourceScan.block("await health.turns.take", in: each)
    #expect(step.contains("return await mirror("))

    // And nothing outside those reaches Health for a drink.
    let mirror = try SourceScan.block("func mirror(_ drink:", in: code)
    #expect(calls("await mirror(") == 2)
    #expect(calls("health.save(") == 1 && mirror.contains("await health.save("))
    #expect(calls("health.retireSample(") == 2 && mirror.contains("await health.retireSample("))
    #expect(calls("health.retract(") == mirror.components(separatedBy: "health.retract(").count - 1)
    #expect(try SourceScan.code(service).contains("let turns = Turns()"))
  }

  /// The log does not wait for a turn, so by the time one comes the row can say
  /// something else, or name another sample.
  @Test("A turn goes by what the row says when it comes")
  func turnsReadTheRowAgain() throws {
    let mirror = try SourceScan.block("func mirror(_ drink:", in: try SourceScan.code(store))
    let again = try #require(mirror.range(of: "try repository.entryOrThrow(with: drink.id)?.logged"))
    let named = try #require(mirror.range(of: "drink.healthKitSampleID = now.healthKitSampleID"))
    let same = try #require(mirror.range(of: "guard now == drink else { return .unchanged }"))
    let first = try #require(mirror.range(of: "if !retiringFirst, old != nil { return .unchanged }"))
    let health = try #require(mirror.range(of: "await health."))
    #expect(again.lowerBound < named.lowerBound && named.lowerBound < same.lowerBound)
    #expect(same.lowerBound < first.lowerBound && first.lowerBound < health.lowerBound)
  }

  /// An edit waiting its turn can name a sample the turn before it deleted. Asked
  /// for that one, Health finds nothing, which is also its answer for another
  /// app's sample, and the drink was then never written again.
  @Test("A sample Health deleted a moment ago still counts as ours")
  func retiredSamplesAreRemembered() throws {
    let retire = try SourceScan.body(of: "func retireSample(", in: service)
    #expect(retire.contains("if deleted > 0 { retired.insert(sampleID) }"))
    #expect(retire.contains("return retired.contains(sampleID) ? .retired : .notOurs"))
  }

  /// A sample from 1.8 has no identifier, so Health keeps it beside ours.
  @Test("A drink another device mirrored meanwhile keeps that device's sample if Health has it")
  func anotherDevicesSampleStands() throws {
    let mirror = try SourceScan.block("func mirror(_ drink:", in: try SourceScan.code(store))
    let theirs = try #require(mirror.range(of: "case .alreadyMirrored(let theirs):"))
    let stale = try #require(mirror.range(of: "case .stale:"))
    #expect(mirror[theirs.upperBound..<stale.lowerBound].contains("await health.holds(theirs) { await health.retract(sampleID) }"))
  }

  @Test("The app looks for duplicate imports when it opens a store and after every iCloud import")
  func duplicatesAreLookedFor() throws {
    let root = try SourceScan.block("struct StoreRoot: View", in: try SourceScan.code("DrinkTracker/DrinkTrackerApp.swift"))
    #expect(root.contains(".task(id: ObjectIdentifier(store.container)) { removeDuplicateImports() }"))
    #expect(root.contains("if note.finishedImport?.succeeded == true { removeDuplicateImports() }"))
  }

  /// A store that opens after a launch on memory rebuilds the screens, and for a
  /// moment there are two Todays.
  @Test("Foreground sweeps wait for one another whichever Today asked")
  func sweepsAreChainedOnTheService() throws {
    let today = try SourceScan.code("DrinkTracker/Features/Today/TodayView.swift")
    let sweep = try SourceScan.block("func runForegroundSweep()", in: today)
    let before = try #require(sweep.range(of: "let previous = health.foregroundSweep"))
    let next = try #require(sweep.range(of: "health.foregroundSweep = Task"))
    let waits = try #require(sweep.range(of: "await previous?.value"))
    #expect(before.lowerBound < next.lowerBound && next.lowerBound < waits.lowerBound)
  }

  @Test("A removed drink goes to its Undo naming a sample only if ours was not removed")
  func undoIsToldWhatHealthDid() throws {
    let delete = try SourceScan.body(of: "func delete(_ drink:", in: store)
    #expect(delete.contains("HealthSampleRetirement.sampleIDForUndo("))
  }

  /// Committed early, a sweep that was cut short would skip what it had not
  /// applied. In one go, it would hold the main actor for all of it.
  @Test("A sweep yields between its steps, and moves the anchor after the last one")
  func sweepYieldsThenCommits() throws {
    let sync = try SourceScan.body(of: "func syncFromHealth(", in: store)
    let loop = try #require(sync.range(of: "while !sweep.isFinished {"))
    let yields = try #require(sync.range(of: "await Task.yield()"))
    let commit = try #require(sync.range(of: "health.commit(delta)"))
    #expect(loop.lowerBound < yields.lowerBound)
    #expect(yields.lowerBound < commit.lowerBound)
  }
}
