import Foundation
import Testing

@testable import DrinkTrackerCore

/// The contract's own cases, read from the `contract/` submodule this checkout
/// pins (semmes/tallyist-product, 3.2.1): the spending vectors every platform's
/// implementation must agree with, and the population table iOS bundles, which
/// the contract keeps byte for byte.
///
/// The files are read where the checkout keeps them, up from `#filePath`, never
/// copied into the package: a copy would pass against itself while the contract
/// moved on. CI checks the submodule out for this job; a checkout without it
/// fails here and says so.
@Suite("The contract's cases")
struct ContractVectorTests {

  /// `…/DrinkTrackerCore/Tests/DrinkTrackerCoreTests/<this file>` up to the
  /// repository, then into the submodule.
  private static let contract = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("contract")

  private static func read(_ path: String) throws -> Data {
    let url = contract.appendingPathComponent(path)
    let present = FileManager.default.fileExists(atPath: url.path)
    try #require(present, "\(path) is missing: `contract/` is not checked out (git submodule update --init)")
    return try Data(contentsOf: url)
  }

  private static func spending() throws -> [String: Any] {
    let object = try JSONSerialization.jsonObject(with: try read("vectors/spending.json"))
    return try #require(object as? [String: Any])
  }

  private static func cases(_ key: String) throws -> [[String: Any]] {
    let all = try #require(try spending()[key] as? [[String: Any]], "no \(key)")
    try #require(!all.isEmpty, "\(key) is empty")
    return all
  }

  private static func calendar(firstWeekday: Int) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    calendar.firstWeekday = firstWeekday
    return calendar
  }

  /// Values are decimal strings, compared by value; an absent figure is null.
  private static func decimal(_ any: Any?) -> Decimal? {
    guard let text = any as? String else { return nil }
    return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
  }

  private static func int(_ any: Any?) -> Int? { (any as? NSNumber)?.intValue }

  /// A field that must be text: one `#require` each, never nested.
  private static func string(_ any: Any?) throws -> String {
    try #require(any as? String)
  }

  /// A date field, read strictly.
  private static func date(_ any: Any?) throws -> CalendarDate {
    let text = try string(any)
    return try #require(CalendarDate(isoString: text))
  }

  private static func range(_ any: Any?) throws -> TrendRange {
    let text = try string(any)
    return try #require(TrendRange(rawValue: text))
  }

  private static func records(_ raw: [[String: Any]]) throws -> [SpendingRecord] {
    try raw.map { entry in
      let minorUnits = try #require((entry["minor_units"] as? NSNumber)?.int64Value)
      let scale = try #require(int(entry["scale"]))
      let code = try #require(entry["currency"] as? String)
      let amount = try #require(MoneyAmount(minorUnits: minorUnits, scale: scale, currencyCode: code))
      let date = try Self.date(entry["date"])
      let place = (entry["place"] as? String).flatMap(SpendingPlace.init(rawValue:))
      return SpendingRecord(date: date, amount: amount, place: place)
    }
  }

  private static func checkTotals(_ id: String, _ expected: [[String: Any]], _ got: [SpendingTotal]) {
    let expectedCodes = expected.compactMap { $0["currency"] as? String }
    let gotCodes = got.map(\.currencyCode)
    #expect(expectedCodes == gotCodes, "\(id)")
    for (want, total) in zip(expected, got) {
      let wantTotal = decimal(want["total"])
      let wantCount = int(want["entry_count"])
      let wantOut = decimal(want["out"])
      let wantHome = decimal(want["home"])
      let wantUntagged = decimal(want["untagged"])
      #expect(wantTotal == total.total, "\(id) total")
      #expect(wantCount == total.entryCount, "\(id) entries")
      #expect(wantOut == total.out, "\(id) out")
      #expect(wantHome == total.home, "\(id) home")
      #expect(wantUntagged == total.untagged, "\(id) untagged")
    }
  }

  /// Noon on a vector's `today`, in the calendar the vector names.
  private static func today(_ text: Any?, in calendar: Calendar) throws -> Date {
    let key = try #require(try date(text).dayKey(in: calendar))
    return key.addingTimeInterval(12 * 3600)
  }

  // MARK: - Spending

  @Test("A typed amount parses as the contract says, or not at all")
  func parse() throws {
    for item in try Self.cases("parse_cases") {
      let expected = (item["expect_minor_units"] as? NSNumber)?.int64Value
      let text = try #require(item["text"] as? String)
      let separator = try #require(item["separator"] as? String)
      let scale = try #require(Self.int(item["scale"]))
      let got = AmountParser.minorUnits(from: text, decimalSeparator: separator, scale: scale)
      #expect(got == expected, "\(item["id"] ?? "?")")
    }
  }

  @Test("A stored date is valid exactly when the contract says")
  func dates() throws {
    for item in try Self.cases("date_cases") {
      let text = try #require(item["text"] as? String)
      let valid = try #require(item["expect_valid"] as? Bool)
      let parsed = CalendarDate(isoString: text) != nil
      #expect(parsed == valid, "\(item["id"] ?? "?")")
    }
  }

  @Test("An amount is valid, and worth, what the contract says")
  func amounts() throws {
    for item in try Self.cases("amount_cases") {
      let id = "\(item["id"] ?? "?")"
      let expected = try #require(item["expect"] as? [String: Any])
      let valid = try #require(expected["valid"] as? Bool)
      let minorUnits = try #require((item["minor_units"] as? NSNumber)?.int64Value)
      let scale = try #require(Self.int(item["scale"]))
      let code = try #require(item["currency"] as? String)
      let amount = MoneyAmount(minorUnits: minorUnits, scale: scale, currencyCode: code)
      let isValid = amount != nil
      #expect(isValid == valid, "\(id)")
      if let amount, valid {
        let wantCode = expected["currency"] as? String
        let wantValue = Self.decimal(expected["value"])
        #expect(amount.currencyCode == wantCode, "\(id)")
        #expect(amount.value == wantValue, "\(id)")
      }
    }
  }

  @Test("Totals are per currency, exact, and never a zero for nothing")
  func totals() throws {
    for item in try Self.cases("total_cases") {
      let id = "\(item["id"] ?? "?")"
      let entries = try Self.records(try #require(item["entries"] as? [[String: Any]]))
      let expected = try #require(item["expect"] as? [[String: Any]])
      Self.checkTotals(id, expected, SpendingSummary.totals(of: entries))
    }
  }

  @Test("The Trends window starts at spending's own first entry")
  func windows() throws {
    for item in try Self.cases("window_cases") {
      let id = "\(item["id"] ?? "?")"
      let calendar = Self.calendar(firstWeekday: try #require(Self.int(item["first_weekday"])))
      let range = try Self.range(item["range"])
      let entries = try Self.records(try #require(item["entries"] as? [[String: Any]]))
      let expected = try #require(item["expect"] as? [String: Any])
      let fold = SpendingSummary.fold(
        entries, range: range, endingOn: try Self.today(item["today"], in: calendar), calendar: calendar
      )
      let firstDay = try Self.date(expected["window_first_day"])
      let wantDays = Self.int(expected["window_days"])
      let wantClipped = expected["clipped"] as? Bool
      #expect(fold.window.firstDay == firstDay.dayKey(in: calendar), "\(id)")
      #expect(fold.window.dayCount == wantDays, "\(id)")
      #expect(fold.window.isClipped == wantClipped, "\(id)")
      Self.checkTotals(id, try #require(expected["totals"] as? [[String: Any]]), fold.totals)
    }
  }

  @Test("A bar is drawn only where something was recorded")
  func bars() throws {
    for item in try Self.cases("bar_cases") {
      let id = "\(item["id"] ?? "?")"
      let calendar = Self.calendar(firstWeekday: try #require(Self.int(item["first_weekday"])))
      let range = try Self.range(item["range"])
      let grainName = try Self.string(item["grain"])
      let grain = try #require(TrendGrain(rawValue: grainName))
      let entries = try Self.records(try #require(item["entries"] as? [[String: Any]]))
      let expected = try #require(item["expect"] as? [String: Any])
      let fold = SpendingSummary.fold(
        entries, range: range, endingOn: try Self.today(item["today"], in: calendar), calendar: calendar
      )
      let bars = fold.bars(currencyCode: try Self.string(item["currency"]), grain: grain)
      func key(_ any: Any?) throws -> Date? {
        try Self.date(any).dayKey(in: calendar)
      }
      let wantCount = Self.int(expected["bar_count"])
      let wantFirst = try key(expected["first_start"])
      let wantLast = try key(expected["last_start"])
      #expect(bars.count == wantCount, "\(id)")
      #expect(bars.first?.start == wantFirst, "\(id)")
      #expect(bars.last?.start == wantLast, "\(id)")
      var want: [Date: Decimal] = [:]
      for (day, value) in try #require(expected["totals"] as? [String: String]) {
        if let start = try key(day) { want[start] = Self.decimal(value) }
      }
      var got: [Date: Decimal] = [:]
      for bar in bars { if let total = bar.total { got[bar.start] = total } }
      #expect(got == want, "\(id)")
    }
  }

  // MARK: - The population table

  /// The contract keeps the table iOS bundles byte for byte, the survey's men's
  /// and women's columns included (contract 3.2.0, iOS ADR-0039).
  @Test("The bundled population table is the contract's, byte for byte")
  func populationTable() throws {
    let contract = try Self.read("platform/population-reference.json")
    let bundled = try #require(Bundle.module.url(forResource: "us-population-reference", withExtension: "json"))
    let app = try Data(contentsOf: bundled)
    #expect(app == contract)
  }
}
