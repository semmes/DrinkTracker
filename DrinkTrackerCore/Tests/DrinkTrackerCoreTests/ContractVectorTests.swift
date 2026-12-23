import Foundation
import Testing

@testable import DrinkTrackerCore

/// The contract's own cases, read from the `contract/` submodule this checkout
/// pins (semmes/tallyist-product, 3.6.0): spending, the stamp a drink logged onto
/// a past day takes, and both export files, which every platform's implementation
/// must agree with, and the population table iOS bundles, which the contract
/// keeps byte for byte.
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

  private static func cases(
    _ key: String, in file: String = "vectors/spending.json"
  ) throws -> [[String: Any]] {
    let object = try JSONSerialization.jsonObject(with: try read(file))
    let vectors = try #require(object as? [String: Any])
    let all = try #require(vectors[key] as? [[String: Any]], "no \(key)")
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

  /// An instant field, `2026-09-22T23:30:00Z`.
  private static func instant(_ any: Any?) throws -> Date {
    let text = try string(any)
    return try #require(ISO8601DateFormatter().date(from: text), "\(text)")
  }

  /// A calendar in the time zone the vector names.
  private static func calendar(zone any: Any?) throws -> Calendar {
    let name = try string(any)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: name), "\(name)")
    return calendar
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

  /// Through `SpendingAverage.shown(digits:)`, the rounding the sentence on
  /// Trends prints, at the digits each case is shown with.
  @Test("Spending's average is the finished bars' mean, to the currency's digits")
  func averages() throws {
    for item in try Self.cases("average_cases") {
      let id = "\(item["id"] ?? "?")"
      let calendar = Self.calendar(firstWeekday: try #require(Self.int(item["first_weekday"])))
      let range = try Self.range(item["range"])
      let grainName = try Self.string(item["grain"])
      let grain = try #require(TrendGrain(rawValue: grainName))
      let entries = try Self.records(try #require(item["entries"] as? [[String: Any]]))
      let digits = try #require(Self.int(item["display_scale"]))
      let expected = try #require(item["expect"] as? [String: Any])
      let fold = SpendingSummary.fold(
        entries, range: range, endingOn: try Self.today(item["today"], in: calendar), calendar: calendar
      )
      let average = fold.average(currencyCode: try Self.string(item["currency"]), grain: grain)
      let want = Self.decimal(expected["average"])
      let wantCount = Self.int(expected["period_count"])
      #expect(average?.shown(digits: digits) == want, "\(id)")
      #expect(average?.periodCount == wantCount, "\(id)")
    }
  }

  // MARK: - A drink logged onto a past day

  @Test("A drink logged onto a past day is stamped when the contract says")
  func pastDayStamps() throws {
    for item in try Self.cases("backfill_cases", in: "vectors/writes.json") {
      let id = "\(item["id"] ?? "?")"
      let calendar = try Self.calendar(zone: item["zone"])
      let day = try #require(try Self.date(item["day"]).dayKey(in: calendar))
      let instants = try #require(item["drinks_at"] as? [String])
      let drinks = try instants.map { text in
        LoggedDrink.standardDrink(in: .unitedStates, at: try Self.instant(text))
      }
      let got = TrendSummary.backfillTimestamp(
        on: day, existing: drinks, calendar: calendar, now: try Self.instant(item["now"])
      )
      let want = try Self.instant(item["expect_at"])
      #expect(got == want, "\(id)")
    }
  }

  // MARK: - The export

  /// Decoded as `Double`, never through `NSNumber`: the cases are about the last
  /// bits of a binary double, such as 1.005, which is just under it.
  private struct NumberCases: Decodable {
    struct Case: Decodable {
      let id: String
      let value: Double
      let expectText: String
    }

    let numberCases: [Case]
  }

  @Test("The log file writes a number as the contract says")
  func exportNumbers() throws {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let vectors = try decoder.decode(NumberCases.self, from: try Self.read("vectors/export.json"))
    try #require(!vectors.numberCases.isEmpty)
    for item in vectors.numberCases {
      let got = LogExport.number(item.value)
      #expect(got == item.expectText, "\(item.id)")
    }
  }

  @Test("The spending file writes an amount exactly as stored")
  func exportAmounts() throws {
    for item in try Self.cases("amount_cases", in: "vectors/export.json") {
      let minorUnits = try #require((item["minor_units"] as? NSNumber)?.int64Value)
      let scale = try #require(Self.int(item["scale"]))
      let amount = try #require(MoneyAmount(minorUnits: minorUnits, scale: scale, currencyCode: "USD"))
      let want = try Self.string(item["expect_text"])
      #expect(SpendingExport.amountText(amount) == want, "\(item["id"] ?? "?")")
    }
  }

  /// The names a case gives are the app's own in English, which is what the
  /// package's strings resolve to here.
  @Test("The log file is the contract's, line for line")
  func logFile() throws {
    for item in try Self.cases("log_file_cases", in: "vectors/export.json") {
      let calendar = try Self.calendar(zone: item["zone"])
      let drinks = try #require(item["drinks"] as? [[String: Any]]).map { drink in
        let typeName = drink["type"] as? String
        let type = try typeName.map { try #require(DrinkType(rawValue: $0)) } ?? .unspecified
        return LoggedDrink(
          loggedAt: try Self.instant(drink["at"]),
          type: type,
          volumeOunces: try #require((drink["volume_oz"] as? NSNumber)?.doubleValue),
          abvPercent: try #require((drink["abv_percent"] as? NSNumber)?.doubleValue)
        )
      }
      let markers = try #require(item["no_alcohol_days"] as? [String]).map { text in
        try #require(try Self.date(text).dayKey(in: calendar))
      }
      let got = LogExport.csv(
        drinks: drinks, alcoholFreeDays: Set(markers), region: .unitedStates, calendar: calendar
      )
      let want = try #require(item["expect_lines"] as? [String])
      #expect(got == want.joined(separator: "\n") + "\n", "\(item["id"] ?? "?")")
    }
  }

  /// The entries reach the file as the repository gives them, in the order they
  /// were recorded, and one whose facts make no amount never becomes a record.
  @Test("The spending file is the contract's, line for line")
  func spendingFile() throws {
    for item in try Self.cases("spending_file_cases", in: "vectors/export.json") {
      let entries = try #require(item["entries"] as? [[String: Any]])
      let recorded = try entries
        .map { (at: try Self.instant($0["recorded_at"]), entry: $0) }
        .sorted { $0.at < $1.at }
        .map(\.entry)
        .filter { entry in
          guard let minorUnits = (entry["minor_units"] as? NSNumber)?.int64Value,
            let scale = Self.int(entry["scale"]), let code = entry["currency"] as? String
          else { return false }
          return MoneyAmount(minorUnits: minorUnits, scale: scale, currencyCode: code) != nil
        }
      let got = SpendingExport.csv(try Self.records(recorded))
      let want = try #require(item["expect_lines"] as? [String])
      #expect(got == want.joined(separator: "\n") + "\n", "\(item["id"] ?? "?")")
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
