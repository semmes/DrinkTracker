import SwiftUI
import WidgetKit

/// The watch complication (watch Phase 6; ADR-0045, ADR-0046): today's count
/// in the day's band on every family — one tile on the rectangular card and
/// in the circular slot, a disc in the corner — with the sitting's dots on
/// the rectangular card while a session runs and the watch's own "Show
/// session pace" is on, and a ＋ there that logs one drink through
/// `LogOneDrinkIntent` without opening the app. `StaticConfiguration`
/// throughout, like `QuickLogWidget`, and the same two strings name it.
///
/// Every count is `.privacySensitive()`, and redacted — the watch off the
/// wrist — each family shows the drop glyph and the plural words with the
/// figure gone, never a blank (ADR-0045). The user's per-glance hide does not
/// reach the face (the owner's decision on the design's fourth question); the
/// system's redaction is what protects it.
///
/// The timeline and the view live in `Shared/` (`CounterProvider.swift`,
/// `CounterComplicationView.swift`), compiled here and into the iOS widget
/// extension, whose `LockScreenCounter` draws the same counter on the
/// iPhone's Lock Screen (ADR-0061). This host passes no metrics, so the face
/// keeps the sizes the design gave it.
///
/// `kind` is the identity of a placed complication across app updates.
struct CounterComplication: Widget {
  static let kind = "CounterComplication"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Self.kind, provider: CounterProvider()) { entry in
      CounterComplicationView(entry: entry)
    }
    .configurationDisplayName("Tallyist")
    .description("See today's count and log a drink in one tap.")
    .supportedFamilies([
      .accessoryCircular,
      .accessoryRectangular,
      .accessoryInline,
      .accessoryCorner,
    ])
  }
}
