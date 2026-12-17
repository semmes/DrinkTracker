import DrinkTrackerCore
import SwiftUI
import WidgetKit

/// The counter on the iPhone's and iPad's Lock Screen (ADR-0061): the watch
/// complication brought to the phone, not a new design. The same timeline and
/// the same view (`Shared/CounterProvider.swift`,
/// `Shared/CounterComplicationView.swift`) in the three shapes the Lock Screen
/// offers — a line beside the date above the clock, and a circle and a
/// rectangle below it — so a reader places whichever fits their Lock Screen.
///
/// Today's count and nothing else, resetting at midnight: no session, no total,
/// no ≈ figure (the Lock Screen plan's rule 3 and decision 5). The circle holds
/// the count's tile; the rectangle draws the row, − · tile · ＋, on a day with a
/// drink, and the face's card, tile · words · ＋, otherwise (ADR-0062). Its ＋
/// and − are the Lock Screen's own intents, `LockScreenLogOneDrinkIntent` and
/// `LockScreenRemoveOneDrinkIntent`: the counter's seed rule and the watch's
/// removal rule, under types that tag their breadcrumbs `(lock …)`. On a locked
/// phone the platform runs no widget button until the phone is unlocked
/// (Apple's rule), and every count is privacy-sensitive, so the system can draw
/// its redacted form; that lock is the privacy argument, and nothing here works
/// around it. What a locked Lock Screen shows is the owner's device check: the
/// simulator cannot hold a passcode.
///
/// The Lock Screen draws in its vibrant mode, which keeps no colour, so the
/// day's band is not shown and the grounds are the face's translucent ones —
/// the tinted face's rule, unchanged (ADR-0046's 2026-09-18 amendment). The
/// numeral and the ＋ are larger than the face's, at the owner's sizes.
///
/// A second `Widget` beside `QuickLogWidget`, not three more families on it:
/// the Home Screen widget stays byte for byte what it is, and each kind
/// appears in exactly one gallery. `kind` is the identity of every placed
/// widget across updates; never rename it once shipped.
struct LockScreenCounter: Widget {
  static let kind = "LockScreenCounter"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Self.kind, provider: CounterProvider()) { entry in
      CounterComplicationView(entry: entry, metrics: .lockScreen)
    }
    .configurationDisplayName("Tallyist")
    // One text for all three shapes, and only the rectangle has ＋ and −, so it
    // promises only what every shape shows (the owner's choice, 2026-12-16).
    .description("See how many drinks you've logged today.")
    .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
  }
}

extension CounterComplicationMetrics {
  /// A 30pt numeral and a 28pt ＋ (the owner's verdict on Phase 0's renders,
  /// 2026-12-07); the tile and the ＋'s disc stay 44.
  ///
  /// On a day the reader recorded as no alcohol the card and the inline line
  /// both say "No alcohol today", the owner's words after their device pass
  /// (2026-12-10, ADR-0061's amendment). In the card's column of 40 to 62pt,
  /// "Recorded as no alcohol today" needed four lines at 8.8 to 11pt, and these
  /// three words take two or three at the full 11. The inline line, beside the
  /// system's date in about 216pt, had said "Recorded as no alcohol" (the whole
  /// sentence truncated there, Phase 0); the owner matched it to the card the
  /// same day. A day with nothing logged shows its 0 and "drinks today".
  /// `LockScreenCard.longestMarkerWordAdvance` is the card sentence's longest
  /// word, "alcohol": change the two together.
  static var lockScreen: CounterComplicationMetrics {
    CounterComplicationMetrics(
      figureSize: LockScreenCard.figureSize,
      plusGlyphSize: LockScreenCard.glyphSize,
      inlineMarker: "No alcohol today",
      cardMarker: "No alcohol today",
      fitsMarkerToColumn: true
    )
  }
}
