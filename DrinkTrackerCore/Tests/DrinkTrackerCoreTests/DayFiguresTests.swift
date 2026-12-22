import Foundation
import Testing

@testable import DrinkTrackerCore

/// What a widget says of the day it was read on, and once that day is over.
@Suite("Day figures")
struct DayFiguresTests {
  private func calendar(_ zone: String) throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: zone))
    return calendar
  }

  private func at(_ month: Int, _ day: Int, _ hour: Int, _ calendar: Calendar) throws -> Date {
    try #require(calendar.date(from: DateComponents(year: 2025, month: month, day: day, hour: hour)))
  }

  private func beer(at date: Date, sample: UUID? = nil) -> LoggedDrink {
    LoggedDrink(loggedAt: date, type: .beer, volumeOunces: 12, abvPercent: 5, healthKitSampleID: sample)
  }

  @Test("The day's count and total, in the reader's units")
  func figuresOfADay() throws {
    let calendar = try calendar("America/New_York")
    let drinks = [beer(at: try at(6, 10, 18, calendar)), beer(at: try at(6, 10, 20, calendar))]
    let us = DayFigures(of: drinks, on: try at(6, 10, 21, calendar), region: .unitedStates, calendar: calendar)
    #expect(us.count == 2)
    #expect(abs(us.total - 2) < 0.001)
    #expect(!us.isMarkedAlcoholFree)
    let uk = DayFigures(of: drinks, on: try at(6, 10, 21, calendar), region: .unitedKingdom, calendar: calendar)
    #expect(uk.count == 2)
    #expect(uk.total > us.total)
  }

  @Test("The − is offered for a newest drink Health does not own, and for no other")
  func removable() throws {
    let calendar = try calendar("America/New_York")
    let now = try at(6, 10, 21, calendar)
    let earlier = beer(at: try at(6, 10, 18, calendar))
    let sampled = beer(at: try at(6, 10, 20, calendar), sample: UUID())
    func canRemove(_ drinks: [LoggedDrink]) -> Bool {
      DayFigures(of: drinks, on: now, region: .unitedStates, calendar: calendar).canRemove
    }
    #expect(canRemove([earlier]))
    #expect(!canRemove([earlier, sampled]))
    #expect(!canRemove([]))
  }

  /// The fault: a timeline built at nine in the evening, and rebuilt whenever
  /// the system chose the next morning, kept showing the evening's count.
  @Test("The figures stand until midnight, and from midnight the new day has none")
  func newDayStartsEmpty() throws {
    let calendar = try calendar("America/New_York")
    let read = DayFigures(
      of: [beer(at: try at(6, 10, 20, calendar))], on: try at(6, 10, 21, calendar),
      region: .unitedStates, calendar: calendar
    )
    let midnight = try at(6, 11, 0, calendar)
    #expect(read.end == midnight)
    #expect(read.standing(at: try at(6, 10, 21, calendar)) == read)
    #expect(read.standing(at: midnight.addingTimeInterval(-1)) == read)

    let next = read.standing(at: midnight)
    #expect(next.count == 0)
    #expect(next.total == 0)
    #expect(!next.canRemove)
    #expect(next.standing(at: try at(6, 11, 9, calendar)) == next)
  }

  @Test("A day recorded as no alcohol says nothing of the next one")
  func markerEndsWithItsDay() throws {
    let calendar = try calendar("America/New_York")
    let read = DayFigures(
      of: [], on: try at(6, 10, 21, calendar), isMarkedAlcoholFree: true, region: .unitedStates, calendar: calendar
    )
    #expect(read.isMarkedAlcoholFree)
    #expect(!read.standing(at: try at(6, 11, 0, calendar)).isMarkedAlcoholFree)
  }

  /// Santiago's clocks went forward at midnight on 7 September 2025: the day
  /// before ends at 01:00, and the day itself at the next midnight, 23 hours on.
  @Test("The day ends where the calendar starts the next, across a clock change at midnight")
  func midnightClockChange() throws {
    let calendar = try calendar("America/Santiago")
    let eve = DayFigures(of: [], on: try at(9, 6, 22, calendar), region: .unitedStates, calendar: calendar)
    #expect(eve.end == (try at(9, 7, 1, calendar)))
    let change = DayFigures(of: [], on: try at(9, 7, 22, calendar), region: .unitedStates, calendar: calendar)
    #expect(change.end == (try at(9, 8, 0, calendar)))
  }
}
