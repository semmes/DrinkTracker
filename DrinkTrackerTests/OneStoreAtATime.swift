import Foundation
import Testing

/// Makes a store while no other test is making one. Every store these tests
/// make goes through here, the memory a `StoreSession` falls back to included.
/// A session may ask its opener again later, so a store made in an opener takes
/// a turn of its own, in there.
///
/// Swift Testing runs tests side by side, and on iOS 26 Core Data cannot make two
/// new stores at once: now and then the whole process ended, with no test
/// failing. Every SwiftData store keeps persistent history, and Core Data gives
/// all the stores in a process one shared model for the history tables. A new
/// store works out that model's trigger SQL the first time it is needed, with no
/// lock (`-[NSSQLEntity_DerivedAttributesExtension _generateTriggerSQL]`), so two
/// new stores fill one dictionary from two threads: a segmentation fault. iOS 27
/// takes a lock there, so this can go once the tests no longer run on iOS 26.
///
/// Making one store before the tests start does not prevent it. Core Data drops
/// the shared model whenever a store is let go, which is at the end of every
/// test here, and the next store made begins again.
///
/// The app does not make two at once, so nothing in it had to change. Each of its
/// processes opens one file. A file whose tables are there never asks for that
/// SQL, and an upgrade asks only for the store's own tables. Of two threads that
/// open one new file, SQLite lets one make the tables while the other waits. The
/// memory a `StoreSession` falls back to is made once, on the main actor.
func oneStoreAtATime<Made>(_ make: () throws -> Made) rethrows -> Made {
  making.lock()
  defer { making.unlock() }
  return try make()
}

/// Recursive, so that making one store from inside another's making is a store
/// made in turn, not a test run that waits for itself.
private let making = NSRecursiveLock()

@Suite("Stores are made one at a time")
struct OneStoreAtATimeTests {
  /// A test that forgets brings the crash back, too seldom for its own pull
  /// request to notice.
  @Test("No test makes a store of its own beside the others")
  func everyStoreGoesThroughIt() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    let files = try FileManager.default.subpathsOfDirectory(atPath: folder.path)
      .filter { $0.hasSuffix(".swift") && $0 != "OneStoreAtATime.swift" }
    #expect(files.count > 15, "the tests' folder was not read")

    var made = 0
    for file in files {
      var code = try SourceScan.code("DrinkTrackerTests/\(file)")
      while code.contains("oneStoreAtATime {") {
        let held = try SourceScan.block("oneStoreAtATime {", in: code)
        let call = try #require(
          code.range(of: "oneStoreAtATime {\(held)}"), "\(file) has a brace in a string where it makes a store")
        // What a session was given stays: its opener needs a turn of its own.
        let later = held.contains("StoreSession(") ? held.replacingOccurrences(of: "StoreSession(", with: "") : ""
        code.replaceSubrange(call, with: later)
        made += 1
      }
      for maker in [
        "ModelContainer(", ".init(for:", "StoreSession(", "SharedModelContainer.make", "SharedModelContainer.open",
        "SharedModelContainer.inMemory",
      ] {
        #expect(!code.contains(maker), "\(file) makes a store outside oneStoreAtATime, with \(maker)")
      }
    }
    #expect(made > 0, "the scan found no store made at all")
  }
}
