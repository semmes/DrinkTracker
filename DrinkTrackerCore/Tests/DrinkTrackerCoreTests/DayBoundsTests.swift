import Foundation
import Testing

@testable import DrinkTrackerCore

/// A day's first and last instants where the clocks change at midnight, and the
/// stamps that must stay inside a day.
///
/// The dates are in 2025, which is past, so a machine's time zone data cannot
/// move them.
@Suite("Day bounds")
struct DayBoundsTests {
  /// A zone, and the day its clocks went forward at midnight: a day with no
  /// 00:00, which starts at 01:00.
  struct Change: Sendable, CustomTestStringConvertible {
    let zone: String
    let month: Int
    let day: Int
    var testDescription: String { zone }

    var calendar: Calendar {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(identifier: zone)!
      return calendar
    }

    func at(_ hour: Int, _ minute: Int = 0, second: Int = 0, dayOffset: Int = 0) -> Date {
      calendar.date(from: DateComponents(
        year: 2025, month: month, day: day + dayOffset, hour: hour, minute: minute, second: second
      ))!
    }
  }

  static let midnightChanges: [Change] = [
    Change(zone: "America/Santiago", month: 9, day: 7),
    Change(zone: "America/Havana", month: 3, day: 9),
    Change(zone: "Africa/Cairo", month: 4, day: 25),
    Change(zone: "Asia/Beirut", month: 3, day: 30),
  ]

  @Test("The day of a midnight change starts at 01:00 and ends at the next midnight", arguments: midnightChanges)
  func changeDay(_ change: Change) throws {
    let calendar = change.calendar
    let bounds = try #require(DayBounds(containing: change.at(12), calendar: calendar))
    #expect(calendar.component(.hour, from: bounds.start) == 1)
    #expect(bounds.end == change.at(0, dayOffset: 1))
    let length: TimeInterval = bounds.end.timeIntervalSince(bounds.start)
    #expect(length == 23 * 3600)
    #expect(bounds.lastSecond == change.at(23, 59, second: 59))
  }

  /// Every minute from two hours before the change's eve to two hours past the
  /// day after, filed by the bounds and by the calendar itself.
  @Test("Each minute around a change belongs to the one day the calendar says", arguments: midnightChanges)
  func everyMinute(_ change: Change) throws {
    let calendar = change.calendar
    for offset in -1...1 {
      let noon = change.at(12, dayOffset: offset)
      let bounds = try #require(DayBounds(containing: noon, calendar: calendar))
      var misfiled = 0
      var minute = bounds.start.addingTimeInterval(-7200)
      while minute < bounds.end.addingTimeInterval(7200) {
        let held = minute >= bounds.start && minute < bounds.end
        if held != calendar.isDate(minute, inSameDayAs: noon) { misfiled += 1 }
        minute = minute.addingTimeInterval(60)
      }
      #expect(misfiled == 0, "\(change.zone), \(offset) days from the change")
    }
  }

  @Test("A zone that changes at 02:00 has a 23 and a 25 hour day, each from midnight to midnight")
  func ordinaryChange() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    for (month, day, hours) in [(3, 9, 23.0), (11, 2, 25.0), (7, 4, 24.0)] {
      let noon = try #require(calendar.date(from: DateComponents(year: 2025, month: month, day: day, hour: 12)))
      let bounds = try #require(DayBounds(containing: noon, calendar: calendar))
      #expect(calendar.component(.hour, from: bounds.start) == 0)
      #expect(calendar.component(.hour, from: bounds.end) == 0)
      #expect(bounds.end.timeIntervalSince(bounds.start) == hours * 3600)
    }
  }

  // MARK: - Stamps that must stay inside their day

  /// ADR-0023's stagger, on the one evening a year whose day used to be read an
  /// hour too long: three drinks spoken at 23:59:59 landed two of them on
  /// tomorrow.
  @Test("A batch logged at the end of a change day stays on it", arguments: midnightChanges)
  func batchStaysOnItsDay(_ change: Change) {
    var draft = DrinkDraft(type: .beer)
    draft.quantity = 3
    draft.loggedAt = change.at(23, 59, second: 59)
    let drinks = draft.makeLoggedDrinks(region: .unitedStates, calendar: change.calendar)
    #expect(drinks.count == 3)
    #expect(Set(drinks.map(\.loggedAt)).count == 3)
    #expect(drinks.allSatisfy { change.calendar.isDate($0.loggedAt, inSameDayAs: change.at(12)) })
  }

  @Test("The day sheet's ＋ after a change day's last second stays on that day", arguments: midnightChanges)
  func backfillStaysOnItsDay(_ change: Change) {
    let last = LoggedDrink(
      loggedAt: change.at(23, 59, second: 59), type: .beer, volumeOunces: 12, abvPercent: 5
    )
    let stamp = TrendSummary.backfillTimestamp(
      on: change.at(12), existing: [last], calendar: change.calendar, now: change.at(12, dayOffset: 30)
    )
    #expect(stamp == change.at(23, 59, second: 59))
  }
}
