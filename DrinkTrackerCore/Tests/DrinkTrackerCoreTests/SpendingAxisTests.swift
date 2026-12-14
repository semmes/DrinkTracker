import Foundation
import Testing
@testable import DrinkTrackerCore

/// The spending chart's amount axis (Phase 3's review, 2026-12-14): every tick
/// formatted with no decimals read 0, 0.5, 1 and 1.5 as "$0, $0, $1, $2".
@Suite("Spending axis labels")
struct SpendingAxisTests {
  private let us = Locale(identifier: "en_US")

  @Test("A whole tick takes no decimals")
  func wholeTicks() {
    let zero: Double = 0
    let one: Double = 1
    let fifty: Double = 50
    #expect(SpendingAxis.label(zero, currencyCode: "USD", locale: us) == "$0")
    #expect(SpendingAxis.label(one, currencyCode: "USD", locale: us) == "$1")
    #expect(SpendingAxis.label(fifty, currencyCode: "USD", locale: us) == "$50")
  }

  @Test("A tick between whole amounts takes the currency's digits")
  func ticksBetweenWholeAmounts() {
    let half: Double = 0.5
    let oneAndHalf: Double = 1.5
    let fifth: Double = 0.2
    #expect(SpendingAxis.label(half, currencyCode: "USD", locale: us) == "$0.50")
    #expect(SpendingAxis.label(oneAndHalf, currencyCode: "USD", locale: us) == "$1.50")
    #expect(SpendingAxis.label(fifth, currencyCode: "USD", locale: us) == "$0.20")
  }

  @Test("Floating-point noise does not change a label")
  func noise() {
    let nearlyOne: Double = 1.0000000000000002
    let threeTenths: Double = 0.30000000000000004
    #expect(SpendingAxis.label(nearlyOne, currencyCode: "USD", locale: us) == "$1")
    #expect(SpendingAxis.label(threeTenths, currencyCode: "USD", locale: us) == "$0.30")
  }

  @Test("A currency's own digits, not two for every one")
  func currencyDigits() {
    let half: Double = 0.5
    let thousand: Double = 1000
    let dinar = SpendingAxis.label(half, currencyCode: "KWD", locale: us)
    #expect(dinar.hasSuffix("0.500"))
    #expect(SpendingAxis.label(thousand, currencyCode: "JPY", locale: us) == "¥1,000")
  }
}
