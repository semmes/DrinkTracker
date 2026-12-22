import Foundation
import Testing

@testable import DrinkTrackerCore

@Suite("Log export")
struct LogExportTests {

  /// UTC and Gregorian, so the expected strings don't depend on the machine
  /// running the tests.
  private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
  }

  private func date(_ y: Int, _ mo: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
  }

  @Test("A logged drink renders its physical facts and the current-region total")
  func loggedDrinkRow() {
    let csv = LogExport.csv(
      drinks: [
        LoggedDrink(loggedAt: date(2026, 8, 25, 19, 42), type: .beer, volumeOunces: 12, abvPercent: 5)
      ],
      alcoholFreeDays: [],
      region: .unitedStates,
      calendar: calendar
    )
    #expect(csv == """
    date,time,entry,volume_oz,abv_percent,standard_drinks,unit,source
    2026-08-25,19:42,Beer,12,5,1,US standard drink,Tallyist

    """)
  }

  /// A cocktail's size and strength columns are the whole drink's volume and
  /// its mixed strength (ADR-0037) — the two facts the row holds, in the same
  /// shape as every other typed drink, which is why the Export footnote needs
  /// no per-type clause — and the total is exactly one US standard drink at
  /// the defaults, ADR-0005's one-drink rule made checkable in the file itself.
  @Test("A cocktail exports the whole drink's facts and one standard drink at its defaults")
  func cocktailRow() {
    let csv = LogExport.csv(
      drinks: [
        LoggedDrink(loggedAt: date(2026, 9, 7, 21, 0), type: .cocktail, volumeOunces: 4, abvPercent: 15)
      ],
      alcoholFreeDays: [],
      region: .unitedStates,
      calendar: calendar
    )
    #expect(csv.contains("2026-09-07,21:00,Cocktail,4,15,1,US standard drink,Tallyist"))
  }

  @Test("The standard_drinks column follows the current region, not the entry's")
  func regionIsALens() {
    // Logged under the US lens; exported under the UK one. A 12oz 5% beer is
    // 1.0 US standard drinks but ~1.75 UK units (14g of alcohol over 8g).
    let drink = LoggedDrink(
      loggedAt: date(2026, 8, 25, 19, 42), type: .beer,
      volumeOunces: 12, abvPercent: 5, region: .unitedStates
    )
    let csv = LogExport.csv(
      drinks: [drink], alcoholFreeDays: [], region: .unitedKingdom, calendar: calendar
    )
    let expected = LogExport.number(drink.standardDrinks(in: .unitedKingdom))
    #expect(csv.contains("Beer,12,5,\(expected),UK unit,Tallyist"))
    #expect(expected == "1.75")
  }

  @Test("An imported drink exports its count and nothing invented")
  func importedDrinkRow() {
    let csv = LogExport.csv(
      drinks: [
        .importedFromHealth(sampleID: UUID(), count: 2, loggedAt: date(2026, 8, 24, 21, 0))
      ],
      alcoholFreeDays: [],
      region: .unitedStates,
      calendar: calendar
    )
    // Volume and ABV stay empty — zero would read as a measurement.
    #expect(csv.contains("2026-08-24,21:00,Imported drink,,,2,US standard drink,Apple Health"))
    // The count is the same number under any lens (ADR-0014).
    let uk = LogExport.csv(
      drinks: [
        .importedFromHealth(sampleID: UUID(), count: 2, loggedAt: date(2026, 8, 24, 21, 0))
      ],
      alcoholFreeDays: [],
      region: .unitedKingdom,
      calendar: calendar
    )
    #expect(uk.contains("Imported drink,,,2,UK unit,Apple Health"))
  }

  @Test("Alcohol-free days appear as recorded facts, in timeline order")
  func alcoholFreeDayRow() {
    let csv = LogExport.csv(
      drinks: [
        LoggedDrink(loggedAt: date(2026, 8, 23, 18, 5), type: .wine, volumeOunces: 5, abvPercent: 12),
        LoggedDrink(loggedAt: date(2026, 8, 25, 20, 30), type: .spirit, volumeOunces: 1.5, abvPercent: 40),
      ],
      alcoholFreeDays: [date(2026, 8, 24)],
      region: .unitedStates,
      calendar: calendar
    )
    let lines = csv.split(separator: "\n").map(String.init)
    #expect(lines.count == 4)
    #expect(lines[1].hasPrefix("2026-08-23,18:05,Wine"))
    #expect(lines[2] == "2026-08-24,,No alcohol recorded,,,0,US standard drink,Tallyist")
    #expect(lines[3].hasPrefix("2026-08-25,20:30,Spirit"))
  }

  /// ADR-0025: the marker's provenance rides in the source column, the same
  /// column that already tells an imported drink from a logged one.
  @Test("A no-alcohol day mirrored from Health names Health as its source")
  func healthAlcoholFreeDayRow() {
    let csv = LogExport.csv(
      drinks: [],
      alcoholFreeDays: [date(2026, 8, 24)],
      alcoholFreeDaysFromHealth: [date(2026, 8, 25)],
      region: .unitedStates,
      calendar: calendar
    )
    let lines = csv.split(separator: "\n").map(String.init)
    #expect(lines.count == 3)
    #expect(lines[1] == "2026-08-24,,No alcohol recorded,,,0,US standard drink,Tallyist")
    #expect(lines[2] == "2026-08-25,,No alcohol recorded,,,0,US standard drink,Apple Health")
  }

  @Test("A day in both marker sets prints once, as Apple Health's — the screen's precedence")
  func overlappingMarkerSetsPrintOnce() {
    let csv = LogExport.csv(
      drinks: [],
      alcoholFreeDays: [date(2026, 8, 24)],
      alcoholFreeDaysFromHealth: [date(2026, 8, 24)],
      region: .unitedStates,
      calendar: calendar
    )
    let lines = csv.split(separator: "\n").map(String.init)
    #expect(lines.count == 2)
    #expect(lines[1].hasSuffix(",Apple Health"))
  }

  /// Two devices can write a drink and a marker for one day before CloudKit
  /// merges. Every screen shows the drink; the file showed both, a row saying
  /// "No alcohol recorded" beside the day's beer.
  @Test("A marker on a day that has drinks is not printed, whoever recorded it")
  func contradictedMarkersAreLeftOut() {
    let csv = LogExport.csv(
      drinks: [
        LoggedDrink(loggedAt: date(2026, 8, 24, 21, 0), type: .beer, volumeOunces: 12, abvPercent: 5),
        .importedFromHealth(sampleID: UUID(), count: 1, loggedAt: date(2026, 8, 25, 20, 0)),
      ],
      alcoholFreeDays: [date(2026, 8, 24), date(2026, 8, 26)],
      alcoholFreeDaysFromHealth: [date(2026, 8, 25)],
      region: .unitedStates,
      calendar: calendar
    )
    let lines = csv.split(separator: "\n").map(String.init)
    #expect(lines.count == 4)
    #expect(lines[1].hasPrefix("2026-08-24,21:00,Beer"))
    #expect(lines[2].hasPrefix("2026-08-25,20:00,Imported drink"))
    #expect(lines[3] == "2026-08-26,,No alcohol recorded,,,0,US standard drink,Tallyist")
  }

  /// The file is data, and both exports' names are dated with `dayString`. iOS
  /// offers the Buddhist and Japanese calendars beside the Gregorian, and each
  /// numbered the year its own way: 2569 and 0008 for 2026.
  @Test("Dates are Gregorian whichever calendar the device uses", arguments: [
    Calendar.Identifier.gregorian, .buddhist, .japanese,
  ])
  func datesAreGregorian(_ identifier: Calendar.Identifier) throws {
    var device = Calendar(identifier: identifier)
    device.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
    // 23:30 on the 23rd in Tokyo, which is the 23rd at 14:30 in UTC.
    let evening = date(2026, 12, 23, 14, 30)
    #expect(LogExport.dayString(evening, calendar: device) == "2026-12-23")

    let csv = LogExport.csv(
      drinks: [LoggedDrink(loggedAt: evening, type: .beer, volumeOunces: 12, abvPercent: 5)],
      alcoholFreeDays: [device.startOfDay(for: date(2026, 12, 22, 3, 0))],
      region: .unitedStates,
      calendar: device
    )
    let lines = csv.split(separator: "\n").map(String.init)
    #expect(lines[1].hasPrefix("2026-12-22,,No alcohol recorded"))
    #expect(lines[2].hasPrefix("2026-12-23,23:30,Beer"))
  }

  @Test("Drinks come out oldest first regardless of input order")
  func chronologicalOrder() {
    let csv = LogExport.csv(
      drinks: [
        LoggedDrink(loggedAt: date(2026, 8, 25, 22, 0), type: .beer, volumeOunces: 12, abvPercent: 5),
        LoggedDrink(loggedAt: date(2026, 8, 25, 9, 0), type: .beer, volumeOunces: 12, abvPercent: 5),
        LoggedDrink(loggedAt: date(2026, 8, 20, 12, 0), type: .beer, volumeOunces: 12, abvPercent: 5),
      ],
      alcoholFreeDays: [],
      region: .unitedStates,
      calendar: calendar
    )
    let times = csv.split(separator: "\n").dropFirst().map { $0.split(separator: ",")[1] }
    #expect(times == ["12:00", "09:00", "22:00"])
  }

  @Test("Number formatting trims without losing the app's totals")
  func numberFormatting() {
    #expect(LogExport.number(12) == "12")
    #expect(LogExport.number(5.0) == "5")
    #expect(LogExport.number(1.3) == "1.3")
    #expect(LogExport.number(1.25) == "1.25")
    #expect(LogExport.number(1.333333) == "1.33")
  }

  @Test("Fields with commas or quotes stay one column")
  func csvEscaping() {
    #expect(LogExport.escaped("Beer") == "Beer")
    #expect(LogExport.escaped("a, b") == "\"a, b\"")
    #expect(LogExport.escaped("say \"when\"") == "\"say \"\"when\"\"\"")
  }

  @Test("An empty log is a header and nothing else")
  func emptyLog() {
    let csv = LogExport.csv(
      drinks: [], alcoholFreeDays: [], region: .unitedStates, calendar: calendar
    )
    #expect(csv == LogExport.header + "\n")
  }
}
