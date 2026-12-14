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

/// A date on the calendar, not an instant (ADR-0067): the day a spending entry
/// belongs to, as the reader picked it. Named in ISO terms ("2026-12-13", the
/// Gregorian calendar) whatever calendar the reader uses, and read back onto
/// the reader's calendar in whatever time zone the device is in, so an entry
/// never moves to the day before when its reader flies west.
///
/// The drink log does not work this way and does not need to: a drink is an
/// instant (when it was logged), and a no-alcohol day is a start-of-day instant
/// from the zone it was recorded in (ADR-0058's "markers stored as instants"
/// limit). A purchase is neither: a tab paid at 01:00 belongs to the evening
/// before, and the reader says which day it was.
public struct CalendarDate: Hashable, Comparable, Sendable {
  public let year: Int
  public let month: Int
  public let day: Int

  private static func gregorian(in timeZone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
  }

  /// A date that exists on the Gregorian calendar, or nil (30 February, month 13).
  public init?(year: Int, month: Int, day: Int) {
    guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
    let utc = Self.gregorian(in: TimeZone(secondsFromGMT: 0)!)
    guard let date = utc.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) else { return nil }
    let back = utc.dateComponents([.year, .month, .day], from: date)
    guard back.year == year, back.month == month, back.day == day else { return nil }
    self.year = year
    self.month = month
    self.day = day
  }

  /// The date `date` falls on in `calendar`'s time zone, named in ISO terms.
  public init(containing date: Date, calendar: Calendar) {
    let components = Self.gregorian(in: calendar.timeZone).dateComponents([.year, .month, .day], from: date)
    year = components.year ?? 1970
    month = components.month ?? 1
    day = components.day ?? 1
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

  /// This date's start-of-day key in `calendar`: the key the package's one day
  /// walk produces (`TrendSummary.dayKeys`), so a spending entry files onto the
  /// same day as a drink logged that day. Built from the date's noon, so on a
  /// day whose midnight does not exist (Santiago, Havana, Cairo, Beirut) it is
  /// the 01:00 `startOfDay` gives, never the day before.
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
/// units, how many decimal places those units have, and the ISO 4217 code.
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

/// How many decimal places a currency's minor unit has, as Foundation knows
/// ISO 4217: 2 for the dollar, 0 for the yen, 3 for the Kuwaiti dinar. Read in
/// the POSIX locale, so the answer is the currency's, not the reader's.
public enum CurrencyDigits {
  public static func digits(for currencyCode: String) -> Int {
    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.numberStyle = .currency
    formatter.currencyCode = MoneyAmount.normalizedCode(currencyCode) ?? "XXX"
    return min(max(formatter.maximumFractionDigits, 0), MoneyAmount.maximumScale)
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

  public var isEmpty: Bool { totals.isEmpty }

  /// One currency's bars at `grain` (the range's own by default): one per bar
  /// the range draws (`TrendSummary.bucketStarts`), each its total, nil where
  /// nothing was recorded. The bars keep the range, as the drink chart's do
  /// (ADR-0058); only the label says "since".
  public func bars(currencyCode: String, grain: TrendGrain? = nil, calendar: Calendar = .current) -> [SpendingBar] {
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
    return SpendingFold(window: window, endDate: endDate, totals: totals(of: inWindow), records: inWindow)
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
