import Foundation
import Testing

@testable import DrinkTrackerCore

/// The run of days the calendar's press and drag picks.
@Suite("Day selection")
struct DaySelectionTests {
  private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
  }()

  private func day(_ number: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: number))!
  }

  private var december: MonthGrid {
    TrendSummary.monthGrid(containing: day(1), totalsByDay: [:], alcoholFreeDays: [], calendar: calendar)
  }

  /// Three in the afternoon of the 22nd.
  private var now: Date { day(22).addingTimeInterval(15 * 3600) }

  private func numbers(_ selection: DaySelection) -> [Int] {
    selection.days(in: december, through: now).map { calendar.component(.day, from: $0.date) }
  }

  @Test("The run follows the finger either way, and stays when it lifts")
  func dragAndRelease() {
    var selection = DaySelection()
    #expect(numbers(selection).isEmpty)
    #expect(selection.isEmpty)
    selection.drag(from: 12, to: 12)
    #expect(!selection.isEmpty)
    selection.drag(from: 12, to: 14)
    #expect(numbers(selection) == [13, 14, 15])
    selection.drag(from: 12, to: 10)
    #expect(numbers(selection) == [11, 12, 13])
    #expect(selection.current == 10)
    selection.release(in: december, through: now)
    #expect(numbers(selection) == [11, 12, 13])
    #expect(selection.current == nil)
    #expect(!selection.isEmpty)
  }

  @Test("A finger past the edge keeps the run it built, and no run holds a day to come")
  func edges() {
    var selection = DaySelection()
    selection.drag(from: 19, to: 20)
    selection.drag(from: 19, to: nil)
    #expect(numbers(selection) == [20, 21])
    selection.drag(from: 19, to: 28)
    #expect(numbers(selection) == [20, 21, 22])
  }

  /// The fault: Home pressed under the finger. No `release` comes, and the next
  /// drag used to run from the press before it.
  @Test("A drag taken away picks nothing, and the next one starts where it is pressed")
  func cancelled() {
    var selection = DaySelection()
    selection.drag(from: 2, to: 6)
    selection.cancelDrag()
    #expect(numbers(selection).isEmpty)
    #expect(selection.current == nil)

    selection.drag(from: 14, to: 15)
    #expect(numbers(selection) == [15, 16])
  }

  @Test("A drag that picks nothing, or is taken away, leaves the run before it")
  func earlierRunSurvives() {
    var selection = DaySelection()
    selection.drag(from: 0, to: 1)
    selection.release(in: december, through: now)

    // From a blank before the 1st, onto the month.
    selection.drag(from: nil, to: 4)
    #expect(numbers(selection) == [1, 2])
    selection.release(in: december, through: now)
    #expect(numbers(selection) == [1, 2])

    selection.drag(from: 7, to: 9)
    selection.cancelDrag()
    #expect(numbers(selection) == [1, 2])

    // Days to come alone are no run either.
    selection.drag(from: 26, to: 28)
    #expect(numbers(selection).isEmpty)
    selection.release(in: december, through: now)
    #expect(numbers(selection) == [1, 2])
  }

  @Test("Ending a drag twice, as a lift and the gesture's own reset do, loses nothing")
  func releaseThenReset() {
    var selection = DaySelection()
    selection.drag(from: 12, to: 14)
    selection.release(in: december, through: now)
    selection.cancelDrag()
    #expect(numbers(selection) == [13, 14, 15])
  }

  @Test("Clearing drops the run, and one still under the finger")
  func cleared() {
    var selection = DaySelection()
    selection.drag(from: 12, to: 14)
    selection.release(in: december, through: now)
    selection.clear()
    #expect(numbers(selection).isEmpty)
    #expect(selection.isEmpty)
    selection.drag(from: 3, to: 5)
    selection.clear()
    #expect(numbers(selection).isEmpty)
  }
}
