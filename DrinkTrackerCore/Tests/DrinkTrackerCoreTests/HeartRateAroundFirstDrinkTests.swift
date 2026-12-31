import Foundation
import Testing

@testable import DrinkTrackerCore

/// ADR-0073: heart rate in the hours around a day's first drink, beside the
/// same clock hours on days recorded as no alcohol. The ten rules are
/// `docs/tallyist-daytime-watch-plan.md`'s, and each test names the one it
/// pins. Every reading here is made up.
@Suite("Heart rate around the first drink")
struct HeartRateAroundFirstDrinkTests {

  // MARK: - A made-up log with made-up readings

  private static func zoned(_ identifier: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: identifier)!
    calendar.firstWeekday = 1
    return calendar
  }

  /// Days are named by the date their evening falls on. An hour before six is
  /// the small hours at the end of that day, on the next date.
  private struct World {
    var calendar = zoned("America/New_York")
    var drinks: [LoggedDrink] = []
    var markers: [Date] = []
    var still: [Date: Double] = [:]
    /// Readings marked as moving, or not marked at all.
    var others: [Date: Double] = [:]

    func at(_ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) -> Date {
      calendar.date(
        from: DateComponents(
          year: 2026, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    func hour(_ hour: Int, of month: Int, _ day: Int) -> Date {
      at(month, hour < 6 ? day + 1 : day, hour)
    }

    mutating func drink(_ instant: Date) {
      drinks.append(LoggedDrink(loggedAt: instant, type: .beer, volumeOunces: 12, abvPercent: 5))
    }

    mutating func read(_ month: Int, _ day: Int, _ hours: [Int], _ beats: (Int) -> Double) {
      for hour in hours { still[self.hour(hour, of: month, day)] = beats(hour) }
    }

    /// `days` of November, from the 2nd, recorded as no alcohol. Each clock
    /// hour has a beat of its own, 50 more than the hour, so a figure says
    /// which hours went into it.
    mutating func noAlcoholInNovember(_ days: Int, hours: [Int] = World.wakingHours) {
      for day in 2..<(2 + days) {
        markers.append(at(11, day))
        read(11, day, hours) { Double(50 + $0) }
      }
    }

    /// Every hour but the one that says the watch was worn to bed.
    static let wakingHours = Array(6...23) + [0, 1, 2, 3, 5]

    var heartRate: HourlyHeartRate {
      func samples(_ readings: [Date: Double]) -> [HealthSample] {
        readings.map { HealthSample(start: $0, end: $0.addingTimeInterval(3600), value: $1) }
      }
      return HourlyHeartRate(
        still: samples(still), all: samples(still.merging(others) { mine, _ in mine }))
    }

    func days(completeBy now: Date? = nil) -> FirstDrinkDays {
      // The days that hold something and one more either side: walking a
      // whole year for each of these logs is most of the suite's time.
      let held = (drinks.map(\.loggedAt) + markers).sorted()
      let day: TimeInterval = 86_400
      let nights = HealthPairing.nights(
        from: held.first! - day, through: held.last! + day,
        completeBy: now ?? at(12, 31, 10), calendar: calendar)
      let buckets = HealthPairing.buckets(
        nights, drinks: drinks, alcoholFreeDays: markers, calendar: calendar)
      return HealthPairing.firstDrinkDays(in: buckets, drinks: drinks, calendar: calendar)
    }

    func figures(minimumDays: Int = 1) -> FirstDrinkFigures? {
      HealthPairing.firstDrinkFigures(days(), heartRate: heartRate, minimumDays: minimumDays)
    }

    /// The clock hours of the only day with a drink, before and after.
    var clockHours: [[Int]] {
      days().drinks.map { ($0.before + $0.after).map { calendar.component(.hour, from: $0) } }
    }
  }

  private func near(_ value: Double?, _ expected: Double) -> Bool {
    guard let value else { return false }
    return abs(value - expected) < 1e-9
  }

  // MARK: - Rules 1 and 2: the day, and its hours

  @Test("Rule 1: a first drink after midnight belongs to the day before")
  func afterMidnight() {
    var world = World()
    world.drink(world.at(12, 5, 0, 30))
    let day = world.days().drinks.first
    #expect(day?.night.evening == world.at(12, 4))
    #expect(world.clockHours == [[23, 0, 1, 2, 3]])
    #expect(day?.after.first == world.at(12, 5, 1))
  }

  @Test("Rule 2: the day's first drink sets the hours, at the nearest hour mark, half past going up")
  func nearestHour() {
    let expected: [(minute: Int, second: Int, hours: [Int])] = [
      (0, 0, [18, 19, 20, 21, 22]),
      (29, 59, [18, 19, 20, 21, 22]),
      (30, 0, [19, 20, 21, 22, 23]),
      (40, 0, [19, 20, 21, 22, 23]),
    ]
    for (minute, second, hours) in expected {
      var world = World()
      // The later drink comes first in the log, and changes nothing.
      world.drink(world.at(12, 4, 23, 10))
      world.drink(world.at(12, 4, 20, minute, second))
      #expect(world.clockHours == [hours])
    }
  }

  @Test("The nights the clocks change have five real hours each")
  func clockChanges() {
    // One o'clock comes round twice on November 1, and two never comes on
    // March 8.
    let nights: [(month: Int, day: Int, hour: Int, minute: Int, hours: [Int])] = [
      (11, 1, 0, 40, [23, 0, 1, 1, 2]),
      (3, 8, 1, 20, [23, 0, 1, 3, 4]),
      (3, 8, 1, 40, [0, 1, 3, 4, 5]),
    ]
    for (month, day, hour, minute, hours) in nights {
      var world = World()
      world.drink(world.at(month, day, hour, minute))
      #expect(world.clockHours == [hours])
      let starts = world.days().drinks.flatMap { $0.before + $0.after }
      let steps = zip(starts, starts.dropFirst()).map { $1.timeIntervalSince($0) }
      #expect(steps == [3600, 3600, 3600, 3600])
    }
  }

  @Test("A no-alcohol night whose clocks skip an hour lends it nothing, and one that repeats an hour gives its first")
  func noAlcoholNightsAsTheClocksChange() {
    var spring = World()
    spring.markers = [spring.at(3, 7), spring.at(3, 10)]
    for day in [7, 10] { spring.read(3, day, [22, 23, 0, 1]) { _ in 60 } }
    spring.still[spring.at(3, 8, 3)] = 200
    spring.still[spring.at(3, 11, 2)] = 90
    spring.drink(spring.at(12, 5, 0, 10))
    spring.read(12, 4, [22, 23, 0, 1, 2]) { _ in 80 }
    #expect(near(spring.figures()?.after.noDrinks.average, 70))
    #expect(spring.figures()?.after.noDrinks.nights == 1)

    var autumn = World()
    autumn.markers = [autumn.at(10, 31)]
    let one = autumn.at(11, 1, 1)
    for (offset, beats) in [(-3, 60.0), (-2, 60), (-1, 60), (0, 60), (1, 200), (2, 60)] {
      autumn.still[one.addingTimeInterval(Double(offset) * 3600)] = beats
    }
    autumn.drink(autumn.at(12, 5, 0, 10))
    autumn.read(12, 4, [22, 23, 0, 1, 2]) { _ in 80 }
    #expect(near(autumn.figures()?.after.noDrinks.average, 60))
  }

  @Test("A no-alcohol night whose clocks skip eleven o'clock doesn't borrow the next evening's")
  func skippedEleven() {
    // Greenland's clocks go from 11 PM to midnight on the last Saturday of March.
    var world = World(calendar: Self.zoned("America/Nuuk"))
    world.markers = [world.at(3, 28), world.at(3, 31)]
    for day in [28, 31] { world.read(3, day, [20, 21, 22]) { _ in 60 } }
    world.read(3, 31, [23]) { _ in 60 }
    // The Sunday between them is in neither column.
    world.read(3, 29, [23]) { _ in 95 }
    world.drink(world.at(4, 10, 22))
    world.read(4, 10, [20, 21, 22, 23]) { _ in 70 }
    #expect(near(world.figures()?.after.noDrinks.average, 60))
    #expect(world.figures()?.after.noDrinks.nights == 1)
  }

  @Test("A zone whose clocks change at midnight, and one half an hour off, keep their own hour marks")
  func otherZones() {
    var santiago = World(calendar: Self.zoned("America/Santiago"))
    santiago.drink(santiago.at(9, 5, 23, 40))
    #expect(santiago.clockHours == [[22, 23, 1, 2, 3]])

    var kolkata = World(calendar: Self.zoned("Asia/Kolkata"))
    kolkata.drink(kolkata.at(12, 4, 20, 20))
    #expect(kolkata.clockHours == [[18, 19, 20, 21, 22]])
    #expect(kolkata.days().drinks.first?.after.first == kolkata.at(12, 4, 20))
  }

  @Test("The Buddhist and Japanese calendars, which iOS offers too, give the same rows")
  func otherCalendars() {
    var world = World()
    world.noAlcoholInNovember(3)
    for day in 4...6 {
      world.drink(world.at(12, day, 20, 20))
      world.read(12, day, [18, 19, 20, 21, 22]) { Double(60 + $0) }
    }
    let gregorian = world.figures(minimumDays: 3)
    #expect(gregorian != nil)
    // 2026 is another year in each of them, so the readings and the moment
    // it is seen from come from the first.
    let now = world.at(12, 31, 10)
    for identifier in [Calendar.Identifier.buddhist, .japanese] {
      var other = world
      other.calendar = Calendar(identifier: identifier)
      other.calendar.timeZone = world.calendar.timeZone
      let figures = HealthPairing.firstDrinkFigures(
        other.days(completeBy: now), heartRate: world.heartRate, minimumDays: 3)
      #expect(figures == gregorian)
    }
  }

  // MARK: - Rules 3 and 4: what each column holds

  @Test("The card as it was drawn: 16 days beside 37 before, and beside 41 after")
  func theCard() {
    var world = World()
    for day in 1...16 {
      world.drink(world.at(12, day, 19, 5))
      world.read(12, day, [17, 18]) { _ in 76 }
      world.read(12, day, [19, 20, 21]) { _ in 81 }
    }
    for index in 0..<41 {
      let (month, day) = index < 30 ? (10, index + 1) : (11, index - 28)
      world.markers.append(world.at(month, day))
      world.read(month, day, index < 37 ? [17, 18, 19, 20, 21] : [19, 20, 21]) { _ in 76 }
    }
    let figures = world.figures(minimumDays: 14)
    typealias Figure = PairedFigures.Figure
    let drawn: [Figure] = [
      Figure(average: 76, nights: 16), Figure(average: 76, nights: 37),
      Figure(average: 81, nights: 16), Figure(average: 76, nights: 41),
    ]
    let shown: [Figure] = figures.map {
      [$0.before.drinks, $0.before.noDrinks, $0.after.drinks, $0.after.noDrinks]
    } ?? []
    #expect(shown == drawn)
    #expect(figures?.after.firstNight == world.at(10, 1))
    #expect(figures?.after.lastNight == world.at(12, 16))
  }

  @Test("A row's span runs from the first day in either column to the last, and only days it used")
  func span() {
    var world = World()
    world.drink(world.at(11, 10, 19))
    world.read(11, 10, [17, 18, 19, 20, 21]) { _ in 80 }
    // One no-alcohol day either side. The second was read after the drink's
    // hours only, and the third never.
    world.markers = [world.at(12, 1), world.at(11, 3), world.at(12, 20)]
    world.read(11, 3, [17, 18, 19, 20, 21]) { _ in 70 }
    world.read(12, 1, [19, 20, 21]) { _ in 70 }
    let figures = world.figures()
    #expect(figures?.before.firstNight == world.at(11, 3))
    #expect(figures?.before.lastNight == world.at(11, 10))
    #expect(figures?.after.firstNight == world.at(11, 3))
    #expect(figures?.after.lastNight == world.at(12, 1))

    var drinkFirst = World()
    drinkFirst.drink(drinkFirst.at(11, 3, 19))
    drinkFirst.markers = [drinkFirst.at(11, 10)]
    for day in [3, 10] { drinkFirst.read(11, day, [17, 18, 19, 20, 21]) { _ in 70 } }
    #expect(drinkFirst.figures()?.before.firstNight == drinkFirst.at(11, 3))
    #expect(drinkFirst.figures()?.after.firstNight == drinkFirst.at(11, 3))
  }

  @Test("Rule 3: a reading that isn't marked as still is in no figure")
  func whileStill() {
    var world = World()
    world.noAlcoholInNovember(1)
    world.drink(world.at(12, 4, 20))
    world.read(12, 4, [18, 19, 20, 21]) { _ in 80 }
    world.others[world.hour(22, of: 12, 4)] = 150
    #expect(near(world.figures()?.after.drinks.average, 80))
    // The hour it was in is out of the other column as well: 70 and 71.
    #expect(near(world.figures()?.after.noDrinks.average, 70.5))
  }

  @Test("Rule 4: lunches among evenings mix the no-drinks hours the way the drinks column does")
  func lunchesAmongEvenings() {
    var world = World()
    world.noAlcoholInNovember(14)
    for day in 1...14 {
      let hour = day <= 10 ? 19 : 13
      world.drink(world.at(12, day, hour, 10))
      // An ordinary day, five faster from the first drink on.
      world.read(12, day, World.wakingHours) { clock in
        let usual = Double(50 + clock)
        return clock >= hour ? usual + 5 : usual
      }
    }
    let figures = world.figures(minimumDays: 14)
    // Ten parts of 67.5 from 5 and 6 PM, four of 61.5 from 11 AM and noon.
    let before: Double = 921.0 / 14
    // Ten parts of 70 from 7 to 10 PM, four of 64 from 1 to 4 PM.
    let after: Double = 956.0 / 14
    #expect(near(figures?.before.noDrinks.average, before))
    #expect(near(figures?.before.drinks.average, before))
    #expect(near(figures?.after.noDrinks.average, after))
    #expect(near(figures?.after.drinks.average, after + 5))
  }

  @Test("Rule 4: a day weighs the same however many of its hours had a reading")
  func daysWeighTheSame() {
    var world = World()
    world.noAlcoholInNovember(1)
    world.drink(world.at(12, 4, 19))
    world.read(12, 4, [17, 18, 19, 20, 21]) { _ in 90 }
    world.drink(world.at(12, 5, 13))
    world.read(12, 5, [11, 13, 14]) { _ in 60 }
    let figures = world.figures()
    #expect(near(figures?.after.drinks.average, 75))
    // 69, 70 and 71 are one day's three, and 63 and 64 the other's two.
    #expect(near(figures?.after.noDrinks.average, 66.75))
    // 67 and 68, then 61 alone.
    #expect(near(figures?.before.noDrinks.average, 64.25))
  }

  @Test("Rule 4: each no-drinks hour is averaged over its own days first")
  func hoursAreAveragedFirst() {
    var world = World()
    // Seven o'clock was read on three days, and the other hours on one.
    for day in 2...4 {
      world.markers.append(world.at(11, day))
      world.read(11, day, day == 2 ? [17, 18, 19, 20, 21] : [19]) { $0 == 19 ? 100 : 70 }
    }
    world.drink(world.at(12, 4, 19))
    world.read(12, 4, [17, 18, 19, 20, 21]) { _ in 80 }
    #expect(near(world.figures()?.after.noDrinks.average, 80))
  }

  // MARK: - Rules 5 and 6: enough behind an hour, enough hours in a day

  @Test("Rule 5: an hour with too few no-alcohol days behind it is out of both columns")
  func tooFewBehindAnHour() {
    var world = World()
    world.noAlcoholInNovember(3, hours: [17, 18, 19, 20])
    for day in 4...6 {
      world.drink(world.at(12, day, 19))
      world.read(12, day, [17, 18, 19, 20]) { _ in 80 }
      world.read(12, day, [21]) { _ in 200 }
    }
    world.still[world.hour(21, of: 11, 2)] = 71
    world.still[world.hour(21, of: 11, 3)] = 71
    let two = world.figures(minimumDays: 3)
    #expect(near(two?.after.drinks.average, 80))
    #expect(near(two?.after.noDrinks.average, 69.5))
    #expect(two?.after.noDrinks.nights == 3)

    world.still[world.hour(21, of: 11, 4)] = 71
    let three = world.figures(minimumDays: 3)
    #expect(near(three?.after.drinks.average, 120))
    #expect(near(three?.after.noDrinks.average, 70))
  }

  @Test("Rule 5: the number beside no drinks is the fewest days behind any hour its row used")
  func fewestBehind() {
    var world = World()
    world.noAlcoholInNovember(9, hours: [18, 19, 20])
    for day in 2...6 { world.still[world.hour(21, of: 11, day)] = 71 }
    world.still[world.hour(17, of: 11, 2)] = 67
    world.drink(world.at(12, 4, 19))
    world.read(12, 4, [18, 19, 20, 21]) { _ in 80 }
    let figures = world.figures()
    // Five o'clock has one day behind it, and nothing read it on the 4th.
    #expect(figures?.before.noDrinks.nights == 9)
    #expect(figures?.after.noDrinks.nights == 5)
  }

  @Test("Rule 6: one hour of the two before and two of the three after, over every way hours go missing")
  func missingHours() {
    let hours = [17, 18, 19, 20, 21]
    for mask in 0..<32 {
      var world = World()
      world.noAlcoholInNovember(1)
      world.drink(world.at(12, 4, 19))
      let read = hours.indices.filter { mask & (1 << $0) != 0 }.map { hours[$0] }
      world.read(12, 4, read) { _ in 80 }
      let counts = read.contains { $0 < 19 } && read.count { $0 >= 19 } >= 2
      #expect((world.figures() != nil) == counts, "hours read: \(read)")
    }
  }

  @Test("Rule 6: an hour that rule 5 leaves out isn't one of the two")
  func hoursLeftToCount() {
    var world = World()
    world.noAlcoholInNovember(1, hours: [18, 19, 20])
    world.drink(world.at(12, 4, 20))
    world.read(12, 4, [18, 19, 20, 21]) { _ in 80 }
    #expect(world.figures() == nil)
    // Nine o'clock on the no-alcohol day gives the second.
    world.still[world.hour(21, of: 11, 2)] = 71
    #expect(world.figures() != nil)
  }

  // MARK: - Rule 7: no sleeping hours

  @Test("Rule 7: worn to bed, a day keeps nothing from 10 PM on")
  func wornToBed() {
    var world = World()
    world.noAlcoholInNovember(1)
    world.drink(world.at(12, 4, 20))
    world.read(12, 4, [18, 19, 20, 21]) { _ in 80 }
    world.read(12, 4, [22, 23, 0, 1]) { _ in 50 }
    #expect(near(world.figures()?.after.drinks.average, 70))

    // Nobody has to have been still, or marked as anything, at four.
    world.others[world.hour(4, of: 12, 4)] = 55
    #expect(near(world.figures()?.after.drinks.average, 80))
    #expect(near(world.figures()?.after.noDrinks.average, 70.5))

    // An hour later and one hour is left after the first drink, which is too
    // few.
    var late = World()
    late.noAlcoholInNovember(1)
    late.drink(late.at(12, 4, 21))
    late.read(12, 4, World.wakingHours) { _ in 80 }
    #expect(late.figures() != nil)
    late.others[late.hour(4, of: 12, 4)] = 55
    #expect(late.figures() == nil)
  }

  @Test("Rule 7: a night out until 2 AM keeps its hours")
  func nightOut() {
    var world = World()
    world.noAlcoholInNovember(1)
    world.drink(world.at(12, 4, 23, 10))
    world.read(12, 4, [21, 22, 23, 0, 1]) { _ in 85 }
    let figures = world.figures()
    #expect(near(figures?.after.drinks.average, 85))
    // 73, 50 and 51: eleven, midnight and one.
    #expect(near(figures?.after.noDrinks.average, 58))
  }

  @Test("Rule 7: 5 AM before a morning drink is the end of the night before")
  func morningDrink() {
    var world = World()
    world.noAlcoholInNovember(1)
    world.drink(world.at(12, 4, 7))
    world.read(12, 3, [5]) { _ in 40 }
    world.read(12, 4, [6, 7, 8, 9]) { _ in 80 }
    #expect(near(world.figures()?.before.drinks.average, 60))

    // The day itself was slept in with the watch on, which is no reason to
    // drop its morning.
    world.others[world.hour(4, of: 12, 4)] = 50
    #expect(near(world.figures()?.before.drinks.average, 60))
    world.others[world.hour(4, of: 12, 3)] = 50
    #expect(near(world.figures()?.before.drinks.average, 80))
  }

  @Test("Rule 7: a no-alcohol night worn to bed gives nothing from 10 PM on either")
  func noAlcoholNightWornToBed() {
    var world = World()
    world.noAlcoholInNovember(2)
    world.read(11, 2, [22]) { _ in 40 }
    world.drink(world.at(12, 4, 20))
    world.read(12, 4, [18, 19, 20, 21, 22]) { _ in 80 }
    let kept = world.figures()
    // 70, 71, and ten o'clock from 40 and 72.
    let three: Double = 197.0 / 3
    #expect(near(kept?.after.noDrinks.average, three))
    #expect(kept?.after.noDrinks.nights == 2)

    world.others[world.hour(4, of: 11, 2)] = 48
    let dropped = world.figures()
    #expect(near(dropped?.after.noDrinks.average, 71))
    #expect(dropped?.after.noDrinks.nights == 1)
    // Its evening still counts.
    #expect(dropped?.before.noDrinks.nights == 2)
  }

  @Test("Rule 7: the small hours of a no-alcohol night worn to bed go too")
  func smallHoursOfANoAlcoholNight() {
    var world = World()
    world.markers = [world.at(11, 2), world.at(11, 4)]
    world.read(11, 2, [21, 22, 23, 0, 1]) { _ in 70 }
    world.read(11, 4, [21, 22, 23]) { _ in 70 }
    world.read(11, 4, [0, 1]) { _ in 40 }
    // The 2nd was a late night, and the watch came off at two. The 4th's
    // was slept in.
    world.others[world.hour(4, of: 11, 4)] = 48
    world.drink(world.at(12, 4, 23, 10))
    world.read(12, 4, [21, 22, 23, 0, 1]) { _ in 85 }
    #expect(near(world.figures()?.after.noDrinks.average, 70))
    #expect(world.figures()?.after.noDrinks.nights == 1)
  }

  // MARK: - Rule 8: only a time somebody gave

  @Test("Rule 8: a time the calendar stamped is nobody's, and the day is left out whole")
  func noonStamp() {
    // Three taps of the day sheet's ＋ on an empty past day.
    var world = World()
    for _ in 1...3 {
      world.drink(
        TrendSummary.backfillTimestamp(
          on: world.at(12, 4), existing: world.drinks, calendar: world.calendar,
          now: world.at(12, 31)))
    }
    #expect(world.drinks.first?.loggedAt == world.at(12, 4, 12))
    #expect(world.days().drinks.isEmpty)
    // The first is given its real time, and the second's stamp is now the
    // day's first.
    world.drinks[0].loggedAt = world.at(12, 4, 20)
    #expect(world.days().drinks.isEmpty)

    var given = World()
    given.drink(given.at(12, 4, 12, 1))
    #expect(given.clockHours == [[10, 11, 12, 13, 14]])
  }

  @Test("Rule 8: a first drink another app sent has no time of its own here, and a later one changes nothing")
  func anotherApp() {
    var world = World()
    world.drinks.append(.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: world.at(12, 4, 19)))
    world.drink(world.at(12, 4, 20))
    #expect(world.days().drinks.isEmpty)

    var later = World()
    later.drink(later.at(12, 4, 19))
    later.drinks.append(.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: later.at(12, 4, 20)))
    #expect(later.clockHours == [[17, 18, 19, 20, 21]])
  }

  /// ADR-0022: a build from before imports existed hands these rows back as
  /// ordinary entries of no size.
  @Test("Rule 8: an import whose mark an older build stripped is still another app's")
  func strippedImport() {
    var world = World()
    world.drinks.append(
      LoggedDrink(loggedAt: world.at(12, 4, 19), type: .other, volumeOunces: 0, abvPercent: 0))
    #expect(world.days().drinks.isEmpty)
  }

  @Test("Rule 8: two first drinks at one moment, and one of them has a time, in either order")
  func sameMoment() {
    var world = World()
    world.drinks.append(.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: world.at(12, 4, 19)))
    world.drink(world.at(12, 4, 19))
    #expect(world.days().drinks.count == 1)
    world.drinks.reverse()
    #expect(world.days().drinks.count == 1)
  }

  // MARK: - Rules 9 and 10: which days are in either column

  @Test("Rule 9: a day with nothing logged is in neither column")
  func silence() {
    var world = World()
    world.noAlcoholInNovember(1)
    world.read(11, 10, World.wakingHours) { _ in 200 }
    world.drink(world.at(12, 4, 19))
    world.read(12, 4, [17, 18, 19, 20, 21]) { _ in 80 }
    #expect(world.days().noDrinks.map(\.evening) == [world.at(11, 2)])
    #expect(near(world.figures()?.after.noDrinks.average, 70))
  }

  @Test("Rule 10: never last night, on either side")
  func neverLastNight() {
    var world = World()
    world.markers = [world.at(12, 1), world.at(12, 3)]
    world.drink(world.at(12, 2, 19))
    world.drink(world.at(12, 4, 19))
    let onTheFifth = world.days(completeBy: world.at(12, 5, 23, 59))
    #expect(onTheFifth.drinks.map(\.night.evening) == [world.at(12, 2)])
    #expect(onTheFifth.noDrinks.map(\.evening) == [world.at(12, 1), world.at(12, 3)])
    let onTheSixth = world.days(completeBy: world.at(12, 6))
    #expect(onTheSixth.drinks.count == 2)
  }

  // MARK: - The floor

  @Test("A column one day short on either side hides both rows")
  func oneDayShort() {
    let columns: [(withDrinks: Int, without: Int, shows: Bool)] = [
      (7, 7, true), (6, 7, false), (7, 6, false),
    ]
    for (withDrinks, without, shows) in columns {
      var world = World()
      world.noAlcoholInNovember(without)
      for day in 1...withDrinks {
        world.drink(world.at(12, day, 19))
        world.read(12, day, [17, 18, 19, 20, 21]) { _ in 80 }
      }
      #expect((world.figures(minimumDays: 7) != nil) == shows)
      // The log knows it by itself, before anything is asked of Health.
      #expect(world.days().clearsGate(minimumDays: 7) == shows)
    }
  }

  @Test("The floor counts days with readings. The log's own check can only be more generous")
  func floorCountsReadings() {
    var world = World()
    world.noAlcoholInNovember(7)
    for day in 1...7 {
      world.drink(world.at(12, day, 19))
      if day > 1 { world.read(12, day, [17, 18, 19, 20, 21]) { _ in 80 } }
    }
    #expect(world.days().clearsGate(minimumDays: 7))
    #expect(!world.days().clearsGate(minimumDays: 8))
    #expect(world.figures(minimumDays: 7) == nil)
    #expect(world.figures(minimumDays: 6)?.before.drinks.nights == 6)
  }

  @Test("A floor of nothing still needs a day")
  func floorOfNothing() {
    var world = World()
    world.markers = [world.at(11, 2)]
    world.drink(world.at(12, 4, 19))
    #expect(world.figures(minimumDays: 0) == nil)
  }

  @Test("Nothing at Week, 7 days a column at Month, 14 at Quarter and Year")
  func floors() {
    let floors = TrendRange.allCases.map { FirstDrinkDays.minimumDays(at: $0) }
    #expect(TrendRange.allCases == [.week, .month, .quarter, .year])
    #expect(floors == [nil, 7, 14, 14])
  }

  @Test("A day listed twice is one day")
  func listedTwice() {
    var world = World()
    world.noAlcoholInNovember(1)
    world.drink(world.at(12, 4, 19))
    let once = world.days()
    let nights = once.drinks.map(\.night)
    let twice = HealthPairing.firstDrinkDays(
      in: NightBuckets(drinks: nights + nights, noDrinks: once.noDrinks + once.noDrinks),
      drinks: world.drinks, calendar: world.calendar)
    #expect(twice == once)
  }

  @Test("A reading that isn't a number is no reading")
  func notANumber() {
    var world = World()
    world.noAlcoholInNovember(1)
    world.drink(world.at(12, 4, 19))
    world.read(12, 4, [17, 18, 19, 20]) { _ in 80 }
    world.read(12, 4, [21]) { _ in .nan }
    world.others[world.hour(4, of: 12, 4)] = .infinity
    #expect(near(world.figures()?.after.drinks.average, 80))
    #expect(!world.heartRate.hasReading(inHourFrom: world.hour(4, of: 12, 4)))
  }

  @Test("Only an average for a whole hour is taken, and a still one says by itself that it was worn")
  func wholeHours() {
    let hour = Date(timeIntervalSinceReferenceDate: 0)
    let reading = HealthSample(start: hour, end: hour.addingTimeInterval(5), value: 90)
    let passedOver = HourlyHeartRate(still: [reading], all: [reading])
    #expect(passedOver.whileStill(inHourFrom: hour) == nil)
    #expect(!passedOver.hasReading(inHourFrom: hour))

    let average = HealthSample(start: hour, end: hour.addingTimeInterval(3600), value: 90)
    let taken = HourlyHeartRate(still: [average], all: [])
    #expect(taken.whileStill(inHourFrom: hour) == 90)
    #expect(taken.hasReading(inHourFrom: hour))
  }

  // MARK: - Two figures and two counts

  /// The plan's first rule that survives: both columns, never the gap. This
  /// catches a stored property. A computed one is review's to catch, as for
  /// `PairedFigures`.
  @Test("Nothing here relates one row to the other: the figures store the two rows and no more")
  func noFigureForTheGap() {
    let row = PairedFigures(
      drinks: .init(average: 81, nights: 16), noDrinks: .init(average: 76, nights: 41),
      firstNight: Date(timeIntervalSince1970: 0), lastNight: Date(timeIntervalSince1970: 86_400))
    let labels = Mirror(reflecting: FirstDrinkFigures(before: row, after: row)).children.compactMap(\.label)
    #expect(labels == ["before", "after"])
  }
}
