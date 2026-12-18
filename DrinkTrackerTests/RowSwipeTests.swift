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
///   sheet's drinks and spending.
/// - **A removal that writes nothing rebuilds its list.** A destructive swipe
///   slides its row away before the removal runs, so a removal that then fails
///   left a row missing with the data unchanged (`DeletionCoordinator`). A
///   file whose rows remove by swiping keys their list on `failedRemovals`.
/// - **Rows outside a `List` swipe only inside a container.** Their
///   `swipeActions` take effect only in a scroll view marked as the container
///   of its rows' swipes (`RowSwipes`), and without the mark nothing fails: the
///   rows simply stop swiping. So a view whose rows swipe, with no `List` of its
///   own, marks its own scroll view with `rowSwipesContainer()` or is placed
///   only in files that do.
/// - **Where they cannot swipe, such rows offer VoiceOver the same actions**
///   themselves, and only there, so VoiceOver never lists one twice.
/// - **The day sheet's rows swipe**, its spending first (the owner, 2026-12-17:
///   an entry opened from Today's "Spent today" could be removed only through
///   its own sheet) and then its drinks, on the owner's word the same day: the
///   app's own drinks, never a Health import, and removed through the
///   presenter's chain, as the sheet's minus is.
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

  /// The app's files whose rows swipe with no `List` of their own.
  private func swipesOutsideLists(in sources: [Source]) throws -> [Source] {
    let swipes = try Regex(#"\.swipeActions\("#)
    let list = try Regex(#"\bList\s*[({]"#)
    return sources.filter { $0.code.contains(swipes) && !$0.code.contains(list) }
  }

  @Test("Rows that swipe outside a List are in a marked scroll view")
  func swipesOutsideListsHaveAContainer() throws {
    let sources = try appSources()
    let declaration = try Regex(#"struct\s+([A-Z][A-Za-z0-9]*)\s*:\s*View\b"#)
    let outside = try swipesOutsideLists(in: sources)
    for source in outside where !source.code.contains(".rowSwipesContainer()") {
      var placements = 0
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
      #expect(placements >= 1, "\(source.name)'s rows swipe outside a List, and nothing marks a container for them")
    }
    // The day sheet, which marks its own, and its spending section, which it
    // places: without them this test checks nothing.
    #expect(outside.count >= 2, "found \(outside.count) files whose rows swipe outside a List")
    let rowSwipes = try source(named: "RowSwipes.swift", in: sources)
    #expect(rowSwipes.code.contains("content.swipeActionsContainer()"))
  }

  @Test("Rows that swipe outside a List offer VoiceOver the same actions where they cannot swipe")
  func swipesOutsideListsHaveAVoiceOverFallback() throws {
    for source in try swipesOutsideLists(in: try appSources()) {
      #expect(source.code.contains(".accessibilityActions {"), "\(source.name) offers VoiceOver no actions of its own")
      #expect(
        source.code.contains("if !RowSwipes.workOutsideLists {"),
        "\(source.name)'s own actions are not limited to where its rows cannot swipe, so VoiceOver would list them twice"
      )
      var words: Set<String> = []
      for block in swipeBlocks(edge: "trailing", in: source.code) + swipeBlocks(edge: "leading", in: source.code) {
        for label in try labels(in: block) {
          if let label { words.insert(label.words) }
        }
      }
      for word in words {
        #expect(source.code.contains("Button(\"\(word)\") {"), "\(source.name) swipes \"\(word)\" but offers VoiceOver no such action")
      }
    }
  }

  @Test("The day sheet's spending rows swipe")
  func daySheetSpendingRowsSwipe() throws {
    let section = try source(named: "SpendingDaySection.swift", in: appSources())
    let trailing = swipeBlocks(edge: "trailing", in: section.code)
    let leading = swipeBlocks(edge: "leading", in: section.code)
    #expect(trailing.contains { $0.contains("removal.remove(record.id") }, "no trailing swipe removes the entry")
    #expect(leading.contains { $0.contains("request = .edit(record)") }, "no leading swipe opens the entry")
  }

  @Test("The day sheet's own drinks swipe, a Health import never, through the presenter's chain")
  func daySheetDrinkRowsSwipe() throws {
    let sources = try appSources()
    let sheet = try source(named: "DayLogSheet.swift", in: sources)
    let trailing = swipeBlocks(edge: "trailing", in: sheet.code)
    let leading = swipeBlocks(edge: "leading", in: sheet.code)
    #expect(trailing.contains { $0.contains("onRemoveDrink(drink)") }, "no trailing swipe removes the drink")
    #expect(leading.contains { $0.contains("onEditDrink(drink)") }, "no leading swipe opens the drink")
    // An import's branch, up to the app's own drinks, carries no swipe:
    // removing one would retract another app's Health sample (ADR-0014).
    let imports: Substring = try #require(
      sheet.code.firstMatch(of: try Regex(#"if drink\.isImportedFromHealth \{(.*?)\} else \{"#).dotMatchesNewlines())?.output[0].substring
    )
    #expect(!imports.contains(".swipeActions"), "a Health import in the day sheet swipes")
    // Both presenters remove the swiped drink behind their counter's chain.
    for name in ["TodayView.swift", "CalendarView.swift"] {
      let presenter = try source(named: name, in: sources)
      #expect(presenter.code.contains("onRemoveDrink: removeDrink"), "\(name) does not pass removeDrink")
      let body: String = try #require(closures(after: "private func removeDrink(", in: presenter.code).first)
      #expect(body.contains("enqueueCounterOp {"), "\(name)'s removeDrink is not chained with the counter")
      #expect(body.contains("deletion.delete(drink, using: store)"), "\(name)'s removeDrink does not remove the drink")
    }
  }
}
