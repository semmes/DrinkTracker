import Foundation

/// The counter on the iPhone's and iPad's Lock Screen (ADR-0061): the watch
/// face's card and tile, drawn larger, in the boxes the Lock Screen gives.
///
/// The Lock Screen's rectangle is not one size any more than the watch's
/// card is. The system gives the view the family's frame less a layout inset
/// of 6 to 8pt on every side, 136 × 55pt on the iPad mini up to 158 × 60 on
/// the Pro Max phones (read from the system's own table and observed on the
/// iPhone 17 Pro, `docs/lock-screen-phase-0-findings.md` §1). Two shapes are
/// drawn in those boxes:
///
/// - **the face's card** — tile · words · ＋ — on a day with nothing to
///   remove, and in Phase 1 on every day. Every Lock Screen box is narrow by
///   the face's own rule (`ComplicationCard`), so it is the face's narrow
///   card: 4pt gaps, the words taking the column between the two 44s.
/// - **the row** — − · tile · ＋, three 44s, over one line of the day's words
///   — once there is a drink today to remove (the Lock Screen plan's Phase 2,
///   which draws the −). It is 140pt wide at the watch counter's 4pt gaps,
///   and the iPad mini's box is 136, so the gaps are a rule, not a constant.
///
/// Arithmetic only, and here rather than in the widget so the rules are
/// pinned at tier 1 against every box the findings list, most of which no
/// simulator here renders. Points throughout.
public enum LockScreenCard {
  // MARK: Sizes

  /// The tile's numeral on the Lock Screen: 30pt, where the face's is 24 —
  /// the owner's choice on Phase 0's renders (2026-12-07, option A). The tile
  /// stays 44; the drop and the no-alcohol check stay three quarters of the
  /// numeral, as on the face.
  public static let figureSize: Double = 30

  /// The ＋'s glyph, and in Phase 2 the −'s: 28pt, where the face's ＋ is 22.
  /// The discs stay 44, the smallest legal target.
  public static let glyphSize: Double = 28

  // MARK: The words

  /// The card's words: 11pt, the face's size, in the iPhone's system font.
  public static let wordsSize: Double = 11

  /// One line of them: 12.96pt (ascent 10.63, descent 2.32, no leading),
  /// read with CoreText from the system font on macOS, the same family.
  public static let wordsLineHeight: Double = 12.96

  /// What "Recorded" — the longest word of the no-alcohol sentence, and the
  /// one thing on the card that cannot wrap — needs at 11pt: its advance
  /// width, 50.31 with CoreText (48.33 of ink), drawn on iOS 27.2 at 47.3 of
  /// ink, so about 49.2 there. Rounded up to 50. The watch's 45 is SF
  /// Compact's, which the phone does not draw.
  public static let longestMarkerWordAdvance: Double = 50

  /// The no-alcohol sentence's size in a column: 11pt where the column holds
  /// "Recorded", and in a narrower one exactly the size at which it does —
  /// 9.9pt on the SE, 10.3 on the 12 and 13 mini, 8.8 on the iPad mini.
  ///
  /// Set, not left to `minimumScaleFactor`: given a four-line limit, SwiftUI
  /// stops at the largest scale at which a character-wrapped version fits,
  /// and on the iPad mini it drew "Recorde / d as no / alcohol / today" at
  /// about 0.82 (rendered, 2026-12-07), where the SE's 45pt column happened
  /// to land on a whole word at 0.88. A size that fits the word cannot break
  /// it.
  public static func markerSize(forColumn column: Double) -> Double {
    guard column.isFinite, column > 0 else { return wordsSize }
    return min(wordsSize, wordsSize * column / longestMarkerWordAdvance)
  }

  // MARK: The row

  /// The −, the tile and the ＋: one side each, all touch targets but the
  /// tile, which is the card's own.
  public static let discSide: Double = 44

  /// The row's three parts without their gaps: 132pt.
  public static var rowParts: Double { 3 * discSide }

  /// The gap the row takes when it has room: the watch counter's own, and the
  /// face's narrow card's (`ComplicationCard.narrowGap`).
  public static let rowGapMaximum: Double = ComplicationCard.narrowGap

  /// The row's two gaps in a box: 4pt where the box holds 140, and what is
  /// left between the three 44s where it does not — 2pt in the iPad mini's
  /// 136, the only box under 140. Never negative: a box under 132 has no
  /// row (`rowFits`).
  public static func rowGap(forContentWidth width: Double) -> Double {
    guard width.isFinite, width > rowParts else { return 0 }
    return min(rowGapMaximum, (width - rowParts) / 2)
  }

  /// The row's width in a box: 140 where the box holds it, the box's own
  /// width below that.
  public static func rowWidth(forContentWidth width: Double) -> Double {
    rowParts + 2 * rowGap(forContentWidth: width)
  }

  /// Whether the three 44s fit side by side at all. Every Lock Screen box
  /// does; a narrower one would draw the face's card, whose words give
  /// instead of a target.
  public static func rowFits(contentWidth width: Double) -> Bool {
    width.isFinite && width >= rowParts
  }

  /// Between the row and its line of words.
  public static let rowWordsSpacing: Double = 1

  /// The row with its words beneath: 44 + 1 + one 11pt line, 57.96pt.
  public static var rowHeight: Double { discSide + rowWordsSpacing + wordsLineHeight }

  /// How far the row runs past a box's height: nothing in a box of 58pt or
  /// more, 2pt on the SE's 56, 3pt on the iPad mini's 55.
  ///
  /// It is drawn, not clipped. The system draws a widget past its content box
  /// into the layout inset around it — 6pt on the SE, 7 on the iPad mini —
  /// and the row was rendered on both for real (a scratch build, 2026-12-07):
  /// the discs started at the box's top edge and the words line ran 2pt past
  /// its bottom with every descender whole. So the row keeps its 11pt line
  /// and its 44pt targets on every box, and needs no smaller variant.
  public static func rowOverflow(contentHeight height: Double) -> Double {
    guard height.isFinite else { return 0 }
    return max(0, rowHeight - height)
  }

  // MARK: The fold

  /// Which shape a box draws: the row with its − while there is a drink
  /// today, the face's card otherwise — an empty day, a day recorded as no
  /// alcohol (there is nothing to remove), and every figureless state.
  ///
  /// Figureless always folds, whatever the count: redacted on a locked phone,
  /// a shape that followed the count would say what the redaction hides —
  /// the row means "a drink today" as surely as the numeral would (ADR-0045,
  /// and ADR-0046's rule that a marker's check goes behind redaction for the
  /// same reason). Unavailable is figureless too, and draws neither − nor ＋.
  public static func drawsRow(
    drinkCount: Int, isMarked: Bool, isFigureless: Bool, contentWidth: Double
  ) -> Bool {
    drinkCount > 0 && !isMarked && !isFigureless && rowFits(contentWidth: contentWidth)
  }
}
