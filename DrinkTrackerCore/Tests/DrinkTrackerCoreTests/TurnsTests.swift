import Testing
@testable import DrinkTrackerCore

@Suite("Turns")
@MainActor
struct TurnsTests {
  /// What happened, in order.
  @MainActor
  private final class Log {
    var asked: [Int] = []
    var events: [String] = []
  }

  @Test("Each piece of work starts once the one asked for before it has finished, however long either waits")
  func oneAtATime() async {
    let turns = Turns()
    let log = Log()
    let tasks: [Task<Int, Never>] = (0..<12).map { index in
      Task { @MainActor in
        log.asked.append(index)
        return await turns.take {
          log.events.append("start \(index)")
          // The earlier ones wait longest, so any overlap would show.
          for _ in 0..<(12 - index) { await Task.yield() }
          log.events.append("end \(index)")
          return index
        }
      }
    }
    var returned: [Int] = []
    for task in tasks { returned.append(await task.value) }

    var inTurn: [String] = []
    for index in log.asked { inTurn += ["start \(index)", "end \(index)"] }
    #expect(log.asked.count == 12)
    #expect(log.events == inTurn)
    #expect(returned == Array(0..<12))
  }

  /// A screen that goes away takes its tasks with it. What it had asked of
  /// Health still has to finish, and finish before the next.
  @Test("A caller that is cancelled neither stops its turn nor lets the next one in early")
  func cancelledCaller() async {
    let turns = Turns()
    let log = Log()
    let caller = Task { @MainActor in
      await turns.take {
        log.events.append("first starts")
        for _ in 0..<10 { await Task.yield() }
        log.events.append(Task.isCancelled ? "first was cancelled" : "first ends")
      }
    }
    while log.events.isEmpty { await Task.yield() }
    caller.cancel()
    await turns.take { log.events.append("second") }
    let expected: [String] = ["first starts", "first ends", "second"]
    #expect(log.events == expected)
  }

  /// A foreground sweep that is only waiting leaves the rest to the next one.
  @Test("Work can tell whether anything else is waiting for it to end")
  func anotherWaiting() async {
    let turns = Turns()
    let log = Log()
    #expect(!turns.isAnotherWaiting)
    let first = Task { @MainActor in
      await turns.take {
        log.events.append("first alone \(!turns.isAnotherWaiting)")
        while !turns.isAnotherWaiting { await Task.yield() }
        log.events.append("first gives way")
      }
    }
    while log.events.isEmpty { await Task.yield() }
    await turns.take { log.events.append("second alone \(!turns.isAnotherWaiting)") }
    await first.value
    let expected: [String] = ["first alone true", "first gives way", "second alone true"]
    #expect(log.events == expected)
    #expect(!turns.isAnotherWaiting)
  }

  @Test("A turn hands back what its work returns")
  func returnsTheResult() async {
    let turns = Turns()
    #expect(await turns.take { 1 } == 1)
    #expect(await turns.take { "two" } == "two")
  }
}
