import Foundation
import SwiftData

/// The schema, versioned — the migration plan every store-opening site goes
/// through (PRD Iteration 3: "a `VersionedSchema` and a migration test belong
/// in Iteration 3 at the latest").
///
/// `AlcoholFreeDay` was added after stores already existed in the wild, and
/// SwiftData's lightweight migration absorbed it because the change was
/// additive. Nothing pinned that. This file is the pin: every shape the app
/// has ever written is a version here, opening always passes
/// `DrinkTrackerMigrationPlan`, and the tier-2 tests in `SchemaMigrationTests`
/// hold the story in place — a store of any shipped shape must reopen intact
/// under the plan, and a model change without a version bump fails a test
/// instead of shipping as an accident.
///
/// ## The versions
///
/// - **1.0.0** — `DrinkEntry` and `AlcoholFreeDay` as v1.0 and v1.1 wrote
///   them. Frozen below as nested copies with stored properties only;
///   neither the app nor the tests instantiate them (two shapes of one
///   entity alive in one process crashed the test run — the suite comment
///   in `SchemaMigrationTests` has the story). They exist so the plan and
///   the pin tests can recognise a store of that shape.
/// - **2.0.0** — `AlcoholFreeDay` gains the optional `healthKitSampleID`
///   (ADR-0025). What 1.2 through 1.7 store. Lightweight stage from 1.0.0;
///   frozen below as V1 is, since 3.0.0.
/// - **3.0.0** — the live classes. `SpendingEntry` arrives (ADR-0066), a new
///   model, so the stage from 2.0.0 is lightweight. 1.8 on.
///
/// ## Adding version 4 (the recipe)
///
/// 1. **Additive change** (new optional property, new model): CloudKit
///    mirroring only supports lightweight migration, so the change must stay
///    additive regardless — every property with a default or optional, no
///    `.unique`, no renames (`DrinkEntry` documents the constraints). Freeze
///    the outgoing shape: copy today's live classes into
///    `DrinkTrackerSchemaV3`'s body as stored-property-only `@Model`s (the
///    way V1 and V2 are below), make the change on the live top-level
///    classes, add `DrinkTrackerSchemaV4` listing them, append it to
///    `schemas`, add `MigrationStage.lightweight(fromVersion:toVersion:)` to
///    `stages`, point `CurrentSchema` at V4, and update the pinned attribute
///    lists and the upgrade-path tests in `SchemaMigrationTests` in the same
///    commit — with new fixture files in `DrinkTrackerTests/Fixtures/`
///    written by the *last V3 commit* through each open path (a copy of that
///    commit, a throwaway test that writes the store, then
///    `PRAGMA wal_checkpoint(TRUNCATE); PRAGMA journal_mode=DELETE;` so the
///    file stands alone), never a store built from the frozen classes.
///    **Nesting is safe**: an entity's name is the class's simple name, so
///    `DrinkTrackerSchemaV1.AlcoholFreeDay` and the live `AlcoholFreeDay` are
///    the same entity to SwiftData and the same record type to CloudKit
///    (the pin test asserts the names).
/// 2. **Shape change** (rename, retype, delete): the same freeze, then a
///    `.custom` stage. **Stop first**: the store mirrors to CloudKit, which
///    cannot migrate deployed record types — a non-additive change likely
///    needs a new CloudKit schema strategy and its own ADR before any code.
/// 3. **The first process to open the upgraded store may not mirror.** The
///    phone's widget and, from 1.4, the watch complication open the store
///    without CloudKit (ADR-0047, ADR-0055), and either can open it first —
///    iOS rebuilds a widget after an update, watchOS updates apps in the
///    background, and the face rebuilds on its own. **Seen for a V3 on a
///    simulator** (spending's Phase 0, item 5, with the probe's
///    `SpendingEntry`, whose fields differ from this one's; adding a model
///    migrates the same way): the widget's process ran the
///    lightweight migration in place, keeping the store's UUID, rows,
///    history and all 18 mirroring tables, and Core Data marked the store
///    `PFCloudKitMetadataNeedsZoneFetchAfterClientMigrationKey`; the app's
///    next open turned the mark into `needsImport` on its zone and reset
///    nothing. **Not seen:** the zone import with an iCloud account, the
///    complication opening first, or any of it on a device. So on a device,
///    after the bump, still confirm the app's mirroring resumes with no reset
///    (Settings → Diagnostics, Last synced).
///
/// **CloudKit needs the new field too, and that is a console step.** The
/// Development environment learns a new attribute, or a new model's record
/// type, the first time a debug build writes one; Production learns nothing
/// on its own. Before the App
/// Store build that carries a new attribute goes out, deploy the schema
/// (CloudKit Console → the app's container → Schema → *Deploy Schema
/// Changes* to Production), or that build's records with the new field fail
/// to export and sync stalls — silently, as every CloudKit failure is. The
/// owner does this; it is recorded in CLAUDE.md as a release step.
///
/// Either way: the migration test that proves an old store survives is part
/// of the change, not a follow-up (PRD invariant discipline, §4 tier 2).
enum DrinkTrackerSchemaV1: VersionedSchema {
  static let versionIdentifier = Schema.Version(1, 0, 0)

  static var models: [any PersistentModel.Type] {
    [DrinkEntry.self, AlcoholFreeDay.self]
  }

  /// `DrinkEntry` exactly as v1.0 and v1.1 stored it. Stored properties only —
  /// no domain projection, because nothing but a migration test ever reads
  /// one of these.
  @Model
  final class DrinkEntry {
    var entryID: UUID = UUID()
    var loggedAt: Date = Date()
    var typeRawValue: String = "beer"
    var volumeOunces: Double = 12
    var abvPercent: Double = 5
    var regionRawValue: String = "unitedStates"
    var healthKitSampleID: UUID?
    var countedDrinks: Double?

    init(
      entryID: UUID = UUID(),
      loggedAt: Date = Date(),
      typeRawValue: String = "beer",
      volumeOunces: Double = 12,
      abvPercent: Double = 5,
      regionRawValue: String = "unitedStates",
      healthKitSampleID: UUID? = nil,
      countedDrinks: Double? = nil
    ) {
      self.entryID = entryID
      self.loggedAt = loggedAt
      self.typeRawValue = typeRawValue
      self.volumeOunces = volumeOunces
      self.abvPercent = abvPercent
      self.regionRawValue = regionRawValue
      self.healthKitSampleID = healthKitSampleID
      self.countedDrinks = countedDrinks
    }
  }

  /// `AlcoholFreeDay` before ADR-0025: a day and when it was recorded, no
  /// provenance.
  @Model
  final class AlcoholFreeDay {
    var day: Date = Date()
    var recordedAt: Date = Date()

    init(day: Date, recordedAt: Date = Date()) {
      self.day = day
      self.recordedAt = recordedAt
    }
  }
}

/// What 1.2 through 1.7 store.
///
/// One change from V1 — `AlcoholFreeDay.healthKitSampleID`, optional, so a
/// V1 store migrates lightweight (the column is added as null, which is what
/// "recorded in this app" already means).
///
/// Frozen since 3.0.0, the way V1 is: nested copies with stored properties
/// only, exactly as V2 stored them, which the app and the tests never
/// instantiate. The plan recognises a V2 store by this shape.
enum DrinkTrackerSchemaV2: VersionedSchema {
  static let versionIdentifier = Schema.Version(2, 0, 0)

  static var models: [any PersistentModel.Type] {
    [DrinkTrackerSchemaV2.DrinkEntry.self, DrinkTrackerSchemaV2.AlcoholFreeDay.self]
  }

  /// `DrinkEntry` as 1.2 through 1.7 stored it: V1's shape, unchanged.
  @Model
  final class DrinkEntry {
    var entryID: UUID = UUID()
    var loggedAt: Date = Date()
    var typeRawValue: String = "beer"
    var volumeOunces: Double = 12
    var abvPercent: Double = 5
    var regionRawValue: String = "unitedStates"
    var healthKitSampleID: UUID?
    var countedDrinks: Double?

    init(
      entryID: UUID = UUID(),
      loggedAt: Date = Date(),
      typeRawValue: String = "beer",
      volumeOunces: Double = 12,
      abvPercent: Double = 5,
      regionRawValue: String = "unitedStates",
      healthKitSampleID: UUID? = nil,
      countedDrinks: Double? = nil
    ) {
      self.entryID = entryID
      self.loggedAt = loggedAt
      self.typeRawValue = typeRawValue
      self.volumeOunces = volumeOunces
      self.abvPercent = abvPercent
      self.regionRawValue = regionRawValue
      self.healthKitSampleID = healthKitSampleID
      self.countedDrinks = countedDrinks
    }
  }

  /// `AlcoholFreeDay` with ADR-0025's provenance.
  @Model
  final class AlcoholFreeDay {
    var day: Date = Date()
    var recordedAt: Date = Date()
    var healthKitSampleID: UUID?

    init(day: Date, recordedAt: Date = Date(), healthKitSampleID: UUID? = nil) {
      self.day = day
      self.recordedAt = recordedAt
      self.healthKitSampleID = healthKitSampleID
    }
  }
}

/// The current shape: the live top-level classes in `DrinkEntry.swift`.
///
/// One change from V2 — `SpendingEntry`, a new model (ADR-0066), so a V2
/// store migrates lightweight: the new table arrives empty, and nothing in
/// the other two changes.
enum DrinkTrackerSchemaV3: VersionedSchema {
  static let versionIdentifier = Schema.Version(3, 0, 0)

  static var models: [any PersistentModel.Type] {
    [DrinkEntry.self, AlcoholFreeDay.self, SpendingEntry.self]
  }
}

/// The version the running app targets. Bump alongside a new schema version.
typealias CurrentSchema = DrinkTrackerSchemaV3

/// One plan, one stage per version.
///
/// Stores in the wild are V1-shaped and stamped 1.0.0 (1.0 and 1.1 wrote them
/// with no plan, and early 1.2 development builds under the V1 plan; a bare
/// `Schema` stamps 1.0.0 too, so their model metadata is identical) or
/// V2-shaped and stamped 2.0.0 (1.2 to 1.7). Core Data takes either through the stages in order;
/// the upgrade-path tests reopen a fixture of each, written through each
/// open path.
enum DrinkTrackerMigrationPlan: SchemaMigrationPlan {
  static var schemas: [any VersionedSchema.Type] {
    [DrinkTrackerSchemaV1.self, DrinkTrackerSchemaV2.self, DrinkTrackerSchemaV3.self]
  }

  static var stages: [MigrationStage] {
    [
      .lightweight(
        fromVersion: DrinkTrackerSchemaV1.self,
        toVersion: DrinkTrackerSchemaV2.self
      ),
      .lightweight(
        fromVersion: DrinkTrackerSchemaV2.self,
        toVersion: DrinkTrackerSchemaV3.self
      ),
    ]
  }
}
