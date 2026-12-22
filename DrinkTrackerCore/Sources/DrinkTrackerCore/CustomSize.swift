import Foundation

/// The drink sheet's Custom size field: the text in it, and the size it states.
///
/// The field is plain text the app reads itself, as the spending sheet's amount
/// is (`AmountParser`). `Double` reads Latin digits alone, so a size typed on an
/// Arabic keypad was no size, and neither was a cleared field or a 0. The sheet
/// kept the last one it could read and still offered Log, and the drink was
/// saved at a size nobody had typed.
public struct CustomSize: Equatable, Sendable {
  public private(set) var text: String
  /// The size in ounces, or nil while the text states none.
  public private(set) var ounces: Double?

  /// The field as the sheet opens it, over a size that did not come from its
  /// text. Until something is typed it stands for that size exactly, whatever
  /// `text` rounded away: an edit that never touches it saves 12.34 as 12.34.
  public init(ounces: Double, shownAs text: String) {
    self.text = text
    self.ounces = ounces.isFinite && ounces > 0 ? ounces : nil
  }

  /// The field's text as the reader leaves it. A text field can report the same
  /// text again when it is entered or left, and that is not typing.
  public mutating func type(_ newText: String) {
    guard newText != text else { return }
    text = newText
    ounces = Self.ounces(from: newText)
  }

  /// The size `text` states, or nil.
  ///
  /// Accepted: digits of any script and at most one decimal mark, with
  /// surrounding spaces trimmed. The mark can be a full stop or a comma whatever
  /// the region, which an amount of money must not allow: here neither is ever a
  /// grouping mark, since no drink is a thousand ounces, and the sheet itself
  /// writes "1.5" where the keypad offers only a comma. Refused: anything else
  /// in the text, and a size that is not above zero.
  public static func ounces(from text: String) -> Double? {
    var number = ""
    var seenMark = false
    for character in text.trimmingCharacters(in: .whitespacesAndNewlines) {
      if let digit = character.decimalDigitValue {
        number.append(String(digit))
      } else if [".", ",", AmountParser.arabicDecimalSeparator].contains(character), !seenMark {
        seenMark = true
        number.append(".")
      } else {
        return nil
      }
    }
    guard let ounces = Double(number), ounces.isFinite, ounces > 0 else { return nil }
    return ounces
  }
}

extension Character {
  /// The value of a decimal digit in any script, and nil for everything else a
  /// number can be written with: fractions, superscripts, Roman numerals.
  var decimalDigitValue: Int? {
    guard unicodeScalars.count == 1, unicodeScalars.first?.properties.numericType == .decimal else { return nil }
    return wholeNumberValue
  }
}

extension DrinkDraft {
  /// Whether there is a size to log: the chosen pill's, or on Custom the one its
  /// field states as it reads now. The draft keeps the last size it could read,
  /// so that the estimate does not fall to nothing between two keystrokes, and
  /// that is not one to save.
  public func hasSize(in field: CustomSize) -> Bool {
    selectedSize.isCustom ? field.ounces != nil : volumeOunces > 0
  }

  /// The strength control's step: where a drag of the slider lands, and how far
  /// one VoiceOver swipe moves it.
  public static let abvStep: Double = 0.5

  /// One step stronger or weaker, never outside the type's range. A strength
  /// given to Siri can lie between two steps, and then this is the next one.
  public mutating func stepABV(up: Bool) {
    let steps = abvPercent / Self.abvStep
    let next = up ? steps.rounded(.down) + 1 : steps.rounded(.up) - 1
    let range = type.abvRange
    abvPercent = min(max(next * Self.abvStep, range.lowerBound), range.upperBound)
  }
}
