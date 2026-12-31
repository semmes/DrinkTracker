import Foundation
import Testing

/// Rules about reading heart rate through the day (ADR-0073), read from the
/// source because no test tier reaches HealthKit.
///
/// - **It is asked for by itself.** The four overnight figures and the offer
///   that turns them on never bring it along.
/// - **The app says so before it reads.** The privacy policy names every kind
///   of Health data the app reads and then says there is no other, so the
///   first screen that calls this read has to arrive with the policy, and with
///   the words Apple's sheet shows.
/// - **Nothing typed in by hand is on the card**, which says that its figures
///   come from a watch or wearable.
@Suite("Heart rate through the day")
struct HeartRateSourceTests {
  private static let service = "DrinkTracker/Services/HealthKitService.swift"
  private static let calls = [
    "hourlyHeartRate(", "requestHeartRateAuthorization(", "heartRateNeedsAsking(",
  ]

  @Test("Heart rate is in none of the overnight figures' requests")
  func askedForByItself() throws {
    let types = try SourceScan.block(
      "func readType(for metric", in: SourceScan.code(Self.service))
    #expect(types.contains("HKQuantityType(.restingHeartRate)"))
    #expect(!types.contains("HKQuantityType(.heartRate)"))
  }

  /// The card is headed "From Apple Watch or wearable device". Wrist temperature
  /// isn't listed, because no app may write it and nobody can type it in.
  @Test(
    "Readings typed into Health are in none of the card's figures",
    arguments: ["func sleep(", "func dailyAverages(", "func hourlyHeartRates("])
  func typedInReadingsStayOut(read: String) throws {
    let query = try SourceScan.block(read, in: SourceScan.code(Self.service))
    #expect(query.contains("Self.notTypedIn"))
  }

  @Test("Nothing calls the read until the policy and Apple's sheet name heart rate itself")
  func saidBeforeItIsRead() throws {
    let callers = try appFiles().filter { path in
      guard path != Self.service else { return false }
      let code = try SourceScan.code(path)
      return Self.calls.contains { code.contains($0) }
    }
    guard !callers.isEmpty else { return }

    for path in ["docs/privacy-policy.md", "DrinkTracker/Features/Settings/PrivacyPolicyView.swift"] {
      let text = try SourceScan.code(path)
      #expect(namesHeartRateItself(text), "\(callers) read heart rate, and \(path) doesn't say so")
    }
    let project = try SourceScan.code("DrinkTracker.xcodeproj/project.pbxproj")
    let purposes = project.split(separator: "\n").filter { $0.contains("NSHealthShareUsageDescription") }
    #expect(purposes.count == 2)
    for purpose in purposes {
      #expect(namesHeartRateItself(String(purpose)), "Apple's sheet doesn't name heart rate")
    }
  }

  @Test("The check can tell heart rate from the two overnight figures named after it")
  func theCheckItself() {
    #expect(!namesHeartRateItself("reads resting heart rate, sleep, heart rate \\\n   variability"))
    #expect(namesHeartRateItself("reads resting heart rate and heart rate around your first drink"))
  }

  /// Whether `text` says "heart rate" other than as resting heart rate or
  /// heart rate variability, however its lines are wrapped.
  private func namesHeartRateItself(_ text: String) -> Bool {
    let words: [Substring] = text.lowercased().split { $0.isWhitespace || $0 == "\\" }
    let line: String = words.joined(separator: " ")
    let others: String = line
      .replacingOccurrences(of: "resting heart rate", with: "")
      .replacingOccurrences(of: "heart rate variability", with: "")
    return others.contains("heart rate")
  }

  /// Every Swift file in the app, by its path in the repository.
  private func appFiles() throws -> [String] {
    let repository = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()  // DrinkTrackerTests
      .deletingLastPathComponent()  // the repository
    let walk = try #require(
      FileManager.default.enumerator(atPath: repository.appendingPathComponent("DrinkTracker").path))
    let files: [String] = walk.compactMap { $0 as? String }.filter { $0.hasSuffix(".swift") }
    #expect(files.count > 50)
    return files.map { "DrinkTracker/" + $0 }
  }
}
