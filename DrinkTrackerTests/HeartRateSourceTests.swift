import Foundation
import Testing

/// Rules about reading heart rate through the day (ADR-0073), read from the
/// source because no test tier reaches HealthKit.
///
/// - **It is asked for by itself, and only from its own switch.** The four
///   overnight figures and the offer that turns them on never bring it along,
///   which the privacy policy says.
/// - **The app says so before it reads.** The privacy policy names every kind
///   of Health data the app reads and then says there is no other, so the
///   first screen that calls this read has to arrive with the policy, and with
///   the words Apple's sheet shows.
/// - **Nothing typed in by hand is on the card**, which says that its figures
///   come from a watch or wearable.
/// - **Each row is what its name says**, and the line under the card speaks
///   for the rows on it.
@Suite("Heart rate through the day")
struct HeartRateSourceTests {
  private static let service = "DrinkTracker/Services/HealthKitService.swift"
  private static let section = "DrinkTracker/Features/Trends/HealthPairingSection.swift"
  private static let rows = "DrinkTracker/Features/Trends/FirstDrinkRows.swift"
  private static let trends = "DrinkTracker/Features/Trends/TrendsView.swift"
  private static let settings = "DrinkTracker/Features/Settings/SettingsHealthSection.swift"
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

  /// The offer lists the overnight four and asks for them. Turning on a fifth
  /// kind there, or asking for it, would be more than the reader said yes to.
  @Test("The offer neither asks for heart rate nor turns it on")
  func theOfferLeavesItAlone() throws {
    let accept = try SourceScan.block(
      "func acceptHealthPairingOffer()", in: SourceScan.code(Self.trends))
    let switches = try SourceScan.block(
      "func setShowsPairing(", in: SourceScan.code(Self.section))
    #expect(accept.contains("requestPairingAuthorization(for: Set(PairedMetric.allCases))"))
    #expect(switches.contains("showsRestingHeartRatePairing = isOn"))
    for code in [accept, switches] {
      #expect(!code.contains("requestHeartRateAuthorization"))
      #expect(!code.contains("showsHeartRateAroundFirstDrink"))
    }
  }

  @Test("Its own switch asks for it, reads it and draws it")
  func onlyItsOwnSwitch() throws {
    let toggle = squeezed(
      try SourceScan.block("struct FirstDrinkSwitch", in: SourceScan.code(Self.settings)))
    #expect(toggle.contains("guard isOn else { return }"))
    #expect(toggle.contains("Task { await health.requestHeartRateAuthorization() }"))

    let trends = try SourceScan.code(Self.trends)
    let request = squeezed(try SourceScan.block("func pairingRequest(", in: trends))
    #expect(request.contains("let aroundFirstDrink = settings.showsHeartRateAroundFirstDrink"))
    #expect(request.contains("aroundFirstDrink: aroundFirstDrink"))
    // The request holds these days only with the switch on, so this is the switch.
    let ask = squeezed(try SourceScan.block("func askForReads(", in: trends))
    #expect(ask.contains("let asksForHeartRate = read.request.firstDrinkMinimum != nil"))
    #expect(ask.contains("if asksForHeartRate, await health.heartRateNeedsAsking()"))

    let drawn = squeezed(try SourceScan.block("func resolve()", in: SourceScan.code(Self.section)))
    #expect(
      drawn.contains(
        "let hasFirstDrink = settings.showsHeartRateAroundFirstDrink && FirstDrinkDays"))
    #expect(drawn.contains("let firstDrink = hasFirstDrink ? loaded.aroundFirstDrink : nil"))
  }

  /// A read made while Apple's sheet is up finds nothing, and nothing reads
  /// again after the answer, so the rows would stay away from somebody who had
  /// just said yes.
  @Test("Every read waits for the sheet to be answered, and none comes up over another tab")
  func readsWaitForTheAnswer() throws {
    let trends = try SourceScan.code(Self.trends)
    let ask = squeezed(try SourceScan.block("func askForReads(", in: trends))
    #expect(ask.hasPrefix("await asking?.value guard !Task.isCancelled else { return }"))
    #expect(ask.hasSuffix("asking = ask await ask.value"))
    #expect(ask.contains("pairingReadsNeedAsking(for: unasked), !Task.isCancelled {"))
    #expect(ask.contains("heartRateNeedsAsking(), !Task.isCancelled {"))
    #expect(
      squeezed(trends).contains(
        "await askForReads(of: read) guard !Task.isCancelled else { return } await pairing.load("))
    let leaving = try SourceScan.block(".onDisappear {", in: trends)
    #expect(leaving.contains("asking?.cancel()"))
    #expect(!leaving.contains("asking = nil"))
  }

  @Test("Before is drawn and spoken as before, and after as after")
  func eachRowIsItsOwn() throws {
    let rows = try SourceScan.code(Self.rows)
    let figures = squeezed(try SourceScan.block("func figures(in", in: rows))
    #expect(figures == "switch self { case .before: figures.before case .after: figures.after }")
    let name = squeezed(try SourceScan.block("var name: LocalizedStringKey", in: rows))
    #expect(name == #"switch self { case .before: "Two hours before" case .after: "Three hours after" }"#)
    let spoken = squeezed(try SourceScan.block("func rowSentence(_ row: FirstDrinkRow", in: rows))
    #expect(spoken.contains(#"case .before: "Heart rate in the two hours before your first drink."#))
    #expect(spoken.contains(#"case .after: "Heart rate in the three hours after your first drink."#))
  }

  /// Not for the kinds read: a switch turned off takes its row away before the
  /// next read lands, and a kind may be read and have too few days for a row.
  @Test("The line under the card speaks for the rows drawn")
  func theLineUnderTheCard() throws {
    let body = squeezed(try SourceScan.block("var body: some View", in: SourceScan.code(Self.section)))
    #expect(
      body.contains(
        #"span: card.span(of: shown.rows.map(\.metric), aroundFirstDrink: shown.firstDrink != nil)"#))
  }

  /// The card is headed "From Apple Watch or wearable device". Wrist temperature
  /// isn't here, because no app may write it and nobody can type it in.
  @Test("Readings typed into Health are in none of the card's figures")
  func typedInReadingsStayOut() throws {
    let service = try SourceScan.code(Self.service)
    // Every average is this one query, whichever kind of reading asks.
    let averages = squeezed(try SourceScan.block("func averages(", in: service))
    #expect(averages.contains("andPredicateWithSubpredicates: [inWindow, Self.notTypedIn] + conditions"))
    #expect(service.components(separatedBy: "HKStatisticsCollectionQueryDescriptor(").count == 2)
    // The readings that were *not* typed in, and not the others.
    #expect(
      squeezed(service).contains(
        "let notTypedIn = NSCompoundPredicate( notPredicateWithSubpredicate: HKQuery.predicateForObjects( withMetadataKey: HKMetadataKeyWasUserEntered, allowedValues: [NSNumber(value: true)]))"
      ))
    // Sleep is a sum, so the domain leaves out the whole night
    // (`HealthPairingTests.sleepTypedInByHand`). Here it is told which.
    let sleep = squeezed(try SourceScan.block("func sleep(", in: service))
    #expect(
      sleep.contains("isTypedIn: sample.metadata?[HKMetadataKeyWasUserEntered] as? Bool ?? false"))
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

  /// The code on one line with single spaces, however it is wrapped.
  private func squeezed(_ code: String) -> String {
    let words: [Substring] = code.split { $0.isWhitespace }
    return words.joined(separator: " ")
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
