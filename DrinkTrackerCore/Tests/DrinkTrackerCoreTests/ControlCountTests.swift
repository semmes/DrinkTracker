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

  @Test("A stale count asks once a day: not again the same day, again the next")
  func onceADay() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let yesterday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 22)))
    let morning = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 0, minute: 0, second: 30)))
    let noon = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12)))
    let tomorrow = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 0, minute: 1)))
    // Read yesterday, never asked: ask.
    #expect(ControlCount.needsReload(lastRead: yesterday, lastAsked: nil, now: morning, calendar: calendar))
    // Asked this morning and nothing answered: not again today.
    #expect(!ControlCount.needsReload(lastRead: yesterday, lastAsked: morning, now: noon, calendar: calendar))
    // Still unanswered the next day: ask once more.
    #expect(ControlCount.needsReload(lastRead: yesterday, lastAsked: morning, now: tomorrow, calendar: calendar))
    // Read today, whenever last asked: nothing to do.
    #expect(!ControlCount.needsReload(lastRead: noon, lastAsked: nil, now: noon, calendar: calendar))
    #expect(!ControlCount.needsReload(lastRead: morning, lastAsked: yesterday, now: noon, calendar: calendar))
    // Never read: no control to ask.
    #expect(!ControlCount.needsReload(lastRead: nil, lastAsked: nil, now: noon, calendar: calendar))
  }
}
