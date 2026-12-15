import Foundation
import Testing

@testable import DrinkTrackerCore

/// Tier 1 — the export's spending file (the spending plan's decision 9).
@Suite("Spending export")
struct SpendingExportTests {

  @Test("The header is the four machine-readable columns, never localized")
  func header() {
    let expected = "date,amount,currency,place"
    #expect(SpendingExport.header == expected)
    let empty: [SpendingRecord] = []
    #expect(SpendingExport.csv(empty) == "date,amount,currency,place\n")
  }

  @Test("Amounts are written exactly as stored, at their own scale")
  func amountsAreExact() throws {
    let cases: [(units: Int64, scale: Int, code: String, text: String)] = [
      (2_400, 2, "USD", "24.00"),
      (1_250, 2, "EUR", "12.50"),
      (5, 2, "USD", "0.05"),
      (1_250, 0, "JPY", "1250"),
      (1_250, 3, "KWD", "1.250"),
      (7, 4, "CLF", "0.0007"),
      (9_007_199_254_740_993, 0, "JPY", "9007199254740993"),
      (Int64.max, 4, "CLF", "922337203685477.5807"),
    ]
    for item in cases {
      let amount = try #require(MoneyAmount(minorUnits: item.units, scale: item.scale, currencyCode: item.code))
      #expect(SpendingExport.amountText(amount) == item.text)
    }
  }

  @Test("Each row is the ISO date, the amount, the code and the place's raw value")
  func rows() throws {
    let day = try #require(CalendarDate(year: 2026, month: 1, day: 5))
    let dollars = try #require(MoneyAmount(minorUnits: 2_400, scale: 2, currencyCode: "usd"))
    let yen = try #require(MoneyAmount(minorUnits: 3_000, scale: 0, currencyCode: "JPY"))
    let records = [
      SpendingRecord(date: day, amount: dollars, place: .out),
      SpendingRecord(date: day, amount: dollars, place: .home),
      SpendingRecord(date: day, amount: yen),
    ]
    let expected = """
      date,amount,currency,place
      2026-01-05,24.00,USD,out
      2026-01-05,24.00,USD,home
      2026-01-05,3000,JPY,

      """
    #expect(SpendingExport.csv(records) == expected)
  }

  @Test("Rows run oldest date first, and a date's entries keep the order given")
  func order() throws {
    let early = try #require(CalendarDate(year: 2025, month: 12, day: 31))
    let late = try #require(CalendarDate(year: 2026, month: 1, day: 1))
    func amount(_ units: Int64) throws -> MoneyAmount {
      try #require(MoneyAmount(minorUnits: units, scale: 2, currencyCode: "USD"))
    }
    let records = [
      SpendingRecord(date: late, amount: try amount(100)),
      SpendingRecord(date: early, amount: try amount(200)),
      SpendingRecord(date: late, amount: try amount(300)),
      SpendingRecord(date: early, amount: try amount(400)),
    ]
    let expected = """
      date,amount,currency,place
      2025-12-31,2.00,USD,
      2025-12-31,4.00,USD,
      2026-01-01,1.00,USD,
      2026-01-01,3.00,USD,

      """
    #expect(SpendingExport.csv(records) == expected)
  }
}
