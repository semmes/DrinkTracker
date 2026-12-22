import Foundation
import Testing

/// The rules every intent a widget, a complication or a control places must
/// keep, read from the source because no test tier reaches an intent: the
/// test bundle does not compile `Shared/LogDrinkIntent.swift`, and a widget's
/// or a control's button runs in its extension. The way `InkTests` reads the
/// app's views.
///
/// - **No parameter.** A widget's tap, and a control's press, can answer no
///   question, and an intent the system cannot resolve without asking is
///   abandoned before `perform()` with no error at all: the widget's
///   dispatch bug (README, "The widget's one-tap logging — resolved").
/// - **The control runs on a locked phone** (ADR-0063): its intent declares
///   `.alwaysAllowed` rather than inheriting it, and is not discoverable.
/// - **One writer of `lastIntentBuild`** (ADR-0047, ADR-0062): only
///   `LogOneDrinkIntent` records its construction, so the key stays the Home
///   Screen ＋'s evidence when the other surfaces' intents are built in the
///   same extension.
/// - **Every widget reload reaches the control** (ADR-0063's amendment): the
///   control keeps the count it last read until it is asked, so a write that
///   redraws the widgets must go through `CounterSurfaces`, which asks it too.
/// - **A timeline build writes collapsed lines.** One reload builds a widget's
///   timeline several times in a second, and a line written each time pushed a
///   tap's intent lines out of Settings' twenty-line timeline.
/// - **A timeline carries the next day** (ADR-0047's amendment): the system
///   rebuilds a widget when it chooses, not at midnight, so the build before it
///   must already hold what the widget says from midnight on.
/// - **Recording no alcohol redraws the surfaces that say so.**
@Suite("Widget and control intents")
struct WidgetIntentTests {
  private var repository: URL {
    URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()  // DrinkTrackerTests
      .deletingLastPathComponent()  // the repository
  }

  /// The folders whose views place intents on a widget, a complication or a
  /// control.
  private static let surfaceFolders = ["Shared", "DrinkTrackerWidget", "DrinkTrackerWatchWidget"]

  /// The source with every line that is only a comment removed.
  private func code(of url: URL) throws -> String {
    // In typed steps: as one chain it took 29ms to type-check, over the 25ms
    // this project builds new tests against, and CI's older compiler is slower.
    let source: String = try String(contentsOf: url, encoding: .utf8)
    let lines: [Substring] = source.split(separator: "\n", omittingEmptySubsequences: false)
    let kept: [Substring] = lines.filter { line in
      !line.trimmingCharacters(in: .whitespaces).hasPrefix("//")
    }
    return kept.joined(separator: "\n")
  }

  private func swiftFiles(in folder: String) throws -> [URL] {
    let root = repository.appendingPathComponent(folder)
    let walk = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
    return walk.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
  }

  /// Every intent type passed as an `intent:` or `action:` argument in the
  /// surfaces' folders, whatever the initializer around it — `Button(intent:)`,
  /// `Button(role:intent:)`, `Toggle(isOn:intent:)`,
  /// `ControlWidgetButton(_:action:)` — written as `X(` or `X.init(`.
  private func placedIntents() throws -> Set<String> {
    let pattern = try Regex(#"\b(?:intent|action):\s*([A-Z][A-Za-z0-9]*)(?:\.init)?\("#)
    var names: Set<String> = []
    for folder in Self.surfaceFolders {
      for url in try swiftFiles(in: folder) {
        for match in try code(of: url).matches(of: pattern) {
          if let name = match.output[1].substring { names.insert(String(name)) }
        }
      }
    }
    return names
  }

  /// The body of `struct <name>`, from its opening brace to the one that
  /// closes it, in `Shared/LogDrinkIntent.swift`, with string literals and
  /// comments left out, so a brace or a word inside one cannot end the body
  /// early or be read as code. An intent that is not a plain `AppIntent` in
  /// that file (a toggle's `SetValueIntent`, say) fails here, loudly, and
  /// needs a rule of its own.
  private func body(of name: String) throws -> String {
    try body(after: "struct \(name): AppIntent {")
  }

  /// The body that follows `header`, which must end with its opening brace
  /// and occur exactly once in `Shared/LogDrinkIntent.swift`, read the same
  /// way as `body(of:)`.
  private func body(after header: String) throws -> String {
    let source = try String(
      contentsOf: repository.appendingPathComponent("Shared/LogDrinkIntent.swift"),
      encoding: .utf8
    )
    let occurrences: Int = source.components(separatedBy: header).count - 1
    #expect(occurrences == 1, "`\(header)` should occur once in Shared/LogDrinkIntent.swift")
    let start = try #require(
      source.range(of: header),
      "No `\(header)` in Shared/LogDrinkIntent.swift"
    )
    var body = ""
    var depth = 1
    var inString = false
    var inLineComment = false
    var inBlockComment = false
    var previous: Character = " "
    var index = start.upperBound
    while index < source.endIndex, depth > 0 {
      let character = source[index]
      if inLineComment {
        if character == "\n" { inLineComment = false; body.append(character) }
      } else if inBlockComment {
        if previous == "*" && character == "/" { inBlockComment = false }
      } else if inString {
        if character == "\"" && previous != "\\" { inString = false }
      } else if previous == "/" && character == "/" {
        body.removeLast()
        inLineComment = true
      } else if previous == "/" && character == "*" {
        body.removeLast()
        inBlockComment = true
      } else if character == "\"" {
        inString = true
      } else {
        if character == "{" { depth += 1 }
        if character == "}" { depth -= 1 }
        if depth > 0 { body.append(character) }
      }
      previous = character
      index = source.index(after: index)
    }
    return body
  }

  @Test("Every intent a widget, complication or control places takes no parameter")
  func placedIntentsAreParameterless() throws {
    let placed = try placedIntents()
    // The walk found the surfaces, not an empty or wrong directory: the five
    // intents the phone's widgets, the watch's card and the control place.
    #expect(placed == [
      "LogOneDrinkIntent",
      "RemoveOneDrinkIntent",
      "LockScreenLogOneDrinkIntent",
      "LockScreenRemoveOneDrinkIntent",
      "ControlLogOneDrinkIntent",
    ])
    for name in placed {
      let body = try body(of: name)
      // `@IntentParameter` is the same property wrapper under its own name.
      #expect(
        !body.contains("@Parameter") && !body.contains("IntentParameter"),
        "\(name) is placed on a widget or a control and must take no parameter"
      )
    }
  }

  @Test("The control's intent runs on a locked phone and stays out of Shortcuts")
  func controlIntentIsAlwaysAllowed() throws {
    let control = try body(of: "ControlLogOneDrinkIntent")
    #expect(control.contains("static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }"))
    #expect(control.contains("static var isDiscoverable: Bool { false }"))
    #expect(control.contains("static var openAppWhenRun: Bool { false }"))
    #expect(!control.contains("recordIntentBuild"))
  }

  @Test("Only LogOneDrinkIntent records that it was built")
  func oneWriterOfTheIntentBuild() throws {
    // The app's folder too: its process writes to the same App Group.
    var callers: [String: Int] = [:]
    for folder in Self.surfaceFolders + ["DrinkTracker"] {
      for url in try swiftFiles(in: folder) {
        let source = try code(of: url)
        let calls = source.components(separatedBy: "recordIntentBuild(").count
          - source.components(separatedBy: "func recordIntentBuild(").count
        if calls > 0 { callers[url.lastPathComponent] = calls }
      }
    }
    #expect(callers == ["LogDrinkIntent.swift": 1])
    #expect(try body(of: "LogOneDrinkIntent").contains("Diagnostics.recordIntentBuild("))
  }

  @Test("Every reload of the phone's widgets goes through CounterSurfaces, which reloads the control too")
  func widgetReloadsReachTheControl() throws {
    var callers: [String: Int] = [:]
    for folder in ["Shared", "DrinkTracker", "DrinkTrackerWidget"] {
      for url in try swiftFiles(in: folder) {
        let calls = try code(of: url).components(separatedBy: "WidgetCenter.shared.reloadAllTimelines()").count - 1
        if calls > 0 { callers[url.lastPathComponent] = calls }
      }
    }
    // `CounterSurfaces.reload()` itself, and a region change, which redraws
    // the medium widget's ≈ line in the new unit and leaves today's count,
    // the control's one figure, as it was. `AppSettings` is compiled into the
    // test bundle, which `CounterSurfaces` is not.
    #expect(callers == ["LogDrinkIntent.swift": 1, "AppSettings.swift": 1])
    // Read from `reload()`'s own body: the midnight path calls the control's
    // reload too, so a scan of the whole file would pass without this one.
    let reload = try body(after: "static func reload() {")
    #expect(reload.contains("WidgetCenter.shared.reloadAllTimelines()"))
    #expect(reload.contains("ControlCenter.shared.reloadAllControls()"))
    // And both widgets' timeline builds ask the control again after midnight,
    // the one moment nothing else asks it.
    for path in ["DrinkTrackerWidget/QuickLogWidget.swift", "Shared/CounterProvider.swift"] {
      let source = try code(of: repository.appendingPathComponent(path))
      #expect(source.contains("CounterSurfaces.reloadControlIfStale("), "\(path) no longer asks the control after midnight")
    }
  }

  @Test("The widgets' timeline builds write collapsed lines")
  func timelineBuildsCollapseRepeats() throws {
    // Nothing in the widget extension, nor the Lock Screen's provider in
    // `Shared/`, writes the timeline without collapsing repeats
    // (`Diagnostics.appendTimelineCollapsingRepeats`).
    let provider: URL = repository.appendingPathComponent("Shared/CounterProvider.swift")
    let files: [URL] = try swiftFiles(in: "DrinkTrackerWidget") + [provider]
    var plain: [String] = []
    var collapsed = 0
    for url in files {
      let source = try code(of: url)
      let writes: Int = source.components(separatedBy: "Diagnostics.appendTimeline").count - 1
      let collapsing: Int = source.components(separatedBy: "Diagnostics.appendTimelineCollapsingRepeats(").count - 1
      if writes > collapsing { plain.append(url.lastPathComponent) }
      collapsed += collapsing
    }
    #expect(plain.isEmpty, "Writes the timeline without collapsing repeats: \(plain)")
    // The scan found the writers: the Home Screen widget's three lines, the
    // control's two and the Lock Screen's one.
    #expect(collapsed == 6)
  }

  /// `DayFigures.standing(at:)`, tier-1 tested, is what each entry says. These
  /// two files only have to ask it, for every entry, and date one at its day's
  /// end; no bundle compiles either.
  @Test("Both counter timelines carry the next day, and every entry says whose day it is")
  func timelinesCarryTheNextDay() throws {
    let home = try SourceScan.code("DrinkTrackerWidget/QuickLogWidget.swift")
    #expect(home.contains("let dates = [now, figures.end]"))
    #expect(home.contains("entries: dates.map { .standing(figures, at: $0, region: region) }"))
    #expect(home.contains("let standing = figures.standing(at: date)"))

    let shared = try SourceScan.code("Shared/CounterProvider.swift")
    #expect(shared.contains("isMarkedAlcoholFree: repository.isMarkedAlcoholFreeOrThrow(now)"))
    #expect(shared.contains("let nextMidnight = snapshot.today.end"))
    #expect(shared.contains("var changes: Set<Date> = [nextMidnight]"))
    #expect(shared.contains("changes.formUnion(SessionPace.changes(in: snapshot.recent, after: now))"))
    #expect(shared.contains("entries: [first] + changes.sorted().map { snapshot.entry(at: $0) }"))
    #expect(shared.contains("let day = today.standing(at: date)"))
  }

  /// The defect ADR-0004 names: losing the store looks like an empty log. A
  /// widget has nobody to tell, so it draws a glyph and no figure (ADR-0047).
  @Test("A store that cannot be read is never drawn as a day with nothing in it")
  func unreadableIsNotEmpty() throws {
    let providers: [(path: String, timeline: String, read: String)] = [
      ("DrinkTrackerWidget/QuickLogWidget.swift", "guard let figures else", "private func figures(at now: Date, region: Region)"),
      ("Shared/CounterProvider.swift", "guard let snapshot = Self.load(at: now) else", "static func load(at now: Date)"),
    ]
    for provider in providers {
      let source = try SourceScan.code(provider.path)
      let unread = try SourceScan.block(provider.timeline, in: source)
      #expect(unread.contains("entries: [.unavailable(at: now"), "\(provider.path) draws something it did not read")

      // The figures come from what was read, once, and every way out says so.
      let read = try SourceScan.block(provider.read, in: source)
      #expect(read.components(separatedBy: "DayFigures(").count == 2)
      #expect(read.contains("let todays = try repository.drinksOrThrow(on: now)"))
      #expect(read.contains("of: todays"))
      #expect(read.contains("guard AppGroup.isAvailable else { return nil }"))
      let failures = read.components(separatedBy: "} catch {").dropFirst()
      #expect(!failures.isEmpty)
      #expect(failures.allSatisfy { $0.contains("return nil") })
    }
  }

  /// Until 1.6 no surface drew the marker, and this intent said so in a comment
  /// beside the reload it did not make.
  @Test("Recording no alcohol by voice reloads the widgets, and a refusal does not")
  func noAlcoholIntentReloads() throws {
    let body = try body(of: "RecordNoAlcoholIntent")
    #expect(body.contains("if recorded { CounterSurfaces.reload() }"))
  }
}
