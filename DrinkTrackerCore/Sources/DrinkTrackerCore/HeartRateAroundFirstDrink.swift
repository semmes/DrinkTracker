import Foundation

// Heart rate around a day's first drink (ADR-0073): the two hours before it
// and the three after, each beside the same clock hours on days recorded as
// no alcohol. It is for someone who wears a watch in the evening and takes it
// off at night, who gets little from the rows that need a night's sleep.
//
// The idea as asked was the hours after against the hours before, and that
// misleads: heart rate falls through an evening with no drink in it, and
// dinner raises it. So nothing here relates one row to the other, and each
// hour is set beside itself on another day. The plan works it through
// (`docs/tallyist-daytime-watch-plan.md`, "Why before and after alone
// misleads"), and the ten rules cited below are its own.
//
// `HealthPairing`'s three rules hold here by the same means. Each row is two
// figures and two counts with nothing that relates them. One floor hides both
// rows together. And the log alone says which column a day is in: a reading
// decides whether a day can be averaged, never whether anything was drunk.

/// Heart rate by clock hour, held for one render. An hour without a reading
/// is absent, never zero.
public struct HourlyHeartRate: Hashable, Sendable {
  private var still: [Int: Double] = [:]
  private var measured: Set<Int> = []

  /// One average per clock hour, each keyed by the hour it starts in, so a
  /// watch that measures more often doesn't count for more (rule 3).
  ///
  /// `still` comes from the readings marked as taken while still, and is what
  /// the figures use. `all` comes from every reading, marked or not, and only
  /// says that somebody was wearing something: `wasWornToBed` asks it.
  ///
  /// Both have to be averages for a whole hour. Anything else is passed over,
  /// or one reading handed in as it came would stand for the hour around it.
  public init(still: [HealthSample], all: [HealthSample]) {
    for hour in still where Self.isAnHour(hour) { self.still[Self.key(hour.start)] = hour.value }
    measured = Set((still + all).filter(Self.isAnHour).map { Self.key($0.start) })
  }

  func whileStill(inHourFrom start: Date) -> Double? { still[Self.key(start)] }
  func hasReading(inHourFrom start: Date) -> Bool { measured.contains(Self.key(start)) }

  private static func isAnHour(_ average: HealthSample) -> Bool {
    average.value.isFinite && abs(average.end.timeIntervalSince(average.start) - 3600) < 1
  }

  /// Whole minutes, so two routes to one hour can't miss each other by the
  /// rounding of a `Double`.
  private static func key(_ date: Date) -> Int {
    Int((date.timeIntervalSinceReferenceDate / 60).rounded())
  }
}

/// A day with a drink in it, and the clock hours around its first one.
public struct FirstDrinkDay: Hashable, Sendable {
  /// The day, from 6 AM to 6 AM as the other Health rows count it (rule 1).
  public let night: DrinkingNight
  /// The two clock hours before the hour mark nearest the first drink, by
  /// their first moments, oldest first.
  public let before: [Date]
  /// The three clock hours from that mark on.
  public let after: [Date]

  public static let hoursBefore = 2
  public static let hoursAfter = 3

  init(night: DrinkingNight, firstDrinkAt instant: Date, calendar: Calendar) {
    let mark = Self.nearestHour(to: instant, calendar: calendar)
    // Elapsed hours, not clock hours, so the five are real ones on the night
    // the clocks change.
    func hour(_ offset: Int) -> Date { mark.addingTimeInterval(Double(offset) * 3600) }
    self.night = night
    self.before = (-Self.hoursBefore..<0).map(hour)
    self.after = (0..<Self.hoursAfter).map(hour)
  }

  /// The hour mark nearest `instant`, half past going up (rule 2).
  private static func nearestHour(to instant: Date, calendar: Calendar) -> Date {
    guard let hour = calendar.dateInterval(of: .hour, for: instant) else { return instant }
    return instant.timeIntervalSince(hour.start) < 30 * 60 ? hour.start : hour.end
  }
}

/// The days either column can use, from the log alone.
public struct FirstDrinkDays: Hashable, Sendable {
  /// Days whose first drink has a time somebody gave.
  public let drinks: [FirstDrinkDay]
  /// Days recorded as no alcohol, with nothing logged in them.
  public let noDrinks: [DrinkingNight]
  /// The calendar the days and hours above were cut with. The figures use it
  /// too, since the same hours asked for in another zone are other hours.
  let calendar: Calendar

  init(drinks: [FirstDrinkDay], noDrinks: [DrinkingNight], calendar: Calendar) {
    self.drinks = drinks
    self.noDrinks = noDrinks
    self.calendar = calendar
  }

  /// Whether the log could fill both columns, before any reading exists.
  /// Without this there is nothing to ask Health for. The rows' own floor
  /// counts days that also have readings, which is never more.
  public func clearsGate(minimumDays: Int) -> Bool {
    drinks.count >= minimumDays && noDrinks.count >= minimumDays
  }

  /// How many days each column needs, or nil where the rows don't show.
  ///
  /// The floor resting heart rate and sleep have at that range, but nothing
  /// at Week. A week has five days that can count, so one column never holds
  /// more than two. At two, a real difference of 5 beats comes out backwards
  /// about one time in five, for somebody whose evenings sit 6 beats from
  /// their usual (decision 7).
  public static func minimumDays(at range: TrendRange) -> Int? {
    switch range {
    case .week: nil
    case .month, .quarter, .year: PairedFigures.minimumNights(at: range)
    }
  }
}

/// The two rows. Each pairs the days with drinks and the days without, and
/// its `nights` are days that run from 6 AM to 6 AM. The number beside "no
/// drinks" is the fewest days behind any hour the row used.
///
/// A test pins the stored properties to these two, as one does for
/// `PairedFigures`: there is no figure here for how the rows compare.
public struct FirstDrinkFigures: Hashable, Sendable {
  public let before: PairedFigures
  public let after: PairedFigures

  public init(before: PairedFigures, after: PairedFigures) {
    self.before = before
    self.after = after
  }
}

extension HealthPairing {

  /// The days the two rows could use, from `buckets` and the log.
  ///
  /// The columns are the buckets' own, which is where rules 9 and 10 come
  /// from. No drinks is only days recorded as no alcohol, and never last
  /// night: that second one is `nights(completeBy:)`'s, so the buckets have to
  /// be cut from nights that have ended.
  ///
  /// A day with drinks is left out when nobody gave its first drink a time
  /// (rule 8). Two kinds are known. A drink another app sent through Health
  /// carries that app's time. And noon is what the calendar stamps on a past
  /// day when nothing better is known. The day is left out whole: its second
  /// drink says when the second drink was, not when the evening began.
  public static func firstDrinkDays(
    in buckets: NightBuckets, drinks: [LoggedDrink], calendar: Calendar
  ) -> FirstDrinkDays {
    // One walk through both in order. Asking the calendar which day each
    // drink belongs to costs more than the rest of this put together.
    let nights = distinct(buckets.drinks).sorted { $0.evening < $1.evening }
    var left = drinks.sorted { $0.loggedAt < $1.loggedAt }[...]
    let days = nights.compactMap { night -> FirstDrinkDay? in
      left = left.drop { $0.loggedAt < night.drinkWindow.start }
      guard let first = left.first?.loggedAt, night.drinkWindow.holds(first) else { return nil }
      // Two drinks at one moment: one of them having a time is enough, and
      // the answer can't depend on which the log lists first.
      let isGiven = left.prefix { $0.loggedAt == first }
        .contains { isTimeGiven($0, calendar: calendar) }
      return isGiven ? FirstDrinkDay(night: night, firstDrinkAt: first, calendar: calendar) : nil
    }
    return FirstDrinkDays(drinks: days, noDrinks: distinct(buckets.noDrinks), calendar: calendar)
  }

  /// The two rows, or nil while either column is short of `minimumDays`.
  ///
  /// Each clock hour is averaged over the no-alcohol days first. Then a day
  /// with drinks gives each row two numbers: the mean of its own hours, and
  /// the mean of those same clock hours on no-alcohol days. A column is the
  /// mean of its numbers. So the two columns always hold the same hours in
  /// the same proportions (rule 4), and every day with drinks weighs the
  /// same however many of its hours had a reading. Averaging the no-alcohol
  /// days whole would be simpler, and would set seven o'clock beside noon.
  public static func firstDrinkFigures(
    _ days: FirstDrinkDays, heartRate: HourlyHeartRate, minimumDays: Int
  ) -> FirstDrinkFigures? {
    let calendar = days.calendar
    let floor = max(1, minimumDays)
    guard days.clearsGate(minimumDays: floor) else { return nil }

    // Whether a night was slept in is asked by every late hour in it.
    var answers: [Date: Bool] = [:]
    func wornToBed(_ night: DrinkingNight) -> Bool {
      if let known = answers[night.evening] { return known }
      let answer = wasWornToBed(night, heartRate: heartRate, calendar: calendar)
      answers[night.evening] = answer
      return answer
    }

    // Rule 5: an hour with too few no-alcohol days behind it has no usual
    // figure, which leaves it out of both columns.
    var usual: [Int: UsualHour] = [:]
    let clockHours = Set(
      days.drinks.flatMap { $0.before + $0.after }.map { calendar.component(.hour, from: $0) })
    for hour in clockHours {
      var values: [Double] = []
      var evenings: [Date] = []
      for night in days.noDrinks {
        guard
          let start = start(ofClockHour: hour, in: night, calendar: calendar),
          let value = heartRate.whileStill(inHourFrom: start),
          !(isLate(hour) && wornToBed(night))
        else { continue }
        values.append(value)
        evenings.append(night.evening)
      }
      if values.count >= floor, let first = evenings.min(), let last = evenings.max() {
        usual[hour] = UsualHour(
          average: mean(values), days: values.count, firstEvening: first, lastEvening: last)
      }
    }

    func usable(_ starts: [Date]) -> [(own: Double, usual: UsualHour)] {
      starts.compactMap { start in
        let hour = calendar.component(.hour, from: start)
        guard let own = heartRate.whileStill(inHourFrom: start), let usual = usual[hour]
        else { return nil }
        // The night an hour belongs to isn't always the day's own: 5 AM
        // before a 7 AM drink is the end of the night before.
        if isLate(hour), let night = DrinkingNight.containing(start, calendar: calendar),
          wornToBed(night)
        {
          return nil
        }
        return (own, usual)
      }
    }

    var before = Row()
    var after = Row()
    for day in days.drinks {
      let hoursBefore = usable(day.before)
      let hoursAfter = usable(day.after)
      // Rule 6, counted after rules 5 and 7 have taken their hours out.
      guard hoursBefore.count >= hoursNeededBefore, hoursAfter.count >= hoursNeededAfter
      else { continue }
      before.add(hoursBefore, on: day.night.evening)
      after.add(hoursAfter, on: day.night.evening)
    }
    guard let before = before.figures(minimumDays: floor), let after = after.figures(minimumDays: floor)
    else { return nil }
    return FirstDrinkFigures(before: before, after: after)
  }

  // MARK: - The rules' parts

  /// Rule 6: a day counts with a reading in one of the two hours before the
  /// first drink and two of the three after.
  static let hoursNeededBefore = 1
  static let hoursNeededAfter = 2
  /// Rule 7: the hours left out of a night the watch was worn to bed begin
  /// here, and end with the day at 6 AM.
  static let bedtimeHour = 22
  /// Rule 7: a reading in this hour is what says it was worn to bed. Late
  /// enough that a night out until two keeps its hours.
  static let asleepHour = 4

  /// One clock hour on no-alcohol days.
  private struct UsualHour {
    let average: Double
    let days: Int
    let firstEvening: Date
    let lastEvening: Date
  }

  /// One row as it fills, a day with drinks at a time.
  private struct Row {
    private var own: [Double] = []
    private var usual: [Double] = []
    private var fewestBehind = Int.max
    private var firstEvening = Date.distantFuture
    private var lastEvening = Date.distantPast

    mutating func add(_ hours: [(own: Double, usual: UsualHour)], on evening: Date) {
      own.append(mean(hours.map(\.own)))
      usual.append(mean(hours.map(\.usual.average)))
      firstEvening = min(firstEvening, evening)
      lastEvening = max(lastEvening, evening)
      for hour in hours {
        fewestBehind = min(fewestBehind, hour.usual.days)
        firstEvening = min(firstEvening, hour.usual.firstEvening)
        lastEvening = max(lastEvening, hour.usual.lastEvening)
      }
    }

    func figures(minimumDays: Int) -> PairedFigures? {
      guard own.count >= minimumDays else { return nil }
      return PairedFigures(
        drinks: .init(average: mean(own), nights: own.count),
        noDrinks: .init(average: mean(usual), nights: fewestBehind),
        firstNight: firstEvening, lastNight: lastEvening)
    }
  }

  /// Rule 8. `isRepeatable` is here because the mark an import carries can be
  /// stripped by an older build that shares the log, and its missing size
  /// can't (ADR-0022). An import somebody gave its details in Tallyist
  /// (ADR-0016) reads as Tallyist's own, and they saw its time when they did.
  ///
  /// The whole minute from noon is the stamp. A past day's second and third
  /// drinks are a second apart (`TrendSummary.backfillTimestamp`), and one of
  /// them is the day's first once the drink at noon is given its real time.
  private static func isTimeGiven(_ drink: LoggedDrink, calendar: Calendar) -> Bool {
    let time = calendar.dateComponents([.hour, .minute], from: drink.loggedAt)
    let isStamp = time.hour == 12 && time.minute == 0
    return !drink.isImportedFromHealth && drink.isRepeatable && !isStamp
  }

  /// Rule 7: whether a clock hour is one a watch worn to bed would spend
  /// asleep.
  private static func isLate(_ hour: Int) -> Bool {
    hour >= bedtimeHour || hour < DrinkingNight.drinkWindowOpensAtHour
  }

  /// Rule 7. Any reading will do, whatever its mark and whatever made it: a
  /// ring worn to bed measures the hours before midnight asleep too.
  private static func wasWornToBed(
    _ night: DrinkingNight, heartRate: HourlyHeartRate, calendar: Calendar
  ) -> Bool {
    start(ofClockHour: asleepHour, in: night, calendar: calendar)
      .map { heartRate.hasReading(inHourFrom: $0) } ?? false
  }

  /// The first moment a clock reads `hour` in a day that runs from 6 AM to
  /// 6 AM, or nil on a night whose clocks skip it. An hour that comes round
  /// twice is its first time.
  ///
  /// Where clocks jump from 11 PM to midnight, as Greenland's do, the calendar
  /// answers with 11 PM the next day. The hour reads right and belongs to
  /// another evening, so the day itself is asked too.
  private static func start(ofClockHour hour: Int, in night: DrinkingNight, calendar: Calendar) -> Date? {
    let day = hour >= DrinkingNight.drinkWindowOpensAtHour ? night.evening : night.dayAfter.start
    guard
      let start = DrinkingNight.boundary(hour: hour, on: day, calendar: calendar),
      night.drinkWindow.holds(start), calendar.component(.hour, from: start) == hour
    else { return nil }
    return start
  }

  private static func distinct(_ nights: [DrinkingNight]) -> [DrinkingNight] {
    var seen: Set<Date> = []
    return nights.filter { seen.insert($0.evening).inserted }
  }

  private static func mean(_ values: [Double]) -> Double {
    values.reduce(0, +) / Double(values.count)
  }
}
