import Foundation
import Testing

@testable import DrinkTrackerCore

/// ADR-0061, pinned: the counter on the Lock Screen is the face's card and
/// tile at the owner's sizes, and every box the Lock Screen gives holds them.
///
/// Most of these boxes cannot be rendered here — the table was read from the
/// system's own host metrics on simulators of every device, and observed only
/// on the iPhone 17 Pro (and, for this phase, the SE and the iPad mini) — so
/// this table is what stands in for a render of the rest.
@Suite("Lock Screen card")
struct LockScreenCardTests {

  private struct Box {
    let name: String
    let width: Double
    let height: Double
    /// The circular family's box: its frame less the same inset.
    let circle: Double
  }

  /// The family's frame less its layout inset, on every device the iOS 27.2
  /// runtime offers (`docs/lock-screen-phase-0-findings.md` §1, read from
  /// `chrono.sql`'s `HostConfigs`, host `…::Complications`, 2026-12-07). The
  /// iPhone 17 Pro's row was observed by a logging build, 148 × 58 and 58,
  /// exactly frame less 14. iOS 26.5 gives the same frames and insets.
  private let boxes: [Box] = [
    Box(name: "iPhone SE", width: 141, height: 56, circle: 56),
    Box(name: "iPhone 12 mini", width: 143, height: 58, circle: 58),
    Box(name: "iPhone 12", width: 146, height: 58, circle: 58),
    Box(name: "iPhone 15 Pro", width: 147.67, height: 58, circle: 58),
    Box(name: "iPhone 17 Pro", width: 148, height: 58, circle: 58),
    Box(name: "iPhone Air", width: 153, height: 57.5, circle: 57.5),
    Box(name: "iPhone 11", width: 154, height: 60, circle: 60),
    Box(name: "iPhone 14 Plus", width: 156, height: 60, circle: 60),
    Box(name: "iPhone 11 Pro Max", width: 156.5, height: 63.75, circle: 63.75),
    Box(name: "iPhone 17 Pro Max", width: 158, height: 60, circle: 60),
    Box(name: "iPad mini", width: 136, height: 55, circle: 55),
    Box(name: "iPad", width: 152, height: 63, circle: 63),
    Box(name: "iPad Air 13-inch", width: 148.8, height: 59.4, circle: 59.4),
    Box(name: "iPad Pro 11-inch", width: 152, height: 61, circle: 61),
    Box(name: "iPad Pro 13-inch", width: 150.4, height: 60.2, circle: 60.2),
  ]

  // The words at the card's 11pt, as the watch measured them (2026-09-18),
  // rounded up to the half point. English, the one language the card ships
  // in; a translation re-measures these.

  /// "drinks", the longer of the two unit words.
  private let longestUnitWord = 28.5
  /// "drinks today" on one line.
  private let unitWordsOnOneLine = 58.0
  /// "Recorded", the longest word of the no-alcohol sentence and the one
  /// thing on the card that cannot wrap.
  private let longestMarkerWord = 45.0
  /// One line of 11pt text: 13.13pt in the system font (findings §1 gives
  /// "about 13.1"), rounded up to the tenth.
  private let lineHeight = 13.2

  @Test("The owner's sizes: a 30pt numeral and 28pt glyphs, larger than the face's, on the same 44pt tile and discs")
  func sizes() {
    #expect(LockScreenCard.figureSize == 30)
    #expect(LockScreenCard.glyphSize == 28)
    #expect(LockScreenCard.figureSize > ComplicationCard.figureSize)
    #expect(LockScreenCard.glyphSize > ComplicationCard.plusGlyphSize)
    #expect(ComplicationCard.figureSize == 24)
    #expect(ComplicationCard.plusGlyphSize == 22)
    #expect(LockScreenCard.discSide == ComplicationTile.cardSide)
    #expect(LockScreenCard.discSide == ComplicationCard.plusSide)
  }

  @Test("Every Lock Screen box is narrow by the face's rule, so the face's card draws narrow there")
  func everyBoxIsNarrow() {
    for box in boxes {
      #expect(ComplicationCard.isNarrow(contentWidth: box.width), "\(box.name)")
    }
    // The widest box is 14pt under the face's threshold.
    #expect(boxes.map(\.width).max() == 158)
  }

  @Test("The face's card holds \"drinks\" at full size in every box, and \"Recorded\" above the floor")
  func faceCardHoldsTheWords() {
    for box in boxes {
      let column = ComplicationCard.wordsColumn(forContentWidth: box.width)
      let besideTheTwo: Double = box.width - 96
      #expect(column == besideTheTwo, "\(box.name)")
      #expect(column >= longestUnitWord, "\(box.name) leaves \(column)")
      #expect(column >= longestMarkerWord * ComplicationCard.minimumScale, "\(box.name) leaves \(column)")
    }
  }

  @Test("Only the iPad mini shrinks the sentence, to 0.89 of full size")
  func whereTheSentenceShrinks() {
    let shrunk = boxes.filter { ComplicationCard.wordsColumn(forContentWidth: $0.width) < longestMarkerWord }
    #expect(shrunk.map(\.name) == ["iPad mini"])
    let column = ComplicationCard.wordsColumn(forContentWidth: 136)
    let scale: Double = column / longestMarkerWord
    #expect(column == 40)
    #expect(abs(scale - 0.889) < 0.001)
  }

  @Test("Where the unit words stay on one line at full size: the three widest phones")
  func oneLine() {
    let oneLine = boxes.filter { ComplicationCard.wordsColumn(forContentWidth: $0.width) >= unitWordsOnOneLine + 1 }
    #expect(oneLine.map(\.name) == ["iPhone 14 Plus", "iPhone 11 Pro Max", "iPhone 17 Pro Max"])
  }

  @Test("The sentence's four lines fit every box's height at full size")
  func sentenceFitsTheHeight() {
    let fourLines: Double = Double(ComplicationCard.lineLimit(isMarker: true, isNarrow: true)) * lineHeight
    #expect(abs(fourLines - 52.8) < 1e-9)
    for box in boxes {
      #expect(fourLines <= box.height, "\(box.name): \(fourLines) in \(box.height)")
      // And the tile beside it, which is the card's height otherwise.
      #expect(ComplicationTile.cardSide <= box.height, "\(box.name)")
    }
  }

  @Test("The row's gaps: 4pt wherever the box holds 140, 2pt in the iPad mini's 136")
  func rowGaps() {
    #expect(LockScreenCard.rowParts == 132)
    #expect(LockScreenCard.rowGapMaximum == ComplicationCard.narrowGap)
    for box in boxes {
      let gap = LockScreenCard.rowGap(forContentWidth: box.width)
      let width = LockScreenCard.rowWidth(forContentWidth: box.width)
      #expect(width <= box.width, "\(box.name): \(width) in \(box.width)")
      if box.name == "iPad mini" {
        #expect(gap == 2)
        #expect(width == 136)
      } else {
        #expect(gap == 4, "\(box.name)")
        #expect(width == 140, "\(box.name)")
      }
    }
    // The SE is the tightest phone: a point to spare.
    let se: Double = 141
    let spare: Double = se - LockScreenCard.rowWidth(forContentWidth: se)
    #expect(spare == 1)
  }

  @Test("The gap rule is min(4, (width − 132) / 2), never negative and never past 4")
  func gapRule() {
    var width = 120.0
    while width <= 200 {
      let gap = LockScreenCard.rowGap(forContentWidth: width)
      #expect(gap >= 0 && gap <= 4, "\(width)")
      if width >= 132 {
        let rule: Double = min(4, (width - 132) / 2)
        #expect(gap == rule, "\(width)")
        #expect(LockScreenCard.rowWidth(forContentWidth: width) <= width, "\(width)")
      }
      #expect(LockScreenCard.rowFits(contentWidth: width) == (width >= 132), "\(width)")
      width += 0.25
    }
  }

  @Test("Every box holds the row")
  func everyBoxHoldsTheRow() {
    for box in boxes {
      #expect(LockScreenCard.rowFits(contentWidth: box.width), "\(box.name)")
    }
  }

  @Test("The row while there is a drink today; the face's card on an empty day, a marked day, and whenever the figure is gone")
  func fold() {
    let width = 148.0
    #expect(LockScreenCard.drawsRow(drinkCount: 1, isMarked: false, isFigureless: false, contentWidth: width))
    #expect(LockScreenCard.drawsRow(drinkCount: 16, isMarked: false, isFigureless: false, contentWidth: width))
    #expect(!LockScreenCard.drawsRow(drinkCount: 0, isMarked: false, isFigureless: false, contentWidth: width))
    #expect(!LockScreenCard.drawsRow(drinkCount: 0, isMarked: true, isFigureless: false, contentWidth: width))
    // Redacted, the shape cannot follow the count: one shape for every day.
    #expect(!LockScreenCard.drawsRow(drinkCount: 3, isMarked: false, isFigureless: true, contentWidth: width))
    #expect(!LockScreenCard.drawsRow(drinkCount: 0, isMarked: false, isFigureless: true, contentWidth: width))
    // A box too narrow for three 44s draws the face's card.
    #expect(!LockScreenCard.drawsRow(drinkCount: 2, isMarked: false, isFigureless: false, contentWidth: 131))
  }

  @Test("The circle's tile is never smaller than the card's, so a numeral that fits the card fits the circle")
  func circleTile() {
    for box in boxes {
      let side = ComplicationTile.side(forSlotDiameter: box.circle)
      #expect(side >= ComplicationTile.cardSide, "\(box.name): \(side)")
    }
    #expect(ComplicationTile.side(forSlotDiameter: 55) == 45.5)
    #expect(ComplicationTile.side(forSlotDiameter: 58) == 48)
    #expect(ComplicationTile.side(forSlotDiameter: 63.75) == 52.5)
  }

  @Test("The circle's tile keeps its corners inside a round slot at every Lock Screen size")
  func circleCornersClear() {
    // As the face's test does: the arc's reach, with SwiftUI's continuous
    // corner a thousandth past it, clear of the slot's radius by half a point.
    func reach(_ side: Double) -> Double {
      let radius = ComplicationTile.cornerRadius(forSide: side)
      let arc: Double = (side / 2 - radius) * 2.0.squareRoot() + radius
      return arc * 1.001
    }
    for box in boxes {
      let side = ComplicationTile.side(forSlotDiameter: box.circle)
      let clearance: Double = box.circle / 2 - reach(side)
      #expect(clearance >= 0.5, "\(box.name): \(clearance)")
    }
  }

  @Test("Nothing to measure has no row")
  func noWidth() {
    let widths: [Double] = [0, -140, .nan, .infinity]
    for width in widths {
      #expect(LockScreenCard.rowGap(forContentWidth: width) == 0)
      #expect(!LockScreenCard.rowFits(contentWidth: width))
      #expect(!LockScreenCard.drawsRow(drinkCount: 2, isMarked: false, isFigureless: false, contentWidth: width))
    }
  }
}
