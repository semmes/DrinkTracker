import Foundation

/// A sample Apple Health holds, as far as telling which drink it stands for.
public struct StandingSample: Hashable, Sendable {
  public let id: UUID
  /// Whether one of the reader's devices may have written it for an edit, so that the
  /// row that goes with it is on its way through iCloud (`HealthSampleVersion`).
  public let isEdit: Bool
  /// The drink it was written for. Only this app's samples say, and only those
  /// written since 1.9 (`HealthKitService.save`).
  public let drinkID: UUID?
  public let moment: Date
  public let count: Double

  public init(id: UUID, isEdit: Bool = false, drinkID: UUID? = nil, moment: Date, count: Double = 1) {
    self.id = id
    self.isEdit = isEdit
    self.drinkID = drinkID
    self.moment = moment
    self.count = count
  }
}

/// What it means for the log that Health no longer holds a sample it names: **a
/// drink somebody deleted in Health leaves the log** (ADR-0071).
///
/// Leaving cannot be taken back, and iCloud carries it to every device, so every
/// doubt here keeps the drink. The app never leaves Health without one the log
/// has, not even for the length of an edit (`HealthKitService.save`). So a drink
/// whose sample is gone, and which Health holds under no other, was deleted there.
public struct HealthDeletions: Equatable, Sendable {
  /// Drinks somebody deleted in Health.
  public private(set) var gone: Set<UUID> = []
  /// Drinks Health holds under another sample than the one they name, and which:
  /// another device mirrored the same drink, or another app wrote its record again.
  /// They are to name that one, or its deletion would pass them by.
  ///
  /// One whose other sample was written for an edit is not among them. iCloud is
  /// bringing the row that edit made. This device's, written meanwhile, would go out
  /// as the newer word and take the drink back to what it was.
  public private(set) var moved: [UUID: UUID] = [:]
  /// Drinks that may be in Health still, out of the app's sight.
  public private(set) var unseen: Set<UUID> = []

  /// - Parameters:
  ///   - drinks: the log's drinks that name a sample Health says it no longer
  ///     holds. Health does not say who deleted it.
  ///   - standing: what Health holds under those drinks' ids, or at their moments.
  ///   - taken: the samples among those that some entry of the log names.
  ///   - hiddenBefore: the day from which the reader lets the app read what other
  ///     apps write, where they gave it only that (iOS 27). Another app's record from
  ///     before then can have been written again where the app cannot see it.
  ///   - own: the drinks whose sample that went was the app's own, by the identifier
  ///     Health keeps of one it no longer holds. The app always sees those.
  public init(
    of drinks: [LoggedDrink], standing: [StandingSample], taken: Set<UUID>,
    hiddenBefore: Date? = nil, own: Set<UUID> = []
  ) {
    var taken = taken
    for drink in drinks {
      // One that only counts what another app recorded goes the way it always has
      // (ADR-0014).
      guard let named = drink.healthKitSampleID, !drink.isImportedFromHealth,
            !standing.contains(where: { $0.id == named }) else { continue }
      let another = standing.first { $0.drinkID == drink.id } ?? standing.first { sample in
        sample.drinkID == nil && sample.count == 1 && !taken.contains(sample.id)
          && abs(sample.moment.timeIntervalSince(drink.loggedAt)) < 0.001
      }
      if let another {
        taken.insert(another.id)
        if !another.isEdit { moved[drink.id] = another.id }
      } else if let hiddenBefore, drink.loggedAt < hiddenBefore, !own.contains(drink.id) {
        unseen.insert(drink.id)
      } else {
        gone.insert(drink.id)
      }
    }
  }

  /// The most days whose drinks leave the log at one time. The Health app deletes a
  /// day with one swipe, however many drinks it had. More than two weeks of them at
  /// once is Health being cleared or put back, not days deleted.
  public static let mostDays = 14

  /// The most days when Health then holds nothing of the app's at all, which is what
  /// its "Delete All" comes to. A log this short may simply have had each of its days
  /// deleted.
  public static let mostDaysWithNothingLeft = 3

  /// Whether these drinks, missing at once, are Health cleared rather than drinks
  /// deleted. The log then stays as it is: someone who takes Tallyist's data out of
  /// Health has not said that it did not happen.
  public static func isClearing(
    _ drinks: [LoggedDrink], healthHoldsOthers: Bool, calendar: Calendar = .current
  ) -> Bool {
    let days = Set(drinks.map { calendar.startOfDay(for: $0.loggedAt) }).count
    return days > mostDays || (days > mostDaysWithNothingLeft && !healthHoldsOthers)
  }
}
