import Foundation
import Testing

@testable import DrinkTrackerCore

/// ADR-0061, pinned: the counter on the Lock Screen is the face's card and
/// tile at the owner's sizes, and every box the Lock Screen gives holds them.
///
/// Three of these boxes were rendered with the widget on them — the iPhone 17
/// Pro, the SE and the iPad mini, the narrowest phone and the narrowest box of
/// all — and the rest stand on the system's own host metrics, read on a
/// simulator of every device, so this table is what stands in for a render of
/// them.
@Suite("Lock Screen card")
struct LockScreenCardTests {

  private struct Box {
    let name: String
    let width: Double
    let height: Double
    /// The circular family's box: its frame less the same inset.
    let circle: Double
    /// The layout inset the system keeps around the box, on every side.
    let inset: Double
  }

  /// The family's frame less twice its layout inset, on every device the iOS 27.2
  /// runtime offers (`docs/lock-screen-phase-0-findings.md` §1, read from
  /// `chrono.sql`'s `HostConfigs`, host `…::Complications`, 2026-12-07). The
  /// iPhone 17 Pro's row was observed by a logging build, 148 × 58 and 58,
  /// exactly frame less 14. iOS 26.5, read for four iPhones (the 17 Pro, the
  /// 17 Pro Max, the SE and the 16e), gives the same frames and insets for
  /// those.
  private let boxes: [Box] = [
    Box(name: "iPhone SE", width: 141, height: 56, circle: 56, inset: 6),
    Box(name: "iPhone 12 mini", width: 143, height: 58, circle: 58, inset: 7),
    Box(name: "iPhone 12", width: 146, height: 58, circle: 58, inset: 7),
    Box(name: "iPhone 15 Pro", width: 147.67, height: 58, circle: 58, inset: 7),
    Box(name: "iPhone 17 Pro", width: 148, height: 58, circle: 58, inset: 7),
    Box(name: "iPhone Air", width: 153, height: 57.5, circle: 57.5, inset: 8),
    Box(name: "iPhone 11", width: 154, height: 60, circle: 60, inset: 8),
    Box(name: "iPhone 14 Plus", width: 156, height: 60, circle: 60, inset: 8),
    Box(name: "iPhone 11 Pro Max", width: 156.5, height: 63.75, circle: 63.75, inset: 8),
    Box(name: "iPhone 17 Pro Max", width: 158, height: 60, circle: 60, inset: 8),
    Box(name: "iPad mini", width: 136, height: 55, circle: 55, inset: 7),
    Box(name: "iPad", width: 152, height: 63, circle: 63, inset: 7),
    Box(name: "iPad Air 13-inch", width: 148.8, height: 59.4, circle: 59.4, inset: 8),
    Box(name: "iPad Pro 11-inch", width: 152, height: 61, circle: 61, inset: 8),
    Box(name: "iPad Pro 13-inch", width: 150.4, height: 60.2, circle: 60.2, inset: 8),
  ]

  // The words at the card's 11pt in the iPhone's system font, as advance
  // widths read with CoreText from the same family on macOS (2026-12-07),
  // rounded up to the half point. Not the watch's: SF Compact is narrower.
  // English, the one language the card ships in; a translation re-measures.

  /// "drinks", the longer of the two unit words: 31.98.
  private let longestUnitWord = 32.0
  /// "today": 29.32.
  private let shorterUnitWord = 29.5
  /// "drinks today" on one line: 64.46, rounded *down* here, because the
  /// assertion that uses it says the words never fit, and the lenient
  /// direction for that is a smaller width.
  private let unitWordsOnOneLine = 64.0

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

  @Test("The face's card holds both unit words at full size in every box, on two lines")
  func faceCardHoldsTheWords() {
    for box in boxes {
      let column = ComplicationCard.wordsColumn(forContentWidth: box.width)
      let besideTheTwo: Double = box.width - 96
      #expect(column == besideTheTwo, "\(box.name)")
      #expect(column >= longestUnitWord, "\(box.name) leaves \(column)")
      #expect(column >= shorterUnitWord, "\(box.name) leaves \(column)")
      // Never on one line: the widest column, the Pro Max's, is 62.
      #expect(column < unitWordsOnOneLine, "\(box.name) leaves \(column)")
    }
    #expect(ComplicationCard.lineLimit(isMarker: false, isNarrow: true) == 2)
  }

  @Test("The sentence takes the size at which its column holds \"alcohol\", its longest word: the full 11pt in every box")
  func markerSize() {
    #expect(LockScreenCard.wordsSize == 11)
    #expect(LockScreenCard.longestMarkerWordAdvance == 38)
    for box in boxes {
      let column = ComplicationCard.wordsColumn(forContentWidth: box.width)
      let size = LockScreenCard.markerSize(forColumn: column)
      let longest: Double = LockScreenCard.longestMarkerWordAdvance * size / LockScreenCard.wordsSize
      #expect(longest <= column + 1e-9, "\(box.name): \(longest) in \(column)")
      #expect(size == LockScreenCard.wordsSize, "\(box.name): \(size)")
    }
    // The rule still shrinks a column too narrow for the word, in proportion.
    let halfColumn: Double = 19
    let exactColumn: Double = 38
    #expect(abs(LockScreenCard.markerSize(forColumn: halfColumn) - 5.5) < 1e-9)
    #expect(LockScreenCard.markerSize(forColumn: exactColumn) == LockScreenCard.wordsSize)
  }

  @Test("\"No alcohol today\" takes two or three lines at 11pt, and three fit every box's height")
  func sentenceLines() {
    // At 11pt, read with CoreText on macOS (2026-12-10) and rounded up to the
    // half point; iOS draws the family a little narrower.
    let alcohol: Double = 38  // 37.71
    let today: Double = 29.5  // 29.32
    let noAlcohol: Double = 56  // 55.66, "No alcohol" with its space
    let lineLimit = ComplicationCard.lineLimit(isMarker: true, isNarrow: true)
    for box in boxes {
      let column = ComplicationCard.wordsColumn(forContentWidth: box.width)
      #expect(alcohol <= column, "\(box.name): \(column)")
      #expect(today <= column, "\(box.name): \(column)")
      let lines: Int = noAlcohol <= column ? 2 : 3
      #expect(lines <= lineLimit, "\(box.name)")
      let height: Double = Double(lines) * LockScreenCard.wordsLineHeight
      #expect(height <= box.height, "\(box.name): \(height) in \(box.height)")
    }
  }

  @Test("The sentence's four lines fit every box's height at the size it is drawn at")
  func sentenceFitsTheHeight() {
    let lines = Double(ComplicationCard.lineLimit(isMarker: true, isNarrow: true))
    for box in boxes {
      let column = ComplicationCard.wordsColumn(forContentWidth: box.width)
      let size = LockScreenCard.markerSize(forColumn: column)
      let fourLines: Double = lines * LockScreenCard.wordsLineHeight * size / LockScreenCard.wordsSize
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

  @Test("The row and its words run past the SE's, the Air's and the iPad mini's boxes into the inset, never past the inset")
  func rowHeight() {
    #expect(abs(LockScreenCard.rowHeight - 58.1) < 1e-9)
    for box in boxes {
      let overflow = LockScreenCard.rowOverflow(contentHeight: box.height)
      // Rendered for real on the two where it is largest: drawn whole.
      #expect(overflow <= box.inset, "\(box.name): \(overflow) past a \(box.inset)pt inset")
    }
    let past = boxes.filter { LockScreenCard.rowOverflow(contentHeight: $0.height) > 0.5 }
    #expect(past.map(\.name) == ["iPhone SE", "iPhone Air", "iPad mini"])
    let se: Double = 56
    let mini: Double = 55
    #expect(abs(LockScreenCard.rowOverflow(contentHeight: se) - 2.1) < 1e-9)
    #expect(abs(LockScreenCard.rowOverflow(contentHeight: mini) - 3.1) < 1e-9)
    #expect(LockScreenCard.rowOverflow(contentHeight: .nan) == 0)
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
      #expect(LockScreenCard.markerSize(forColumn: width) == LockScreenCard.wordsSize)
      #expect(!LockScreenCard.drawsRow(drinkCount: 2, isMarked: false, isFigureless: false, contentWidth: width))
    }
  }
}
