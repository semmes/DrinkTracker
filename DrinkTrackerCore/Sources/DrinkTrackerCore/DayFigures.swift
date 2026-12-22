import Foundation

/// What a counter surface shows of one day, read once: the Home Screen widget,
/// the Lock Screen's and the watch's complication.
///
/// It says which day that is. WidgetKit draws a surface from a timeline built
/// earlier and rebuilds it when it chooses, not at midnight because it was asked
/// to, so a count that did not know its own day stayed up as "drinks today" on
/// the day after. A timeline carries a second entry from the start of the next
/// day instead, and `standing(at:)` is what each of its entries shows.
public struct DayFigures: Equatable, Sendable {
  /// Drinks logged that day.
  public let count: Int
  /// The same drinks in the region's units.
  public let total: Double
  public let isMarkedAlcoholFree: Bool
  /// Whether the day's newest drink is one a surface with no HealthKit of its
  /// own may remove (`LoggedDrink.removableNewest`, ADR-0043). For the drawing
  /// only: a tap decides again from the store.
  public let canRemove: Bool
  /// When the day is over: the next one's first instant. Nil only if the
  /// calendar could not place it, and then the figures stand for good, as they
  /// used to.
  public let end: Date?

  public init(
    of drinks: [LoggedDrink],
    on day: Date,
    isMarkedAlcoholFree: Bool = false,
    region: Region,
    calendar: Calendar = .current
  ) {
    self.count = drinks.count
    self.total = drinks.reduce(0) { $0 + $1.standardDrinks(in: region) }
    self.isMarkedAlcoholFree = isMarkedAlcoholFree
    self.canRemove = LoggedDrink.removableNewest(in: drinks, on: day, calendar: calendar) != nil
    self.end = DayBounds(containing: day, calendar: calendar)?.end
  }

  /// These figures until the day is over, and from then on those of a day with
  /// nothing recorded yet.
  public func standing(at date: Date) -> DayFigures {
    guard let end, date >= end else { return self }
    return DayFigures(newDayAfter: end)
  }

  private init(newDayAfter end: Date) {
    count = 0
    total = 0
    isMarkedAlcoholFree = false
    canRemove = false
    self.end = end
  }
}
