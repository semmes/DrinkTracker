import Foundation
import Testing

/// Two rules of the calendar's Month page, which no test bundle compiles. What
/// a drag picks is `DaySelection`'s, tested in the package.
@Suite("The calendar's month, read from its source")
struct CalendarSourceTests {
  private let path = "DrinkTracker/Features/Calendar/CalendarView.swift"

  /// Home pressed under the finger left the action bar up over a run with dead
  /// buttons: a gesture the system takes away never reaches `onEnded`.
  @Test("A drag ends however it ends, and everything that dismisses a run clears all of it")
  func dragEnds() throws {
    let code = try SourceScan.code(path)
    #expect(code.contains("@GestureState private var isSelecting = false"))
    #expect(try SourceScan.block(".updating($isSelecting)", in: code).contains("isSelecting = true"))
    let ended = try SourceScan.block(".onChange(of: isSelecting)", in: code)
    #expect(ended.contains("if !isDown { daySelection.cancelDrag() }"))

    let left = try SourceScan.block(".onDisappear", in: code)
    let unreadable = try SourceScan.block(".onChange(of: isUnreadable)", in: code)
    let shifted = try SourceScan.block("private func shiftMonth(by months: Int)", in: code)
    let switched = try SourceScan.block("private var periodBinding", in: code)
    let marked = try SourceScan.block("private func markNoDrinks(on days: [CalendarDay])", in: code)
    let bar = try SourceScan.block("private func selectionBar(for days: [CalendarDay])", in: code)
    let places: [(name: String, block: String)] = [
      ("leaving the tab", left), ("a log that stops reading", unreadable), ("another month", shifted),
      ("Month | Year", switched), ("Mark no drinks", marked), ("the close button", bar),
    ]
    for place in places {
      #expect(place.block.contains("daySelection.clear()"), "\(place.name) leaves the run behind")
    }
    // The bar is still drawn for a moment after its run has gone.
    #expect(marked.contains("guard !daySelection.isEmpty else { return }"))
    #expect(bar.contains("guard !daySelection.isEmpty else { return }"))
  }

  /// The totals read every drink in the log. Read from the grid's cells, they
  /// were read once for each of them on every step of a drag.
  @Test("The month is built once in a pass, and nothing drawn from it reads the log again")
  func builtOnce() throws {
    let code = try SourceScan.code(path)
    let body = try SourceScan.block("var body: some View", in: code)
    #expect(uses(of: "monthPageData", in: body) == 1)
    #expect(uses(of: "monthPageData", in: code) == 2, "its declaration, and the body's one use")

    let itself = try SourceScan.block("private var totalsByDay", in: code)
    let month = try SourceScan.block("private var monthPageData: MonthPageData", in: code)
    let year = try SourceScan.block("private var yearPageData: YearPageData", in: code)
    let known = [itself, month, year].reduce(1) { $0 + uses(of: "totalsByDay", in: $1) }
    #expect(uses(of: "totalsByDay", in: code) == known, "something besides the two pages' data reads the whole log")
  }

  private func uses(of name: String, in code: String) -> Int {
    code.components(separatedBy: name).count - 1
  }
}
