import Foundation
import Testing

@testable import DrinkTrackerCore

/// Which entries go when several mirror one Health sample: the reader's own
/// words never, and otherwise the same choice on every device.
@Suite("Duplicate Health mirrors")
struct HealthMirrorsTests {
  private let day = Date(timeIntervalSince1970: 1_700_000_000)

  private func mirror(_ sample: UUID, id: UUID = UUID(), count: Double = 1) -> LoggedDrink {
    LoggedDrink(
      id: id, loggedAt: day, type: .other, volumeOunces: 0, abvPercent: 0,
      healthKitSampleID: sample, countedDrinks: count
    )
  }

  private func typed(_ sample: UUID?, id: UUID = UUID()) -> LoggedDrink {
    LoggedDrink(
      id: id, loggedAt: day, type: .wine, volumeOunces: 5, abvPercent: 12, healthKitSampleID: sample
    )
  }

  @Test("A log with one entry for each sample has nothing to remove")
  func nothingSurplus() {
    let log = [mirror(UUID()), mirror(UUID(), count: 3), typed(UUID()), typed(nil), typed(nil)]
    #expect(HealthMirrors.surplus(in: log).isEmpty)
    #expect(HealthMirrors.surplus(in: []).isEmpty)
  }

  @Test("Of several mirrors of one sample, the smallest id stays, whatever order the rows are read in")
  func smallestIDStays() {
    let sample = UUID()
    let ids = (0..<4).map { _ in UUID() }.sorted { $0.uuidString < $1.uuidString }
    let rows = ids.map { mirror(sample, id: $0) }
    #expect(HealthMirrors.surplus(in: rows) == Set(ids.dropFirst()))
    #expect(HealthMirrors.surplus(in: rows.reversed()) == Set(ids.dropFirst()))
    #expect(HealthMirrors.surplus(in: [rows[2], rows[0], rows[3], rows[1]]) == Set(ids.dropFirst()))
  }

  @Test("An entry the reader described stays, and every mirror of its sample goes")
  func describedEntryWins() {
    let sample = UUID()
    let mirrors = [mirror(sample), mirror(sample)]
    let own = typed(sample)
    #expect(HealthMirrors.surplus(in: mirrors + [own]) == Set(mirrors.map(\.id)))
    #expect(HealthMirrors.surplus(in: [own, mirrors[0]]) == [mirrors[0].id])
  }

  @Test("Two entries the reader described are both theirs, even for one sample")
  func describedEntriesAreNeverRemoved() {
    let sample = UUID()
    #expect(HealthMirrors.surplus(in: [typed(sample), typed(sample)]).isEmpty)
  }

  @Test("Mirrors of different samples do not affect each other")
  func samplesAreSeparate() {
    let shared = UUID()
    let pair = [mirror(shared), mirror(shared)]
    let others = [mirror(UUID()), mirror(UUID()), typed(UUID())]
    let surplus = HealthMirrors.surplus(in: others + pair)
    #expect(surplus.count == 1)
    #expect(surplus.isSubset(of: Set(pair.map(\.id))))
  }

  /// Each device may see only some of the rows when it runs this. The last one
  /// standing is never removed by any of them, whichever pairs met first.
  @Test("Devices that each see part of the rows never remove the last one between them")
  func partialViewsConverge() {
    let sample = UUID()
    let rows = (0..<3).map { _ in mirror(sample) }
    for views in [[[0, 1], [1, 2]], [[0, 2], [0, 1]], [[1, 2], [0, 2]], [[0, 1], [1, 2], [0, 2]]] {
      let removed = views.reduce(into: Set<UUID>()) { removed, view in
        removed.formUnion(HealthMirrors.surplus(in: view.map { rows[$0] }))
      }
      let left = rows.filter { !removed.contains($0.id) }
      #expect(!left.isEmpty)
      #expect(HealthMirrors.surplus(in: left).count == left.count - 1)
    }
  }

  @Test("Two rows that share an entry id as well are left alone")
  func sharedEntryID() {
    let sample = UUID()
    let id = UUID()
    #expect(HealthMirrors.surplus(in: [mirror(sample, id: id), mirror(sample, id: id)]).isEmpty)
  }
}
