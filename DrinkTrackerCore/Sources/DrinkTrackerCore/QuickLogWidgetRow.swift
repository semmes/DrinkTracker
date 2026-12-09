import Foundation

/// The home-screen widget's layout (`QuickLogWidget`, ADR-0057 and its
/// amendment, ADR-0062 and its amendment): the day's count over its words,
/// with the ＋ and the −.
///
/// **The medium family** is a row: the count's column, then the − and the ＋,
/// 60pt discs one 12pt gap apart.
///
/// **The small family** is not one size. iOS 26 gives it from 146pt on an
/// iPhone SE to 176.67 on a 17 Pro Max, and draws the content inside margins
/// that grow with it, so the content is a square 114 to 138pt across. Until
/// 2026-12-09 it was a row too, the ＋ beside the count, and the count's column
/// was the content less the ＋ and a gap, 50 to 74pt: "drinks today" (64.5pt
/// on one line, 74.7 on the Plus and Pro Max phones, which draw the widget's
/// text larger) took two lines, and every count from 20 shrank on an SE
/// (ADR-0057 and its amendment). Beside the count the row cannot hold a −
/// as well on any iPhone, so the small family now puts the count and its
/// words across the top, on one line and the whole width, and the − and the
/// ＋ in a row beneath, 44pt each, at the leading and trailing edges (the
/// owner's option B, ADR-0062's amendment). The − stands well away from where
/// the ＋ used to be, so a tap from habit there never removes a drink.
///
/// Arithmetic only, and here rather than in the widget so it is pinned at
/// tier 1 against every iPhone's real size; most of those sizes can only be
/// seen on hardware or a simulator of that size. Points throughout.
public enum QuickLogWidgetRow {
  /// The small family's − and ＋: 44pt discs, Apple's minimum touch target,
  /// in a row under the count and its words (ADR-0062's amendment). The ＋
  /// was 52pt beside the count until 2026-12-09.
  public static let smallButtonSide: Double = 44

  /// The medium's ＋, unchanged.
  public static let mediumPlusSide: Double = 60

  /// The medium family's −, the ＋'s twin (ADR-0062): the same 60pt disc,
  /// before it, one gap apart.
  public static let mediumMinusSide: Double = 60

  /// The −'s opacity while there is nothing it may remove: the 0.4 Today's
  /// stepper gives its − at zero.
  public static let dimmedMinusOpacity: Double = 0.4

  /// Whether the − and the ＋ stand in a row under the count and its words
  /// rather than beside them. On the small family they do: beside the count
  /// its row cannot hold a second disc on any iPhone — at the ＋'s former
  /// 52pt and the 12pt gap the count's column would be −14 to 10pt, and even
  /// at 44pt discs and 4pt gaps the SE's 18pt would be under "drinks" at its
  /// floor. The medium has the width for both beside the count.
  public static func buttonsUnderWords(isSmall: Bool) -> Bool { isSmall }

  /// The ＋'s side in the family the widget is drawn in.
  public static func plusSide(isSmall: Bool) -> Double {
    isSmall ? smallButtonSide : mediumPlusSide
  }

  /// The −'s side in the family the widget is drawn in.
  public static func minusSide(isSmall: Bool) -> Double {
    isSmall ? smallButtonSide : mediumMinusSide
  }

  /// The least space the small family leaves between the − and the ＋, side
  /// by side at its leading and trailing edges. Every iPhone's small widget
  /// leaves far more: 25.95pt on an SE.
  public static let smallButtonMinimumSpacing: Double = 4

  /// The least space between the small family's words and its buttons. None:
  /// the space between them stretches on every widget larger than an SE's,
  /// and on an SE's the layout fits only without it (the tests' heights).
  public static let smallRowMinimumSpacing: Double = 0

  /// The small family's words take one line: with the whole width they fit
  /// one at full size on every iPhone, even at the largest text the widget
  /// draws, and a second line would only push the buttons down.
  public static let smallWordsLineLimit = 1

  /// Between the medium's count column and its buttons: the row's spacing.
  public static let gap: Double = 12

  /// The floor the words may shrink to. Wrapping comes first; this is what is
  /// left when a single word is wider than its column, which no iPhone's
  /// column is at any text size the widget draws (the tests' table).
  public static let minimumScale: Double = 0.8

  /// The medium family's words: two lines allowed, as ADR-0057 built the row,
  /// though no medium widget ever needs the second.
  public static let wordsLineLimit = 2

  /// The count is one line, never broken over two (ADR-0057's amendment of
  /// 2026-09-26): before, when a small widget's column was 50 to 74pt, every
  /// count from 20 on an iPhone SE drew as "…", and 100 on every other iPhone
  /// as "1…". With the whole width the small family's count is full size to
  /// three digits on every iPhone, and by the digits' measured advances to
  /// four (the tests' table; 8000 leaves an SE 0.44pt).
  public static let countLineLimit = 1

  /// The floor the count may shrink to where it is wider than its column:
  /// the one every count numeral in the app uses — Today's hero, the watch
  /// counter, the complication. It shrinks rather than wraps or truncates,
  /// the owner's choice, and the digits stay proportional.
  public static let countMinimumScale: Double = 0.6

  /// The scale a count this wide draws at in this column, as SwiftUI draws
  /// one line with a scale floor: its full size where it fits, as much
  /// smaller as it must be where it does not, and nil where even the floor
  /// is too wide — the one case it is still cut short.
  ///
  /// The rule, not SwiftUI's arithmetic to the last digit: measured, SwiftUI
  /// picks a shrunk count's size on a quarter-point grid, with about a tenth
  /// of a point to spare, and never under 26.5pt for a 44pt count — so a
  /// count within about 0.02 of the floor can be cut short too (200 on an
  /// iPhone SE needs 26.43). The tests claim only what clears it by that.
  public static func countScale(forWidth width: Double, inColumn column: Double) -> Double? {
    guard width > column else { return 1 }
    let scale = column / width
    return scale >= countMinimumScale ? scale : nil
  }

  /// What the layout leaves the count and its words across: on the small
  /// family the whole content, since the buttons are beneath; on the medium
  /// everything but the − and the ＋ and their two gaps.
  public static func wordsColumn(forContentWidth width: Double, isSmall: Bool) -> Double {
    if buttonsUnderWords(isSmall: isSmall) { return width }
    return width - minusSide(isSmall: isSmall) - gap - plusSide(isSmall: isSmall) - gap
  }
}
