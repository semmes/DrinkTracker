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
    try String(contentsOf: url, encoding: .utf8)
      .split(separator: "\n", omittingEmptySubsequences: false)
      .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
      .joined(separator: "\n")
  }

  private func swiftFiles(in folder: String) throws -> [URL] {
    let root = repository.appendingPathComponent(folder)
    let walk = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
    return walk.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
  }

  /// Every intent type named by `Button(intent: X(` or
  /// `ControlWidgetButton(action: X(` in the surfaces' folders.
  private func placedIntents() throws -> Set<String> {
    let pattern = try Regex(#"(?:Button\(intent:|ControlWidgetButton\(action:)\s*([A-Z][A-Za-z0-9]*)\("#)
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
  /// closes it, in `Shared/LogDrinkIntent.swift`.
  private func body(of name: String) throws -> String {
    let source = try code(of: repository.appendingPathComponent("Shared/LogDrinkIntent.swift"))
    let header = try #require(
      source.range(of: "struct \(name): AppIntent {"),
      "No `struct \(name): AppIntent` in Shared/LogDrinkIntent.swift"
    )
    var depth = 1
    var index = header.upperBound
    while index < source.endIndex, depth > 0 {
      switch source[index] {
      case "{": depth += 1
      case "}": depth -= 1
      default: break
      }
      index = source.index(after: index)
    }
    return String(source[header.upperBound..<index])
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
      #expect(
        try !body(of: name).contains("@Parameter"),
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
    var callers: [String: Int] = [:]
    for folder in Self.surfaceFolders {
      for url in try swiftFiles(in: folder) {
        let calls = try code(of: url).components(separatedBy: "Diagnostics.recordIntentBuild(").count - 1
        if calls > 0 { callers[url.lastPathComponent] = calls }
      }
    }
    #expect(callers == ["LogDrinkIntent.swift": 1])
    #expect(try body(of: "LogOneDrinkIntent").contains("Diagnostics.recordIntentBuild("))
  }
}
