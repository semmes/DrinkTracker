import Foundation
import Testing

@testable import DrinkTrackerCore

/// Spending (ADR-0066, ADR-0067, ADR-0068): money recorded on a day, summed
/// exactly, one currency at a time, with untagged money its own line, and no
/// figure where nothing was recorded.
@Suite("Spending")
struct SpendingTests {

  // MARK: - Fixtures

  private func zoned(_ identifier: String) -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: identifier)!
    cal.firstWeekday = 1
    return cal
  }

  private var utc: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    cal.firstWeekday = 1
    return cal
  }

  private func at(
    _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0,
    in calendar: Calendar
  ) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
  }

  private func day(_ year: Int, _ month: Int, _ day: Int) -> CalendarDate {
    CalendarDate(year: year, month: month, day: day)!
  }

  private func money(_ minorUnits: Int64, _ code: String = "USD", scale: Int = 2) -> MoneyAmount {
    MoneyAmount(minorUnits: minorUnits, scale: scale, currencyCode: code)!
  }

  private func record(
    _ date: CalendarDate, _ minorUnits: Int64, _ place: SpendingPlace? = nil,
    code: String = "USD", scale: Int = 2
  ) -> SpendingRecord {
    SpendingRecord(date: date, amount: money(minorUnits, code, scale: scale), place: place)
  }

  /// A decimal read in the POSIX locale, so "12.50" means twelve and a half
  /// whatever the Mac running the tests is set to.
  private func dec(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
  }

  // MARK: - A date on the calendar

  @Test("A calendar date exists or is nil: 30 February, 29 February in a common year and month 13 are refused")
  func calendarDateValidity() {
    #expect(CalendarDate(year: 2028, month: 2, day: 29) != nil)
    #expect(CalendarDate(year: 2027, month: 2, day: 29) == nil)
    #expect(CalendarDate(year: 2026, month: 2, day: 30) == nil)
    #expect(CalendarDate(year: 2026, month: 13, day: 1) == nil)
    #expect(CalendarDate(year: 2026, month: 0, day: 1) == nil)
    #expect(CalendarDate(year: 2026, month: 4, day: 31) == nil)
    #expect(CalendarDate(year: 0, month: 1, day: 1) == nil)
    // From the Gregorian calendar's first whole year to the last four-digit one.
    #expect(CalendarDate(year: 1583, month: 1, day: 1) != nil)
    #expect(CalendarDate(year: 1582, month: 12, day: 31) == nil)
    #expect(CalendarDate(year: 1582, month: 10, day: 10) == nil)
    #expect(CalendarDate(year: 1500, month: 2, day: 29) == nil)
    #expect(CalendarDate(year: 9999, month: 12, day: 31) != nil)
    #expect(CalendarDate(year: 10000, month: 1, day: 1) == nil)
  }

  @Test("The ISO form round-trips, and the parse is strict")
  func isoRoundTrip() {
    let date = day(2026, 12, 13)
    #expect(date.isoString == "2026-12-13")
    #expect(CalendarDate(isoString: "2026-12-13") == date)
    #expect(day(1600, 1, 2).isoString == "1600-01-02")
    #expect(CalendarDate(isoString: "1600-01-02") == day(1600, 1, 2))
    // Before 1583 there is no date to name, padded or not.
    #expect(CalendarDate(isoString: "0987-01-02") == nil)
    for bad in [
      "2026-1-13", "2026-12-3", "26-12-13", "2026/12/13", "2026-12-13T00:00", " 2026-12-13",
      "+2026-12-13", "2026-02-30", "２０２６-12-13", "2026-١٢-13", "", "2026-12-", "2026--12-13",
      "+026-12-13", "10000-01-01", "1582-10-10", "1500-02-29", "2026-+1-13", "2026-12-+3",
    ] {
      #expect(CalendarDate(isoString: bad) == nil, "\(bad)")
    }
  }

  @Test("An instant names the date it falls on in the calendar's zone")
  func containingAnInstant() {
    let losAngeles = zoned("America/Los_Angeles")
    let lateEvening = at(2026, 12, 13, 23, 30, in: losAngeles)
    #expect(CalendarDate(containing: lateEvening, calendar: losAngeles) == day(2026, 12, 13))
    #expect(CalendarDate(containing: lateEvening, calendar: utc) == day(2026, 12, 14))
    // An instant outside the years a date may name has no date, rather than
    // one the other initializers would refuse.
    // Foundation counts years before the common era upward, so 2026 BC comes
    // through as year 2026 unless its era is read.
    let longAgo = utc.date(from: DateComponents(era: 0, year: 2026, month: 3, day: 15, hour: 12))!
    #expect(CalendarDate(containing: longAgo, calendar: utc) == nil)
    let farFuture = utc.date(from: DateComponents(year: 12026, month: 1, day: 1, hour: 12))!
    #expect(CalendarDate(containing: farFuture, calendar: utc) == nil)
    #expect(CalendarDate(containing: at(1583, 1, 1, in: utc), calendar: utc) == day(1583, 1, 1))
  }

  @Test("A date is named in ISO terms whatever calendar the reader uses")
  func nonGregorianCalendars() throws {
    for identifier: Calendar.Identifier in [.buddhist, .hebrew, .islamicUmmAlQura, .japanese, .persian] {
      var cal = Calendar(identifier: identifier)
      cal.timeZone = TimeZone(secondsFromGMT: 0)!
      let noon = at(2026, 12, 13, 12, in: utc)
      let date = try #require(CalendarDate(containing: noon, calendar: cal))
      #expect(date == day(2026, 12, 13), "\(identifier)")
      let key = try #require(date.dayKey(in: cal))
      #expect(key == cal.startOfDay(for: noon), "\(identifier)")
    }
  }

  @Test("A date's key is the day walk's key, on a day whose midnight does not exist too")
  func dayKeyMatchesTheWalk() throws {
    // Santiago, 2026-09-06: the clocks skip from 00:00 to 01:00, so the day's
    // start is 01:00. The key is built from noon, which no zone skips, so it
    // does not depend on how a skipped midnight is resolved.
    let santiago = zoned("America/Santiago")
    let keys = TrendSummary.dayKeys(
      from: at(2026, 9, 4, in: santiago), through: at(2026, 9, 8, in: santiago), calendar: santiago)
    let dates = [day(2026, 9, 4), day(2026, 9, 5), day(2026, 9, 6), day(2026, 9, 7), day(2026, 9, 8)]
    #expect(dates.compactMap { $0.dayKey(in: santiago) } == keys)
    let transition = try #require(day(2026, 9, 6).dayKey(in: santiago))
    #expect(santiago.component(.hour, from: transition) == 1)
    #expect(santiago.component(.day, from: transition) == 6)
    // And the date an instant on the transition day names files back onto it.
    let earlyMorning = at(2026, 9, 6, 1, 30, in: santiago)
    #expect(CalendarDate(containing: earlyMorning, calendar: santiago)?.dayKey(in: santiago) == transition)
  }

  @Test("A date's key is the walk's key in every zone, from twelve hours behind UTC to fourteen ahead")
  func dayKeyInEveryZone() throws {
    let zones = [
      "Etc/GMT+12", "Pacific/Pago_Pago", "Pacific/Honolulu", "America/Santiago", "America/Havana",
      "America/New_York", "UTC", "Africa/Cairo", "Asia/Beirut", "Asia/Kolkata", "Asia/Kathmandu",
      "Australia/Lord_Howe", "Pacific/Auckland", "Pacific/Chatham", "Pacific/Apia", "Pacific/Kiritimati",
    ]
    // Ordinary days and the year's clock changes in the zones above.
    let dates = [
      day(2026, 1, 15), day(2026, 3, 8), day(2026, 4, 5), day(2026, 9, 6), day(2026, 9, 27),
      day(2026, 10, 4), day(2026, 11, 1), day(2026, 12, 13),
    ]
    for identifier in zones {
      let cal = zoned(identifier)
      for date in dates {
        let noon = at(date.year, date.month, date.day, 12, in: cal)
        let walk = TrendSummary.dayKeys(
          from: noon.addingTimeInterval(-2 * 86_400), through: noon.addingTimeInterval(2 * 86_400), calendar: cal)
        let expected = walk.first { key in
          let parts = cal.dateComponents([.year, .month, .day], from: key)
          return parts.year == date.year && parts.month == date.month && parts.day == date.day
        }
        let key = try #require(date.dayKey(in: cal), "\(identifier) \(date.isoString)")
        #expect(key == expected, "\(identifier) \(date.isoString)")
        #expect(CalendarDate(containing: key, calendar: cal) == date, "\(identifier) \(date.isoString)")
      }
    }
  }

  @Test("A date stays on its day when the reader changes zone")
  func dateTravels() throws {
    let tokyo = zoned("Asia/Tokyo")
    let honolulu = zoned("Pacific/Honolulu")
    let date = day(2026, 12, 13)
    let tokyoKey = try #require(date.dayKey(in: tokyo))
    let honoluluKey = try #require(date.dayKey(in: honolulu))
    #expect(CalendarDate(containing: tokyoKey, calendar: tokyo) == date)
    #expect(CalendarDate(containing: honoluluKey, calendar: honolulu) == date)
    #expect(tokyoKey != honoluluKey)
  }

  @Test("Dates order by year, then month, then day")
  func dateOrder() {
    #expect(day(2025, 12, 31) < day(2026, 1, 1))
    #expect(day(2026, 1, 31) < day(2026, 2, 1))
    #expect(day(2026, 2, 1) < day(2026, 2, 2))
    #expect(!(day(2026, 2, 2) < day(2026, 2, 2)))
  }

  // MARK: - An amount

  @Test("An amount is positive, in a scale ISO 4217 can have, with a three-letter code")
  func amountValidity() {
    #expect(MoneyAmount(minorUnits: 0, scale: 2, currencyCode: "USD") == nil)
    #expect(MoneyAmount(minorUnits: -1250, scale: 2, currencyCode: "USD") == nil)
    #expect(MoneyAmount(minorUnits: 1250, scale: -1, currencyCode: "USD") == nil)
    #expect(MoneyAmount(minorUnits: 1250, scale: 5, currencyCode: "USD") == nil)
    for bad in ["US", "USDX", "U$D", "123", "", "ÜSD", "U D"] {
      #expect(MoneyAmount(minorUnits: 1250, scale: 2, currencyCode: bad) == nil, "\(bad)")
    }
    #expect(MoneyAmount(minorUnits: 1250, scale: 2, currencyCode: "usd")?.currencyCode == "USD")
    #expect(MoneyAmount(minorUnits: 1250, scale: 4, currencyCode: "CLF") != nil)
  }

  @Test("An amount's value is exact, past what a double can hold")
  func amountValueIsExact() {
    let twelveFifty: Decimal = dec("12.50")
    #expect(money(1250).value == twelveFifty)
    let oneCent: Decimal = dec("0.01")
    #expect(money(1).value == oneCent)
    // 2^53 + 1 yen: the amount Phase 0 sent through iCloud and back.
    let yen = money(9_007_199_254_740_993, "JPY", scale: 0)
    #expect(yen.value.description == "9007199254740993")
    let largest = money(Int64.max, "JPY", scale: 0)
    #expect(largest.value.description == "9223372036854775807")
    let fils: Decimal = dec("12.345")
    #expect(money(12_345, "KWD", scale: 3).value == fils)
  }

  @Test("A new amount takes the digits its currency is shown with, whatever the reader's locale")
  func currencyDigits() {
    #expect(CurrencyDigits.digits(for: "USD") == 2)
    #expect(CurrencyDigits.digits(for: "EUR") == 2)
    #expect(CurrencyDigits.digits(for: "GBP") == 2)
    #expect(CurrencyDigits.digits(for: "EGP") == 2)
    #expect(CurrencyDigits.digits(for: "JPY") == 0)
    #expect(CurrencyDigits.digits(for: "ISK") == 0)
    #expect(CurrencyDigits.digits(for: "KWD") == 3)
    #expect(CurrencyDigits.digits(for: "jpy") == 0)
    // A code that is not three letters has no digits rather than a guess.
    #expect(CurrencyDigits.digits(for: "US") == nil)
    #expect(CurrencyDigits.digits(for: "") == nil)
    #expect(CurrencyDigits.digits(for: "U$D") == nil)
  }

  // MARK: - Totals

  @Test("A sum is exact to the minor unit: ten cents and twenty cents are thirty")
  func sumsAreExact() throws {
    let date = day(2026, 12, 13)
    let totals = SpendingSummary.totals(of: [record(date, 10), record(date, 20)])
    let thirty: Decimal = dec("0.30")
    #expect(try #require(totals.first).total == thirty)
    let pennies = (0..<1000).map { _ in record(date, 1) }
    let ten: Decimal = dec("10.00")
    let penniesTotal = try #require(SpendingSummary.totals(of: pennies).first)
    #expect(penniesTotal.total == ten)
    #expect(penniesTotal.entryCount == 1000)
  }

  @Test("Currencies are never summed together: one total per currency, ordered by code")
  func currenciesStayApart() {
    let date = day(2026, 12, 13)
    let totals = SpendingSummary.totals(of: [
      record(date, 2400, code: "USD"), record(date, 1000, code: "EUR"), record(date, 1800, code: "USD"),
      record(date, 1500, code: "JPY", scale: 0),
    ])
    #expect(totals.map(\.currencyCode) == ["EUR", "JPY", "USD"])
    let usd: Decimal = dec("42.00")
    let eur: Decimal = dec("10.00")
    let jpy: Decimal = dec("1500")
    let byCode: [Decimal] = [eur, jpy, usd]
    #expect(totals.map(\.total) == byCode)
    #expect(totals.map(\.entryCount) == [1, 1, 2])
  }

  @Test("Amounts in one currency at two scales add by value")
  func scalesAddByValue() throws {
    let date = day(2026, 12, 13)
    let total = try #require(
      SpendingSummary.totals(of: [record(date, 1250, code: "USD", scale: 2), record(date, 5, code: "USD", scale: 0)]).first)
    let seventeenFifty: Decimal = dec("17.50")
    #expect(total.total == seventeenFifty)
  }

  @Test("Each place's line sums with the untagged line to the total, and untagged money is never filed under a place")
  func linesByPlace() throws {
    let date = day(2026, 12, 13)
    let total = try #require(
      SpendingSummary.totals(of: [
        record(date, 2400, .out), record(date, 1800, .home), record(date, 1000),
        record(date, 600, .out), record(date, 250),
      ]).first)
    let out: Decimal = dec("30.00")
    let home: Decimal = dec("18.00")
    let untagged: Decimal = dec("12.50")
    let all: Decimal = dec("60.50")
    #expect(total.out == out)
    #expect(total.home == home)
    #expect(total.untagged == untagged)
    #expect(total.total == all)
    #expect(total.amount(for: .out) == out)
    #expect(total.amount(for: .home) == home)
    #expect(total.amount(for: nil) == untagged)
    let zero = Decimal(0)
    let lines: Decimal = (total.out ?? zero) + (total.home ?? zero) + (total.untagged ?? zero)
    #expect(lines == total.total)
  }

  @Test("A place with nothing recorded has no line, never zero")
  func absentLinesAreNil() throws {
    let date = day(2026, 12, 13)
    let onlyOut = try #require(SpendingSummary.totals(of: [record(date, 2400, .out)]).first)
    #expect(onlyOut.home == nil)
    #expect(onlyOut.untagged == nil)
    let onlyUntagged = try #require(SpendingSummary.totals(of: [record(date, 2400)]).first)
    #expect(onlyUntagged.out == nil)
    #expect(onlyUntagged.home == nil)
    let twentyFour: Decimal = dec("24.00")
    #expect(onlyUntagged.untagged == twentyFour)
  }

  @Test("Nothing recorded is no figure, not zero")
  func emptyIsNoFigure() {
    #expect(SpendingSummary.totals(of: []).isEmpty)
    let date = day(2026, 12, 13)
    let otherDay: Set<Date> = Set([day(2026, 12, 12)].compactMap { $0.dayKey(in: utc) })
    #expect(otherDay.count == 1)
    #expect(SpendingSummary.totals(of: [record(date, 2400)], on: otherDay, calendar: utc).isEmpty)
  }

  @Test("Totals over a set of days count only the records dated on them")
  func totalsOnDays() {
    let keys: Set<Date> = Set([day(2026, 12, 1), day(2026, 12, 2)].compactMap { $0.dayKey(in: utc) })
    #expect(keys.count == 2)
    let totals = SpendingSummary.totals(
      of: [record(day(2026, 12, 1), 1000), record(day(2026, 12, 2), 500), record(day(2026, 12, 3), 9900)],
      on: keys, calendar: utc)
    let fifteen: Decimal = dec("15.00")
    #expect(totals.map(\.total) == [fifteen])
    #expect(totals.map(\.entryCount) == [2])
  }

  // MARK: - A Trends range

  /// Sunday 13 December 2026, UTC, Sunday-first.
  private var today: Date { at(2026, 12, 13, 18, in: utc) }

  @Test("While spending is younger than the range, the window starts at its first entry and says so")
  func clipAtSpendingsFirstEntry() throws {
    let records = [record(day(2026, 11, 3), 2400, .out), record(day(2026, 12, 12), 1800, .home)]
    let fold = SpendingSummary.fold(records, range: .quarter, endingOn: today, calendar: utc)
    #expect(fold.window.isClipped)
    #expect(fold.window.firstDay == day(2026, 11, 3).dayKey(in: utc))
    // 3 November through 13 December.
    #expect(fold.window.dayCount == 41)
    let total: Decimal = dec("42.00")
    #expect(fold.totals.map(\.total) == [total])
    #expect(!fold.isEmpty)
  }

  @Test("Spending older than the range leaves the range whole and stays out of its totals")
  func olderSpendingIsOutside() {
    let records = [record(day(2026, 1, 15), 9900), record(day(2026, 12, 10), 2400)]
    let fold = SpendingSummary.fold(records, range: .month, endingOn: today, calendar: utc)
    #expect(!fold.window.isClipped)
    #expect(fold.window.dayCount == 30)
    let total: Decimal = dec("24.00")
    #expect(fold.totals.map(\.total) == [total])
  }

  @Test("A range with nothing recorded in it has no figure, and a future date is in no window")
  func emptyRange() {
    let older = SpendingSummary.fold([record(day(2026, 1, 15), 9900)], range: .week, endingOn: today, calendar: utc)
    #expect(older.isEmpty)
    #expect(older.totals.isEmpty)
    let future = SpendingSummary.fold([record(day(2026, 12, 20), 9900)], range: .week, endingOn: today, calendar: utc)
    #expect(future.isEmpty)
    #expect(!future.window.isClipped)
    let none = SpendingSummary.fold([], range: .year, endingOn: today, calendar: utc)
    #expect(none.isEmpty)
    #expect(!none.window.isClipped)
  }

  @Test("The drink log's first record does not clip spending's window; spending's own first entry does")
  func spendingClipsOnItsOwn() {
    // Spending first recorded today: the window is today alone, whatever the
    // drink log holds.
    let fold = SpendingSummary.fold([record(day(2026, 12, 13), 2400)], range: .year, endingOn: today, calendar: utc)
    #expect(fold.window.isClipped)
    #expect(fold.window.dayCount == 1)
  }

  @Test("On a day whose midnight does not exist, an entry lands in the window and on its own bar")
  func midnightTransitionWindow() throws {
    let santiago = zoned("America/Santiago")
    let end = at(2026, 9, 8, 18, in: santiago)
    let fold = SpendingSummary.fold(
      [record(day(2026, 9, 6), 1200, code: "CLP", scale: 0), record(day(2026, 9, 2), 800, code: "CLP", scale: 0)],
      range: .week, endingOn: end, calendar: santiago)
    let total: Decimal = dec("2000")
    #expect(fold.totals.map(\.total) == [total])
    let bars = fold.bars(currencyCode: "CLP")
    #expect(bars.count == 7)
    let transition = try #require(day(2026, 9, 6).dayKey(in: santiago))
    let twelveHundred: Decimal = dec("1200")
    #expect(bars.first { $0.start == transition }?.total == twelveHundred)
    #expect(bars.compactMap(\.total).count == 2)
  }

  @Test("Year's bars are its months: a month with nothing recorded has no bar, never zero")
  func yearBarsByMonth() throws {
    let records = [
      record(day(2026, 3, 3), 4000, .out), record(day(2026, 3, 20), 1600, .home),
      record(day(2026, 6, 1), 2100), record(day(2026, 12, 12), 620, .out),
      record(day(2026, 6, 2), 1000, code: "GBP"),
    ]
    let fold = SpendingSummary.fold(records, range: .year, endingOn: today, calendar: utc)
    let bars = fold.bars(currencyCode: "USD")
    #expect(bars.count == 12)
    #expect(bars.map(\.start) == TrendSummary.bucketStarts(range: .year, endingOn: today, calendar: utc))
    let march: Decimal = dec("56.00")
    let june: Decimal = dec("21.00")
    let december: Decimal = dec("6.20")
    #expect(bars.map(\.total) == [nil, nil, march, nil, nil, june, nil, nil, nil, nil, nil, december])
    // The pound's month is the pound's alone.
    let pounds = fold.bars(currencyCode: "GBP")
    let tenPounds: Decimal = dec("10.00")
    #expect(pounds.compactMap(\.total) == [tenPounds])
    #expect(fold.bars(currencyCode: "EUR").allSatisfy { $0.total == nil })
    #expect(fold.bars(currencyCode: "nope").isEmpty)
    #expect(fold.bars(currencyCode: "usd") == bars)
  }

  @Test("A bar holds only the window's entries: not one before the range in its first week, nor one after today")
  func barsHoldOnlyTheWindow() throws {
    // Year runs from Thursday 1 January 2026, so its first weekly bar is the
    // week of Sunday 28 December 2025, and an entry on the 29th shares it.
    let records = [
      record(day(2026, 1, 1), 300), record(day(2025, 12, 29), 5000),
      record(day(2026, 12, 12), 100), record(day(2026, 12, 20), 6900),
    ]
    let fold = SpendingSummary.fold(records, range: .year, endingOn: today, calendar: utc)
    let total: Decimal = dec("4.00")
    #expect(fold.totals.map(\.total) == [total])
    let firstWeek = try #require(fold.bars(currencyCode: "USD", grain: .week).first)
    #expect(firstWeek.start == at(2025, 12, 28, 0, in: utc))
    let three: Decimal = dec("3.00")
    #expect(firstWeek.total == three)
    let december: Decimal = dec("1.00")
    #expect(fold.bars(currencyCode: "USD").last?.total == december)
  }

  @Test("A fold far from UTC cuts its window, keys its bars and counts its days in its own zone")
  func farZones() throws {
    for identifier in ["Pacific/Pago_Pago", "Pacific/Kiritimati", "Pacific/Auckland"] {
      let cal = zoned(identifier)
      let end = at(2026, 12, 13, 18, in: cal)
      let fold = SpendingSummary.fold(
        [record(day(2026, 11, 3), 2400), record(day(2026, 12, 13), 600)],
        range: .quarter, endingOn: end, calendar: cal)
      #expect(fold.window.isClipped, "\(identifier)")
      let first = try #require(fold.window.firstDay)
      #expect(CalendarDate(containing: first, calendar: cal) == day(2026, 11, 3), "\(identifier)")
      let last = try #require(fold.window.days.last)
      #expect(CalendarDate(containing: last, calendar: cal) == day(2026, 12, 13), "\(identifier)")
      let thirty: Decimal = dec("30.00")
      #expect(fold.totals.map(\.total) == [thirty], "\(identifier)")
      let todayKey = try #require(day(2026, 12, 13).dayKey(in: cal))
      let six: Decimal = dec("6.00")
      let daily = fold.bars(currencyCode: "USD", grain: .day)
      #expect(daily.first { $0.start == todayKey }?.total == six, "\(identifier)")
      let onToday = SpendingSummary.totals(of: [record(day(2026, 12, 13), 600)], on: [todayKey], calendar: cal)
      #expect(onToday.map(\.total) == [six], "\(identifier)")
    }
  }

  @Test("The bars follow the grain the reader picks, as the drink chart's do")
  func barsFollowTheGrain() {
    let records = [record(day(2026, 12, 1), 1000), record(day(2026, 12, 2), 500), record(day(2026, 12, 9), 700)]
    let fold = SpendingSummary.fold(records, range: .year, endingOn: today, calendar: utc)
    let weekly = fold.bars(currencyCode: "USD", grain: .week)
    #expect(weekly.map(\.start) == TrendSummary.bucketStarts(range: .year, grain: .week, endingOn: today, calendar: utc))
    // 1 and 2 December share the week of Sunday 29 November; 9 December is
    // the next week's.
    let firstWeek: Decimal = dec("15.00")
    let secondWeek: Decimal = dec("7.00")
    #expect(weekly.compactMap(\.total) == [firstWeek, secondWeek])
    let daily = fold.bars(currencyCode: "USD", grain: .day)
    #expect(daily.count == TrendSummary.bucketStarts(range: .year, grain: .day, endingOn: today, calendar: utc).count)
    #expect(daily.compactMap(\.total).count == 3)
  }

  // MARK: - Reading a typed amount

  @Test("A typed amount is read at the currency's scale")
  func parseAtScale() {
    #expect(AmountParser.minorUnits(from: "12.50", decimalSeparator: ".", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: "12.5", decimalSeparator: ".", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: "12", decimalSeparator: ".", scale: 2) == 1200)
    #expect(AmountParser.minorUnits(from: "12.", decimalSeparator: ".", scale: 2) == 1200)
    #expect(AmountParser.minorUnits(from: ".5", decimalSeparator: ".", scale: 2) == 50)
    #expect(AmountParser.minorUnits(from: "0012.50", decimalSeparator: ".", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: " 12.50 ", decimalSeparator: ".", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: "1500", decimalSeparator: ".", scale: 0) == 1500)
    #expect(AmountParser.minorUnits(from: "12.345", decimalSeparator: ".", scale: 3) == 12_345)
    #expect(AmountParser.minorUnits(from: "0", decimalSeparator: ".", scale: 2) == 0)
    #expect(AmountParser.minorUnits(from: "12.50\n", decimalSeparator: ".", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: "\t12.50", decimalSeparator: ".", scale: 2) == 1250)
  }

  @Test("The other separator, grouping, signs, symbols and extra digits are refused, never guessed")
  func parseRefuses() {
    for bad in [
      "12,50", "1,250.00", "12.505", "12.5.0", "-12", "+12", "$12", "12 50", "", ".", "12e2",
      "½", "1²", "12\u{2009}50", "∞", "12\u{FF0E}50", "12.500", "1\u{00A0}250", "1\u{202F}250", "1'250",
      "\u{0661}\u{066C}\u{0662}\u{0665}\u{0660}\u{066B}\u{0660}\u{0660}",
    ] {
      #expect(AmountParser.minorUnits(from: bad, decimalSeparator: ".", scale: 2) == nil, "\(bad)")
    }
    // Germany: the comma is the separator, and the full stop is refused.
    #expect(AmountParser.minorUnits(from: "12,50", decimalSeparator: ",", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: "12.50", decimalSeparator: ",", scale: 2) == nil)
    #expect(AmountParser.minorUnits(from: "1.250,50", decimalSeparator: ",", scale: 2) == nil)
    // Yen: no separator at all, by any route.
    #expect(AmountParser.minorUnits(from: "12.5", decimalSeparator: ".", scale: 0) == nil)
    #expect(AmountParser.minorUnits(from: "1500.", decimalSeparator: ".", scale: 0) == nil)
    #expect(AmountParser.minorUnits(from: "1500\u{066B}0", decimalSeparator: ".", scale: 0) == nil)
    #expect(AmountParser.minorUnits(from: "12.3456", decimalSeparator: ".", scale: 3) == nil)
    #expect(AmountParser.minorUnits(from: "12", decimalSeparator: ".", scale: 5) == nil)
    #expect(AmountParser.minorUnits(from: "12", decimalSeparator: ".", scale: -1) == nil)
  }

  @Test("Digits of any script are read, and the Arabic decimal separator beside the locale's own")
  func parseScripts() {
    // What an Egyptian phone's keypad types: Arabic-Indic digits and U+066B.
    #expect(AmountParser.minorUnits(from: "١٢٫٥٠", decimalSeparator: ".", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: "١٢٫٥٠", decimalSeparator: ",", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: "۱۲٫۵", decimalSeparator: ".", scale: 2) == 1250)
    #expect(AmountParser.minorUnits(from: "１２", decimalSeparator: ".", scale: 2) == 1200)
    // Two separators are still two, whichever they are.
    #expect(AmountParser.minorUnits(from: "1.2٫5", decimalSeparator: ".", scale: 2) == nil)
  }

  @Test("An amount too large for 64 bits is refused, and the largest that fits is read exactly")
  func parseOverflow() {
    #expect(AmountParser.minorUnits(from: "92233720368547758.07", decimalSeparator: ".", scale: 2) == Int64.max)
    #expect(AmountParser.minorUnits(from: "92233720368547758.08", decimalSeparator: ".", scale: 2) == nil)
    #expect(AmountParser.minorUnits(from: "9223372036854775807", decimalSeparator: ".", scale: 0) == Int64.max)
    #expect(AmountParser.minorUnits(from: "9223372036854775808", decimalSeparator: ".", scale: 0) == nil)
    #expect(AmountParser.minorUnits(from: "99999999999999999999999", decimalSeparator: ".", scale: 0) == nil)
  }
}
