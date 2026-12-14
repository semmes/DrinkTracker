import Foundation
import Testing
@testable import DrinkTrackerCore

/// The spending sheet's quick amounts, only in a currency where $5 to $100 is
/// the right money (ADR-0067's amendment of 2026-12-14).
@Suite("Quick amounts")
struct QuickAmountsTests {
  @Test("The chips and the currencies they are offered in are the decided ones")
  func decidedLists() {
    let units: [Int64] = [5, 10, 20, 40, 60, 80, 100]
    let currencies: Set<String> = [
      "USD", "EUR", "GBP", "CAD", "AUD", "NZD", "CHF", "SGD",
      "BSD", "BMD", "PAB", "GIP", "FKP", "SHP", "BND",
      "KYD", "JOD", "AZN", "XCG", "AWG", "BZD", "BBD",
    ]
    #expect(QuickAmounts.wholeUnits == units)
    #expect(QuickAmounts.currencies == currencies)
  }

  @Test("Offered in the currencies the answer named, and not where the chips are the wrong money")
  func offeredOrNot() {
    let named = ["USD", "EUR", "GBP", "CAD", "AUD", "NZD", "CHF"]
    for code in named {
      #expect(QuickAmounts.areOffered(in: code), "\(code)")
    }
    let wrongScale = [
      "JPY", "KRW", "INR", "HUF", "IDR", "SEK", "NOK", "DKK", "MXN", "BRL", "ZAR",
      "KWD", "BHD", "OMR", "XCD", "FJD", "CNY", "HKD", "TWD", "THB", "ISK", "PLN",
    ]
    for code in wrongScale {
      #expect(!QuickAmounts.areOffered(in: code), "\(code)")
    }
  }

  @Test("A code is read as the domain reads one: any case and spaces around it, three letters or nothing")
  func codeForms() {
    #expect(QuickAmounts.areOffered(in: "usd"))
    #expect(QuickAmounts.areOffered(in: " eur "))
    #expect(!QuickAmounts.areOffered(in: "US"))
    #expect(!QuickAmounts.areOffered(in: ""))
    #expect(!QuickAmounts.areOffered(in: "US1"))
    #expect(QuickAmounts.amounts(in: "US").isEmpty)
  }

  @Test("The chips are 5 to 100 whole units, at the currency's scale")
  func dollarChips() {
    let expectedUnits: [Int64] = [500, 1_000, 2_000, 4_000, 6_000, 8_000, 10_000]
    let chips = QuickAmounts.amounts(in: "USD")
    #expect(chips.map(\.minorUnits) == expectedUnits)
    #expect(chips.allSatisfy { $0.scale == 2 && $0.currencyCode == "USD" })
  }

  @Test("Every offered currency gives seven chips at the scale a new amount in it takes")
  func everyCurrency() throws {
    for code in QuickAmounts.currencies {
      #expect(MoneyAmount.normalizedCode(code) == code, "\(code)")
      let scale = try #require(CurrencyDigits.digits(for: code), "\(code)")
      let chips = QuickAmounts.amounts(in: code)
      #expect(chips.count == QuickAmounts.wholeUnits.count, "\(code)")
      for (chip, whole) in zip(chips, QuickAmounts.wholeUnits) {
        #expect(chip.scale == scale, "\(code)")
        #expect(chip.value == Decimal(whole), "\(code) \(whole)")
      }
    }
  }

  @Test("No chips where they are not offered, and no chip from a count too large")
  func noChips() {
    #expect(QuickAmounts.amounts(in: "JPY").isEmpty)
    #expect(QuickAmounts.amounts(in: "KWD").isEmpty)
    let tooLarge: Int64 = .max
    #expect(QuickAmounts.amount(tooLarge, in: "USD") == nil)
  }
}

/// The currency list for one spending entry (ADR-0067's amendment of
/// 2026-12-14). Names come from a fixed table, never the platform's, so the
/// order tested is the same on every OS.
@Suite("Currency choices")
struct CurrencyChoicesTests {
  private static let table: [String: String] = [
    "USD": "US Dollar", "EUR": "Euro", "GBP": "British Pound", "JPY": "Japanese Yen",
    "MXN": "Mexican Peso", "CLP": "Chilean Peso", "PHP": "Philippine Peso",
    "STN": "São Tomé & Príncipe Dobra", "XAU": "Gold",
  ]

  private func name(_ code: String) -> String { Self.table[code] ?? "" }

  private let all = ["USD", "JPY", "EUR", "GBP", "MXN", "PHP", "CLP", "STN"]

  @Test("The device's currency first, then the log's by recency, then the rest by name, each once")
  func order() {
    let choices = CurrencyChoices(
      device: "USD", used: ["EUR", "usd", "GBP", "EUR"], all: all, selected: "USD", name: name)
    let used = ["EUR", "GBP"]
    let others = ["CLP", "JPY", "MXN", "PHP", "STN"]
    #expect(choices.device == "USD")
    #expect(choices.used == used)
    #expect(choices.others == others)
  }

  @Test("The entry's own currency is listed when no list holds it, and stays in place when one does")
  func selection() {
    let unlisted = CurrencyChoices(device: "USD", used: [], all: all, selected: "xau", name: name)
    let gold = ["XAU"]
    #expect(unlisted.used == gold)
    #expect(unlisted.name(of: "XAU") == "Gold")

    let listed = CurrencyChoices(device: "USD", used: [], all: all, selected: "JPY", name: name)
    #expect(listed.used.isEmpty)
    #expect(listed.others.contains("JPY"))

    let own = CurrencyChoices(device: "EUR", used: [], all: all, selected: "EUR", name: name)
    #expect(own.used.isEmpty)
    #expect(!own.others.contains("EUR"))
  }

  @Test("A code that is not three letters is left out, and a code with no name is named by itself")
  func malformed() {
    let choices = CurrencyChoices(
      device: "USD", used: ["E1R", "", "eur"], all: ["us", "JPY", "ABC"], selected: "USD", name: name)
    let used = ["EUR"]
    let others = ["ABC", "JPY"]
    #expect(choices.used == used)
    #expect(choices.others == others)
    #expect(choices.name(of: "ABC") == "ABC")
  }

  @Test("A search matches a name or a code, ignoring case and accents, in the list's order")
  func search() {
    let choices = CurrencyChoices(device: "USD", used: ["GBP"], all: all, selected: "USD", name: name)
    let pesos = ["CLP", "MXN", "PHP"]
    let dobra = ["STN"]
    let dollar = ["USD"]
    let pound = ["GBP"]
    let everything = ["USD", "GBP", "CLP", "EUR", "JPY", "MXN", "PHP", "STN"]
    #expect(choices.matching("peso") == pesos)
    #expect(choices.matching("SAO") == dobra)
    #expect(choices.matching("usd") == dollar)
    #expect(choices.matching(" pound ") == pound)
    #expect(choices.matching("   ") == everything)
    #expect(choices.matching("krona").isEmpty)
  }
}
