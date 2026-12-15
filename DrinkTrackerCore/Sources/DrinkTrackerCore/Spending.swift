import Foundation

// Spending (ADR-0066, ADR-0067, ADR-0068). Money that left the reader's pocket,
// recorded on a day: a record of its own, separate from the drinks, so the drink
// log, ＋, the seed rule, the widgets, the watch and Health never meet it.
//
// Three rules shape everything here:
//
// - Unknown is not zero. A set of days with nothing recorded has no figure, so
//   every total here is absent rather than zero where nothing was recorded: a
//   currency with no entries has no total, a place with no entries no line,
//   and a bar with no entries no value.
// - Money is exact and never converted. An amount is a count of a currency's
//   minor units with their scale, summed as `Decimal`, one currency at a time.
//   Nothing here holds an exchange rate, and nothing ever adds two currencies.
// - A spending entry is filed by the calendar date the reader picked, not by an
//   instant, so it stays on that date wherever the reader travels.

/// Where money was spent, as the reader says: one of two fixed places,
/// optional, never a default and never inferred from anything (ADR-0068).
public enum SpendingPlace: String, CaseIterable, Identifiable, Sendable {
  case out
  case home

  public var id: String { rawValue }
}

/// A date on the calendar, not an instant (ADR-0066): the day a spending entry
/// belongs to, as the reader picked it. Named in ISO terms ("2026-12-13", the
/// Gregorian calendar) whatever calendar the reader uses, and read back onto
/// the reader's calendar in whatever time zone the device is in, so an entry
/// never moves to the day before when its reader flies west.
///
/// Years run from 1583, the Gregorian calendar's first whole year, to 9999.
/// Foundation's Gregorian calendar is Julian before 15 October 1582, where ISO
/// 8601's is Gregorian all the way back, so before 1583 the two disagree about
/// which dates exist (29 February 1500, 10 October 1582). From 1583 they agree
/// on every date, so a date here is the same date in every implementation of
/// the contract.
///
/// The drink log does not work this way and does not need to: a drink is an
/// instant (when it was logged), and a no-alcohol day is a start-of-day instant
/// from the zone it was recorded in (ADR-0058's "markers stored as instants"
/// limit). A purchase is neither: a tab paid at 01:00 belongs to the evening
/// before, and the reader says which day it was.
public struct CalendarDate: Hashable, Comparable, Sendable {
  /// The years a date may name: the Gregorian calendar's first whole year to
  /// the last with four digits.
  public static let years = 1583...9999

  public let year: Int
  public let month: Int
  public let day: Int

  private static func gregorian(in timeZone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
  }

  /// A date that exists on the Gregorian calendar in `years`, or nil
  /// (30 February, month 13, 1582).
  public init?(year: Int, month: Int, day: Int) {
    guard Self.years.contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
    let utc = Self.gregorian(in: TimeZone(secondsFromGMT: 0)!)
    guard let date = utc.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) else { return nil }
    let back = utc.dateComponents([.year, .month, .day], from: date)
    guard back.year == year, back.month == month, back.day == day else { return nil }
    self.year = year
    self.month = month
    self.day = day
  }

  /// The date `date` falls on in `calendar`'s time zone, named in ISO terms, or
  /// nil for an instant outside `years` (one before the common era included,
  /// whose year Foundation counts upward from 1 BC).
  public init?(containing date: Date, calendar: Calendar) {
    let components = Self.gregorian(in: calendar.timeZone)
      .dateComponents([.era, .year, .month, .day], from: date)
    guard components.era == 1, let year = components.year, let month = components.month,
      let day = components.day
    else { return nil }
    self.init(year: year, month: month, day: day)
  }

  /// "2026-12-13": what the store keeps, and what the export prints.
  public var isoString: String {
    func padded(_ value: Int, _ width: Int) -> String {
      let digits = String(value)
      return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }
    return "\(padded(year, 4))-\(padded(month, 2))-\(padded(day, 2))"
  }

  /// The date an ISO string names, read strictly: four digits, a hyphen, two
  /// digits, a hyphen, two digits, and a date that exists. Anything else is nil.
  public init?(isoString: String) {
    let parts = isoString.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3,
      parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
      parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
      let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
    else { return nil }
    self.init(year: year, month: month, day: day)
  }

  /// This date's start-of-day key in `calendar`: `startOfDay` of the date's
  /// local noon, the key the package's one day walk produces
  /// (`TrendSummary.dayKeys`), so a spending entry files onto the same day as a
  /// drink logged that day. Built from noon, which no zone skips, so the key
  /// never depends on how Foundation resolves a skipped midnight (Santiago,
  /// Havana, Cairo, Beirut), where `startOfDay` gives 01:00.
  ///
  /// It is only as good as `calendar`'s `startOfDay`, which is wrong on some days
  /// under six of the Indian calendars Foundation added in the OS 26 releases
  /// (four in the 27 releases): on macOS 26 and iOS 26, Vikram gives 10 July 2024
  /// for the noon of the 9th in Kolkata. No device Tallyist runs on lets a reader
  /// make one of them their calendar, so the reader's calendar is never one
  /// (ADR-0066's note of 2026-12-13).
  public func dayKey(in calendar: Calendar) -> Date? {
    let local = Self.gregorian(in: calendar.timeZone)
    guard let noon = local.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) else {
      return nil
    }
    return calendar.startOfDay(for: noon)
  }

  public static func < (lhs: CalendarDate, rhs: CalendarDate) -> Bool {
    (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
  }
}

/// An amount in one currency, exact (ADR-0067): a count of the currency's minor
/// units, how many decimal places those units have, and the currency's code.
///
/// Never a `Double`, and not a stored `Decimal` either: SwiftData keeps a
/// `Decimal` as a double (Phase 0, item 3). Minor units reach iCloud as a
/// 64-bit integer field and come back exact, 2^53 + 1 yen included (Phase 0,
/// item 2). The scale is stored with each amount rather than looked up, so an
/// amount says what it is even if a currency's minor unit ever changes.
public struct MoneyAmount: Hashable, Sendable {
  /// ISO 4217's largest minor unit is four places (CLF, UYW).
  public static let maximumScale = 4

  public let minorUnits: Int64
  public let scale: Int
  public let currencyCode: String

  /// A positive amount with a scale ISO 4217 can have and a three-letter code,
  /// stored upper-case; anything else is nil. Spending records money that left
  /// the reader's pocket, so there is no zero and no negative amount.
  ///
  /// The code's form is checked, not whether this OS lists it: like the
  /// scale, a stored amount must never depend on the currency table of the OS
  /// reading it, and a currency added to ISO 4217 after this OS shipped is
  /// still three letters.
  public init?(minorUnits: Int64, scale: Int, currencyCode: String) {
    guard minorUnits > 0, (0...Self.maximumScale).contains(scale),
      let code = Self.normalizedCode(currencyCode)
    else { return nil }
    self.minorUnits = minorUnits
    self.scale = scale
    self.currencyCode = code
  }

  /// Three ASCII letters, upper-cased; nil otherwise.
  static func normalizedCode(_ raw: String) -> String? {
    let trimmed = raw.trimmingCharacters(in: .whitespaces)
    guard trimmed.count == 3, trimmed.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
    return trimmed.uppercased()
  }

  /// The amount as a `Decimal`, exactly: minor units × 10^−scale.
  public var value: Decimal {
    Decimal(sign: .plus, exponent: -scale, significand: Decimal(minorUnits.magnitude))
  }
}

/// How many decimal places a new amount in a currency takes: the fraction
/// digits Foundation's currency formatting shows it with, read in the POSIX
/// locale so the answer is the currency's, not the reader's. 2 for the dollar,
/// 0 for the yen, 3 for the Kuwaiti dinar.
///
/// This is Apple's data, not ISO 4217's. For some currencies ISO lists a minor
/// unit nobody uses in practice and Apple shows none: on macOS 26, HUF, IDR,
/// COP and PKR take 0 here where ISO 4217 says 2. Following the formatter keeps
/// the field and the display in agreement, so the field never takes a digit the
/// amount would be shown without. A stored amount keeps its own scale, so a
/// later change to this data moves only new entries (ADR-0067).
public enum CurrencyDigits {
  /// nil when the code is not three ASCII letters. A three-letter code
  /// Foundation does not know takes its default, 2.
  public static func digits(for currencyCode: String) -> Int? {
    guard let code = MoneyAmount.normalizedCode(currencyCode) else { return nil }
    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.numberStyle = .currency
    formatter.currencyCode = code
    return min(max(formatter.maximumFractionDigits, 0), MoneyAmount.maximumScale)
  }
}

/// The labels on a spending chart's amount axis.
public enum SpendingAxis {
  /// A tick at a whole amount takes no decimals, as the drink chart's axis
  /// reads ("$0", "$50"). A tick between whole amounts takes the currency's
  /// own digits, so a tick at 0.5 reads "$0.50" and never "$0" or "$1": Swift
  /// Charts spaces its ticks 0.5 or 0.2 apart when the tallest bar is a few
  /// units (Phase 3's review, 2026-12-14). A currency with no minor unit keeps
  /// whole labels; ticks under one yen apart mean bars of a few yen.
  public static func label(_ tick: Double, currencyCode: String, locale: Locale = .current) -> String {
    let digits = isWhole(tick) ? 0 : (CurrencyDigits.digits(for: currencyCode) ?? 2)
    return Decimal(tick).formatted(
      .currency(code: currencyCode).precision(.fractionLength(digits)).locale(locale))
  }

  /// Within a billionth of a whole number counts as whole: a tick reached by
  /// adding steps can carry floating-point noise, such as 1.0000000000000002.
  static func isWhole(_ tick: Double) -> Bool {
    abs(tick - tick.rounded()) < 1e-9
  }
}

/// One spending entry as the domain sees it (ADR-0066): an amount on a day,
/// with an optional place. No note and no time of day: the reader picks a day.
public struct SpendingRecord: Hashable, Sendable, Identifiable {
  public let id: UUID
  public let date: CalendarDate
  public let amount: MoneyAmount
  public let place: SpendingPlace?

  public init(id: UUID = UUID(), date: CalendarDate, amount: MoneyAmount, place: SpendingPlace? = nil) {
    self.id = id
    self.date = date
    self.amount = amount
    self.place = place
  }
}

/// One currency's spending over a set of days (ADR-0066): the total, how many
/// entries made it, and the total for each place, with untagged money its own
/// line. A line with no entries is nil, never zero.
public struct SpendingTotal: Hashable, Sendable {
  public let currencyCode: String
  public let total: Decimal
  public let entryCount: Int
  public let out: Decimal?
  public let home: Decimal?
  /// Money recorded with no place. Never filed under a place, and never folded
  /// into one: a total does not guess where money was spent (ADR-0068).
  public let untagged: Decimal?

  /// The line for `place`, where nil asks for the untagged line.
  public func amount(for place: SpendingPlace?) -> Decimal? {
    switch place {
    case .out: out
    case .home: home
    case nil: untagged
    }
  }
}

/// One bar of spending on a Trends chart: the bar's start (a day key, or the
/// start of its week or month) and its total, nil where nothing was recorded.
/// A bar with nothing recorded is not drawn, and never drawn as zero.
public struct SpendingBar: Hashable, Sendable {
  public let start: Date
  public let total: Decimal?
}

/// A Trends range's spending (ADR-0066, following ADR-0058): its window, cut at
/// spending's own first entry while spending is younger than the range, and the
/// per-currency totals over it.
public struct SpendingFold: Hashable, Sendable {
  public let window: TrendWindow
  public let endDate: Date
  /// One total per currency recorded in the window, ordered by currency code.
  /// Empty when nothing was recorded in it, which is no figure, not $0.
  public let totals: [SpendingTotal]
  /// The window's records, kept for the bars.
  let records: [SpendingRecord]
  /// The calendar the window was cut in. The bars are read in it too, so they
  /// cannot be keyed in one zone over a window cut in another.
  let calendar: Calendar

  public var isEmpty: Bool { totals.isEmpty }

  /// One currency's bars at `grain` (the range's own by default): one per bar
  /// the range draws (`TrendSummary.bucketStarts`), each its total, nil where
  /// nothing was recorded. The bars keep the range, as the drink chart's do
  /// (ADR-0058); only the label says "since". Only the window's records are
  /// in them, so neither an entry before the range in its first week nor one
  /// dated after today in its last can reach a bar.
  public func bars(currencyCode: String, grain: TrendGrain? = nil) -> [SpendingBar] {
    guard let code = MoneyAmount.normalizedCode(currencyCode) else { return [] }
    let unit = (grain ?? window.range.defaultGrain).component
    var sums: [Date: Decimal] = [:]
    for record in records where record.amount.currencyCode == code {
      guard let key = record.date.dayKey(in: calendar) else { continue }
      let start = unit == .day ? key : (calendar.dateInterval(of: unit, for: key)?.start ?? key)
      sums[start, default: 0] += record.amount.value
    }
    return TrendSummary.bucketStarts(range: window.range, grain: grain, endingOn: endDate, calendar: calendar)
      .map { SpendingBar(start: $0, total: sums[$0]) }
  }
}

/// The spending arithmetic: totals over a set of days, and a Trends range's fold.
public enum SpendingSummary {

  /// Per-currency totals of the records whose date falls on one of `days`
  /// (start-of-day keys in `calendar`), ordered by currency code. Empty when
  /// none does: a set of days with nothing recorded has no figure.
  public static func totals(
    of records: [SpendingRecord],
    on days: Set<Date>,
    calendar: Calendar = .current
  ) -> [SpendingTotal] {
    let inDays = records.filter { record in
      record.date.dayKey(in: calendar).map(days.contains) ?? false
    }
    return totals(of: inDays)
  }

  /// Per-currency totals of every record given, ordered by currency code.
  public static func totals(of records: [SpendingRecord]) -> [SpendingTotal] {
    let byCurrency = Dictionary(grouping: records, by: \.amount.currencyCode)
    return byCurrency.keys.sorted().map { code in
      let entries = byCurrency[code] ?? []
      func sum(_ subset: [SpendingRecord]) -> Decimal? {
        subset.isEmpty ? nil : subset.reduce(Decimal(0)) { $0 + $1.amount.value }
      }
      return SpendingTotal(
        currencyCode: code,
        total: sum(entries) ?? 0,
        entryCount: entries.count,
        out: sum(entries.filter { $0.place == .out }),
        home: sum(entries.filter { $0.place == .home }),
        untagged: sum(entries.filter { $0.place == nil })
      )
    }
  }

  /// The day key of the earliest record, or nil for none: where a Trends
  /// range's spending window is cut while spending is younger than the range.
  public static func firstDay(of records: [SpendingRecord], calendar: Calendar = .current) -> Date? {
    records.map(\.date).min()?.dayKey(in: calendar)
  }

  /// A Trends range's spending, ending on the day containing `endDate`: the
  /// range's window cut at spending's own first record (`TrendSummary
  /// .trendWindow`, the same cut the drink figures make at the log's first
  /// record), and the per-currency totals of the records inside it. A record
  /// dated after today is in no window.
  public static func fold(
    _ records: [SpendingRecord],
    range: TrendRange,
    endingOn endDate: Date,
    calendar: Calendar = .current
  ) -> SpendingFold {
    let window = TrendSummary.trendWindow(
      range: range, endingOn: endDate, firstRecord: firstDay(of: records, calendar: calendar), calendar: calendar)
    let keys = Set(window.days)
    let inWindow = records.filter { record in
      record.date.dayKey(in: calendar).map(keys.contains) ?? false
    }
    return SpendingFold(
      window: window, endDate: endDate, totals: totals(of: inWindow), records: inWindow, calendar: calendar)
  }
}

/// The strict reading of a typed or pasted amount (ADR-0067; Phase 0, item 4).
///
/// The field is plain text that the app reads itself, because every lenient
/// reader misreads with no error: Foundation's `FormatStyle` takes the other
/// decimal separator as grouping, so "12,50" is 1,250 on a US phone and "12.50"
/// on a German one, and SwiftUI's own currency field saved 12.50 as 1,250 in
/// three regions, on an Egyptian phone from the system keypad's own keys.
public enum AmountParser {
  /// U+066B, the Arabic decimal separator, which an Arabic-region keypad types
  /// even where the English-only app's locale uses ".". It is never a grouping
  /// mark, so it is read as the decimal separator beside the locale's own.
  public static let arabicDecimalSeparator: Character = "\u{066B}"

  /// The minor units `text` states at `scale`, or nil.
  ///
  /// Accepted: digits of any script, at most one decimal separator (the
  /// locale's own, or U+066B), and at most `scale` digits after it — none at
  /// all for a currency with no minor unit — with surrounding spaces trimmed.
  /// Refused, never skipped: grouping marks, the other decimal separator,
  /// signs, currency symbols, spaces inside, and an amount too large for 64
  /// bits. Zero reads as zero; the caller refuses it.
  public static func minorUnits(from text: String, decimalSeparator: String, scale: Int) -> Int64? {
    guard (0...MoneyAmount.maximumScale).contains(scale) else { return nil }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    var whole: Int64 = 0
    var fraction: Int64 = 0
    var fractionDigits = 0
    var seenSeparator = false
    var sawDigit = false
    for character in trimmed {
      if String(character) == decimalSeparator || character == arabicDecimalSeparator {
        guard !seenSeparator, scale > 0 else { return nil }
        seenSeparator = true
        continue
      }
      guard character.unicodeScalars.count == 1,
        character.unicodeScalars.first?.properties.numericType == .decimal,
        let digit = character.wholeNumberValue
      else { return nil }
      sawDigit = true
      if seenSeparator {
        fractionDigits += 1
        guard fractionDigits <= scale else { return nil }
        fraction = fraction * 10 + Int64(digit)
      } else {
        let (shifted, overflowA) = whole.multipliedReportingOverflow(by: 10)
        let (next, overflowB) = shifted.addingReportingOverflow(Int64(digit))
        guard !overflowA, !overflowB else { return nil }
        whole = next
      }
    }
    guard sawDigit else { return nil }
    var unit: Int64 = 1
    for _ in 0..<scale { unit *= 10 }
    var fractionUnit: Int64 = 1
    for _ in 0..<(scale - fractionDigits) { fractionUnit *= 10 }
    let (wholeMinor, overflowC) = whole.multipliedReportingOverflow(by: unit)
    let (total, overflowD) = wholeMinor.addingReportingOverflow(fraction * fractionUnit)
    guard !overflowC, !overflowD else { return nil }
    return total
  }
}

/// The spending sheet's quick amounts (ADR-0067's amendment of 2026-12-14):
/// the design's chips, 5 to 100 whole units of the entry's currency, offered
/// only where those amounts are what a drink, a round or a night out costs.
/// That is a currency whose unit is worth from half a US dollar to one and a
/// half: the seven the owner's answer named (USD, EUR, GBP, CAD, AUD, NZD and
/// CHF), the Singapore dollar among them, and the currencies pegged inside
/// that range. Elsewhere a chip would be the wrong money (¥5, ₩100), so the
/// sheet offers the amount field alone.
///
/// The list was drawn once, from 2025's exchange rates, and does not follow
/// them: nothing here converts an amount or holds a rate (ADR-0067).
public enum QuickAmounts {
  /// The chips before Other, in whole units of the entry's currency: the
  /// design's grid of eight, less Other (the owner's pick, 2026-12-13).
  public static let wholeUnits: [Int64] = [5, 10, 20, 40, 60, 80, 100]

  /// The currencies the chips are offered in.
  public static let currencies: Set<String> = [
    // The seven the owner's answer named, and the Singapore dollar.
    "USD", "EUR", "GBP", "CAD", "AUD", "NZD", "CHF", "SGD",
    // Pegged at par to one of those.
    "BSD", "BMD", "PAB", "GIP", "FKP", "SHP", "BND",
    // Pegged inside the range: the Cayman dollar at $1.20, the Jordanian
    // dinar at about $1.41, the manat at about $0.59, the Bosnian mark (to the
    // euro) at about $0.59, the Caribbean guilder and the florin at about
    // $0.56, the Belize and Barbados dollars at $0.50. The mark came with the
    // review of 2026-12-14, which found it missing by the list's own rule.
    "KYD", "JOD", "AZN", "BAM", "XCG", "AWG", "BZD", "BBD",
  ]

  /// Whether the sheet offers chips for an amount in `currencyCode`.
  public static func areOffered(in currencyCode: String) -> Bool {
    MoneyAmount.normalizedCode(currencyCode).map(currencies.contains) ?? false
  }

  /// The chips in `currencyCode`, each at the scale a new amount in it takes;
  /// none where they are not offered.
  public static func amounts(in currencyCode: String) -> [MoneyAmount] {
    guard areOffered(in: currencyCode) else { return [] }
    return wholeUnits.compactMap { amount($0, in: currencyCode) }
  }

  /// `whole` units of `currencyCode` as an exact amount, at the scale a new
  /// amount in it takes (`CurrencyDigits`); nil for a code that is not three
  /// letters, or a count too large for 64 bits.
  public static func amount(_ whole: Int64, in currencyCode: String) -> MoneyAmount? {
    guard let scale = CurrencyDigits.digits(for: currencyCode) else { return nil }
    return amount(whole, in: currencyCode, scale: scale)
  }

  /// `whole` units of `currencyCode` at `scale`: an edit's own while its
  /// currency stays (ADR-0067), so a chip does not move the entry to the
  /// formatter's scale. Nil for a code that is not three letters, a scale
  /// outside 0 to 4, or a count too large for 64 bits.
  public static func amount(_ whole: Int64, in currencyCode: String, scale: Int) -> MoneyAmount? {
    guard (0...MoneyAmount.maximumScale).contains(scale) else { return nil }
    var minorUnits = whole
    for _ in 0..<scale {
      let (product, overflow) = minorUnits.multipliedReportingOverflow(by: 10)
      guard !overflow else { return nil }
      minorUnits = product
    }
    return MoneyAmount(minorUnits: minorUnits, scale: scale, currencyCode: currencyCode)
  }
}

/// The currencies the spending sheet offers for one entry (ADR-0067's
/// amendment of 2026-12-14), each once: the device's first, which is the one a
/// new entry starts in; then those already in the log, the most recently
/// recorded first; then every other one, by name. A pick is the entry's alone,
/// so nothing here remembers one.
public struct CurrencyChoices: Hashable, Sendable {
  /// Currencies Foundation still lists that have been withdrawn. They are left
  /// out of "All currencies", and stay reachable for an entry already in one,
  /// through the log's list or the entry's own. The review of 2026-12-14 found
  /// a search for "Netherlands" offering only the guilder Curaçao retired:
  /// HRK (the euro, 2023), BGN (the euro, 2026), ANG (the Caribbean guilder,
  /// 2025), CUC (2021), SLL (the new leone, 2022) and VEF (the sovereign
  /// bolívar, 2018).
  public static let withdrawn: Set<String> = ["HRK", "BGN", "ANG", "CUC", "SLL", "VEF"]

  /// The device's currency.
  public let device: String
  /// The log's other currencies, the most recently recorded first, and the
  /// entry's own last when no other list holds it.
  public let used: [String]
  /// Every other currency, by name, the withdrawn ones left out.
  public let others: [String]
  /// Each listed code's name; a code with no name is named by itself.
  public let names: [String: String]

  /// - Parameters:
  ///   - device: the currency a new entry starts in.
  ///   - used: the log's currencies, the most recently recorded first.
  ///   - all: every currency to offer, in any order. The app passes
  ///     Foundation's `Locale.commonISOCurrencyCodes`; the withdrawn ones are
  ///     left out of it here.
  ///   - selected: the entry's currency, listed even when no list holds it.
  ///   - name: a code's name for the reader, or "" for none.
  ///
  /// A code that is not three letters is left out; the rest are upper-cased.
  public init(
    device: String, used: [String], all: [String], selected: String, name: (String) -> String
  ) {
    let device = MoneyAmount.normalizedCode(device) ?? device
    var seen: Set<String> = [device]
    var used = used.compactMap(MoneyAmount.normalizedCode).filter { seen.insert($0).inserted }
    let rest = all.compactMap(MoneyAmount.normalizedCode).filter {
      !Self.withdrawn.contains($0) && seen.insert($0).inserted
    }
    if let picked = MoneyAmount.normalizedCode(selected), !seen.contains(picked) {
      used.append(picked)
    }
    var names: [String: String] = [:]
    for code in [device] + used + rest {
      let named = name(code)
      names[code] = named.isEmpty ? code : named
    }
    self.device = device
    self.used = used
    self.others = rest.sorted { lhs, rhs in
      let order = (names[lhs] ?? lhs).localizedStandardCompare(names[rhs] ?? rhs)
      return order == .orderedSame ? lhs < rhs : order == .orderedAscending
    }
    self.names = names
  }

  /// A listed code's name, or the code itself.
  public func name(of code: String) -> String {
    names[code] ?? code
  }

  /// The currencies whose name or code contains `query`, ignoring case and
  /// accents, in the order the lists show them; all of them for a query of
  /// nothing but spaces.
  public func matching(_ query: String) -> [String] {
    let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
    let listed = [device] + used + others
    guard !needle.isEmpty else { return listed }
    return listed.filter {
      name(of: $0).localizedStandardContains(needle) || $0.localizedStandardContains(needle)
    }
  }
}

/// The spending sheet's amount as the reader builds it: a quick amount, or
/// text in the amount field, in a currency the reader can change (Phase 3,
/// ADR-0067 and its amendment of 2026-12-14). A value with no view, so every
/// rule the sheet follows is pinned at tier 1:
/// - an edit keeps its stored scale while its currency stays, a chip's
///   amount included;
/// - a chip counts only where chips are offered;
/// - the field takes over in a currency without them, keeping what was typed
///   while the field was the choice, and never text left behind a chip;
/// - a chip set aside by such a change comes back if the reader changes back
///   before typing anything;
/// - a tap on the amount at the top opens the field holding the chosen amount,
///   and that text goes if the reader picks a chip without changing it.
public struct SpendingAmountDraft: Hashable, Sendable {
  public enum Choice: Hashable, Sendable {
    /// A quick amount, in whole units of the currency.
    case quick(Int64)
    /// The amount field: Other's, or the only input where there are no chips.
    case typed
  }

  public private(set) var currencyCode: String
  public private(set) var choice: Choice?
  /// The amount field's text, read with `AmountParser`.
  public var typedText: String
  /// The entry's stored amount when editing. Its scale holds while its
  /// currency does (ADR-0067).
  public let original: MoneyAmount?
  /// The field's decimal separator, beside U+066B.
  public let decimalSeparator: String
  /// A chip chosen before a change to a currency without chips.
  private var setAsideChip: Int64?
  /// Text a tap on the amount put in the field, cleared if the reader then
  /// picks a chip without changing it, so it cannot come back as an amount
  /// they did not type (the review of 2026-12-14).
  private var suppliedText: String?

  /// A new entry in `currencyCode`: nothing chosen where there are chips, and
  /// the field where there are none.
  public init(newIn currencyCode: String, decimalSeparator: String) {
    let code = MoneyAmount.normalizedCode(currencyCode) ?? currencyCode
    self.currencyCode = code
    self.original = nil
    self.typedText = ""
    self.decimalSeparator = decimalSeparator
    self.choice = QuickAmounts.areOffered(in: code) ? nil : .typed
  }

  /// An entry to edit: its chip where its amount is one, the field holding it
  /// otherwise.
  public init(editing amount: MoneyAmount, decimalSeparator: String) {
    self.currencyCode = amount.currencyCode
    self.original = amount
    self.decimalSeparator = decimalSeparator
    let code = amount.currencyCode
    if QuickAmounts.areOffered(in: code),
      let whole = QuickAmounts.wholeUnits.first(where: {
        QuickAmounts.amount($0, in: code, scale: amount.scale) == amount
      }) {
      self.choice = .quick(whole)
      self.typedText = ""
    } else {
      self.choice = .typed
      self.typedText = Self.fieldText(for: amount, decimalSeparator: decimalSeparator)
    }
  }

  /// Whether the chips are offered in the current currency.
  public var offersQuickAmounts: Bool { QuickAmounts.areOffered(in: currencyCode) }

  /// Whether the amount field shows.
  public var showsField: Bool { choice == .typed }

  /// The scale an amount takes: the entry's own while an edit keeps its
  /// currency, the formatter's otherwise, as a new entry's.
  public var scale: Int {
    if let original, original.currencyCode == currencyCode { return original.scale }
    return CurrencyDigits.digits(for: currencyCode) ?? 2
  }

  /// The amount as it would be saved, or nil while there is none.
  public var amount: MoneyAmount? {
    switch choice {
    case .quick(let whole):
      guard offersQuickAmounts else { return nil }
      return QuickAmounts.amount(whole, in: currencyCode, scale: scale)
    case .typed:
      guard
        let units = AmountParser.minorUnits(
          from: typedText, decimalSeparator: decimalSeparator, scale: scale)
      else { return nil }
      return MoneyAmount(minorUnits: units, scale: scale, currencyCode: currencyCode)
    case nil:
      return nil
    }
  }

  /// A chip, where chips are offered.
  public mutating func chooseQuick(_ whole: Int64) {
    guard offersQuickAmounts else { return }
    if let suppliedText, suppliedText == typedText { typedText = "" }
    suppliedText = nil
    choice = .quick(whole)
    setAsideChip = nil
  }

  /// Other: the field, keeping anything already typed in it.
  public mutating func chooseTyped() {
    choice = .typed
    setAsideChip = nil
  }

  /// A tap on the amount at the top (the owner's phone test, 2026-12-14): the
  /// field opens holding the chosen chip's amount, ready to change, or empty
  /// when nothing was chosen.
  public mutating func typeFromHeader() {
    switch choice {
    case .quick:
      if let amount {
        typedText = Self.fieldText(for: amount, decimalSeparator: decimalSeparator)
        suppliedText = typedText
      }
      choice = .typed
    case nil:
      choice = .typed
    case .typed:
      // Already the field: only focus moves. A chip set aside by a change of
      // currency stays aside (the review of 2026-12-14).
      break
    }
  }

  /// A currency picked from the list. A chip carries over where the new
  /// currency has them, so $20 becomes €20. Where it has none the field takes
  /// over, keeping anything typed, so $20 never becomes ¥20, and the chip is
  /// set aside: it comes back on a change to a currency with chips while the
  /// field is still empty. A code that is not three letters changes nothing.
  public mutating func changeCurrency(to code: String) {
    guard let code = MoneyAmount.normalizedCode(code) else { return }
    currencyCode = code
    if QuickAmounts.areOffered(in: code) {
      if choice == .typed, let chip = setAsideChip,
        typedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        choice = .quick(chip)
      }
      setAsideChip = nil
    } else {
      if case .quick(let whole) = choice {
        // The chip is the reader's last word: text left behind in the field
        // from before it is stale, and is not brought back as the amount.
        setAsideChip = whole
        typedText = ""
        suppliedText = nil
      }
      choice = .typed
    }
  }

  /// An amount as the field shows it: digits and the separator, with no
  /// grouping and no symbol, so the field reads it back; a whole amount with
  /// no fraction, "20" rather than "20.00".
  public static func fieldText(for amount: MoneyAmount, decimalSeparator: String) -> String {
    let digits = String(amount.minorUnits)
    guard amount.scale > 0 else { return digits }
    let padded = String(repeating: "0", count: max(0, amount.scale + 1 - digits.count)) + digits
    let whole = padded.dropLast(amount.scale)
    let fraction = padded.suffix(amount.scale)
    if fraction.allSatisfy({ $0 == "0" }) { return String(whole) }
    return "\(whole)\(decimalSeparator)\(fraction)"
  }
}

extension SpendingBar {
  /// The start of the bar at `grain` that holds `date`, keyed the way
  /// `SpendingFold.bars` keys its bars: a day's start, or the calendar week's
  /// or month's. A press on the chart is resolved through it, so a press
  /// outside the bars drawn matches none (the review of 2026-12-14).
  public static func start(of date: Date, grain: TrendGrain, calendar: Calendar) -> Date? {
    grain == .day
      ? calendar.startOfDay(for: date)
      : calendar.dateInterval(of: grain.component, for: date)?.start
  }
}

extension SpendingSummary {
  /// The entries in `currencyCode` with no place, dated `first` through
  /// `last`, the newest date first: what Trends' "Not tagged" line opens, to
  /// choose Out or Home (the owner's phone test, 2026-12-14). Entries on one
  /// date keep the order given.
  public static func untagged(
    _ records: [SpendingRecord],
    currencyCode: String,
    from first: CalendarDate,
    through last: CalendarDate
  ) -> [SpendingRecord] {
    guard let code = MoneyAmount.normalizedCode(currencyCode) else { return [] }
    let matching = records.enumerated().filter { _, record in
      record.place == nil && record.amount.currencyCode == code
        && record.date >= first && record.date <= last
    }
    return matching
      .sorted { lhs, rhs in
        lhs.element.date == rhs.element.date ? lhs.offset < rhs.offset : lhs.element.date > rhs.element.date
      }
      .map(\.element)
  }
}

extension SpendingSummary {
  /// Each day's totals for the calendar's month grid, where the figure under a
  /// date is the day's spending (the owner's pick of the design's "The calendar
  /// month, both at once", 2026-12-14). One key per day of `days`
  /// (start-of-day keys in `calendar`, the grid's own) with something
  /// recorded, its totals per currency ordered by code, never added across
  /// currencies (ADR-0067). A day with nothing recorded has no key: no figure,
  /// never a zero.
  public static func dailyTotals(
    of records: [SpendingRecord],
    on days: Set<Date>,
    calendar: Calendar = .current
  ) -> [Date: [SpendingTotal]] {
    var byDay: [Date: [SpendingRecord]] = [:]
    for record in records {
      guard let key = record.date.dayKey(in: calendar), days.contains(key) else { continue }
      byDay[key, default: []].append(record)
    }
    return byDay.mapValues { totals(of: $0) }
  }
}
