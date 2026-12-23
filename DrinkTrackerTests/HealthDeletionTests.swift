import DrinkTrackerCore
import Foundation
import SwiftData
import Testing

/// Tier 2: the log's side of a drink deleted in Health (ADR-0071). Which drinks
/// those are is `HealthDeletionsTests`, tier 1; when they go is `DrinkStore`,
/// read from its source below because no test compiles it.
@Suite("Drinks deleted in Health, and the log")
struct HealthDeletionTests {
  private let day = Date(timeIntervalSince1970: 1_700_000_000)

  private func memory() throws -> DrinkRepository {
    DrinkRepository(context: ModelContext(try oneStoreAtATime {
      try ModelContainer(
        for: SharedModelContainer.schema,
        configurations: ModelConfiguration(schema: SharedModelContainer.schema, isStoredInMemoryOnly: true)
      )
    }))
  }

  private func beer(_ sample: UUID?, minutes: Double = 0) -> LoggedDrink {
    LoggedDrink(
      loggedAt: day.addingTimeInterval(minutes * 60), type: .beer, volumeOunces: 12, abvPercent: 5,
      healthKitSampleID: sample
    )
  }

  @Test("The drinks that name a sample are the reader's own and those they described, never a mirror")
  func naming() throws {
    let repository = try memory()
    let own = beer(UUID()), other = beer(UUID(), minutes: 1), unmirrored = beer(nil, minutes: 2)
    for drink in [own, other, unmirrored] { try repository.saveOrThrow(drink) }
    let counted = UUID(), described = UUID()
    try repository.importExternalSample(id: counted, count: 2, loggedAt: day)
    try repository.importExternalSample(id: described, count: 1, loggedAt: day)
    let import1 = try #require(try repository.historyOrThrow().first { $0.healthKitSampleID == described })
    let wine = import1.adopting(type: .wine, volumeOunces: 5, abvPercent: 12, region: .unitedStates)
    try repository.saveOrThrow(wine)

    let ownSample = try #require(own.healthKitSampleID)
    let asked: Set<UUID> = [ownSample, counted, described, UUID()]
    #expect(Set(try repository.drinks(naming: asked).map(\.id)) == [own.id, wine.id])
    #expect(try repository.drinks(naming: []).isEmpty)
    // A clearing in Health reports thousands, and those are looked up the other way.
    let many = asked.union((0..<600).map { _ in UUID() })
    #expect(Set(try repository.drinks(naming: many).map(\.id)) == [own.id, wine.id])

    #expect(try repository.samplesNamed(among: Array(asked)) == [ownSample, counted, described])
    #expect(try repository.samplesNamed(among: []).isEmpty)
  }

  @Test("Only a drink that still reads as it did when Health was asked goes")
  func onlyAsDecided() throws {
    let repository = try memory()
    let gone = beer(UUID()), edited = beer(UUID(), minutes: 1), mirroredAgain = beer(UUID(), minutes: 2), kept = beer(UUID(), minutes: 3)
    for drink in [gone, edited, mirroredAgain, kept] { try repository.saveOrThrow(drink) }
    var tall = edited
    tall.volumeOunces = 16
    try repository.saveOrThrow(tall)
    let fresh = UUID()
    #expect(try repository.recordHealthSample(fresh, for: mirroredAgain, replacing: mirroredAgain.healthKitSampleID) == .recorded)

    #expect(try repository.removeDeletedInHealth([gone, edited, mirroredAgain]) == 1)
    #expect(Set(try repository.historyOrThrow().map(\.id)) == [edited.id, mirroredAgain.id, kept.id])
    // Asked again, there is nothing left to do.
    #expect(try repository.removeDeletedInHealth([gone]) == 0)
    #expect(try repository.removeDeletedInHealth([]) == 0)
  }

  @Test("A log that cannot be read says so, and loses nothing")
  func unreadable() throws {
    let store = try DamageableStore()
    let sample = UUID()
    let drink = beer(sample)
    try DrinkRepository(context: ModelContext(store.container)).saveOrThrow(drink)

    try store.damage()
    let repository = DrinkRepository(context: ModelContext(store.container))
    #expect(throws: (any Error).self) { try repository.drinks(naming: [sample]) }
    #expect(throws: (any Error).self) { try repository.samplesNamed(among: [sample]) }
    #expect(throws: (any Error).self) { try repository.removeDeletedInHealth([drink]) }
    try store.restore()
    #expect(try DrinkRepository(context: ModelContext(store.container)).historyOrThrow() == [drink])
  }
}
