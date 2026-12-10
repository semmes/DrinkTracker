import Foundation
import Testing

@testable import DrinkTrackerCore

/// The home-screen widget's layout, pinned against every iPhone iOS 26
/// supports. ADR-0057 and its amendment made the small family's words and
/// count fit beside the ＋; ADR-0062's amendment (the owner's option B,
/// 2026-12-09) then moved the small family's ＋ under the count, beside a −,
/// and gave the count and its words the whole width.
///
/// Most of these sizes can only be seen on a phone of that size, so this
/// table is what stands in for a render of each.
@Suite("Home-screen widget row")
struct QuickLogWidgetRowTests {

  /// How big a phone draws the widget's caption2 at the default text size.
  /// The Plus and Pro Max phones draw it larger — 1.158 times, measured, with
  /// the environment still reporting the default size — and the others at
  /// its 11pt. The count is a fixed size and is the same on all of them.
  private enum Text { case plain, larger }

  private struct Phones {
    let names: String
    /// The small family's content width: its size less its content margins.
    let width: Double
    let text: Text
  }

  /// What iOS 26 gives the small family on every iPhone it supports: the
  /// family's size less its content margins, read from chronod's own host
  /// metrics (`chrono.sql`, `HostConfigs`, the SpringBoard home screen's
  /// host) on an iOS 26.5 simulator of each of the 31 (2026-09-24). iOS 27.0
  /// gives the same eleven. The margins are 9/82 of the side on every one, so
  /// the content is square: the width is also the height. Floored to the
  /// hundredth.
  private let small: [Phones] = [
    Phones(names: "iPhone SE (2nd and 3rd generation)", width: 113.95, text: .plain),
    Phones(names: "iPhone 11 Pro, 12 mini, 13 mini", width: 124.09, text: .plain),
    Phones(names: "iPhone 12, 12 Pro, 13, 13 Pro, 14, 16e, 17e", width: 126.43, text: .plain),
    Phones(names: "iPhone 14 Pro, 15, 15 Pro, 16", width: 126.95, text: .plain),
    Phones(names: "iPhone 16 Pro, 17, 17 Pro", width: 128.26, text: .plain),
    Phones(names: "iPhone 11", width: 129.95, text: .plain),
    Phones(names: "iPhone 11 Pro Max", width: 133.72, text: .larger),
    Phones(names: "iPhone Air", width: 134.76, text: .plain),
    Phones(names: "iPhone 12 Pro Max, 13 Pro Max, 14 Plus", width: 136.06, text: .larger),
    Phones(names: "iPhone 14 Pro Max, 15 Plus, 15 Pro Max, 16 Plus", width: 136.32, text: .larger),
    Phones(names: "iPhone 16 Pro Max, 17 Pro Max", width: 137.88, text: .larger),
  ]

  /// The narrowest medium family, the iPhone SE's, for the same reason.
  private let narrowestMedium = 286.95

  // The words as the widget lays them out, measured from renders of both
  // kinds of phone (2026-09-24) and rounded up to the half point. English, the
  // one language the widget ships in; a translation re-measures these.

  /// "drinks today" on one line.
  private func plural(_ text: Text) -> Double { text == .plain ? 65.0 : 75.0 }
  /// "drinks", the longer of the two words.
  private func longerWord(_ text: Text) -> Double { text == .plain ? 32.0 : 37.5 }

  // Larger text. The words follow the reader's text size, but only so far:
  // on both kinds of phone "drinks today" stopped growing at 93.5pt on one
  // line — the same on each, reached at AX1 on the SE and at xxLarge on the
  // 17 Pro Max, and unchanged up to AX5 (measured 2026-09-24). The count and
  // the buttons are fixed sizes and do not grow at all.

  /// "drinks today" on one line at the largest size the widget draws it.
  private let pluralAtLargest = 93.5

  // The small family's heights (option B), measured on an iPhone SE simulator
  // on iOS 27.2 (2026-12-09): with the space above the buttons at its least,
  // the layout was 112.0pt tall at the default text (the count's line, 2pt,
  // a 13pt line of words, and the 44pt buttons) and 116.0pt at the largest
  // text, where the line of words is 17pt — the buttons' bottom edge 1pt past
  // the content's on a widget with 113.95 of it.

  /// The count's line at 44pt, and the 2pt between it and the words.
  private let countLine = 53.0
  private let countToWords = 2.0
  /// One line of the words at the default text on a plain phone, and at the
  /// largest text, both measured on an SE. Taken as the bound for the Plus and
  /// Pro Max phones' larger default text too, by inference rather than
  /// measurement: their words stop growing at the same 93.5pt width, and the
  /// height has room to spare there (116 against 133.72 or more).
  private let wordsLine = 13.0
  private let wordsLineAtLargest = 17.0

  private func smallHeight(wordsLine line: Double) -> Double {
    let top: Double = countLine + countToWords + line
    return top + QuickLogWidgetRow.smallRowMinimumSpacing + QuickLogWidgetRow.smallButtonSide
  }

  /// A small widget's content margin, 9/82 of its side; the content is the
  /// other 64/82, so the margin is 9/64 of the content.
  private func margin(_ phones: Phones) -> Double { phones.width * 9 / 64 }

  private func column(_ phones: Phones) -> Double {
    QuickLogWidgetRow.wordsColumn(forContentWidth: phones.width, isSmall: true)
  }

  /// The widths are hundredths, so what is derived from them is compared to
  /// a ten-thousandth rather than for bit equality.
  private func close(_ a: Double, _ b: Double) -> Bool {
    abs(a - b) < 0.0001
  }

  @Test("The buttons keep their sizes: the small family's − and ＋ at 44, the medium's at 60, the medium's gap at 12")
  func touchTargetsHold() {
    let smallButton: Double = 44
    let mediumButton: Double = 60
    let gap: Double = 12
    let floor: Double = 0.8
    let buttonSpacing: Double = 4
    let rowSpacing: Double = 0
    #expect(QuickLogWidgetRow.plusSide(isSmall: true) == smallButton)
    #expect(QuickLogWidgetRow.minusSide(isSmall: true) == smallButton)
    #expect(QuickLogWidgetRow.plusSide(isSmall: false) == mediumButton)
    #expect(QuickLogWidgetRow.minusSide(isSmall: false) == mediumButton)
    #expect(QuickLogWidgetRow.gap == gap)
    #expect(QuickLogWidgetRow.minimumScale == floor)
    #expect(QuickLogWidgetRow.wordsLineLimit == 2)
    #expect(QuickLogWidgetRow.smallWordsLineLimit == 1)
    #expect(QuickLogWidgetRow.smallButtonMinimumSpacing == buttonSpacing)
    #expect(QuickLogWidgetRow.smallRowMinimumSpacing == rowSpacing)
  }

  // MARK: - The small family (option B, ADR-0062's amendment)

  @Test("On the small family the buttons go under the words, and the count and its words take the whole width")
  func smallTakesTheWholeWidth() {
    #expect(QuickLogWidgetRow.buttonsUnderWords(isSmall: true))
    #expect(!QuickLogWidgetRow.buttonsUnderWords(isSmall: false))
    for phones in small {
      #expect(close(column(phones), phones.width), "\(phones.names)")
    }
  }

  @Test("The words take one line at full size on every phone, at the default text and at the largest")
  func wordsOnOneLine() {
    for phones in small {
      #expect(column(phones) >= plural(phones.text), "\(phones.names)")
      #expect(column(phones) >= pluralAtLargest, "\(phones.names)")
    }
    // The tightest is the SE's: 113.95 for 93.5 at the largest text.
    let seSpare: Double = 20.45
    #expect(close(column(small[0]) - pluralAtLargest, seSpare))
  }

  @Test("Every small widget has room for two 44pt discs side by side, at least 25.95pt apart")
  func buttonsSideBySide() {
    let seBetween: Double = 25.95
    let pair: Double = 2 * QuickLogWidgetRow.smallButtonSide
    for phones in small {
      let between = phones.width - pair
      #expect(between >= QuickLogWidgetRow.smallButtonMinimumSpacing, "\(phones.names) leaves \(between)")
    }
    #expect(close(small[0].width - pair, seBetween))
  }

  /// The habit the layout protects: a tap where the small family's ＋ used to
  /// be (beside the count, at the trailing edge, 52pt) must never land on the
  /// −, which now stands at the leading edge.
  @Test("A 44pt − at the leading edge ends before the old 52pt ＋'s leading edge on every phone")
  func minusIsAwayFromTheOldPlus() {
    let oldPlus: Double = 52
    let seClearance: Double = 17.95
    for phones in small {
      let oldPlusLeadingEdge = phones.width - oldPlus
      let clearance = oldPlusLeadingEdge - QuickLogWidgetRow.smallButtonSide
      #expect(clearance > 0, "\(phones.names): \(clearance)")
    }
    #expect(close(small[0].width - oldPlus - QuickLogWidgetRow.smallButtonSide, seClearance))
  }

  @Test("At the default text the layout fits every small widget's height, the SE's with 1.95pt to spare")
  func heightAtDefaultText() {
    let plain = smallHeight(wordsLine: wordsLine)
    let bound = smallHeight(wordsLine: wordsLineAtLargest)
    let seSpare: Double = 1.95
    for phones in small {
      // The Plus and Pro Max phones draw the words larger; the largest text
      // bounds them.
      let height = phones.text == .plain ? plain : bound
      #expect(height <= phones.width, "\(phones.names): \(height) in \(phones.width)")
    }
    #expect(close(small[0].width - plain, seSpare))
  }

  @Test("At the largest text the layout fits every small widget but the SE's, where it runs 1pt into each 16pt margin")
  func heightAtLargestText() {
    let height = smallHeight(wordsLine: wordsLineAtLargest)
    let expected: Double = 116
    #expect(height == expected)
    let over = small.filter { height > $0.width }
    #expect(over.map(\.names) == ["iPhone SE (2nd and 3rd generation)"])
    for phones in small {
      // Centred, so half of any overflow goes into each margin, and it stays
      // well inside the widget.
      let intoMargin = max(0, height - phones.width) / 2
      #expect(intoMargin < margin(phones) / 4, "\(phones.names): \(intoMargin)")
    }
    let seIntoMargin: Double = 1.025
    #expect(close((height - small[0].width) / 2, seIntoMargin))
  }

  /// Why the small family's buttons went under the words (ADR-0062 and its
  /// amendment): no small widget's row holds a second disc beside the count.
  @Test("No small widget's row holds a second disc beside the count, at the old ＋'s size or at the smallest target")
  func smallRowCannotHoldTheMinus() {
    let oldPlus: Double = 52           // the small ＋ beside the count, until 2026-12-09
    let rowGap: Double = 12
    let smallestDigit: Double = 20.90  // "1" at 44pt, the narrowest digit
    let target: Double = 44            // the smallest legal touch target
    let tightGap: Double = 4           // the watch counter's and the Lock Screen row's
    for phones in small {
      // Two 52pt discs and two 12pt gaps: −14.05 on the SE, 9.88 on a 17 Pro Max.
      let atPlusSize = phones.width - 2 * oldPlus - 2 * rowGap
      #expect(atPlusSize < smallestDigit, "\(phones.names) leaves \(atPlusSize)")
    }
    // Two 44s and two 4pt gaps leave the SE 17.95, under "drinks" at its floor.
    let seAtTarget = small[0].width - 2 * target - 2 * tightGap
    #expect(seAtTarget < longerWord(.plain) * QuickLogWidgetRow.minimumScale)
  }

  // MARK: - The medium family

  @Test("The medium family never needs the second line, even at the largest text, beside the −")
  func mediumIsOneLine() {
    let column = QuickLogWidgetRow.wordsColumn(forContentWidth: narrowestMedium, isSmall: false)
    // 286.95 less the − and the ＋, 60 each, and their two gaps (ADR-0062);
    // 214.95 before the −.
    let expected: Double = 142.95
    #expect(close(column, expected))
    #expect(column >= pluralAtLargest)
  }

  @Test("Each family's − is its ＋'s size, dimmed at Today's stepper's 0.4")
  func minusConstants() {
    let dimmed: Double = 0.4
    #expect(QuickLogWidgetRow.minusSide(isSmall: false) == QuickLogWidgetRow.plusSide(isSmall: false))
    #expect(QuickLogWidgetRow.minusSide(isSmall: true) == QuickLogWidgetRow.plusSide(isSmall: true))
    #expect(QuickLogWidgetRow.dimmedMinusOpacity == dimmed)
  }

  /// The ≈ line, caption2 on one line with a 0.8 floor, measured with
  /// CoreText in SF Pro (2026-12-08; "drinks today" read 64.46 by the same
  /// method, the 64.5 above), rounded up. Its widest form is a two-digit
  /// figure with a decimal; at the largest text it grows as "drinks today"
  /// does, to 1.45 times.
  private let estimateLine = 118.5
  private let estimateLineAtLargest = 171.75
  private let estimateFloor = 0.8

  @Test("The ≈ line keeps one line in the narrowest medium beside the −: whole at the default text, above its floor at the largest")
  func estimateLineFitsBesideTheMinus() {
    let column = QuickLogWidgetRow.wordsColumn(forContentWidth: narrowestMedium, isSmall: false)
    #expect(estimateLine <= column)
    // At the largest text it shrinks, to about 0.83, and stays one line.
    #expect(estimateLineAtLargest > column)
    #expect(estimateLineAtLargest * estimateFloor <= column)
  }

  // MARK: - The count (ADR-0057's amendment of 2026-09-26)

  // The count shares the words' column, at a fixed 44pt (40 on the medium),
  // SF Rounded semibold with proportional digits — the owner kept them — and
  // the same on every phone: the Plus and Pro Max phones' larger text is the
  // text styles', not a fixed size's.

  /// Each digit's advance at 44pt, measured with CoreText (2026-09-26) — it
  /// agrees with the simulator's frames to the hundredth ("0" 28.42, "16"
  /// 48.84, "100" 77.74) — and rounded up. Some pairs kern tighter, by up to
  /// 3.4pt, and none looser, so a count is never wider than its digits'
  /// sum: what fits by the sum fits on screen.
  private let digitAdvance: [Double] = [
    28.43, 20.90, 26.31, 27.47, 28.17, 27.23, 27.95, 25.14, 28.22, 28.00,
  ]

  private func countWidthAtMost(_ count: Int, numeralSize: Double = 44) -> Double {
    let atFortyFour = String(count).reduce(0.0) { width, digit in
      width + digitAdvance[digit.wholeNumberValue ?? 0]
    }
    return atFortyFour * numeralSize / 44
  }

  @Test("The count takes one line and may shrink to 0.6, the floor of every count numeral in the app")
  func countConstants() {
    let floor: Double = 0.6
    #expect(QuickLogWidgetRow.countLineLimit == 1)
    #expect(QuickLogWidgetRow.countMinimumScale == floor)
  }

  @Test("Full size where it fits, smaller where it must be, cut short only past the floor")
  func countScaleRule() {
    let full: Double = 1
    let threeQuarters: Double = 0.75
    let floor: Double = 0.6
    #expect(QuickLogWidgetRow.countScale(forWidth: 40, inColumn: 50) == full)
    #expect(QuickLogWidgetRow.countScale(forWidth: 50, inColumn: 50) == full)
    #expect(QuickLogWidgetRow.countScale(forWidth: 80, inColumn: 60) == threeQuarters)
    #expect(QuickLogWidgetRow.countScale(forWidth: 100, inColumn: 60) == floor)
    #expect(QuickLogWidgetRow.countScale(forWidth: 100, inColumn: 59) == nil)
  }

  @Test("By the digits' measured advances, every count to four digits fits a small widget's whole width at full size")
  func smallCountAtFullSize() {
    let full: Double = 1
    // The table runs narrowest first, so what fits the SE fits every phone.
    let widths = small.map(\.width)
    #expect(widths == widths.sorted())
    for count in 0...9999 {
      let width = countWidthAtMost(count)
      #expect(QuickLogWidgetRow.countScale(forWidth: width, inColumn: column(small[0])) == full, "\(count)")
    }
    // 8000 is the widest four-digit count by the sum, 113.51 in the SE's 113.95.
    // The sum does not allow for SwiftUI rounding a frame to the pixel grid,
    // and no count over 100 was rendered under this layout, so read four
    // digits on an SE as a near thing; three digits have room to spare.
    let eightThousand: Double = 113.51
    #expect(close(countWidthAtMost(8000), eightThousand))
  }

  @Test("The medium family never shrinks the count, to four digits")
  func mediumCountAtFullSize() {
    let full: Double = 1
    let column = QuickLogWidgetRow.wordsColumn(forContentWidth: narrowestMedium, isSmall: false)
    // 8000 is the widest four-digit count by the sum: 8 is the widest
    // leading digit, 0 the widest digit.
    for count in [9999, 8888, 8000, 999, 800, 80] {
      let width = countWidthAtMost(count, numeralSize: 40)
      #expect(QuickLogWidgetRow.countScale(forWidth: width, inColumn: column) == full, "\(count)")
    }
  }
}
