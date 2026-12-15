import ComponentsKit
import DrinkTrackerCore
import SwiftUI

/// A window of days, as facts: the month shown or the year shown (ADR-0026,
/// ADR-0064). "Recent" predates both; the card first covered the last 30
/// days.
///
/// This is where a competitor puts a "sobriety score". It deliberately isn't one.
/// A single composite number is a number that goes up and down, which makes it a
/// target; and the cheapest way to protect a target is to stop logging, which
/// destroys the only thing this app actually offers. See ADR-0006.
///
/// So: four independent figures, each checkable against the log, none combined into
/// a verdict. No arrow, no delta against another window, no colour that grades them.
struct RecentSummaryCard: View {
  let summary: RecentSummary
  let region: Region
  let heading: SummaryHeading
  /// The period's spending while Track spending is on (the design's calendar
  /// card, 2026-12-13): each currency's sum over the card's own days, never
  /// added across currencies; empty for none, so no line; nil when spending
  /// could not be read, which says so rather than drawing no line. Never on a
  /// share image, which draws `RecentSummaryFigures` and not this card.
  var spending: [SpendingTotal]? = []

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    SUCard(model: .glass) {
      VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
        titleRow
        RecentSummaryFigures(summary: summary, region: region)
        spendingLines
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      // The window changed, not the value: the figures crossfade. Never a
      // digit roll — a roll from 27 down to 1 draws a direction between two
      // windows, which is the delta ADR-0006 forbids (design-system §5).
      .animation(.smooth(duration: 0.25), value: summary)
    }
  }

  /// The window's name, with its day count beside it. One VoiceOver element:
  /// "September 2026, through today, 2 days".
  private var titleRow: some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .firstTextBaseline) {
        title
        Spacer(minLength: GlassTokens.Spacing.regular)
        dayCount
      }
      VStack(alignment: .leading, spacing: 2) {
        title
        dayCount
      }
    }
    .accessibilityElement(children: .combine)
  }

  /// "Spending recorded" and the period's sum, one line per currency with the
  /// words on the first, under a rule like the one between the figures.
  @ViewBuilder
  private var spendingLines: some View {
    if let spending {
      let totals = SpendingMoney.ordered(spending)
      if !totals.isEmpty {
        Divider().opacity(0.5)
        if dynamicTypeSize.isAccessibilitySize {
          // The words over the sums, each sum on a line of its own: side by
          // side at these sizes both wrapped, and a sum broke mid-number,
          // "$2,90" over "5.06" (found rendering the calendar's figures,
          // 2026-12-14).
          VStack(alignment: .leading, spacing: 4) {
            Text("Spending recorded")
              .font(.subheadline)
              .foregroundStyle(.primary)
            ForEach(totals, id: \.currencyCode) { total in
              spendingSum(total)
            }
          }
          .accessibilityElement(children: .combine)
        } else {
          VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(totals.enumerated()), id: \.element.currencyCode) { index, total in
              HStack(alignment: .firstTextBaseline) {
                Text("Spending recorded")
                  .font(.subheadline)
                  .foregroundStyle(.primary)
                  .opacity(index == 0 ? 1 : 0)
                  .accessibilityHidden(index > 0)
                Spacer(minLength: GlassTokens.Spacing.regular)
                spendingSum(total)
              }
              .accessibilityElement(children: .combine)
            }
          }
        }
      }
    } else {
      Divider().opacity(0.5)
      Text("Spending couldn't be read.")
        .font(.subheadline)
        .foregroundStyle(.secondaryInk)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  /// One currency's sum, on one line: it shrinks before it wraps, because a
  /// sum broken across lines reads as two numbers.
  private func spendingSum(_ total: SpendingTotal) -> some View {
    Text(verbatim: SpendingMoney.text(total.total, currencyCode: total.currencyCode))
      .font(.body.weight(.semibold))
      .fontDesign(.rounded)
      .monospacedDigit()
      .foregroundStyle(.primary)
      .lineLimit(1)
      .minimumScaleFactor(0.5)
  }

  private var title: some View {
    heading.titleText
      .font(GlassTokens.Typography.cardLabel)
      .foregroundStyle(.secondaryInk)
      .fixedSize(horizontal: false, vertical: true)
  }

  /// Keeps the card's three day counts checkable against a window that is
  /// a month or a year, never a fixed 30.
  private var dayCount: some View {
    Text(RecentSummaryCaptions.dayCount(summary.dayCount))
      .font(.caption)
      .foregroundStyle(.secondaryInk)
      .fixedSize(horizontal: false, vertical: true)
  }
}

/// ADR-0006's four figures plus the named unlogged count — the part of the
/// card every summarising surface shares, so the copy, the plural keys, and
/// the spoken labels cannot drift between the calendar card and anything
/// else that reports a window of days.
struct RecentSummaryFigures: View {
  let summary: RecentSummary
  let region: Region

  var body: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      HStack(alignment: .top, spacing: GlassTokens.Spacing.regular) {
        figure(
          value: "\(summary.daysWithDrinks)",
          label: RecentSummaryCaptions.daysWithDrinks(summary.daysWithDrinks),
          spoken: RecentSummaryCaptions.spokenDaysWithDrinks(summary.daysWithDrinks)
        )
        figure(
          value: "\(summary.daysAlcoholFree)",
          label: RecentSummaryCaptions.daysWithNone(summary.daysAlcoholFree),
          spoken: RecentSummaryCaptions.spokenDaysWithNone(summary.daysAlcoholFree)
        )
      }

      Divider().opacity(0.5)

      HStack(alignment: .top, spacing: GlassTokens.Spacing.regular) {
        figure(
          value: StandardDrink.formatted(summary.totalStandardDrinks),
          label: RecentSummaryCaptions.total(summary.totalStandardDrinks, region: region)
        )
        figure(
          value: RecentSummaryCaptions.averageValue(summary),
          label: RecentSummaryCaptions.averageCaption,
          spoken: summary.daysWithDrinks == 0 ? RecentSummaryCaptions.spokenNoAverage : nil
        )
      }

      if let unlogged = RecentSummaryCaptions.unlogged(summary.daysUnlogged) {
        Text(unlogged)
          .font(.caption)
          .foregroundStyle(.secondaryInk)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// One figure: a large number with a caption naming it. The captions carry
  /// no count, and the spoken forms do — see `RecentSummaryCaptions`.
  @ViewBuilder
  private func figure(
    value: String,
    label: LocalizedStringKey,
    spoken: Text? = nil
  ) -> some View {
    let figure = VStack(alignment: .leading, spacing: 2) {
      Text(value)
        .font(GlassTokens.Typography.cardValue)
        .foregroundStyle(.primary)
        .contentTransition(.opacity)
      Text(label)
        .font(GlassTokens.Typography.cardLabel)
        .foregroundStyle(.secondaryInk)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)

    if let spoken {
      figure.accessibilityLabel(spoken)
    } else {
      figure
    }
  }
}
