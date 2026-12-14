import DrinkTrackerCore
import SwiftUI

/// Today's two adds while Track spending is on: the design's option B,
/// approved 2026-12-13. Each is its glyph over its words, with no ground
/// (ADR-0034's quiet style, a bigger picture doing the work), drinks first and
/// both in the accent, since money never gets a colour. The counter's ＋ stays
/// the screen's one filled circle.
///
/// With the switch off Today has neither: the typed path is the "Add drink
/// type" link it already was.
///
/// Once today has an entry the second reads "Add more spending", so it is
/// plain that something is recorded already (the owner's phone test,
/// 2026-12-14). "More" is entries, never a nudge: the line under it says
/// what was recorded.
struct SpendingAddsPair: View {
  /// Whether today already has spending recorded.
  var hasSpending = false
  var onAddDrinkType: () -> Void
  var onAddSpending: () -> Void

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  /// The design's 28pt glyph, growing with its caption.
  @ScaledMetric(relativeTo: .footnote) private var glyphSize: CGFloat = 28

  var body: some View {
    // Side by side, the design's pair; one over the other at accessibility
    // sizes, where two captions this size do not share a row.
    let layout = dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: GlassTokens.Spacing.tight))
      : AnyLayout(HStackLayout(alignment: .top, spacing: GlassTokens.Spacing.block))
    layout {
      add(SpendingGlyph.types, "Add drink type", action: onAddDrinkType)
      add(SpendingGlyph.spending, hasSpending ? "Add more spending" : "Add spending", action: onAddSpending)
    }
    .frame(maxWidth: .infinity)
  }

  private func add(_ glyph: String, _ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 2) {
        Image(decorative: glyph)
          .font(.system(size: glyphSize))
          .frame(height: glyphSize + 2)
        Text(title)
          .font(.footnote.weight(.medium))
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, GlassTokens.Spacing.tight)
      .frame(minWidth: 96, minHeight: GlassTokens.Layout.minimumTouchTarget)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .foregroundStyle(Color.accentColor)
  }
}

/// The quiet line under the adds once today has spending: "Spent today: $24",
/// opening the day sheet for today (the owner's answer, 2026-12-13). Each
/// currency's own sum, never one total across them (ADR-0067).
struct SpentTodayLine: View {
  let totals: [SpendingTotal]
  var onTap: () -> Void

  var body: some View {
    let amounts = SpendingMoney.list(totals)
    Button(action: onTap) {
      HStack(spacing: 4) {
        Text("Spent today:")
          .foregroundStyle(.secondaryInk)
        Text(verbatim: amounts)
          .fontWeight(.semibold)
          .fontDesign(.rounded)
          .monospacedDigit()
          .foregroundStyle(.primary)
        Image(systemName: "chevron.right")
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.secondaryInk)
      }
      .font(.footnote)
      .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    // The label goes on the button itself, which keeps its action and its
    // trait; an element built over it with `children: .ignore` would rely on
    // VoiceOver finding the button by touch (Phase 3's review).
    .accessibilityLabel(Text("Spent today, \(amounts)"))
    .accessibilityHint("Opens today's drinks and spending")
    .frame(maxWidth: .infinity)
  }
}
