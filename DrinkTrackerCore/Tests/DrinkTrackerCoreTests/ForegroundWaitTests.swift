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

  /// A sweep that iOS suspended goes on when the app next runs. By then its fifteen
  /// seconds had long gone by, and it took back an edit made on another device meanwhile.
  @Test("Once iOS suspends the app, neither time nor iCloud ends it until the app is in front again")
  func suspended() {
    for heard in [false, true] {
      var wait = ForegroundWait(launchedAt: launch)
      if heard { wait.hearFromICloud(at: moment(2)) }
      wait.cutShort()
      #expect(wait.isCutShort)
      #expect(!wait.isOver(at: moment(30)))
      #expect(!wait.isOver(at: moment(9000)))
      // A push runs the app while it is away. It can be suspended again at any moment.
      wait.hearFromICloud(at: moment(9001))
      #expect(!wait.isOver(at: moment(9002)))
      wait.comeToFront(at: moment(20_000))
      #expect(!wait.isCutShort)
      #expect(!wait.isOver(at: moment(20_001)))
      #expect(wait.isOver(at: moment(20_015)))
    }
  }
}
