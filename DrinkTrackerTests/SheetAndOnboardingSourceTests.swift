import Foundation
import Testing

/// Three rules in views no test bundle compiles. What each one rests on is
/// tested where it can be: `CustomSize` and `DrinkDraft.stepABV` in the package.
@Suite("The drink sheet and onboarding, read from their source")
struct SheetAndOnboardingSourceTests {
  private let sheet = "DrinkTracker/Features/DrinkDetail/DrinkDetailSheet.swift"

  /// A cleared field, a 0 and Arabic-Indic digits all left the last size in the
  /// draft with Log still offered.
  @Test("The Custom field is read by CustomSize, and Log waits for a size it states")
  func customSize() throws {
    let code = try SourceScan.code(sheet)
    #expect(code.contains("private var canLog: Bool { draft.hasSize(in: customSize) }"))
    #expect(code.contains("isEnabled: canLog && !isSaving"))
    #expect(try SourceScan.block("private var customVolumeField", in: code).contains("text: customSizeText)"))
    let typed = try SourceScan.block("private var customSizeText", in: code)
    #expect(typed.contains("customSize.type(text)"))
    #expect(typed.contains("if let ounces = customSize.ounces { draft.customVolumeOunces = ounces }"))
    // Another drink type is another size, in the field as in the draft.
    let type = try SourceScan.block("private var typeBinding", in: code)
    #expect(type.contains("customSize = Self.customSize(of: draft)"))
  }

  /// ComponentsKit's slider has nothing in it for VoiceOver.
  @Test("The strength control answers VoiceOver's swipes, by the slider's own step")
  func strength() throws {
    let section = try SourceScan.block("private var abvSection", in: SourceScan.code(sheet))
    let swipes = try SourceScan.block(".accessibilityAdjustableAction", in: section)
    #expect(swipes.contains("case .increment: draft.stepABV(up: true)"))
    #expect(swipes.contains("case .decrement: draft.stepABV(up: false)"))
    #expect(section.contains(".accessibilityElement(children: .combine)"))
    #expect(!section.contains("accessibilityHidden"))
    let slider = try SourceScan.block("static func abv(", in: SourceScan.code("DrinkTracker/DesignSystem/AppTheme.swift"))
    #expect(slider.contains("$0.step = DrinkDraft.abvStep"))
  }

  /// At the largest text on an iPhone SE, all three steps ran off the screen and
  /// took their only button with them.
  @Test("Onboarding scrolls where it does not fit, and its button never does")
  func onboarding() throws {
    let code = try SourceScan.code("DrinkTracker/Features/Onboarding/OnboardingFlow.swift")
    let layouts = try SourceScan.block("ViewThatFits(in: .vertical)", in: code)
    let scrolled = try SourceScan.block("ScrollView", in: layouts)
    #expect(scrolled.contains("contentStack"))
    #expect(!scrolled.contains("actionStack"))
    #expect(layouts.components(separatedBy: "actionStack").count == 3, "the button is in both layouts")
    // The one that does not scroll is tried first, so it is what draws wherever it fits.
    let first = try #require(layouts.components(separatedBy: "ScrollView").first)
    #expect(first.contains("contentStack") && first.contains("actionStack"))
  }
}
