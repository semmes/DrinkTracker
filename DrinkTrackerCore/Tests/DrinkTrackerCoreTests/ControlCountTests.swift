import Foundation
import Testing

@testable import DrinkTrackerCore

/// ADR-0063's amendment, pinned: the control draws today's count as a
/// numbered drop, the plain drop when there is nothing to count or the count
/// could not be read, and "9+" above the cap.
@Suite("Control count")
struct ControlCountTests {
  @Test("No count, or none today, draws the plain drop")
  func plainDrop() {
    #expect(ControlCount.symbolName(for: nil) == DrinkType.Symbol.standard)
    #expect(ControlCount.symbolName(for: 0) == DrinkType.Symbol.standard)
    #expect(ControlCount.symbolName(for: -3) == DrinkType.Symbol.standard)
  }

  @Test("One to the cap draws its own number")
  func numbered() {
    for count in 1...ControlCount.maximumShown {
      #expect(ControlCount.symbolName(for: count) == "tally.control.\(count)")
    }
  }

  @Test("Above the cap draws the cap and a plus")
  func capped() {
    let cap = ControlCount.maximumShown
    let plus = "tally.control.\(cap)plus"
    #expect(ControlCount.symbolName(for: cap + 1) == plus)
    #expect(ControlCount.symbolName(for: 100) == plus)
    #expect(ControlCount.symbolName(for: Int.max) == plus)
  }

  @Test("Every symbol a count can name is in the list the catalog is checked against")
  func everyNameIsListed() {
    let listed = Set(ControlCount.allSymbols)
    #expect(listed.count == ControlCount.maximumShown + 1)
    for count in 1...(ControlCount.maximumShown + 5) {
      #expect(listed.contains(ControlCount.symbolName(for: count)))
    }
  }

  @Test("A count read on an earlier day is stale; one read today, or never, is not")
  func staleness() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let read = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 23, minute: 59)))
    let laterToday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 23, minute: 59, second: 59)))
    let afterMidnight = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 0, minute: 0, second: 1)))
    #expect(!ControlCount.isStale(lastRead: read, now: laterToday, calendar: calendar))
    #expect(ControlCount.isStale(lastRead: read, now: afterMidnight, calendar: calendar))
    #expect(!ControlCount.isStale(lastRead: nil, now: afterMidnight, calendar: calendar))
  }

  @Test("A stale count is asked for again an hour after an unanswered ask, and not before")
  func askAgainHourly() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let lateYesterday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 23, minute: 59)))
    let midnight = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 0, minute: 0, second: 30)))
    let halfPast = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 0, minute: 30)))
    let anHourOn = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 1, minute: 0, second: 30)))
    let noon = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12)))
    let laterNoon = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12, minute: 30)))
    // Read yesterday, never asked: ask.
    #expect(ControlCount.needsReload(lastRead: lateYesterday, lastAsked: nil, now: midnight, calendar: calendar))
    // Asked at midnight, nothing answered: not again within the hour...
    #expect(!ControlCount.needsReload(lastRead: lateYesterday, lastAsked: midnight, now: halfPast, calendar: calendar))
    // ...and again once it has passed.
    #expect(ControlCount.needsReload(lastRead: lateYesterday, lastAsked: midnight, now: anHourOn, calendar: calendar))
    // Asked a minute before midnight, so on an earlier day: ask.
    #expect(ControlCount.needsReload(lastRead: lateYesterday, lastAsked: lateYesterday, now: midnight, calendar: calendar))
    // An ask dated after now, by a clock change, counts as none.
    #expect(ControlCount.needsReload(lastRead: lateYesterday, lastAsked: laterNoon, now: noon, calendar: calendar))
    // Read today, whenever last asked: nothing to do.
    #expect(!ControlCount.needsReload(lastRead: noon, lastAsked: nil, now: noon, calendar: calendar))
    #expect(!ControlCount.needsReload(lastRead: midnight, lastAsked: lateYesterday, now: noon, calendar: calendar))
    // Never read: no control to ask.
    #expect(!ControlCount.needsReload(lastRead: nil, lastAsked: nil, now: noon, calendar: calendar))
    #expect(ControlCount.staleRetryInterval == 3600)
  }
}
