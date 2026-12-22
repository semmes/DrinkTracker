import Foundation
import Testing

/// Reads the app's own source, for rules in code that no test bundle compiles:
/// the app, the widget and the watch app have no test host.
enum SourceScan {
  /// A file's text, by its path in the repository, without the lines that are
  /// only a comment: a rule must hold in the code, not in what is said about it.
  static func code(_ path: String) throws -> String {
    let url = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()  // DrinkTrackerTests
      .deletingLastPathComponent()  // the repository
      .appendingPathComponent(path)
    let source: String = try String(contentsOf: url, encoding: .utf8)
    let lines: [Substring] = source.split(separator: "\n", omittingEmptySubsequences: false)
    let kept: [Substring] = lines.filter { line in
      !line.trimmingCharacters(in: .whitespaces).hasPrefix("//")
    }
    return kept.joined(separator: "\n")
  }

  /// One function of a type, from its name to the next function at the same
  /// indentation.
  static func body(of function: String, in path: String) throws -> Substring {
    let code = try code(path)
    let start = try #require(code.range(of: function), "\(path) has no \(function)")
    let rest: Substring = code[start.upperBound...]
    return rest.range(of: "\n  func ").map { rest[..<$0.lowerBound] } ?? rest
  }

  /// What a declaration's braces hold: a view's, a property's, a closure's.
  /// Braces are counted as they stand, so not for code with one in a string.
  static func block(_ declaration: String, in code: some StringProtocol) throws -> String {
    let start = try #require(code.range(of: declaration), "no \(declaration)")
    var depth = 0
    var held = ""
    for character in code[start.lowerBound...] {
      if character == "}" { depth -= 1 }
      if depth > 0 { held.append(character) }
      if character == "{" { depth += 1 }
      if character == "}", depth == 0 { return held }
    }
    Issue.record("\(declaration) never closes")
    return held
  }
}
