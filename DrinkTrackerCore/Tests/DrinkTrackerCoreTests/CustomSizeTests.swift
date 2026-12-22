import Foundation
import Testing

@testable import DrinkTrackerCore

/// The drink sheet's Custom size field, and the strength VoiceOver steps.
@Suite("Custom size and strength")
struct CustomSizeTests {
  @Test("A size is read in any script's digits, with either decimal mark", arguments: [
    ("12", 12.0), ("12.5", 12.5), ("12,5", 12.5), (" 9 ", 9.0), (".5", 0.5), ("5.", 5.0), ("016", 16.0),
    ("٣٥٥", 355.0), ("١٢٫٥", 12.5), ("۱۲٫۵", 12.5), ("१२.५", 12.5),
  ])
  func reads(_ text: String, _ expected: Double) {
    #expect(CustomSize.ounces(from: text) == expected)
  }

  @Test("Anything that is not a size above zero is refused, never skipped over", arguments: [
    "", " ", "0", "0.0", "٠", ".", "-4", "+4", "1e3", "inf", "nan", "0x10", "1.2.3", "1,2.3", "1 2", "12oz", "½", "²", "十",
  ])
  func refuses(_ text: String) {
    #expect(CustomSize.ounces(from: text) == nil)
  }

  @Test("A size too long to hold is not infinity")
  func notInfinite() {
    #expect(CustomSize.ounces(from: String(repeating: "9", count: 400)) == nil)
  }

  /// The fault: the field cleared, or a size typed the app could not read, and
  /// Log still offered over the size before it.
  @Test("Log needs a size the field states now, and the draft's last one is not it")
  func logNeedsAStatedSize() {
    var draft = DrinkDraft(type: .beer)
    var field = CustomSize(ounces: draft.customVolumeOunces, shownAs: "12")
    #expect(draft.hasSize(in: field))

    draft.selectedSize = .custom
    #expect(draft.hasSize(in: field))
    for text in ["", "0", "12oz"] {
      field.type(text)
      #expect(!draft.hasSize(in: field), "\(text)")
      #expect(draft.volumeOunces == 12)
    }
    field.type("٩")
    #expect(draft.hasSize(in: field))
    #expect(field.ounces == 9)

    // A pill's size is its own, whatever is left in the field.
    field.type("")
    draft.selectedSize = DrinkType.beer.defaultSizeOption
    #expect(draft.hasSize(in: field))
  }

  /// "Add drink type" opens on one, and pressing Log before naming a type is the
  /// ＋'s own row (ADR-0034).
  @Test("An untyped drink's size is the region's, and can be logged as it opens")
  func untypedDraftHasItsSize() {
    let draft = DrinkDraft.standardDrink(region: .unitedKingdom)
    #expect(draft.hasSize(in: CustomSize(ounces: draft.customVolumeOunces, shownAs: "0.3")))
  }

  @Test("A field nobody typed in keeps the size it was opened over, and not its rounding")
  func untouchedFieldKeepsItsSize() {
    var field = CustomSize(ounces: 12.34, shownAs: "12.3")
    field.type("12.3")
    #expect(field.ounces == 12.34)
    field.type("12.")
    field.type("12.3")
    #expect(field.ounces == 12.3)
    // Too small to show, and still a size.
    #expect(CustomSize(ounces: 0.04, shownAs: "0.0").ounces == 0.04)
    // A row an older build stripped of its size has none to keep (ADR-0022).
    #expect(CustomSize(ounces: 0, shownAs: "0").ounces == nil)
  }

  @Test("Strength steps by half a percent, to the ends of the type's range and no further")
  func strengthSteps() {
    var beer = DrinkDraft(type: .beer)
    beer.stepABV(up: true)
    #expect(beer.abvPercent == 5.5)
    beer.stepABV(up: false)
    beer.stepABV(up: false)
    #expect(beer.abvPercent == 4.5)

    beer.abvPercent = 15
    beer.stepABV(up: true)
    #expect(beer.abvPercent == 15)
    beer.abvPercent = 0.5
    beer.stepABV(up: false)
    beer.stepABV(up: false)
    #expect(beer.abvPercent == 0)
  }

  @Test("A strength between two steps goes to the next one either way")
  func strengthBetweenSteps() {
    var up = DrinkDraft(type: .beer)
    up.abvPercent = 4.7
    var down = up
    up.stepABV(up: true)
    down.stepABV(up: false)
    #expect(up.abvPercent == 5)
    #expect(down.abvPercent == 4.5)
  }
}
