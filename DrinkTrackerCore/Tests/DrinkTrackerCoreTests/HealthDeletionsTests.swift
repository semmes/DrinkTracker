import Foundation
import Testing

@testable import DrinkTrackerCore

/// Which drinks leave the log because somebody deleted them in Health (ADR-0071):
/// only one whose own sample is gone, and that Health holds under no other.
@Suite("Drinks deleted in Health")
struct HealthDeletionsTests {
  private let noon = Date(timeIntervalSince1970: 1_700_000_000)

  private func drink(_ sample: UUID?, minutes: Double = 0) -> LoggedDrink {
    LoggedDrink(
      loggedAt: noon.addingTimeInterval(minutes * 60), type: .wine, volumeOunces: 5, abvPercent: 12,
      healthKitSampleID: sample
    )
  }

  private func found(
    _ drinks: [LoggedDrink], _ standing: [StandingSample] = [], taken: Set<UUID> = []
  ) -> HealthDeletions {
    HealthDeletions(of: drinks, standing: standing, taken: taken)
  }

  @Test("A drink whose sample is gone, with none in its place, was deleted there")
  func deleted() {
    let wine = drink(UUID()), beer = drink(UUID(), minutes: 30)
    let result = found([wine, beer])
    #expect(result.gone == [wine.id, beer.id])
    #expect(result.moved.isEmpty)
  }

  @Test("A drink whose sample Health still holds stays, whatever was reported")
  func stillThere() {
    let sample = UUID()
    let result = found([drink(sample)], [StandingSample(id: sample, moment: noon)])
    #expect(result.gone.isEmpty)
    #expect(result.moved.isEmpty)
  }

  /// Two devices each mirrored a drink from the watch, and Health kept one sample.
  @Test("A drink Health holds under another of the app's samples is told which")
  func replaced() {
    let wine = drink(UUID())
    let another = StandingSample(id: UUID(), drinkID: wine.id, moment: noon.addingTimeInterval(-7200))
    let result = found([wine], [another])
    #expect(result.gone.isEmpty)
    #expect(result.moved == [wine.id: another.id])
  }

  /// A row written here before iCloud brings the edit's own would go out as the newer
  /// word, and take the drink back to what it was on every device.
  @Test("One that another device has edited stays as it is here, until iCloud brings the edit")
  func edited() {
    let wine = drink(UUID()), beer = drink(UUID(), minutes: 30)
    let since19 = StandingSample(id: UUID(), isEdit: true, drinkID: wine.id, moment: noon.addingTimeInterval(600))
    let from18 = StandingSample(id: UUID(), isEdit: true, moment: beer.loggedAt)
    let result = found([wine, beer], [since19, from18])
    #expect(result.gone.isEmpty)
    #expect(result.moved.isEmpty)
    #expect(result.unseen.isEmpty)
  }

  /// Another app that writes its record again deletes the first, and so does 1.8
  /// on another device when a drink is edited there. Neither says which drink its
  /// sample stands for.
  @Test("One drink's worth at the same moment, that nothing else names, is the same drink")
  func rewritten() {
    let wine = drink(UUID())
    let again = StandingSample(id: UUID(), moment: noon)
    #expect(found([wine], [again]).moved == [wine.id: again.id])
  }

  @Test("A sample that may be something else does not keep a drink", arguments: [
    "another moment", "more than one drink", "named by another entry", "written for another drink"
  ])
  func somethingElse(_ what: String) {
    let wine = drink(UUID())
    let id = UUID()
    let sample: StandingSample = switch what {
    case "another moment": StandingSample(id: id, moment: noon.addingTimeInterval(60))
    case "more than one drink": StandingSample(id: id, moment: noon, count: 2)
    case "written for another drink": StandingSample(id: id, drinkID: UUID(), moment: noon)
    default: StandingSample(id: id, moment: noon)
    }
    let result = found([wine], [sample], taken: what == "named by another entry" ? [id] : [])
    #expect(result.gone == [wine.id])
    #expect(result.moved.isEmpty)
  }

  @Test("One sample keeps one drink, of two at the same moment")
  func oneEach() {
    let pair = [drink(UUID()), drink(UUID())]
    let result = found(pair, [StandingSample(id: UUID(), moment: noon)])
    #expect(result.moved.count == 1)
    #expect(result.gone.count == 1)
    #expect(result.gone.union(result.moved.keys) == Set(pair.map(\.id)))
  }

  /// What only counts another app's sample goes with it already (ADR-0014), and a
  /// drink that names none has nothing in Health to miss.
  @Test("Nothing is said of an import, or of a drink that names no sample")
  func notAsked() {
    let mirror = LoggedDrink(
      loggedAt: noon, type: .other, volumeOunces: 0, abvPercent: 0, healthKitSampleID: UUID(), countedDrinks: 2
    )
    let result = found([mirror, drink(nil)])
    #expect(result.gone.isEmpty)
    #expect(result.moved.isEmpty)
  }

  /// With only the last month to read, the app is told that another app's older
  /// record went and not that it was written again.
  @Test("From before what the app may read, only a drink's own sample counts as deleted")
  func hidden() {
    let old = drink(UUID(), minutes: -60), older = drink(UUID(), minutes: -90), recent = drink(UUID(), minutes: 30)
    let result = HealthDeletions(
      of: [old, older, recent], standing: [], taken: [], hiddenBefore: noon, own: [older.id]
    )
    #expect(result.gone == [older.id, recent.id])
    // Its day still counts, or a clearing would pass for a few recent deletions.
    #expect(result.unseen == [old.id])
    #expect(result.moved.isEmpty)
  }

  // MARK: - Health cleared

  private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
  }()

  /// So many drinks on each of so many days in a row.
  private func log(days: Int, each: Int = 1) -> [LoggedDrink] {
    (0..<days * each).map { drink(UUID(), minutes: Double(-24 * 60 * ($0 / each) - $0 % each)) }
  }

  @Test("Two weeks of days at once are deletions, and more is Health being cleared")
  func many() {
    #expect(!HealthDeletions.isClearing([], healthHoldsOthers: true, calendar: calendar))
    #expect(!HealthDeletions.isClearing(log(days: 14, each: 5), healthHoldsOthers: true, calendar: calendar))
    #expect(HealthDeletions.isClearing(log(days: 15), healthHoldsOthers: true, calendar: calendar))
  }

  @Test("With nothing of the app's left in Health, more than three days is a clearing too")
  func nothingLeft() {
    #expect(!HealthDeletions.isClearing(log(days: 1, each: 12), healthHoldsOthers: false, calendar: calendar))
    #expect(!HealthDeletions.isClearing(log(days: 3, each: 4), healthHoldsOthers: false, calendar: calendar))
    #expect(HealthDeletions.isClearing(log(days: 4), healthHoldsOthers: false, calendar: calendar))
  }
}
