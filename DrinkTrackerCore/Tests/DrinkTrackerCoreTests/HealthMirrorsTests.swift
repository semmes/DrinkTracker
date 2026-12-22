import Foundation
import Testing

@testable import DrinkTrackerCore

/// Which entries go when several mirror one Health sample: the same choice on
/// every device, and what the reader said of the drink never.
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

  /// Ids in the order the rule reads them.
  private func ids(_ count: Int) -> [UUID] {
    (0..<count).map { _ in UUID() }.sorted { $0.uuidString < $1.uuidString }
  }

  /// The log once a merge has been carried out.
  private func merged(_ log: [LoggedDrink]) -> [LoggedDrink] {
    let merge = HealthMirrors.merge(log)
    let left = log.filter { !($0.isImportedFromHealth ? merge.imports : merge.takenOver).contains($0.id) }
    return left.map { drink in merge.described.first { $0.id == drink.id && drink.isImportedFromHealth } ?? drink }
  }

  @Test("A log with one entry for each sample has nothing to remove")
  func nothingSurplus() {
    let log = [mirror(UUID()), mirror(UUID(), count: 3), typed(UUID()), typed(nil), typed(nil)]
    #expect(HealthMirrors.merge(log).isEmpty)
    #expect(HealthMirrors.merge([]).isEmpty)
  }

  @Test("Of several mirrors of one sample, the smallest id stays, whatever order the rows are read in")
  func smallestIDStays() {
    let sample = UUID()
    let rows = ids(4).map { mirror(sample, id: $0) }
    #expect(merged(rows) == [rows[0]])
    #expect(merged(rows.reversed()) == [rows[0]])
    #expect(merged([rows[2], rows[0], rows[3], rows[1]]) == [rows[0]])
  }

  @Test("What the reader said of a drink is on the entry that stays, whichever they said it of")
  func descriptionSurvives() {
    let sample = UUID()
    let ids = ids(3)
    for described in ids {
      let rows = ids.map { $0 == described ? typed(sample, id: $0) : mirror(sample, id: $0) }
      for log in [rows, rows.reversed()] {
        #expect(merged(log) == [typed(sample, id: ids[0])])
      }
    }
  }

  @Test("Two entries the reader described are both theirs, even for one sample")
  func describedEntriesAreNeverRemoved() {
    let sample = UUID()
    let ids = ids(3)
    #expect(HealthMirrors.merge([typed(sample), typed(sample)]).isEmpty)
    // The import takes over the first of them, and the count stays what it was.
    let log = [mirror(sample, id: ids[0]), typed(sample, id: ids[1]), typed(sample, id: ids[2])]
    #expect(merged(log) == [typed(sample, id: ids[0]), typed(sample, id: ids[2])])
  }

  /// A phone and an iPad that have each imported one sample, and a reader who
  /// describes the iPad's. iCloud brings either one the other's changes at any
  /// time, a removal beating a change to the same entry, and each merges what it
  /// then has.
  @Test("Two devices end with one entry, the same, however the news travels", arguments: [true, false])
  func twoDevicesAgree(phoneIsFirst: Bool) throws {
    enum Event: CaseIterable { case described, reachesPad, reachesPhone }
    struct Device {
      var rows: [LoggedDrink]
      var removed: Set<UUID> = []
      mutating func take(_ other: Device) {
        removed.formUnion(other.removed)
        for row in other.rows where row.isImportedFromHealth == false || !rows.contains(where: { $0.id == row.id }) {
          rows.removeAll { $0.id == row.id }
          rows.append(row)
        }
        rows.removeAll { removed.contains($0.id) }
      }
    }
    let sample = UUID()
    let ids = ids(2)
    var orders: [[Event]] = [[]]
    for _ in 0..<4 { orders += orders.flatMap { order in Event.allCases.map { order + [$0] } } }

    for order in orders {
      var phone = Device(rows: [mirror(sample, id: ids[phoneIsFirst ? 0 : 1])])
      var pad = Device(rows: [mirror(sample, id: ids[phoneIsFirst ? 1 : 0])])
      let mine = pad.rows[0].id
      func merge(_ device: inout Device) {
        let left = merged(device.rows)
        device.removed.formUnion(Set(device.rows.map(\.id)).subtracting(left.map(\.id)))
        device.rows = left
      }
      for event in order + [.reachesPad, .reachesPhone, .reachesPad, .reachesPhone] {
        switch event {
        case .described:
          if let row = pad.rows.firstIndex(where: { $0.id == mine }) { pad.rows[row] = typed(sample, id: mine) }
        case .reachesPad:
          pad.take(phone)
          merge(&pad)
        case .reachesPhone:
          phone.take(pad)
          merge(&phone)
        }
      }
      #expect(pad.rows.map(\.id) == [ids[0]], "\(order)")
      #expect(phone.rows == pad.rows, "\(order)")
    }
  }

  @Test("Mirrors of different samples do not affect each other")
  func samplesAreSeparate() {
    let shared = UUID()
    let pair = [mirror(shared), mirror(shared)]
    let others = [mirror(UUID()), mirror(UUID()), typed(UUID())]
    let merge = HealthMirrors.merge(others + pair)
    #expect(merge.imports.count == 1)
    #expect(merge.imports.isSubset(of: Set(pair.map(\.id))))
    #expect(merge.described.isEmpty)
  }

  /// Each device may see only some of the rows when it runs this. The last one
  /// standing is never removed by any of them, whichever pairs met first.
  @Test("Devices that each see part of the rows never remove the last one between them")
  func partialViewsConverge() {
    let sample = UUID()
    let rows = (0..<3).map { _ in mirror(sample) }
    for views in [[[0, 1], [1, 2]], [[0, 2], [0, 1]], [[1, 2], [0, 2]], [[0, 1], [1, 2], [0, 2]]] {
      let removed = views.reduce(into: Set<UUID>()) { removed, view in
        removed.formUnion(HealthMirrors.merge(view.map { rows[$0] }).imports)
      }
      let left = rows.filter { !removed.contains($0.id) }
      #expect(!left.isEmpty)
      #expect(HealthMirrors.merge(left).imports.count == left.count - 1)
    }
  }

  @Test("Two imports that share an entry id as well are left alone, unless the reader described the drink")
  func sharedEntryID() {
    let sample = UUID()
    let ids = ids(2)
    let twins = [mirror(sample, id: ids[0]), mirror(sample, id: ids[0])]
    #expect(HealthMirrors.merge(twins).isEmpty)
    #expect(merged(twins + [typed(sample, id: ids[1])]) == [typed(sample, id: ids[1])])
    // The same entry, twice: what the reader said of it stays.
    #expect(merged([twins[0], typed(sample, id: ids[0])]) == [typed(sample, id: ids[0])])
  }
}
