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
}
