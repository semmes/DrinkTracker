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
      "KYD", "JOD", "AZN", "BAM", "XCG", "AWG", "BZD", "BBD",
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
    "STN": "São Tomé & Príncipe Dobra", "XAU": "Gold", "CHF": "Swiss Franc",
    "ANG": "Netherlands Antillean Guilder", "XCG": "Caribbean Guilder",
    "AAA": "Same Name", "AAB": "Same Name",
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

  @Test("Others sort by name where names and codes order differently, and a tie by code")
  func nameOrder() {
    let choices = CurrencyChoices(
      device: "USD", used: [], all: ["CHF", "EUR", "AAB", "AAA"], selected: "USD", name: name)
    // By code these would be AAA, AAB, CHF, EUR; by name, Euro sorts before
    // Same Name and Swiss Franc, and the two Same Names keep their codes' order.
    let others = ["EUR", "AAA", "AAB", "CHF"]
    #expect(choices.others == others)
  }

  @Test("A search keeps the list's order across its sections, and the device's currency is named")
  func searchAcrossSections() {
    let choices = CurrencyChoices(
      device: "CHF", used: ["MXN"], all: ["CLP", "PHP", "USD"], selected: "CHF", name: name)
    // "Peso" in the log's list first, then in the rest by name.
    let pesos = ["MXN", "CLP", "PHP"]
    #expect(choices.matching("peso") == pesos)
    #expect(choices.name(of: choices.device) == "Swiss Franc")
  }

  @Test("Withdrawn currencies are left out of the rest, and stay for an entry already in one")
  func withdrawn() {
    let fresh = CurrencyChoices(
      device: "USD", used: [], all: ["ANG", "XCG", "EUR"], selected: "USD", name: name)
    let current = ["XCG", "EUR"].sorted { name($0) < name($1) }
    #expect(fresh.others == current)
    #expect(fresh.matching("Netherlands").isEmpty)

    let logged = CurrencyChoices(
      device: "USD", used: ["ANG"], all: ["ANG", "XCG"], selected: "USD", name: name)
    let used = ["ANG"]
    #expect(logged.used == used)
    #expect(!logged.others.contains("ANG"))

    let editing = CurrencyChoices(
      device: "USD", used: [], all: ["ANG", "XCG"], selected: "ang", name: name)
    #expect(editing.used == used)

    let list: Set<String> = ["HRK", "BGN", "ANG", "CUC", "SLL", "VEF"]
    #expect(CurrencyChoices.withdrawn == list)
    #expect(CurrencyChoices.withdrawn.isDisjoint(with: QuickAmounts.currencies))
  }
}

/// The spending sheet's amount, as the reader builds it (Phase 3; ADR-0067 and
/// its amendment of 2026-12-14; the owner's phone test, 2026-12-14).
@Suite("Spending amount draft")
struct SpendingAmountDraftTests {
  private func money(_ units: Int64, _ scale: Int, _ code: String) throws -> MoneyAmount {
    try Self.money(units, scale, code)
  }

  static func money(_ units: Int64, _ scale: Int, _ code: String) throws -> MoneyAmount {
    try #require(MoneyAmount(minorUnits: units, scale: scale, currencyCode: code))
  }

  @Test("A new entry: nothing chosen where there are chips, the field where there are none")
  func newEntry() throws {
    var dollars = SpendingAmountDraft(newIn: "usd", decimalSeparator: ".")
    #expect(dollars.currencyCode == "USD")
    #expect(dollars.choice == nil)
    #expect(dollars.amount == nil)
    #expect(!dollars.showsField)
    dollars.chooseQuick(20)
    #expect(dollars.amount == (try money(2_000, 2, "USD")))

    var yen = SpendingAmountDraft(newIn: "JPY", decimalSeparator: ".")
    #expect(yen.choice == .typed)
    #expect(yen.showsField)
    yen.chooseQuick(20)
    #expect(yen.choice == .typed)
    yen.typedText = "3500"
    #expect(yen.amount == (try money(3_500, 0, "JPY")))
    yen.typedText = "12.50"
    #expect(yen.amount == nil)
  }

  @Test("An edit opens on its chip, or with its amount in the field")
  func editing() throws {
    let chip = SpendingAmountDraft(editing: try money(2_000, 2, "USD"), decimalSeparator: ".")
    #expect(chip.choice == .quick(20))
    #expect(chip.amount == (try money(2_000, 2, "USD")))

    let typed = SpendingAmountDraft(editing: try money(1_250, 2, "USD"), decimalSeparator: ",")
    #expect(typed.choice == .typed)
    #expect(typed.typedText == "12,50")
    #expect(typed.amount == (try money(1_250, 2, "USD")))

    let yen = SpendingAmountDraft(editing: try money(3_000, 0, "JPY"), decimalSeparator: ".")
    #expect(yen.typedText == "3000")
    #expect(yen.amount == (try money(3_000, 0, "JPY")))
  }

  @Test("An edit keeps its stored scale while its currency stays, and only then")
  func editScale() throws {
    let stored = try money(12_345, 3, "USD")
    var draft = SpendingAmountDraft(editing: stored, decimalSeparator: ".")
    #expect(draft.choice == .typed)
    #expect(draft.typedText == "12.345")
    #expect(draft.scale == 3)
    #expect(draft.amount == stored)
    draft.changeCurrency(to: "EUR")
    #expect(draft.scale == 2)
    #expect(draft.amount == nil)
    draft.changeCurrency(to: "KWD")
    #expect(draft.amount == (try money(12_345, 3, "KWD")))
    draft.changeCurrency(to: "USD")
    #expect(draft.amount == stored)
  }

  @Test("A chip in an edit takes the edit's stored scale, and opens on its chip")
  func chipAtEditScale() throws {
    let stored = try money(20_000, 3, "USD")
    var draft = SpendingAmountDraft(editing: stored, decimalSeparator: ".")
    #expect(draft.choice == .quick(20))
    #expect(draft.amount == stored)
    draft.chooseQuick(10)
    #expect(draft.amount == (try money(10_000, 3, "USD")))
    draft.changeCurrency(to: "EUR")
    #expect(draft.amount == (try money(1_000, 2, "EUR")))
    draft.changeCurrency(to: "USD")
    #expect(draft.amount == (try money(10_000, 3, "USD")))
  }

  @Test("A chip carries over where the new currency has them, and never becomes yen")
  func chipAcrossCurrencies() throws {
    var draft = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    draft.chooseQuick(20)
    draft.changeCurrency(to: "EUR")
    #expect(draft.amount == (try money(2_000, 2, "EUR")))
    draft.changeCurrency(to: "JPY")
    #expect(draft.choice == .typed)
    #expect(draft.typedText.isEmpty)
    #expect(draft.amount == nil)
    draft.changeCurrency(to: "KWD")
    #expect(draft.amount == nil)
    // Back to a currency with chips before typing: the chip comes back.
    draft.changeCurrency(to: "GBP")
    #expect(draft.choice == .quick(20))
    #expect(draft.amount == (try money(2_000, 2, "GBP")))
  }

  @Test("A chip set aside stays aside once something is typed")
  func typedReplacesSetAside() throws {
    var draft = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    draft.chooseQuick(20)
    draft.changeCurrency(to: "JPY")
    draft.typedText = "3000"
    draft.changeCurrency(to: "USD")
    #expect(draft.choice == .typed)
    #expect(draft.amount == (try money(300_000, 2, "USD")))
  }

  @Test("Typed text survives every change; a scale that cannot hold it reads as no amount")
  func typedAcrossCurrencies() throws {
    var draft = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    draft.chooseTyped()
    draft.typedText = "12.50"
    draft.changeCurrency(to: "JPY")
    #expect(draft.amount == nil)
    #expect(draft.typedText == "12.50")
    draft.changeCurrency(to: "KWD")
    #expect(draft.amount == (try money(12_500, 3, "KWD")))
    draft.changeCurrency(to: "USD")
    #expect(draft.amount == (try money(1_250, 2, "USD")))
    draft.changeCurrency(to: "US")
    #expect(draft.currencyCode == "USD")
  }

  @Test("A tap on the amount opens the field holding the chosen amount")
  func typeFromHeader() throws {
    var chip = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    chip.chooseQuick(40)
    chip.typeFromHeader()
    #expect(chip.choice == .typed)
    #expect(chip.typedText == "40")
    #expect(chip.amount == (try money(4_000, 2, "USD")))

    var empty = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    empty.typeFromHeader()
    #expect(empty.choice == .typed)
    #expect(empty.typedText.isEmpty)
    #expect(empty.amount == nil)

    var typed = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    typed.chooseTyped()
    typed.typedText = "7.5"
    typed.typeFromHeader()
    #expect(typed.typedText == "7.5")
  }

  @Test("The field's text for an amount: digits and the separator, a whole amount bare")
  func fieldText() throws {
    #expect(SpendingAmountDraft.fieldText(for: try money(2_000, 2, "USD"), decimalSeparator: ".") == "20")
    #expect(SpendingAmountDraft.fieldText(for: try money(1_250, 2, "EUR"), decimalSeparator: ",") == "12,50")
    #expect(SpendingAmountDraft.fieldText(for: try money(5, 2, "USD"), decimalSeparator: ".") == "0.05")
    #expect(SpendingAmountDraft.fieldText(for: try money(12_345, 3, "KWD"), decimalSeparator: ".") == "12.345")
    #expect(SpendingAmountDraft.fieldText(for: try money(3_000, 0, "JPY"), decimalSeparator: ".") == "3000")
  }
}

extension SpendingAmountDraftTests {
  @Test("Text a tap on the amount supplied goes when a chip is picked, and never returns as an amount")
  func suppliedTextCleared() throws {
    var draft = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    draft.chooseQuick(40)
    draft.typeFromHeader()
    #expect(draft.typedText == "40")
    draft.chooseQuick(60)
    draft.changeCurrency(to: "MXN")
    #expect(draft.typedText.isEmpty)
    #expect(draft.amount == nil)
    draft.changeCurrency(to: "USD")
    #expect(draft.choice == .quick(60))
    #expect(draft.amount == (try SpendingAmountDraftTests.money(6_000, 2, "USD")))
    draft.chooseTyped()
    #expect(draft.typedText.isEmpty)
  }

  @Test("Text the reader typed stays with Other, and stays out of a currency without chips")
  func typedThenChip() throws {
    var draft = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    draft.chooseTyped()
    draft.typedText = "45"
    draft.chooseQuick(60)
    draft.chooseTyped()
    #expect(draft.typedText == "45")
    draft.chooseQuick(60)
    draft.changeCurrency(to: "JPY")
    #expect(draft.typedText.isEmpty)
    #expect(draft.amount == nil)
  }

  @Test("A tap on the amount in a currency without chips keeps a chip set aside")
  func headerKeepsSetAside() throws {
    var draft = SpendingAmountDraft(newIn: "USD", decimalSeparator: ".")
    draft.chooseQuick(20)
    draft.changeCurrency(to: "JPY")
    draft.typeFromHeader()
    draft.changeCurrency(to: "USD")
    #expect(draft.choice == .quick(20))
    #expect(draft.amount == (try SpendingAmountDraftTests.money(2_000, 2, "USD")))
  }
}

/// The spending chart's press-and-drag (the owner's phone test, 2026-12-14)
/// and Trends' "Not tagged" list.
@Suite("Spending chart and untagged entries")
struct SpendingChartReadTests {
  private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
  }()

  private func day(_ y: Int, _ m: Int, _ d: Int) throws -> Date {
    try #require(utc.date(from: DateComponents(year: y, month: m, day: d)))
  }

  @Test("A press resolves to the start of the bar that holds it, as the fold keys bars")
  func barStart() throws {
    let noon = try #require(utc.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12)))
    #expect(SpendingBar.start(of: noon, grain: .day, calendar: utc) == (try day(2026, 12, 9)))
    #expect(SpendingBar.start(of: noon, grain: .month, calendar: utc) == (try day(2026, 12, 1)))
    // Wednesday 9 December: the week from Sunday the 6th, or Monday the 7th.
    #expect(SpendingBar.start(of: noon, grain: .week, calendar: utc) == (try day(2026, 12, 6)))
    var mondays = utc
    mondays.firstWeekday = 2
    #expect(SpendingBar.start(of: noon, grain: .week, calendar: mondays) == (try day(2026, 12, 7)))
  }

  @Test("Not tagged lists the range's entries in one currency with no place, newest first")
  func untagged() throws {
    func record(_ y: Int, _ m: Int, _ d: Int, _ units: Int64, _ code: String = "USD",
                _ place: SpendingPlace? = nil) throws -> SpendingRecord {
      let date = try #require(CalendarDate(year: y, month: m, day: d))
      let amount = try #require(MoneyAmount(minorUnits: units, scale: 2, currencyCode: code))
      return SpendingRecord(date: date, amount: amount, place: place)
    }
    let early = try record(2026, 12, 1, 1_000)
    let sameDayFirst = try record(2026, 12, 10, 2_000)
    let sameDaySecond = try record(2026, 12, 10, 3_000)
    let tagged = try record(2026, 12, 11, 4_000, "USD", .out)
    let pounds = try record(2026, 12, 11, 5_000, "GBP")
    let before = try record(2026, 11, 30, 6_000)
    let after = try record(2026, 12, 15, 7_000)
    let all = [early, sameDayFirst, sameDaySecond, tagged, pounds, before, after]
    let first = try #require(CalendarDate(year: 2026, month: 12, day: 1))
    let last = try #require(CalendarDate(year: 2026, month: 12, day: 14))

    let expected = [sameDayFirst, sameDaySecond, early]
    #expect(SpendingSummary.untagged(all, currencyCode: "usd", from: first, through: last) == expected)
    let poundsOnly = [pounds]
    #expect(SpendingSummary.untagged(all, currencyCode: "GBP", from: first, through: last) == poundsOnly)
    #expect(SpendingSummary.untagged(all, currencyCode: "US", from: first, through: last).isEmpty)
  }
}
