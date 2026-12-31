import Foundation
import Testing

/// Tier 2 — the Settings page (ADR-0072), read from its source, because no tier
/// draws it: what the buttons under its two statuses do, when what it says is
/// asked for again, that nothing on it takes a segmented control's taps, and
/// that its choices can be read at accessibility sizes.
///
/// What it says while the app runs on memory is in `StoreSessionTests`.
@Suite("The Settings page")
struct SettingsPageTests {
  private static let folder = "DrinkTracker/Features/Settings/"
  private static let parts = folder + "SettingsCards.swift"
  private static let health = folder + "SettingsHealthSection.swift"
  private static let diagnostics = folder + "SettingsDiagnosticsSection.swift"
  /// What the page is drawn from. The tip jar and the privacy policy are pages
  /// of their own.
  private static let page = [folder + "SettingsView.swift", parts, health, diagnostics]

  // MARK: - The buttons under Health and iCloud

  /// Every state with what it draws, so that one added without its button, and
  /// a button added where nothing is wrong, both show here.
  @Test("Each thing that can be wrong with Health or iCloud has its button, and nothing else has one")
  func eachStateHasItsButton() throws {
    let health: String = try body(of: "HealthStatusRow")
    let healthButtons: [String: String] = [
      "case .notDetermined:": #"SettingsFixButton("Set up Apple Health", action: ask).disabled(isAsking)"#,
      "case .denied:": #"SettingsFixButton("Grant Health access", action: openURL.settingsApp)"#,
      "case .authorized, .unavailable:": "EmptyView()",
    ]
    #expect(states(in: health) == healthButtons)

    let iCloud: String = try body(of: "CloudStatusRow")
    let onMemory: String = try SourceScan.block("if isStoreInMemory", in: iCloud)
    #expect(onMemory.trimmingCharacters(in: .whitespacesAndNewlines) == #"SettingsFixButton("Try again", action: tryAgain)"#)
    let iCloudButtons: [String: String] = [
      #"case "available" where hasSynced:"#: "EmptyView()",
      #"case "noAccount":"#: #"SettingsFixButton("Sign in to iCloud", action: openURL.settingsApp)"#,
      "default:": #"SettingsFixButton("Open the Settings app", action: openURL.settingsApp)"#,
    ]
    #expect(states(in: iCloud) == iCloudButtons)

    let buttons: Int = try SourceScan.code(Self.health).components(separatedBy: "Button(").count - 1
    #expect(buttons == 5, "a button beside the five above")
  }

  /// An app may open its own page in the Settings app and nothing further in.
  /// The addresses that go further are private, and App Review refuses them.
  @Test("The buttons that leave the app open its own page in the Settings app")
  func opensItsOwnPage() throws {
    let opens = try SourceScan.block("func settingsApp()", in: SourceScan.code(Self.health))
    #expect(opens.contains("URL(string: UIApplication.openSettingsURLString)"))
  }

  /// The one button that does something here. Its answer has to be the store's,
  /// or a press that did not help would look like one that did; and one that did
  /// not help changes nothing else on the page, so it has to be answered.
  @Test("Try again asks for the store, and says when that did not help")
  func tryAgainAsksForTheStore() throws {
    let row = try SourceScan.block("struct CloudStatusRow: View", in: SourceScan.code(Self.health))
    let tryAgain = try SourceScan.block("private func tryAgain()", in: row)
    let asked = try #require(tryAgain.range(of: "guard !session.reopenStoreIfNeeded() else { return }"))
    let answer = tryAgain[asked.upperBound...]
    #expect(answer.contains("failedTries += 1"))
    #expect(answer.contains("AccessibilityNotification.Announcement("))
    // What the count moves: a haptic, and a word in the note.
    #expect(row.contains(".sensoryFeedback(.error, trigger: failedTries)"))
    let note = try SourceScan.block("private var cloudNote:", in: row)
    #expect(note.contains("return failedTries == 0"))
    #expect(note.contains("? \"The app couldn't open its storage"))
    #expect(note.contains(": \"The app still couldn't open its storage"))

    let app = try SourceScan.code("DrinkTracker/DrinkTrackerApp.swift")
    #expect(try SourceScan.block("func reopenStoreIfNeeded() -> Bool", in: app).contains("return !store.isInMemory"))
  }

  // MARK: - Keeping up

  /// Health's and iCloud's answers change in the Settings app, where these
  /// buttons send a reader.
  @Test("What it says of things that change elsewhere is asked for again when it opens, and when the app comes back")
  func asksAgain() throws {
    let shown = try SourceScan.block("struct PageShown: ViewModifier", in: SourceScan.code(Self.parts))
    #expect(shown.contains(".onAppear(perform: action)"))
    #expect(try SourceScan.block(".onChange(of: scenePhase)", in: shown).contains("if phase == .active { action() }"))

    let card = try SourceScan.block("struct SettingsStatusCard: View", in: SourceScan.code(Self.health))
    #expect(card.contains(".onPageShown(perform: askAgain)"))
    let askAgain = try SourceScan.block("private func askAgain()", in: card)
    #expect(askAgain.contains("health.refreshAuthorization()"))
    #expect(askAgain.contains("CloudKitStatusProbe.refresh()"))

    #expect(try SourceScan.code(Self.diagnostics).contains(".onPageShown { reading += 1 }"))
  }

  /// The check that opening the page starts ends a moment after the page is
  /// drawn, and a sync ends whenever it does.
  @Test("What iCloud answers while the page is up changes it there and then", arguments: [
    (health, ["cloudKitStatusCodeKey", "syncSucceededKey"]),
    (diagnostics, ["cloudKitStatusKey", "syncSucceededKey", "syncFailureKey"]),
  ])
  func watchesICloud(_ path: String, _ keys: [String]) throws {
    let code = try SourceScan.code(path)
    for key in keys {
      #expect(code.contains("@AppStorage(Diagnostics.\(key), store: AppGroup.defaults)"), "\(path) no longer watches \(key)")
    }
  }

  /// The names are made when the card is drawn, which on a page left up can be
  /// days before they are used.
  @Test("The export's files are named for the day they are shared on")
  func exportIsNamedForToday() throws {
    let card = try SourceScan.block("struct SettingsExportCard: View", in: SourceScan.code(Self.health))
    #expect(card.contains("LogExportFile.defaultFileName(on: today)"))
    #expect(card.contains("LogExportFile.spendingFileName(on: today)"))
    #expect(card.contains(".onPageShown(perform: nameForToday)"))
    let newDay = try SourceScan.block(".onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged))", in: card)
    #expect(newDay.contains("nameForToday()"))
    #expect(try SourceScan.block("private func nameForToday()", in: card)
      .contains("today = Calendar.current.startOfDay(for: Date())"))
  }

  // MARK: - Answering a press

  /// `isTappable` is what makes an `SUCard`'s glass interactive.
  @Test("No card on it is interactive glass, which takes a segmented control's taps on iOS 27")
  func cardsArePlainGlass() throws {
    let card = try SourceScan.block(
      "static var glass: CardVM", in: SourceScan.code("DrinkTracker/DesignSystem/AppTheme.swift")
    )
    for code in try Self.page.map({ try SourceScan.code($0) }) + [card] {
      #expect(!code.contains("interactive: true"))
      #expect(!code.contains("isTappable"))
    }
  }

  // MARK: - Large text

  /// A segment's label barely grows at the sizes where the page around it does
  /// (the critique of 2026-12-14).
  @Test("Every choice on it becomes rows with a check at accessibility sizes")
  func choicesBecomeRows() throws {
    let everything = try Self.page.map { try SourceScan.code($0) }.joined(separator: "\n")
    #expect(everything.components(separatedBy: "Picker(").count == 2, "a picker outside SettingsChoices")

    let choices = try SourceScan.block("struct SettingsChoices<Value: Hashable>: View", in: everything)
    let rows = try #require(choices.range(of: "if dynamicTypeSize.isAccessibilitySize {"))
    let segments = try #require(choices.range(of: ".pickerStyle(.segmented)"))
    #expect(choices[rows.upperBound..<segments.lowerBound].contains("SettingsChoiceRow("))
  }

  // MARK: - Helpers

  private func body(of row: String) throws -> String {
    try SourceScan.block(
      "var body: some View", in: SourceScan.block("struct \(row): View", in: SourceScan.code(Self.health))
    )
  }

  /// A switch's cases, each with what stands under it, on one line.
  private func states(in code: String) -> [String: String] {
    var states: [String: String] = [:]
    var state: String?
    for whole in code.components(separatedBy: "\n") {
      let line = whole.trimmingCharacters(in: .whitespaces)
      if line.hasSuffix(":"), line.hasPrefix("case ") || line.hasPrefix("default") {
        state = line
        states[line] = ""
      } else if line.hasPrefix("}") {
        state = nil
      } else if let state {
        states[state, default: ""] += line
      }
    }
    return states
  }
}
