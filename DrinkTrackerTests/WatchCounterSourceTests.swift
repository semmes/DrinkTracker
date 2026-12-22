import Foundation
import Testing

/// What the watch's counter must keep doing, read from its source: no test
/// bundle compiles the watch app, so its rules are held the way
/// `WidgetIntentTests` holds the widgets'.
@Suite("The watch's counter, from its source")
struct WatchCounterSourceTests {
  /// A marker and a drink can share a day while two devices' writes merge. The
  /// rule that the drink wins is `DayIntensity.bucket`'s, pinned in the core
  /// package, so the counter must ask the band and never the marker.
  @Test("The marked day is drawn from the band, and the marker feeds only the band")
  func markedDayComesFromTheBand() throws {
    let source = try SourceScan.code("DrinkTrackerWatch/CounterView.swift")
    #expect(source.contains("} else if band == .alcoholFree {\n          markedState"))
    let marker = try Regex(#"\bisTodayMarked\b"#).wordBoundaryKind(.simple)
    let uses: Int = source.matches(of: marker).count
    // Its declaration, and `band`.
    #expect(uses == 2)
    #expect(source.contains("isMarkedAlcoholFree: isTodayMarked,"))
  }

  /// A touch opens the type picker by holding ＋. To VoiceOver the row is one
  /// element with no ＋ in it, so until this had a name the picker could not be
  /// reached at all.
  @Test("VoiceOver can open the type picker from the counter, while the day can be read")
  func typePickerHasAName() throws {
    let source = try SourceScan.code("DrinkTrackerWatch/CounterView.swift")
    let row = try SourceScan.block("private func counterRow(_ metrics: CounterMetrics)", in: source)
    #expect(row.contains(".accessibilityElement(children: .ignore)"))
    let actions = try SourceScan.block(".accessibilityActions {", in: row)
    #expect(actions.contains("if !isTodayUnreadable {"))
    #expect(actions.contains(#"Button("Add drink type") { showsPicker = true }"#))
    // The phone's words for the same question.
    #expect(try SourceScan.code("DrinkTracker/Features/Today/TodayView.swift").contains(#"Text("Add drink type")"#))
  }
}
