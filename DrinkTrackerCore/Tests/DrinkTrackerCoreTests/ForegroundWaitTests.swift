import Testing
@testable import DrinkTrackerCore

@Suite("Letting iCloud go first")
struct ForegroundWaitTests {
  private let launch = ContinuousClock.now

  private func moment(_ seconds: Double) -> ContinuousClock.Instant { launch.advanced(by: .seconds(seconds)) }

  @Test("It is over once an import has ended, or after fifteen seconds")
  func over() {
    var wait = ForegroundWait(launchedAt: launch)
    #expect(!wait.isOver(at: moment(0)))
    #expect(!wait.isOver(at: moment(14.9)))
    #expect(wait.isOver(at: moment(15)))
    wait.hearFromICloud(at: moment(1))
    #expect(wait.isOver(at: moment(1.1)))
  }

  /// Where a push was lost, Core Data asks by itself ten seconds after the app began to
  /// come to the front, and the answer takes a second or two.
  @Test("It is long enough for Core Data to ask by itself")
  func coreDataAsks() {
    #expect(ForegroundWait.limit >= .seconds(10 + 3))
  }

  /// What came while the app was away can be hours old.
  @Test("An import counts for the time in front that it ended in, or after")
  func eachTimeInFront() {
    var wait = ForegroundWait(launchedAt: launch)
    wait.hearFromICloud(at: moment(1))
    wait.hearFromICloud(at: moment(600))
    wait.comeToFront(at: moment(9000))
    #expect(!wait.isOver(at: moment(9001)))
    wait.hearFromICloud(at: moment(9002))
    #expect(wait.isOver(at: moment(9002)))
  }
}
