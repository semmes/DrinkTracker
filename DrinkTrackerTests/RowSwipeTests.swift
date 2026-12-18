import Foundation
import Testing

/// The rows a reader removes by swiping, read from the source because no test
/// tier reaches a view: the app target is not in the test bundle, which has no
/// `TEST_HOST`. The way `InkTests` and `WidgetIntentTests` read theirs.
///
/// - **One vocabulary.** Every trailing swipe is the destructive "Remove" with
///   the trash, and every leading swipe "Edit" with the pencil, or "Add
///   details" where a drink has nothing recorded to correct (ADR-0016,
///   ADR-0023): Today's drink rows, History's drinks and spending, and the day
///   sheet's spending.
/// - **A removal that writes nothing rebuilds its list.** A destructive swipe
///   slides its row away before the removal runs, so a removal that then fails
///   left a row missing with the data unchanged (`DeletionCoordinator`). A
///   file whose rows remove by swiping keys their list on `failedRemovals`.
/// - **Rows outside a `List` swipe only inside a container.** Their
///   `swipeActions` take effect only in a scroll view marked as the container
///   of its rows' swipes (`RowSwipes`), and without the mark nothing fails: the
///   rows simply stop swiping. So a view whose rows swipe, with no `List` of its
///   own, is placed only in files that mark their scroll view with
///   `rowSwipesContainer()`.
/// - **The day sheet's spending rows swipe** (the owner, 2026-12-17: an entry
///   opened from Today's "Spent today" could be removed only through its own
///   sheet), and where rows outside a List cannot swipe they offer VoiceOver
///   the same two actions themselves.
@Suite("Rows that swipe")
struct RowSwipeTests {
  /// The repository, found from this file's own path, so the test reads the
  /// tree it was built from and needs no bundle resource.
  private var repository: URL {
    URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()  // DrinkTrackerTests
      .deletingLastPathComponent()  // the repository
  }

  /// A Swift file of the app target, with its comment lines dropped: comments
  /// may name what they describe, and code is what is checked.
  private struct Source {
    let name: String
    let code: String
  }

  private func appSources() throws -> [Source] {
    let root: URL = repository.appendingPathComponent("DrinkTracker")
    let walk = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
    var sources: [Source] = []
    for case let url as URL in walk where url.pathExtension == "swift" {
      let text: String = try String(contentsOf: url, encoding: .utf8)
      let lines: [Substring] = text.split(separator: "\n", omittingEmptySubsequences: false)
      let kept: [Substring] = lines.filter { line in
        !line.trimmingCharacters(in: .whitespaces).hasPrefix("//")
      }
      sources.append(Source(name: url.lastPathComponent, code: kept.joined(separator: "\n")))
    }
    return sources
  }

  private func source(named name: String, in sources: [Source]) throws -> Source {
    try #require(sources.first { $0.name == name }, "\(name) is not in the app target")
  }

  /// The swipes on one edge in `code`, each the closure of a `.swipeActions`:
  /// written with the edge, or for the trailing edge, which is the default,
  /// without it.
  private func swipeBlocks(edge: String, in code: String) -> [String] {
    var markers: [String] = [".swipeActions(edge: .\(edge)"]
    if edge == "trailing" {
      markers.append(".swipeActions {")
      markers.append(".swipeActions(allowsFullSwipe:")
    }
    var blocks: [String] = []
    for marker in markers {
      blocks.append(contentsOf: closures(after: marker, in: code))
    }
    return blocks
  }

  /// The closure that follows each `marker` in `code`: what lies between its
  /// opening brace and the brace that closes it. String literals are skipped,
  /// so a brace inside one cannot end the closure early.
  private func closures(after marker: String, in code: String) -> [String] {
    var closures: [String] = []
    for range in code.ranges(of: marker) {
      guard let open = code[range.upperBound...].firstIndex(of: "{") else { continue }
      var depth = 0
      var inString = false
      var escaped = false
      var cursor = open
      while cursor < code.endIndex {
        let character: Character = code[cursor]
        if inString {
          if escaped {
            escaped = false
          } else if character == "\\" {
            escaped = true
          } else if character == "\"" {
            inString = false
          }
        } else if character == "\"" {
          inString = true
        } else if character == "{" {
          depth += 1
        } else if character == "}" {
          depth -= 1
          if depth == 0 {
            closures.append(String(code[code.index(after: open)..<cursor]))
            break
          }
        }
        cursor = code.index(after: cursor)
      }
    }
    return closures
  }

  /// Every label in a swipe, as its words and its symbol, or nil for a label
  /// written any other way, which the vocabulary rules count as wrong.
  private func labels(in block: String) throws -> [(words: String, symbol: String)?] {
    let any = try Regex(#"Label\("#)
    let plain = try Regex(#"^Label\("([^"]*)", systemImage: "([^"]*)"\)"#)
    var labels: [(words: String, symbol: String)?] = []
    for match in block.matches(of: any) {
      let rest: Substring = block[match.range.lowerBound...]
      if let label = rest.firstMatch(of: plain),
        let words = label.output[1].substring, let symbol = label.output[2].substring
      {
        labels.append((String(words), String(symbol)))
      } else {
        labels.append(nil)
      }
    }
    return labels
  }

  @Test("Every trailing swipe is the destructive Remove with the trash")
  func trailingSwipesSayRemove() throws {
    var checked = 0
    for source in try appSources() {
      for block in swipeBlocks(edge: "trailing", in: source.code) {
        checked += 1
        #expect(block.contains("Button(role: .destructive)"), "\(source.name): a trailing swipe that is not destructive")
        let found = try labels(in: block)
        #expect(!found.isEmpty, "\(source.name): a trailing swipe with no label")
        for label in found {
          #expect(
            label?.words == "Remove" && label?.symbol == "trash",
            "\(source.name): a trailing swipe labelled \(String(describing: label)), not Remove with the trash"
          )
        }
      }
    }
    // Today's drinks, History's drinks and spending, the day sheet's spending.
    #expect(checked >= 4, "found \(checked) trailing swipes, so the scan is not reading them")
  }

  @Test("Every leading swipe is Edit with the pencil, or Add details")
  func leadingSwipesSayEdit() throws {
    var checked = 0
    for source in try appSources() {
      for block in swipeBlocks(edge: "leading", in: source.code) {
        checked += 1
        let found = try labels(in: block)
        #expect(!found.isEmpty, "\(source.name): a leading swipe with no label")
        for label in found {
          let edits: Bool = label?.words == "Edit" && label?.symbol == "pencil"
          let addsDetails: Bool = label?.words == "Add details" && label?.symbol == "square.and.pencil"
          #expect(
            edits || addsDetails,
            "\(source.name): a leading swipe labelled \(String(describing: label)), neither Edit nor Add details"
          )
        }
      }
    }
    #expect(checked >= 4, "found \(checked) leading swipes, so the scan is not reading them")
  }

  @Test("A file whose rows remove by swiping rebuilds its list after a removal that wrote nothing")
  func removalsRebuildTheirList() throws {
    let identity = try Regex(#"\.id\([^)\n]*failedRemovals"#)
    for source in try appSources() where !swipeBlocks(edge: "trailing", in: source.code).isEmpty {
      #expect(source.code.contains(identity), "\(source.name) removes by swiping but keys no list on failedRemovals")
    }
  }

  @Test("Rows that swipe outside a List are placed only in a marked scroll view")
  func swipesOutsideListsHaveAContainer() throws {
    let sources = try appSources()
    let swipes = try Regex(#"\.swipeActions\("#)
    let list = try Regex(#"\bList\s*[({]"#)
    let declaration = try Regex(#"struct\s+([A-Z][A-Za-z0-9]*)\s*:\s*View\b"#)
    var placements = 0
    for source in sources where source.code.contains(swipes) && !source.code.contains(list) {
      for match in source.code.matches(of: declaration) {
        guard let name = match.output[1].substring else { continue }
        let use = try Regex("\\b\(name)\\(")
        for other in sources where other.name != source.name && other.code.contains(use) {
          placements += 1
          #expect(
            other.code.contains(".rowSwipesContainer()"),
            "\(other.name) places \(name), whose rows swipe outside a List, in a scroll view not marked as their container"
          )
        }
      }
    }
    // The day sheet's spending, in the day sheet: without it this test checks
    // nothing.
    #expect(placements >= 1, "no view with rows that swipe outside a List was found placed anywhere")
    let rowSwipes = try source(named: "RowSwipes.swift", in: sources)
    #expect(rowSwipes.code.contains("content.swipeActionsContainer()"))
  }

  @Test("The day sheet's spending rows swipe, and offer VoiceOver the same where they cannot")
  func daySheetSpendingRowsSwipe() throws {
    let section = try source(named: "SpendingDaySection.swift", in: appSources())
    let trailing = swipeBlocks(edge: "trailing", in: section.code)
    let leading = swipeBlocks(edge: "leading", in: section.code)
    #expect(trailing.contains { $0.contains("removal.remove(record.id") }, "no trailing swipe removes the entry")
    #expect(leading.contains { $0.contains("request = .edit(record)") }, "no leading swipe opens the entry")
    // The fallback: the same two actions, only where the swipes are missing.
    #expect(section.code.contains("if !RowSwipes.workOutsideLists {"))
    #expect(section.code.contains(#"Button("Remove") {"#))
    #expect(section.code.contains(#"Button("Edit") {"#))
  }
}
