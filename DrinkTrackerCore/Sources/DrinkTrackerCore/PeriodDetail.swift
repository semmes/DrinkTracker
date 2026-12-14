import Foundation

/// What was logged in one bar of the Trends chart, by kind (ADR-0028).
///
/// Rows come back in `DrinkType.allCases` order with Health imports last, so
/// the same log always lists the same way. `count` is entries for typed and
/// untyped rows — one entry is one drink (invariant 7) — and the summed
/// sample counts for imports, which is why it is a Double. `standardDrinks`
/// is the row's contribution to the bar in the caller's region: imports
/// contribute their count under every lens (ADR-0014); everything else
/// re-expresses (ADR-0002). A row an older build materialised with
/// `countedDrinks` stripped (ADR-0022) reads as `.type(.other)`, which is
/// what that row now is.
public struct DrinkShare: Hashable, Sendable, Identifiable {
  public enum Kind: Hashable, Sendable {
    case type(DrinkType)
    case importedFromHealth
  }

  public let kind: Kind
  public let count: Double
  public let standardDrinks: Double

  public var id: Kind { kind }

  public init(kind: Kind, count: Double, standardDrinks: Double) {
    self.kind = kind
    self.count = count
    self.standardDrinks = standardDrinks
  }
}

/// How one day stands in the log — the calendar's three-way split
/// (`DayIntensity`) without the magnitude buckets. Entries beat a marker,
/// exactly as `DayIntensity.bucket` decides it; a 0% drink is still `.drinks`.
public enum DayRecord: Hashable, Sendable {
  case drinks
  /// `fromHealth` is true when another app's zero put the marker there
  /// (ADR-0025), so the detail can say "From Apple Health" as the day sheet
  /// does.
  case alcoholFree(fromHealth: Bool)
  case unlogged
}

/// The facts behind one bar on the Trends chart: a calendar day, week or month
/// — the chart's grain (ADR-0059; by default a day on Week and Month, a week on
/// Quarter, a month on Year) — clipped to the range (ADR-0028).
///
/// Every field is an independent, checkable figure in ADR-0006's sense.
/// Nothing here is expressed against the range's average, ranked against
/// other bars, or scaled to the range — the chart draws the average line;
/// this reports the bar. There is deliberately no field for a delta, and a
/// test pins that a day's detail is identical whichever range contains it.
public struct PeriodDetail: Hashable, Sendable {
  /// `.day`, `.weekOfYear`, or `.month` — the grain's `component`.
  public let unit: Calendar.Component
  /// The bar's key — equal to the `DayTotal.date` or `PeriodTotal.start` it
  /// describes, so a view matches it against the bars it drew by equality.
  public let start: Date
  /// Start of the bucket's first day inside the range. Equals `start` but for
  /// a leading bucket that begins before the range — Year's first weekly bar
  /// (ADR-0059) — where `start` is the week's own first day and stays the
  /// bar's key, and this is the day the bar's figures begin on.
  public let firstDay: Date
  /// Start of the bucket's last day inside the range. Equals `start` for a
  /// day bar.
  public let lastDay: Date
  /// Days the full calendar period holds — 1, 7, or 28–31 — counted as the
  /// days that exist, never elapsed hours (`TrendSummary.periodLength`'s reason).
  public let periodLength: Int
  /// ADR-0006's four figures plus the unlogged count, over `summary.dayCount`
  /// days — the days of the period that lie inside the range. Always
  /// `daysWithDrinks + daysAlcoholFree + daysUnlogged == dayCount`.
  public let summary: RecentSummary
  /// For a `.day` bar, which kind of day it is; nil for buckets, whose
  /// `summary` carries the counts.
  public let dayRecord: DayRecord?
  /// What was logged, by kind, in a stable order. Empty when nothing was.
  public let shares: [DrinkShare]
  /// The longest run of consecutive days inside this bar recorded as having no
  /// alcohol (ADR-0033) — markers only, never days with nothing recorded, and
  /// clipped to the bar's own days.
  public let longestAlcoholFreeRun: Int

  /// True while the period runs past the range: the trailing bucket, or the
  /// first one when the grain's buckets do not start where the range does
  /// (weekly bars at Year, whose range starts on the 1st of a month).
  public var isPartial: Bool { summary.dayCount < periodLength }

  /// The bar's height by another name; equal to the bar and to the sum of
  /// `shares` by test.
  public var standardDrinks: Double { summary.totalStandardDrinks }

  public init(
    unit: Calendar.Component,
    start: Date,
    firstDay: Date? = nil,
    lastDay: Date,
    periodLength: Int,
    summary: RecentSummary,
    dayRecord: DayRecord?,
    shares: [DrinkShare],
    longestAlcoholFreeRun: Int = 0
  ) {
    self.unit = unit
    self.start = start
    self.firstDay = firstDay ?? start
    self.lastDay = lastDay
    self.periodLength = periodLength
    self.summary = summary
    self.dayRecord = dayRecord
    self.shares = shares
    self.longestAlcoholFreeRun = longestAlcoholFreeRun
  }
}

extension TrendSummary {

  /// Start-of-day keys for every day of the range, oldest first — the same
  /// walk `dailyTotals` makes, so buckets and the detail see exactly the
  /// same days.
  static func days(in range: TrendRange, endingOn endDate: Date, calendar: Calendar) -> [Date] {
    dayKeys(from: range.startDate(endingOn: endDate, calendar: calendar), through: endDate, calendar: calendar)
  }

  /// ADR-0006's figures over a whole Trends range — what the chart card's
  /// header names beside the range total.
  ///
  /// Built from the same three internals `periodDetail` uses, so the header, a
  /// bar's readout, and the calendar cannot disagree about what a day is. It is
  /// deliberately **not** `daysWithoutDrinks`'s complement: that counts days
  /// whose *total* is zero, so a day whose only drink is 0% ABV falls on the
  /// other side of it, and the header would contradict by one the very bar
  /// sitting under it. The filter before `totalsByDay` matters for the same
  /// reason `periodDetail` filters first — `totalsByDay` walks whatever log it
  /// is handed, not just the range's days.
  public static func rangeSummary(
    range: TrendRange,
    endingOn endDate: Date,
    drinks: [LoggedDrink],
    alcoholFreeDays: Set<Date>,
    region: Region,
    calendar: Calendar = .current
  ) -> RecentSummary {
    summary(of: rangeDays(
      range: range, endingOn: endDate, drinks: drinks,
      alcoholFreeDays: alcoholFreeDays, region: region, calendar: calendar
    ))
  }

  /// The range's days, classified — the one walk both range-level folds share,
  /// so a caller that wants the summary *and* the longest run pays for one pass
  /// rather than two (ADR-0033).
  public static func rangeDays(
    range: TrendRange,
    endingOn endDate: Date,
    drinks: [LoggedDrink],
    alcoholFreeDays: Set<Date>,
    region: Region,
    calendar: Calendar = .current
  ) -> [CalendarDay] {
    let keys = days(in: range, endingOn: endDate, calendar: calendar)
    let keySet = Set(keys)
    let inRange = drinks.filter { keySet.contains(calendar.startOfDay(for: $0.loggedAt)) }
    let totals = totalsByDay(inRange, region: region, calendar: calendar)
    return calendarDays(keys, totalsByDay: totals, alcoholFreeDays: alcoholFreeDays)
  }

  /// The distinct bar keys of a range at a grain, oldest first: the day keys
  /// themselves on daily charts, the calendar-period starts `bucketed` keys on
  /// otherwise. `grain` defaults to the range's own (`defaultGrain`).
  static func bucketStarts(
    range: TrendRange,
    grain: TrendGrain? = nil,
    endingOn endDate: Date,
    calendar: Calendar
  ) -> [Date] {
    let unit = (grain ?? range.defaultGrain).component
    let keys = days(in: range, endingOn: endDate, calendar: calendar)
    guard unit != .day else { return keys }
    var order: [Date] = []
    var seen: Set<Date> = []
    for key in keys {
      guard let start = calendar.dateInterval(of: unit, for: key)?.start else { continue }
      if seen.insert(start).inserted { order.append(start) }
    }
    return order
  }

  /// Start of the bar containing `date` on a chart of `range` ending on
  /// `endDate`, or nil when `date` falls on no bar.
  ///
  /// Selection hands back a continuous x value. On a daily chart a touch
  /// past the last bar (the chart pads its domain) or before the first
  /// resolves to nothing — never a clamp to the nearest bar. On a bucketed
  /// chart the trailing bar is *drawn* across its whole calendar week or
  /// month, so the clip is on the bucket, not the touch: a touch anywhere in
  /// that unit — including its days after today — resolves to the trailing
  /// bar, and a touch past the unit's end resolves to nothing;
  /// `periodDetail` then clips the bucket's days to the range. Day keys are
  /// re-normalised through `startOfDay`; week and month starts come from
  /// `dateInterval(of:for:)`, which is what `bucketed` keys on, so on a
  /// midnight-DST day both agree on 01:00.
  ///
  /// A bucket is a bar when it holds at least one of the range's days: it
  /// starts on or before the range's last day and ends after its first. At the
  /// range's own grain the first bucket starts on the range's first day
  /// (`TrendRange.startDate`), so this is the old "starts inside the range";
  /// at a finer grain the first bucket can start before it — Year's weekly bars
  /// begin with the week holding the 1st of the month eleven back — and a touch
  /// on its drawn days before the range resolves to it, as one on the trailing
  /// bar's days after today does (ADR-0059).
  public static func bucketStart(
    containing date: Date,
    range: TrendRange,
    grain: TrendGrain? = nil,
    endingOn endDate: Date,
    calendar: Calendar = .current
  ) -> Date? {
    let unit = (grain ?? range.defaultGrain).component
    let day = calendar.startOfDay(for: date)
    let firstDay = calendar.startOfDay(for: range.startDate(endingOn: endDate, calendar: calendar))
    let lastDay = calendar.startOfDay(for: endDate)
    guard unit != .day else {
      return day >= firstDay && day <= lastDay ? day : nil
    }
    guard let interval = calendar.dateInterval(of: unit, for: day),
      interval.start <= lastDay, interval.end > firstDay
    else { return nil }
    return interval.start
  }

  /// The bar after (`direction > 0`) or before (`direction < 0`) the bar at
  /// `start`, for VoiceOver's adjustable stepping; nil at either end of the
  /// range, and nil if `start` is not a bar.
  public static func adjacentBucketStart(
    from start: Date,
    direction: Int,
    range: TrendRange,
    grain: TrendGrain? = nil,
    endingOn endDate: Date,
    calendar: Calendar = .current
  ) -> Date? {
    let starts = bucketStarts(range: range, grain: grain, endingOn: endDate, calendar: calendar)
    guard let index = starts.firstIndex(of: start) else { return nil }
    let next = index + (direction > 0 ? 1 : -1)
    return starts.indices.contains(next) ? starts[next] : nil
  }

  /// The facts behind the bar containing `date`, or nil when `date` is
  /// outside the range.
  ///
  /// `healthMarkedDays` is the subset of `alcoholFreeDays` another app's
  /// zero put there (ADR-0025); the view passes both sets, as `CalendarView`
  /// does. The period's days are the range's own walk (`days(in:)`) filtered
  /// to the bucket, so a Santiago week that begins at 01:00 still yields
  /// seven keys matching `alcoholFreeDays` and the per-day sums. One pass
  /// over `drinks` plus the bucket's days — nothing quadratic — so a scrub
  /// across a month re-runs it per frame without a cache.
  public static func periodDetail(
    containing date: Date,
    range: TrendRange,
    grain: TrendGrain? = nil,
    endingOn endDate: Date,
    drinks: [LoggedDrink],
    alcoholFreeDays: Set<Date>,
    healthMarkedDays: Set<Date> = [],
    region: Region,
    calendar: Calendar = .current
  ) -> PeriodDetail? {
    guard let start = bucketStart(containing: date, range: range, grain: grain, endingOn: endDate, calendar: calendar)
    else { return nil }
    let unit = (grain ?? range.defaultGrain).component

    let bucketDays = days(in: range, endingOn: endDate, calendar: calendar).filter { key in
      unit == .day ? key == start : calendar.dateInterval(of: unit, for: key)?.start == start
    }
    guard let firstDay = bucketDays.first, let lastDay = bucketDays.last else { return nil }

    let periodLength = unit == .day
      ? 1
      : (periodLength(of: unit, containing: start, calendar: calendar) ?? bucketDays.count)

    let bucketSet = Set(bucketDays)
    let inBucket = drinks.filter { bucketSet.contains(calendar.startOfDay(for: $0.loggedAt)) }
    let totalsByDay = totalsByDay(inBucket, region: region, calendar: calendar)
    // One classification of the bucket's days, folded twice — the counts and
    // the longest run cannot disagree about what a day is (ADR-0033).
    let classified = calendarDays(bucketDays, totalsByDay: totalsByDay, alcoholFreeDays: alcoholFreeDays)
    let summary = summary(of: classified)

    var dayRecord: DayRecord?
    if unit == .day {
      if totalsByDay[start] != nil {
        dayRecord = .drinks
      } else if alcoholFreeDays.contains(start) {
        dayRecord = .alcoholFree(fromHealth: healthMarkedDays.contains(start))
      } else {
        dayRecord = .unlogged
      }
    }

    return PeriodDetail(
      unit: unit,
      start: start,
      firstDay: firstDay,
      lastDay: lastDay,
      periodLength: periodLength,
      summary: summary,
      dayRecord: dayRecord,
      shares: shares(of: inBucket, region: region),
      longestAlcoholFreeRun: longestAlcoholFreeRun(of: classified)
    )
  }

  /// What was logged among `drinks`, by kind, in a stable order (see
  /// `DrinkShare`). `region` is the caller's current region, never the
  /// entry's (invariant 3).
  public static func shares(of drinks: [LoggedDrink], region: Region) -> [DrinkShare] {
    var sums: [DrinkShare.Kind: (count: Double, drinks: Double)] = [:]
    for drink in drinks {
      let kind: DrinkShare.Kind = drink.isImportedFromHealth ? .importedFromHealth : .type(drink.type)
      var entry = sums[kind, default: (0, 0)]
      entry.count += drink.isImportedFromHealth ? (drink.countedDrinks ?? 0) : 1
      entry.drinks += drink.standardDrinks(in: region)
      sums[kind] = entry
    }
    let order: [DrinkShare.Kind] = DrinkType.allCases.map { .type($0) } + [.importedFromHealth]
    return order.compactMap { kind in
      sums[kind].map { DrinkShare(kind: kind, count: $0.count, standardDrinks: $0.drinks) }
    }
  }
}
