import CoreData
import DrinkTrackerCore
import Foundation
import SwiftData
import Testing

/// Pins the schema version story (see `Shared/SchemaVersions.swift`).
///
/// Two things are load-bearing here. First, every store in the wild must
/// reopen under the migration plan with its rows intact, or the upgrade
/// bricks real logs: V1-shaped stores — created either without a versioned
/// schema at all (v1.0, v1.1) or stamped 1.0.0 by an early 1.2 build — and
/// V2-shaped ones, stamped 2.0.0 by 1.2 through 1.7. Each goes to V3 through
/// the plan's stages. Second, the schema's exact shape is pinned attribute by
/// attribute: a model change that skips the versioning recipe now fails here
/// instead of shipping as an accidental lightweight migration, which is
/// precisely the gap the PRD flagged ("nothing pins that").
///
/// ## The fixtures
///
/// `Fixtures/v1-unversioned.sqlite` and `Fixtures/v1-stamped.sqlite` are real
/// store files, written by the code on `main` at f7b6581 (the last V1 commit)
/// through the same two open paths shipped builds used — a bare `Schema` with
/// no plan, and the V1 plan. A bare `Schema` stamps a store 1.0.0 as well,
/// so their model metadata is byte-identical and the second test is
/// belt-and-braces over the two writer paths, not a second store shape. Each
/// holds one beer, one imported drink, and one alcohol-free day, with fixed
/// ids and UTC dates.
///
/// `Fixtures/v2-cloudkit-requested.sqlite` and `Fixtures/v2-no-cloudkit.sqlite`
/// were written by `main` at c75b1a9, the last V2 commit, through the
/// configurations of V2's two rungs (`SharedModelContainer.open()`): the plan
/// with `.automatic`, which in a process with no iCloud entitlement opens
/// without mirroring as the extensions do, and the plan with `.none`, each
/// with `ModelContainer(for:migrationPlan:configurations:)` on a file URL
/// rather than the App Group. Each holds a beer, a wine with
/// its own Health sample and the UK region, a Health import counting two, a
/// day recorded as no alcohol here and one from Health (V2's own field), with
/// fixed ids and UTC dates, checkpointed so the file stands alone. A store a
/// mirroring app wrote also holds the 18 tables mirroring keeps, which no
/// test can write; spending's Phase 0 (item 5) saw those survive a V3
/// migration on a simulator, with the probe's `SpendingEntry` rather than this
/// one (adding a model migrates the same way whatever its fields).
///
/// They are files rather than stores the test builds from the frozen classes
/// because SwiftData keeps one process-wide notion of what "AlcoholFreeDay"
/// is: two containers with different shapes of the same entity alive at
/// once — which is what building a V1 store while other suites run V2
/// in-memory stores amounts to — crashed the run with
/// `setValue:forUndefinedKey:`. Nothing in the app ever does that (the plan
/// uses the frozen shapes inside one container's opening, alone), so the
/// tests must not either.
///
/// When version 4 arrives, write its fixtures the same way from the last V3
/// commit; do not regenerate these.
@Suite("Schema versioning")
struct SchemaMigrationTests {

  private final class BundleAnchor {}

  /// Fixed facts the fixtures were written with.
  private enum Fixture {
    static let drinkID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    static let wineID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    static let importedSampleID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
    static let markerSampleID = UUID(uuidString: "44444444-4444-4444-4444-444444444444")!
    static let wineSampleID = UUID(uuidString: "55555555-5555-5555-5555-555555555555")!
    static var utc: Calendar {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(identifier: "UTC")!
      return calendar
    }
    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
      utc.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }
    static let markedDay = date(2026, 8, 23)
  }

  /// A private, writable copy of a fixture — migration happens to a file, and
  /// the bundle's copy must stay exactly what a shipped build wrote.
  private func copyOfFixture(_ name: String) throws -> URL {
    let source = try #require(
      Bundle(for: BundleAnchor.self).url(forResource: name, withExtension: "sqlite"),
      "fixture \(name).sqlite is not in the test bundle"
    )
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("migration-test-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let destination = directory.appendingPathComponent("store.sqlite")
    try FileManager.default.copyItem(at: source, to: destination)
    return destination
  }

  /// Opens a store the way the app opens stores from now on.
  private func openUnderPlan(_ storeURL: URL) throws -> ModelContainer {
    try oneStoreAtATime {
      try ModelContainer(
        for: SharedModelContainer.schema,
        migrationPlan: DrinkTrackerMigrationPlan.self,
        configurations: ModelConfiguration(schema: SharedModelContainer.schema, url: storeURL)
      )
    }
  }

  /// The store file's own record of its identity and model.
  private struct StoreStamp {
    let identity: String?
    let versions: [String]?
    let entities: Set<String>
  }

  private func stamp(_ storeURL: URL) throws -> StoreStamp {
    let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: storeURL)
    let hashes = metadata[NSStoreModelVersionHashesKey] as? [String: Any] ?? [:]
    return StoreStamp(
      identity: metadata[NSStoreUUIDKey] as? String,
      versions: metadata[NSStoreModelVersionIdentifiersKey] as? [String],
      entities: Set(hashes.keys)
    )
  }

  /// Checks the V1 rows came through both lightweight stages intact.
  private func assertUpgradedFromV1(_ storeURL: URL) throws {
    defer { try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent()) }
    let before = try stamp(storeURL)
    let versionOne: [String] = ["1.0.0"]
    #expect(before.versions == versionOne)
    let identity = try #require(before.identity)
    do {
      let context = ModelContext(try openUnderPlan(storeURL))

      let drinks = try context.fetch(FetchDescriptor<DrinkEntry>())
      #expect(drinks.count == 2)
      let beer = try #require(drinks.first { $0.entryID == Fixture.drinkID })
      // The stored physical facts, byte-exact — derived math is tier 1's job.
      #expect(beer.loggedAt == Fixture.date(2026, 8, 24, 20))
      #expect(beer.typeRawValue == DrinkType.beer.rawValue)
      #expect(beer.volumeOunces == 12)
      #expect(beer.abvPercent == 5)
      #expect(beer.countedDrinks == nil)
      let imported = try #require(drinks.first { $0.healthKitSampleID == Fixture.importedSampleID })
      #expect(imported.countedDrinks == 2)
      #expect(imported.loggedAt == Fixture.date(2026, 8, 25, 21))

      let markers = try context.fetch(FetchDescriptor<AlcoholFreeDay>())
      #expect(markers.count == 1)
      #expect(markers.first?.day == Fixture.markedDay)
      #expect(markers.first?.recordedAt == Fixture.date(2026, 8, 23, 22))
      // V2's added column arrives empty, which is what "recorded here" means.
      #expect(markers.first?.healthKitSampleID == nil)
      #expect(markers.first?.isImportedFromHealth == false)

      // And the migrated store takes V2's shape: a marker with provenance
      // writes and reads back through the same file.
      let sampleID = UUID()
      context.insert(AlcoholFreeDay(day: Fixture.date(2026, 8, 26), healthKitSampleID: sampleID))
      try context.save()
      let mirrored = try context.fetch(FetchDescriptor<AlcoholFreeDay>())
        .first { $0.healthKitSampleID != nil }
      #expect(mirrored?.healthKitSampleID == sampleID)
      #expect(mirrored?.day == Fixture.date(2026, 8, 26))
    }
    try assertTakesSpending(storeURL)
    try assertStampedVersionThree(storeURL, identity: identity)
  }

  /// Checks the V2 rows, V2's own field included, came through the second
  /// stage intact.
  private func assertUpgradedFromV2(_ storeURL: URL) throws {
    defer { try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent()) }
    let before = try stamp(storeURL)
    let versionTwo: [String] = ["2.0.0"]
    #expect(before.versions == versionTwo)
    let identity = try #require(before.identity)
    do {
      let context = ModelContext(try openUnderPlan(storeURL))

      let drinks = try context.fetch(FetchDescriptor<DrinkEntry>())
      #expect(drinks.count == 3)
      let beer = try #require(drinks.first { $0.entryID == Fixture.drinkID })
      #expect(beer.loggedAt == Fixture.date(2026, 12, 12, 20))
      #expect(beer.typeRawValue == DrinkType.beer.rawValue)
      #expect(beer.volumeOunces == 12)
      #expect(beer.abvPercent == 5)
      #expect(beer.regionRawValue == Region.unitedStates.rawValue)
      #expect(beer.healthKitSampleID == nil)
      #expect(beer.countedDrinks == nil)
      let wine = try #require(drinks.first { $0.entryID == Fixture.wineID })
      #expect(wine.loggedAt == Fixture.date(2026, 12, 12, 21))
      #expect(wine.typeRawValue == DrinkType.wine.rawValue)
      #expect(wine.volumeOunces == 5)
      #expect(wine.abvPercent == 12)
      #expect(wine.regionRawValue == Region.unitedKingdom.rawValue)
      #expect(wine.healthKitSampleID == Fixture.wineSampleID)
      #expect(wine.countedDrinks == nil)
      let imported = try #require(drinks.first { $0.healthKitSampleID == Fixture.importedSampleID })
      #expect(imported.countedDrinks == 2)
      #expect(imported.loggedAt == Fixture.date(2026, 12, 13, 21))
      #expect(imported.typeRawValue == DrinkType.other.rawValue)

      let markers = try context.fetch(
        FetchDescriptor<AlcoholFreeDay>(sortBy: [SortDescriptor(\.day)]))
      let days: [Date] = [Fixture.date(2026, 12, 10), Fixture.date(2026, 12, 11)]
      let recorded: [Date] = [Fixture.date(2026, 12, 10, 23), Fixture.date(2026, 12, 11, 22)]
      let samples: [UUID?] = [Fixture.markerSampleID, nil]
      #expect(markers.map(\.day) == days)
      #expect(markers.map(\.recordedAt) == recorded)
      #expect(markers.map(\.healthKitSampleID) == samples)

      // The new table arrives empty: an upgrade records no money.
      #expect(try context.fetch(FetchDescriptor<SpendingEntry>()).isEmpty)
    }
    try assertTakesSpending(storeURL)
    try assertStampedVersionThree(storeURL, identity: identity)
  }

  /// The migrated file takes V3's new model, and a second container on it
  /// reads the entries back exactly: an amount no double can hold, a scale of
  /// 0, a place, and none.
  private func assertTakesSpending(_ storeURL: URL) throws {
    let yen = try #require(MoneyAmount(minorUnits: 9_007_199_254_740_993, scale: 0, currencyCode: "JPY"))
    let dollars = try #require(MoneyAmount(minorUnits: 2_400, scale: 2, currencyCode: "USD"))
    let thirteenth = try #require(CalendarDate(year: 2026, month: 12, day: 13))
    let records = [
      SpendingRecord(date: thirteenth, amount: dollars, place: .out),
      SpendingRecord(date: thirteenth, amount: yen),
    ]
    do {
      let context = ModelContext(try openUnderPlan(storeURL))
      #expect(try context.fetch(FetchDescriptor<SpendingEntry>()).isEmpty)
      for record in records {
        context.insert(SpendingEntry(record))
      }
      try context.save()
    }
    let reader = ModelContext(try openUnderPlan(storeURL))
    let read = try reader.fetch(FetchDescriptor<SpendingEntry>()).compactMap(\.record)
    #expect(Set(read) == Set(records))
  }

  /// The upgraded file is the same store — its identity kept, which is what
  /// mirroring follows — stamped 3.0.0, its model now holding all three.
  private func assertStampedVersionThree(_ storeURL: URL, identity: String) throws {
    let after = try stamp(storeURL)
    let versionThree: [String] = ["3.0.0"]
    let entities: Set<String> = ["DrinkEntry", "AlcoholFreeDay", "SpendingEntry"]
    #expect(after.identity == identity)
    #expect(after.versions == versionThree)
    #expect(after.entities == entities)
  }

  // MARK: - Upgrade paths

  @Test("A store v1.0 and v1.1 wrote — bare Schema, no plan, stamped 1.0.0 all the same — reaches 3.0.0 intact")
  func unversionedStoreMigrates() throws {
    try assertUpgradedFromV1(try copyOfFixture("v1-unversioned"))
  }

  @Test("A store stamped 1.0.0 migrates to 3.0.0 through both lightweight stages")
  func versionOneStoreMigrates() throws {
    try assertUpgradedFromV1(try copyOfFixture("v1-stamped"))
  }

  @Test("A store 1.2 to 1.7 wrote on its first rung, CloudKit requested, migrates to 3.0.0 intact")
  func versionTwoStoreMigrates() throws {
    try assertUpgradedFromV2(try copyOfFixture("v2-cloudkit-requested"))
  }

  @Test("A store 1.2 to 1.7 wrote on its fallback rung, no CloudKit, migrates to 3.0.0 intact")
  func versionTwoFallbackStoreMigrates() throws {
    try assertUpgradedFromV2(try copyOfFixture("v2-no-cloudkit"))
  }

  @Test("The in-memory last resort opens under the plan too")
  func inMemoryOpensUnderPlan() throws {
    // The app's catch-all rung (DrinkTrackerApp.init) uses exactly this shape.
    let container = try oneStoreAtATime {
      try ModelContainer(
        for: SharedModelContainer.schema,
        migrationPlan: DrinkTrackerMigrationPlan.self,
        configurations: ModelConfiguration(
          schema: SharedModelContainer.schema,
          isStoredInMemoryOnly: true
        )
      )
    }
    let context = ModelContext(container)
    context.insert(DrinkEntry(LoggedDrink(type: .wine, volumeOunces: 5, abvPercent: 12)))
    let day = try #require(CalendarDate(year: 2026, month: 12, day: 13))
    let amount = try #require(MoneyAmount(minorUnits: 1_250, scale: 2, currencyCode: "EUR"))
    context.insert(SpendingEntry(SpendingRecord(date: day, amount: amount, place: .home)))
    try context.save()
    #expect(try context.fetch(FetchDescriptor<DrinkEntry>()).count == 1)
    #expect(try context.fetch(FetchDescriptor<SpendingEntry>()).count == 1)
  }

  // MARK: - Version pins

  @Test("The current version is 3.0.0, reached from 1.0.0 by one lightweight stage per version")
  func versionThreeTwoStages() {
    #expect(CurrentSchema.self == DrinkTrackerSchemaV3.self)
    #expect(DrinkTrackerSchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
    #expect(DrinkTrackerSchemaV2.versionIdentifier == Schema.Version(2, 0, 0))
    #expect(DrinkTrackerSchemaV3.versionIdentifier == Schema.Version(3, 0, 0))
    #expect(DrinkTrackerMigrationPlan.schemas.count == 3)
    #expect(DrinkTrackerMigrationPlan.schemas.first == DrinkTrackerSchemaV1.self)
    #expect(DrinkTrackerMigrationPlan.schemas.last == DrinkTrackerSchemaV3.self)
    // One stage per step. A fourth version arrives with its own stage and
    // its own upgrade-path fixtures, never by editing this count.
    #expect(DrinkTrackerMigrationPlan.stages.count == 2)
  }

  @Test("The shared schema is the versioned schema, not a parallel list")
  func sharedSchemaMatchesVersioned() {
    let shared = Set(SharedModelContainer.schema.entities.map(\.name))
    let versioned = Set(Schema(versionedSchema: CurrentSchema.self).entities.map(\.name))
    #expect(shared == versioned)
  }

  /// The nesting-is-safe proof the recipe relies on: an entity is named by
  /// its class's simple name, so the frozen copies and the live classes are
  /// the same entities — and the same CloudKit record types.
  @Test("The frozen V1 and V2 models are the same entities as the live ones")
  func frozenModelsShareEntityNames() {
    let v1 = Set(Schema(versionedSchema: DrinkTrackerSchemaV1.self).entities.map(\.name))
    let v2 = Set(Schema(versionedSchema: DrinkTrackerSchemaV2.self).entities.map(\.name))
    let v3 = Set(Schema(versionedSchema: DrinkTrackerSchemaV3.self).entities.map(\.name))
    #expect(v1 == ["DrinkEntry", "AlcoholFreeDay"])
    #expect(v2 == ["DrinkEntry", "AlcoholFreeDay"])
    #expect(v3 == ["DrinkEntry", "AlcoholFreeDay", "SpendingEntry"])
  }

  /// The drift alarm. Adding, renaming, or removing a stored property lands
  /// here first: update the pin **and** follow the recipe in
  /// `SchemaVersions.swift` (new version, stage, fixtures) in the same
  /// commit — never by editing this list alone.
  @Test("V3's exact shape is pinned, attribute by attribute")
  func schemaShapeIsPinned() throws {
    let entities = Dictionary(
      uniqueKeysWithValues: SharedModelContainer.schema.entities.map { ($0.name, $0) }
    )
    #expect(Set(entities.keys) == ["DrinkEntry", "AlcoholFreeDay", "SpendingEntry"])

    let drinkEntry = try #require(entities["DrinkEntry"])
    #expect(
      Set(drinkEntry.attributes.map(\.name)) == [
        "entryID", "loggedAt", "typeRawValue", "volumeOunces",
        "abvPercent", "regionRawValue", "healthKitSampleID", "countedDrinks",
      ]
    )
    #expect(drinkEntry.relationships.isEmpty)

    let alcoholFreeDay = try #require(entities["AlcoholFreeDay"])
    #expect(
      Set(alcoholFreeDay.attributes.map(\.name)) == ["day", "recordedAt", "healthKitSampleID"]
    )
    #expect(alcoholFreeDay.relationships.isEmpty)

    // The names are CloudKit fields too, and six of them are the ones
    // spending's Phase 0 probe already created in Development, with these
    // types (`SpendingEntry`'s comment): renaming one is a new field.
    let spendingEntry = try #require(entities["SpendingEntry"])
    #expect(
      Set(spendingEntry.attributes.map(\.name)) == [
        "entryID", "date", "recordedAt", "amountMinorUnits",
        "minorUnitScale", "currencyCode", "tagRawValue",
      ]
    )
    #expect(spendingEntry.relationships.isEmpty)
    // The place is the only optional: nothing else may be missing from an
    // entry, and a place is never defaulted (ADR-0068).
    #expect(Set(spendingEntry.attributes.filter(\.isOptional).map(\.name)) == ["tagRawValue"])

    // CloudKit constraints, pinned as facts rather than remembered as lore:
    // no attribute may be unique, and every non-optional needs a default
    // (the @Model defaults satisfy this; uniqueness we can assert directly).
    for entity in entities.values {
      for attribute in entity.attributes {
        #expect(!attribute.isUnique, "\(entity.name).\(attribute.name) is unique — CloudKit mirroring forbids this")
      }
    }
  }

  /// V1 is history and must stay exactly what shipped: the plan recognises a
  /// store by this shape, and a "tidy-up" of the frozen copy would make every
  /// real store unrecognisable. Schema only — the classes are never
  /// instantiated here (see the suite comment).
  @Test("V1's frozen shape is pinned too")
  func frozenShapeIsPinned() throws {
    let entities = Dictionary(
      uniqueKeysWithValues: Schema(versionedSchema: DrinkTrackerSchemaV1.self).entities
        .map { ($0.name, $0) }
    )
    let drinkEntry = try #require(entities["DrinkEntry"])
    #expect(
      Set(drinkEntry.attributes.map(\.name)) == [
        "entryID", "loggedAt", "typeRawValue", "volumeOunces",
        "abvPercent", "regionRawValue", "healthKitSampleID", "countedDrinks",
      ]
    )
    let alcoholFreeDay = try #require(entities["AlcoholFreeDay"])
    #expect(Set(alcoholFreeDay.attributes.map(\.name)) == ["day", "recordedAt"])
  }

  /// Names and optionality are pinned above; types are not, and a frozen copy
  /// with one attribute's type changed would no longer be the shape a shipped
  /// store holds. A model's checksum covers every attribute's name, type and
  /// optionality, so each frozen version's must equal the one its fixtures
  /// were stamped with by the build that wrote them, the stamp Core Data
  /// matches a store against (the Phase 2 review, which found the fixtures,
  /// not the pins, were what guarded the frozen types).
  @Test("Each frozen version's model checksum is the one its fixtures were stamped with")
  func frozenChecksumsMatchTheirFixtures() throws {
    let cases: [(schema: any VersionedSchema.Type, fixtures: [String])] = [
      (DrinkTrackerSchemaV1.self, ["v1-unversioned", "v1-stamped"]),
      (DrinkTrackerSchemaV2.self, ["v2-cloudkit-requested", "v2-no-cloudkit"]),
    ]
    for item in cases {
      let model = try #require(NSManagedObjectModel.makeManagedObjectModel(for: item.schema.models))
      for name in item.fixtures {
        let url = try copyOfFixture(name)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        // The key has no public constant; this is the name Core Data writes.
        let stamped = metadata["NSStoreModelVersionChecksumKey"] as? String
        #expect(stamped == model.versionChecksum, "\(name) was stamped \(stamped ?? "nothing")")
      }
    }
  }

  /// V3 has no fixture yet, so its checksum is pinned outright: a change to
  /// any stored property's name, type or optionality lands here, and with it
  /// the reminder that the six names spending's Phase 0 probe already gave
  /// CloudKit Development keep their types (`SpendingEntry`'s comment).
  @Test("V3's model checksum is pinned")
  func versionThreeChecksumIsPinned() throws {
    let model = try #require(NSManagedObjectModel.makeManagedObjectModel(for: DrinkTrackerSchemaV3.models))
    let pinned = "GzO9JmKOPFf8ZATqr5ciCuvADQy04XNHc+H2Uw4RXJ4="
    #expect(model.versionChecksum == pinned)
  }

  /// V2 is history now too, for the same reason: every store 1.2 to 1.7
  /// wrote is recognised by this shape.
  @Test("V2's frozen shape is pinned too")
  func frozenVersionTwoShapeIsPinned() throws {
    let entities = Dictionary(
      uniqueKeysWithValues: Schema(versionedSchema: DrinkTrackerSchemaV2.self).entities
        .map { ($0.name, $0) }
    )
    let drinkEntry = try #require(entities["DrinkEntry"])
    #expect(
      Set(drinkEntry.attributes.map(\.name)) == [
        "entryID", "loggedAt", "typeRawValue", "volumeOunces",
        "abvPercent", "regionRawValue", "healthKitSampleID", "countedDrinks",
      ]
    )
    let alcoholFreeDay = try #require(entities["AlcoholFreeDay"])
    #expect(
      Set(alcoholFreeDay.attributes.map(\.name)) == ["day", "recordedAt", "healthKitSampleID"]
    )
  }
}
