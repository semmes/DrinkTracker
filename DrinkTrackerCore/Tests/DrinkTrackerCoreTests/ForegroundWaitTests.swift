import Foundation
import Testing
@testable import DrinkTrackerCore

@Suite("Letting iCloud go first")
struct ForegroundWaitTests {
  private let launch = Date(timeIntervalSince1970: 1_700_000_000)

  private func moment(_ seconds: TimeInterval) -> Date { launch.addingTimeInterval(seconds) }

  @Test("It is over once an import has ended, or after five seconds")
  func over() {
    var wait = ForegroundWait(launchedAt: launch)
    #expect(!wait.isOver(at: moment(0)))
    #expect(!wait.isOver(at: moment(4.9)))
    #expect(wait.isOver(at: moment(5)))
    wait.hearFromICloud(at: moment(1))
    #expect(wait.isOver(at: moment(1.1)))
  }

  /// What came while the app was away can be hours old.
  @Test("An import counts for the time in front that it ended in")
  func eachTimeInFront() {
    var wait = ForegroundWait(launchedAt: launch)
    wait.hearFromICloud(at: moment(1))
    wait.leave()
    wait.hearFromICloud(at: moment(600))
    wait.comeToFront(at: moment(9000))
    #expect(!wait.isOver(at: moment(9001)))
    wait.hearFromICloud(at: moment(9002))
    #expect(wait.isOver(at: moment(9002)))
  }

  /// Someone who looks at the app for two seconds a day would otherwise never have a
  /// drink from the widget saved to Health.
  @Test("Leaving the app ends it")
  func leaving() {
    var wait = ForegroundWait(launchedAt: launch)
    wait.leave()
    #expect(wait.isOver(at: moment(1)))
  }
}
