import Foundation
import Testing

@testable import DrinkTrackerCore

@Suite("How far back a card's readings go")
struct SharedSpanTests {
  private static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
  }()

  private static func at(_ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
  }

  /// Thirteen weeks to the last day of the year.
  private static let window = DateInterval(start: at(10, 2), end: at(12, 31))

  private func span(_ limits: Date?...) -> SharedSpan {
    SharedSpan(limits: limits, window: Self.window, calendar: Self.calendar)
  }

  @Test("Everything shared names the range")
  func everythingShared() {
    let shared = span(nil, nil)
    #expect(shared.since == nil)
    #expect(!shared.differs)
  }

  @Test("A limit names its own day, though the readings start partway through it")
  func recentOnly() {
    let shared = span(Self.at(12, 1, 13))
    #expect(shared.since == Self.at(12, 1))
    #expect(!shared.differs)
  }

  @Test("A limit older than the range, or on its first day, changes nothing")
  func olderThanTheRange() {
    for limit in [Self.at(9, 20, 9), Self.at(10, 2, 13)] {
      let shared = span(limit, nil)
      #expect(shared.since == nil)
      #expect(!shared.differs)
    }
  }

  @Test("One kind shared in full keeps the range's name, and the note says the rest differ")
  func oneInFull() {
    let shared = span(nil, Self.at(12, 1, 13))
    #expect(shared.since == nil)
    #expect(shared.differs)
  }

  @Test("Every kind limited, by different days, names the earliest")
  func limitedByDifferentDays() {
    let shared = span(Self.at(12, 1, 13), Self.at(11, 3, 8))
    #expect(shared.since == Self.at(11, 3))
    #expect(shared.differs)
  }

  @Test("Limited on one day at different times is one day")
  func limitedOnOneDay() {
    let shared = span(Self.at(12, 1, 13), Self.at(12, 1, 20))
    #expect(shared.since == Self.at(12, 1))
    #expect(!shared.differs)
  }

  /// Far enough from both the machine's own zone and CI's that borrowing
  /// either would name another day.
  @Test("The day is the reader's, wherever the tests run", arguments: ["Pacific/Auckland", "Pacific/Honolulu"])
  func theReadersDay(zone: String) throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: zone))
    func at(_ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
      calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }
    let window = DateInterval(start: at(10, 2), end: at(12, 31))
    for hour in [1, 12, 23] {
      let shared = SharedSpan(limits: [at(12, 1, hour)], window: window, calendar: calendar)
      #expect(shared.since == at(12, 1))
    }
  }

  @Test("A card with nothing on it names the range")
  func nothingRead() {
    let shared = span()
    #expect(shared.since == nil)
    #expect(!shared.differs)
  }
}
