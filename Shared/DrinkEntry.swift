import DrinkTrackerCore
import Foundation
import SwiftData

/// SwiftData persistence shell around `LoggedDrink`.
///
/// Shaped for CloudKit mirroring: every stored property has a default value and
/// nothing is marked `@Attribute(.unique)`, both of which CloudKit requires. The
/// enums are stored as their raw strings so adding a case later can't fail to
/// decode existing records.
@Model
final class DrinkEntry {
  var entryID: UUID = UUID()
  var loggedAt: Date = Date()
  var typeRawValue: String = DrinkType.beer.rawValue
  var volumeOunces: Double = 12
  var abvPercent: Double = 5
  var regionRawValue: String = Region.unitedStates.rawValue
  var healthKitSampleID: UUID?
  /// Non-nil for entries mirrored from another app's Health data (ADR-0014).
  /// For those rows `healthKitSampleID` is the *external* sample's UUID.
  /// Optional with no default constraint change — an additive field, which is
  /// the only schema evolution CloudKit mirrors without a migration plan.
  var countedDrinks: Double?

  init(_ drink: LoggedDrink) {
    self.entryID = drink.id
    self.loggedAt = drink.loggedAt
    self.typeRawValue = drink.type.rawValue
    self.volumeOunces = drink.volumeOunces
    self.abvPercent = drink.abvPercent
    self.regionRawValue = drink.region.rawValue
    self.healthKitSampleID = drink.healthKitSampleID
    self.countedDrinks = drink.countedDrinks
  }

  /// Projects the stored row back into the domain value the app computes over.
  var logged: LoggedDrink {
    LoggedDrink(
      id: entryID,
      loggedAt: loggedAt,
      type: DrinkType(rawValue: typeRawValue) ?? .other,
      volumeOunces: volumeOunces,
      abvPercent: abvPercent,
      region: Region(rawValue: regionRawValue) ?? .unitedStates,
      healthKitSampleID: healthKitSampleID,
      countedDrinks: countedDrinks
    )
  }

  /// Overwrites this row in place, used by the edit-after path so a correction
  /// replaces the original rather than adding a second entry.
  func apply(_ drink: LoggedDrink) {
    loggedAt = drink.loggedAt
    typeRawValue = drink.type.rawValue
    volumeOunces = drink.volumeOunces
    abvPercent = drink.abvPercent
    regionRawValue = drink.region.rawValue
    healthKitSampleID = drink.healthKitSampleID
    countedDrinks = drink.countedDrinks
  }
}

extension Array where Element == DrinkEntry {
  /// Convenience for handing a `@Query` result to the pure domain layer.
  var loggedDrinks: [LoggedDrink] { map(\.logged) }
}

// MARK: - Alcohol-free days

/// A day recorded as having no alcohol.
///
/// This exists because "no entries" and "no alcohol" are different facts, and the
/// calendar has to tell them apart. Every day before the app was installed has no
/// entries; treating that as abstinence would have the year view claim a history
/// that never happened. Only an explicit marker can say "I was here, and there was
/// nothing to log."
///
/// The person who said it is usually the user, in this app. Since ADR-0025 it can
/// also be the user in *another* app: a `numberOfAlcoholicBeverages` sample whose
/// value is zero is that app's way of recording the same fact, and it mirrors
/// here as a marker carrying the sample's id — read-only in Tallyist, like every
/// other Health mirror, and removed again when the sample is (ADR-0014).
///
/// Shaped for CloudKit like `DrinkEntry`: a default value on every stored property
/// and no `@Attribute(.unique)`. Uniqueness per day is enforced by the repository
/// instead — see `DrinkRepository.markAlcoholFree`.
@Model
final class AlcoholFreeDay {
  /// The first moment of the day, in the calendar in force when it was recorded.
  /// Read elsewhere it starts no day there, so nothing asks it which day this is:
  /// that is `start(in:)`.
  var day: Date = Date()
  var recordedAt: Date = Date()
  /// Non-nil for markers mirrored from another app's zero-count Health sample
  /// (ADR-0025): the *external* sample's UUID, which is the dedup key and what
  /// deletion sync matches on. Optional and additive — schema version 2, the
  /// same kind of change `countedDrinks` was (see `SchemaVersions.swift`).
  var healthKitSampleID: UUID?

  init(day: Date, recordedAt: Date = Date(), healthKitSampleID: UUID? = nil) {
    self.day = day
    self.recordedAt = recordedAt
    self.healthKitSampleID = healthKitSampleID
  }

  /// The first moment, in `calendar`, of the date this record is about, wherever
  /// it was made (`MarkerDay`, ADR-0070).
  func start(in calendar: Calendar) -> Date {
    MarkerDay.start(of: day, in: calendar)
  }

  /// Whether this record is about the day that begins at `start` in `calendar`.
  /// Cheap to ask of every record for one day: those too far from it to be are
  /// not worked out.
  func marks(_ start: Date, in calendar: Calendar) -> Bool {
    abs(day.timeIntervalSince(start)) <= MarkerDay.reach && self.start(in: calendar) == start
  }

  /// Whether another app's Health record is what put this marker here. Such a
  /// marker is disclosed as "From Apple Health" and offers no remove control:
  /// HealthKit will not let this app delete another app's sample, so a
  /// Tallyist-side removal could never propagate (ADR-0014's rule, inherited).
  var isImportedFromHealth: Bool { healthKitSampleID != nil }
}

// MARK: - Spending

/// Money spent on alcohol: an amount in one currency, on a date the reader
/// picked, with an optional place (ADR-0066, ADR-0067, ADR-0068). Schema
/// version 3.
///
/// A record of its own, never part of a drink: a round, a tab, a case bought
/// for the week and a purchase on a day recorded as no alcohol are each one
/// entry, and saving one never clears that day's no-alcohol marker.
///
/// It lives in this file, beside the other two models, so that every target
/// that opens the store compiles it: the app, the widget, the watch app, the
/// complication and the tests. Any of them may be the first to open an
/// upgraded store and run the migration (`SchemaVersions.swift`, step 3).
///
/// Shaped for CloudKit like `DrinkEntry`: a default value on every stored
/// property and nothing `@Attribute(.unique)`. The defaults make no entry:
/// an amount of 0 in no currency on no date reads as nothing, never as money.
///
/// **The stored names are the probe's.** Phase 0's item 2 sent two entries
/// from a probe build to CloudKit Development, which created
/// `CD_SpendingEntry` with a field for each property, and a field keeps its
/// type once created. So every name here that the probe used keeps the
/// probe's type: `entryID`, `recordedAt`, `amountMinorUnits`,
/// `minorUnitScale`, `currencyCode` and `tagRawValue`. The probe stored the
/// day as a `Date` named `spentOn`. ADR-0066 stores the date's ISO form, a
/// string, so `date` is a new field and `spentOn` is one no build writes.
@Model
final class SpendingEntry {
  var entryID: UUID = UUID()
  /// The date the reader picked, `YYYY-MM-DD` (`CalendarDate.isoString`):
  /// never an instant, so the entry never moves to another day when the zone
  /// changes. Every year from 1583 to 9999 has four digits, so these strings
  /// sort in date order.
  var date: String = ""
  /// When the entry was first written. It orders a day's entries and is
  /// never shown or summed (ADR-0066); an edit keeps it.
  var recordedAt: Date = Date()
  /// The amount as a count of its currency's minor units, exact in iCloud
  /// as a 64-bit integer field (ADR-0067; Phase 0, items 2 and 3).
  var amountMinorUnits: Int64 = 0
  /// How many decimal places those units have, as recorded: never looked up
  /// when the amount is read (ADR-0067).
  var minorUnitScale: Int = 0
  var currencyCode: String = ""
  /// The place, `SpendingPlace`'s raw value, or nil for none (ADR-0068, whose
  /// "tag" is this field's name). Never defaulted and never inferred.
  var tagRawValue: String?

  /// `unknownPlace` puts back a place this build does not know, as removal
  /// found it (`RemovedSpending.unknownPlace`), when the record has none.
  init(_ record: SpendingRecord, recordedAt: Date = Date(), unknownPlace: String? = nil) {
    self.entryID = record.id
    self.recordedAt = recordedAt
    self.date = record.date.isoString
    self.amountMinorUnits = record.amount.minorUnits
    self.minorUnitScale = record.amount.scale
    self.currencyCode = record.amount.currencyCode
    self.tagRawValue = record.place?.rawValue ?? unknownPlace
  }

  /// The stored facts as the domain value, or nil when they make no entry:
  /// a date that does not exist, or an amount that is not positive, has no
  /// scale from 0 to 4 or no three-letter code. Such a row was written by
  /// nothing in this app; it is left out of every figure, never guessed at.
  ///
  /// A place this build does not know, written by a later version, reads as
  /// none, so the amount still counts in its currency's total. ADR-0068 has
  /// no "Other" to file it under.
  var record: SpendingRecord? {
    guard let day = CalendarDate(isoString: date),
      let amount = MoneyAmount(
        minorUnits: amountMinorUnits, scale: minorUnitScale, currencyCode: currencyCode)
    else { return nil }
    return SpendingRecord(
      id: entryID, date: day, amount: amount,
      place: tagRawValue.flatMap(SpendingPlace.init(rawValue:)))
  }

  /// The stored place when this build does not know it, written by a later
  /// version; nil for none and for Out or Home.
  var unknownPlace: String? {
    tagRawValue.flatMap { SpendingPlace(rawValue: $0) == nil ? $0 : nil }
  }

  /// Overwrites this row in place with an edited record, keeping its id and
  /// when it was first recorded.
  ///
  /// A place this build does not know is kept when the record has none: the
  /// sheet showed it as none, so the reader could not have cleared it, and
  /// writing nil would erase it on every device, for good. Only Out or Home
  /// is cleared by an edit (ADR-0068's note).
  func apply(_ record: SpendingRecord) {
    date = record.date.isoString
    amountMinorUnits = record.amount.minorUnits
    minorUnitScale = record.amount.scale
    currencyCode = record.amount.currencyCode
    if let place = record.place {
      tagRawValue = place.rawValue
    } else if unknownPlace == nil {
      tagRawValue = nil
    }
  }
}
