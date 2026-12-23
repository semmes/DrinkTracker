import DrinkTrackerCore
import Foundation
import SwiftData
import Testing

/// Tier 2: a sweep of Health's changes, applied a step at a time, and the
/// duplicates two devices can leave between them (ADR-0014's 2026-12-22
/// amendment).
@Suite("Health sweep, in steps")
struct HealthSweepTests {
  private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
  }()

  private func memory() throws -> DrinkRepository {
    DrinkRepository(context: ModelContext(try oneStoreAtATime {
      try ModelContainer(
        for: SharedModelContainer.schema,
        configurations: ModelConfiguration(schema: SharedModelContainer.schema, isStoredInMemoryOnly: true)
      )
    }))
  }

  /// Noon on a day in March 2025, one of whose nights has 23 hours.
  private func noon(_ day: Int) -> Date {
    calendar.date(from: DateComponents(year: 2025, month: 3, day: day, hour: 12))!
  }

  // MARK: - The rules, one sample at a time

  /// What a sweep must come to, written the slow way: each deletion, then each
  /// addition in turn, against plain dictionaries. The repository reads once for
  /// a hundred samples, so this is what holds it to the same answers.
  private struct Reference {
    var mirrors: [UUID: Double] = [:]
    var described: Set<UUID> = []
    var drinkDays: [UUID: Date] = [:]
    /// The sample a marker came from, or nil for the reader's own.
    var markers: [Date: UUID?] = [:]
    let calendar: Calendar

    mutating func apply(_ added: [ExternalBeverageSample], deleting deletedIDs: [UUID]) {
      for id in deletedIDs {
        if mirrors.removeValue(forKey: id) != nil { drinkDays[id] = nil }
        for (day, sample) in markers where sample == id { markers.removeValue(forKey: day) }
      }
      for sample in added where sample.count.isFinite && sample.count >= 0 {
        let day = calendar.startOfDay(for: sample.loggedAt)
        if sample.count > 0 {
          guard mirrors[sample.id] == nil, !described.contains(sample.id) else { continue }
          mirrors[sample.id] = sample.count
          drinkDays[sample.id] = day
          markers.removeValue(forKey: day)
        } else {
          let isKnown = markers.values.contains { $0 == sample.id }
          guard !isKnown, !drinkDays.values.contains(day), markers[day] == nil else { continue }
          markers[day] = .some(sample.id)
        }
      }
    }
  }

  @Test("A sweep in steps comes to what one sample at a time comes to", arguments: 1...12)
  func matchesOneAtATime(_ seed: Int) throws {
    var random = SeededGenerator(seed: UInt64(seed))
    let repository = try memory()
    var reference = Reference(calendar: calendar)

    // A log to sweep into: the reader's own drinks and days, and one import
    // they have described.
    for day in [2, 9, 20] {
      let own = LoggedDrink(loggedAt: noon(day), type: .beer, volumeOunces: 12, abvPercent: 5)
      try repository.saveOrThrow(own, calendar: calendar)
      reference.drinkDays[own.id] = calendar.startOfDay(for: own.loggedAt)
    }
    for day in [4, 10] {
      #expect(try repository.markAlcoholFreeOrThrow(noon(day), calendar: calendar))
      reference.markers[calendar.startOfDay(for: noon(day))] = .some(nil)
    }
    let described = UUID()
    try repository.saveOrThrow(
      LoggedDrink(loggedAt: noon(12), type: .wine, volumeOunces: 5, abvPercent: 12, healthKitSampleID: described),
      calendar: calendar
    )
    reference.described.insert(described)
    reference.drinkDays[described] = calendar.startOfDay(for: noon(12))

    // Three sweeps, each longer than a step, over a month: so days repeat,
    // zeros meet drinks, some samples come twice in one sweep, and later sweeps
    // delete and re-offer earlier ones.
    var offered: [ExternalBeverageSample] = [
      ExternalBeverageSample(id: described, count: 1, loggedAt: noon(12))
    ]
    for _ in 0..<3 {
      let counts: [Double] = [0, 0, 0, 1, 1, 2, 3.5, -1, .nan, .infinity]
      var added: [ExternalBeverageSample] = (0..<230).map { _ in
        let minutes = Double.random(in: 0..<(30 * 24 * 60), using: &random)
        return ExternalBeverageSample(
          id: UUID(), count: counts.randomElement(using: &random)!,
          loggedAt: noon(1).addingTimeInterval(-12 * 3600 + minutes * 60)
        )
      }
      added += offered.shuffled(using: &random).prefix(20)
      added += added.shuffled(using: &random).prefix(20)
      added.shuffle(using: &random)
      let deleted: [UUID] = Array(offered.shuffled(using: &random).prefix(130).map(\.id)) + [UUID()]
      // Health never offers a sample it reports as deleted.
      added.removeAll { deleted.contains($0.id) }
      try repository.applyExternalChanges(added: added, deletedIDs: deleted, calendar: calendar)
      reference.apply(added, deleting: deleted)
      offered += added

      // Lists, not dictionaries, so a sample written twice is a difference
      // rather than a trap.
      let entries = try repository.context.fetch(FetchDescriptor<DrinkEntry>())
      let mirrors: [String] = entries.compactMap { entry in
        entry.countedDrinks.map { "\(entry.healthKitSampleID!) \($0)" }
      }
      let expectedMirrors: [String] = reference.mirrors.map { "\($0.key) \($0.value)" }
      #expect(mirrors.sorted() == expectedMirrors.sorted())
      #expect(entries.count == reference.drinkDays.count)
      let markers: [String] = try repository.context.fetch(FetchDescriptor<AlcoholFreeDay>()).map {
        "\($0.day) \($0.healthKitSampleID?.uuidString ?? "own")"
      }
      let expectedMarkers: [String] = reference.markers.map { "\($0.key) \($0.value?.uuidString ?? "own")" }
      #expect(markers.sorted() == expectedMarkers.sorted())
    }
  }

  // MARK: - Between two steps

  /// The app yields between steps, so the reader's own taps land there.
  @Test("Every step is saved when it returns, and deletions all come first")
  func stepsAreSavedAndOrdered() throws {
    let repository = try memory()
    let old = (0..<150).map { ExternalBeverageSample(id: UUID(), count: 1, loggedAt: noon(1 + $0 % 28)) }
    try repository.applyExternalChanges(added: old, deletedIDs: [], calendar: calendar)
    let new = (0..<150).map { ExternalBeverageSample(id: UUID(), count: 2, loggedAt: noon(1 + $0 % 28)) }

    var sweep = ExternalSweep(added: new, deletedIDs: old.map(\.id))
    var counts: [Int] = []
    while !sweep.isFinished {
      try repository.applyNextStep(of: &sweep, calendar: calendar)
      #expect(!repository.context.hasChanges)
      counts.append(try repository.context.fetchCount(FetchDescriptor<DrinkEntry>()))
    }
    #expect(counts == [50, 0, 100, 150])
  }

  @Test("What the reader records between two steps counts in the next")
  func readerActsBetweenSteps() throws {
    let repository = try memory()
    let filler = (0..<ExternalSweep.step).map {
      ExternalBeverageSample(id: UUID(), count: 1, loggedAt: noon(1).addingTimeInterval(Double($0)))
    }
    let zero = ExternalBeverageSample(id: UUID(), count: 0, loggedAt: noon(20))
    let drink = ExternalBeverageSample(id: UUID(), count: 1, loggedAt: noon(21))
    var sweep = ExternalSweep(added: filler + [zero, drink], deletedIDs: [])
    try repository.applyNextStep(of: &sweep, calendar: calendar)
    #expect(!sweep.isFinished)

    // A drink on the day Health is about to call empty, and no alcohol on the
    // day it is about to put a drink on.
    try repository.logged(on: noon(20), calendar: calendar)
    #expect(try repository.markAlcoholFreeOrThrow(noon(21), calendar: calendar))
    try repository.applyNextStep(of: &sweep, calendar: calendar)

    #expect(sweep.isFinished)
    #expect(try !repository.isMarkedAlcoholFreeOrThrow(noon(20), calendar: calendar))
    #expect(try !repository.isMarkedAlcoholFreeOrThrow(noon(21), calendar: calendar))
    #expect(try repository.drinksOrThrow(on: noon(21), calendar: calendar).count == 1)
  }

  @Test("A step that fails is offered again, and what landed before it is not written twice")
  func failedStepReplays() throws {
    let store = try DamageableStore()
    let context = ModelContext(store.container)
    let repository = DrinkRepository(context: context)
    let added = (0..<250).map { ExternalBeverageSample(id: UUID(), count: 1, loggedAt: noon(1 + $0 % 28)) }
    var sweep = ExternalSweep(added: added, deletedIDs: [])
    try repository.applyNextStep(of: &sweep, calendar: calendar)

    store.damageOnNextSave(of: context)
    #expect(throws: (any Error).self) {
      try repository.applyNextStep(of: &sweep, calendar: calendar)
    }
    #expect(!context.hasChanges)
    try store.restore()

    // The anchor was not committed, so the next foreground brings all of it.
    try repository.applyExternalChanges(added: added, deletedIDs: [], calendar: calendar)
    let landed = try ModelContext(store.container).fetch(FetchDescriptor<DrinkEntry>()).compactMap(\.healthKitSampleID)
    #expect(landed.count == 250)
    #expect(Set(landed) == Set(added.map(\.id)))
  }

  // MARK: - Two devices, one sample

  /// Each device imports what it finds in Health before iCloud brings the
  /// other's rows, which is a new iPad's first launch.
  @Test("Two devices' imports of one sample come down to one entry, the same one on both")
  func duplicateImportsConverge() throws {
    let phone = try memory()
    let pad = try memory()
    let samples = (0..<30).map { ExternalBeverageSample(id: UUID(), count: 1, loggedAt: noon(1 + $0 % 28)) }
    try phone.applyExternalChanges(added: samples, deletedIDs: [], calendar: calendar)
    try pad.applyExternalChanges(added: samples, deletedIDs: [], calendar: calendar)
    let phoneRows = try phone.historyOrThrow()
    let padRows = try pad.historyOrThrow()

    for drink in padRows { try phone.saveOrThrow(drink, calendar: calendar) }
    for drink in phoneRows.reversed() { try pad.saveOrThrow(drink, calendar: calendar) }
    #expect(try phone.historyOrThrow().count == 60)

    #expect(try phone.removeDuplicateImports() == 30)
    #expect(try pad.removeDuplicateImports() == 30)
    let left = Set(try phone.historyOrThrow().map(\.id))
    #expect(left == Set(try pad.historyOrThrow().map(\.id)))
    #expect(Set(try phone.historyOrThrow().compactMap(\.healthKitSampleID)) == Set(samples.map(\.id)))
    #expect(try phone.removeDuplicateImports() == 0)
  }

  /// Beside few other imports and beside many, which are looked for differently;
  /// and with the other device's entry the one to go, or the one to stay.
  @Test("A drink the reader described stays described, and counts once", arguments: [0, 600], [true, false])
  func describedImportStays(besides others: Int, otherStays: Bool) throws {
    let repository = try memory()
    try repository.applyExternalChanges(
      added: (0..<others).map { ExternalBeverageSample(id: UUID(), count: 1, loggedAt: noon(5 + $0 % 20)) },
      deletedIDs: [], calendar: calendar
    )
    let sample = ExternalBeverageSample(id: UUID(), count: 1, loggedAt: noon(3))
    try repository.applyExternalChanges(added: [sample], deletedIDs: [], calendar: calendar)
    let mirror = try #require(try repository.historyOrThrow().first { $0.healthKitSampleID == sample.id })
    var described = mirror.adopting(type: .wine, volumeOunces: 5, abvPercent: 12, region: .unitedStates)
    try repository.saveOrThrow(described, calendar: calendar)
    var other = LoggedDrink.importedFromHealth(sampleID: sample.id, count: 1, loggedAt: noon(3))
    while (other.id.uuidString < described.id.uuidString) != otherStays { other.id = UUID() }
    try repository.saveOrThrow(other, calendar: calendar)
    try repository.logged(on: noon(3), calendar: calendar)

    #expect(try repository.removeDuplicateImports() == 1)
    let left = try DrinkRepository(context: ModelContext(repository.context.container)).historyOrThrow()
    #expect(left.count == 2 + others)
    if otherStays { described.id = other.id }
    #expect(left.contains(described))
    #expect(left.filter(\.isImportedFromHealth).count == others)
    #expect(try repository.removeDuplicateImports() == 0)
  }

  @Test("A log with no duplicate, or none from Health, loses nothing")
  func nothingToRemove() throws {
    let repository = try memory()
    #expect(try repository.removeDuplicateImports() == 0)
    try repository.logged(on: noon(3), calendar: calendar)
    #expect(try repository.removeDuplicateImports() == 0)
    try repository.applyExternalChanges(
      added: (0..<3).map { ExternalBeverageSample(id: UUID(), count: 1, loggedAt: noon(4 + $0)) },
      deletedIDs: [], calendar: calendar
    )
    #expect(try repository.removeDuplicateImports() == 0)
    #expect(try repository.historyOrThrow().count == 4)
  }

  @Test("Duplicates whose removal cannot be saved are all still there")
  func failedRemovalKeepsBoth() throws {
    let store = try DamageableStore()
    let context = ModelContext(store.container)
    let repository = DrinkRepository(context: context)
    let sample = UUID()
    try repository.saveOrThrow(.importedFromHealth(sampleID: sample, count: 1, loggedAt: noon(3)))
    try repository.saveOrThrow(.importedFromHealth(sampleID: sample, count: 1, loggedAt: noon(3)))

    store.damageOnNextSave(of: context)
    #expect(throws: (any Error).self) { try repository.removeDuplicateImports() }
    #expect(!context.hasChanges)
    try store.restore()
    try context.save()
    #expect(try DrinkRepository(context: ModelContext(store.container)).historyOrThrow().count == 2)
  }
}

private extension DrinkRepository {
  /// One drink of the reader's own, waiting for its sample.
  func logged(on date: Date, calendar: Calendar) throws {
    try saveOrThrow(LoggedDrink(loggedAt: date, type: .beer, volumeOunces: 12, abvPercent: 5), calendar: calendar)
  }
}

/// SplitMix64, so a failing seed fails again.
private struct SeededGenerator: RandomNumberGenerator {
  private var state: UInt64
  init(seed: UInt64) { state = seed }

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
