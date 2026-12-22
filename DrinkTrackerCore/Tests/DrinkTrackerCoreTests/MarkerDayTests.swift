import Foundation
import Testing

@testable import DrinkTrackerCore

/// Which date a no-alcohol record is about, wherever it is read (ADR-0070).
@Suite("The date of a no-alcohol record")
struct MarkerDayTests {
  private static func calendar(_ zone: String, _ identifier: Calendar.Identifier = .gregorian) -> Calendar {
    var calendar = Calendar(identifier: identifier)
    calendar.timeZone = TimeZone(identifier: zone)!
    return calendar
  }

  private static func date(_ year: Int, _ month: Int, _ day: Int) -> CalendarDate {
    CalendarDate(year: year, month: month, day: day)!
  }

  /// Winter and summer, so that every zone is met on both sides of its clocks.
  private static let dates: [CalendarDate] = [date(2026, 1, 15), date(2026, 7, 15)]

  /// Zones across the whole map, from ten hours behind UTC to thirteen ahead.
  private static let readers: [String] = [
    "Pacific/Honolulu", "America/Los_Angeles", "America/New_York", "UTC", "Europe/London",
    "Asia/Kolkata", "Asia/Tokyo", "Pacific/Auckland",
  ]

  /// The zones whose midnight belongs to another date's, by the hour.
  private static let sharingAnothersMidnight: Set<String> = [
    "Pacific/Kiritimati", "Pacific/Midway", "Pacific/Niue", "Pacific/Pago_Pago", "Pacific/Samoa", "US/Samoa",
  ]

  /// The fault: a record made in New York was nobody's midnight in London.
  @Test("A record made in any zone is read as its own date in every other", arguments: readers)
  func sameDateEverywhere(_ reader: String) throws {
    let here = Self.calendar(reader)
    var wrong: [String] = []
    for zone in TimeZone.knownTimeZoneIdentifiers where !Self.sharingAnothersMidnight.contains(zone) {
      let maker = Self.calendar(zone)
      for date in Self.dates {
        let stored = try #require(date.dayKey(in: maker))
        if MarkerDay.start(of: stored, in: here) != date.dayKey(in: here) { wrong.append("\(zone) \(date.isoString)") }
      }
    }
    #expect(wrong.isEmpty, "\(wrong)")
  }

  @Test("A record is always its own date where it was made")
  func sameDateAtHome() throws {
    var wrong: [String] = []
    for zone in TimeZone.knownTimeZoneIdentifiers {
      let home = Self.calendar(zone)
      for date in Self.dates {
        let stored = try #require(date.dayKey(in: home))
        if MarkerDay.start(of: stored, in: home) != stored { wrong.append("\(zone) \(date.isoString)") }
      }
    }
    #expect(wrong.isEmpty, "\(wrong)")
  }

  /// Written down so that it is known: nothing in the instant could say better.
  @Test("The four zones that share another date's midnight are a day out when read elsewhere", arguments: [
    ("Pacific/Kiritimati", -1), ("Pacific/Midway", 1), ("Pacific/Niue", 1), ("Pacific/Pago_Pago", 1),
  ])
  func aDayOut(_ zone: String, _ days: Int) throws {
    let london = Self.calendar("Europe/London")
    let stored = try #require(Self.date(2026, 7, 15).dayKey(in: Self.calendar(zone)))
    #expect(MarkerDay.start(of: stored, in: london) == Self.date(2026, 7, 15 + days).dayKey(in: london))
  }

  /// Santiago's clocks went forward at midnight on 7 September 2025, so that day
  /// starts at 01:00 there.
  @Test("A day with no midnight keeps its date, made there or read there")
  func midnightClockChange() throws {
    let santiago = Self.calendar("America/Santiago")
    let newYork = Self.calendar("America/New_York")
    let change = Self.date(2025, 9, 7)
    let there = try #require(change.dayKey(in: santiago))
    let elsewhere = try #require(change.dayKey(in: newYork))
    #expect(santiago.component(.hour, from: there) == 1)
    #expect(MarkerDay.start(of: there, in: newYork) == elsewhere)
    #expect(MarkerDay.start(of: elsewhere, in: santiago) == there)
    #expect(MarkerDay.start(of: there, in: santiago) == there)
  }

  @Test("The reader's calendar names the same day whichever it is", arguments: [
    Calendar.Identifier.buddhist, .japanese,
  ])
  func otherCalendars(_ identifier: Calendar.Identifier) throws {
    let tokyo = Self.calendar("Asia/Tokyo", identifier)
    let stored = try #require(Self.date(2026, 12, 23).dayKey(in: Self.calendar("America/New_York")))
    #expect(MarkerDay.start(of: stored, in: tokyo) == Self.date(2026, 12, 23).dayKey(in: tokyo))
  }

  /// What a read asks the store for before it works out any dates.
  @Test("No record lies further from its day than the reach, wherever it was made", arguments: readers)
  func reach(_ reader: String) throws {
    let here = Self.calendar(reader)
    var furthest: TimeInterval = 0
    for zone in TimeZone.knownTimeZoneIdentifiers {
      let stored = try #require(Self.date(2026, 7, 15).dayKey(in: Self.calendar(zone)))
      let day = MarkerDay.start(of: stored, in: here)
      furthest = max(furthest, abs(stored.timeIntervalSince(day)))
    }
    #expect(furthest <= MarkerDay.reach)
  }

  @Test("An instant no calendar date can name is the day it falls on here")
  func unnamed() {
    let london = Self.calendar("Europe/London")
    let instant = Date.distantPast.addingTimeInterval(12_345)
    #expect(MarkerDay.start(of: instant, in: london) == london.startOfDay(for: instant))
  }
}
