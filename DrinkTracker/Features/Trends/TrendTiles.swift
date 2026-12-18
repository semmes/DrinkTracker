import Charts
import DrinkTrackerCore
import SwiftUI

// Trends with Track spending on: two tiles over one chart, standard drinks or
// spending (ADR-0069, the owner's option D of 2026-12-16). With spending off
// the chart card is the one that shipped, its header and all.

/// What Trends' chart shows while Track spending is on.
enum TrendSeries: Hashable {
  case drinks
  case spending
}

/// One tile over the chart: what it counts, the figure, and the span the
/// figure covers, or why there is none. A button that picks what the chart
/// shows; the picked one carries a 2pt accent ring where the other has a
/// hairline, a weight as well as a colour (invariant 10), and the selected
/// trait for VoiceOver.
///
/// On the card's own ground, not a fill of its own: the design drew white
/// tiles on a grey card, and the app's glass card is the white one. On the
/// system's grey fill the caption's secondary ink measured 3.24:1 in light,
/// under the 3.44:1 it has everywhere else on a card (design-system §2); on
/// the card's ground it keeps 3.44:1 in light and 6.36:1 in dark.
///
/// The figure and the caption each keep to one line, so a tile is the same
/// height whatever it shows and the card does not move while a bar is read
/// (ADR-0028's rule for the header the tiles replace).
struct TrendTile: View {
  let title: Text
  /// The figure, or nil for a dash: nothing recorded, never a zero.
  let value: String?
  let caption: Text
  let isSelected: Bool
  /// The figure and its caption as VoiceOver says them.
  let spokenValue: Text
  var onSelect: () -> Void

  @Environment(\.colorScheme) private var colorScheme

  private let shape = RoundedRectangle(cornerRadius: GlassTokens.Radius.control, style: .continuous)

  var body: some View {
    Button(action: onSelect) {
      VStack(alignment: .leading, spacing: 2) {
        title
          .font(GlassTokens.Typography.cardLabel)
          .foregroundStyle(.secondaryInk)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        Text(verbatim: value ?? "—")
          .font(GlassTokens.Typography.cardValue)
          .monospacedDigit()
          .foregroundStyle(value == nil ? AnyShapeStyle(.secondaryInk) : AnyShapeStyle(.primary))
          .lineLimit(1)
          .minimumScaleFactor(0.6)
          // A different bar, not a value moving: a crossfade, never a roll
          // (ADR-0026, design-system §5).
          .contentTransition(.opacity)
        caption
          .font(.caption)
          .foregroundStyle(.secondaryInk)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
          .contentTransition(.opacity)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, GlassTokens.Spacing.regular)
      .padding(.vertical, 10)
      .overlay {
        if isSelected {
          shape.strokeBorder(Color.accentColor, lineWidth: 2)
        } else {
          shape.strokeBorder(Color(.separator), lineWidth: 1)
        }
      }
      .contentShape(shape)
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(title)
    .accessibilityValue(spokenValue)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    .accessibilityHint(isSelected ? Text(verbatim: "") : Text("Shows this on the chart"))
  }
}

/// A pressed bar's span, short enough for a tile: "Today", "Mon, Dec 14",
/// "Nov 30 – Dec 6", "August", "Dec, through today". The readout's periods
/// (`PeriodDetailView.titleString`) in their short forms; a week names only
/// its days in the range (ADR-0059), and a month says "through today" only
/// before its last day (`PeriodDetail.isPartial`).
enum TrendTileCaption {
  static func period(_ detail: PeriodDetail, isToday: Bool, calendar: Calendar) -> String {
    switch detail.unit {
    case .day:
      return isToday
        ? String(localized: "Today")
        : detail.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    case .month:
      guard detail.isPartial else { return detail.start.formatted(.dateTime.month(.wide)) }
      let name = detail.start.formatted(.dateTime.month(.abbreviated))
      return String(localized: "\(name), through today")
    default:
      // Noon of the last day, which is inside it in every zone.
      let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: detail.lastDay) ?? detail.lastDay
      return (detail.firstDay..<max(noon, detail.firstDay)).formatted(.interval.month(.abbreviated).day())
    }
  }
}

/// The bar still in progress: a light fill under a dashed outline (ADR-0028's
/// amendment of 2026-12-16). A fill is a final total; an outline is a total
/// that can still change. Stroked here for the key's swatch; on the chart the
/// outline is drawn as marks to these same measures (`InProgressOutlineMarks`),
/// so it moves with its bar.
struct InProgressOutline: View {
  let color: Color
  var cornerRadius: CGFloat = 3

  /// The fill under the outline, as a share of the bar's colour.
  static let fillOpacity: Double = 0.18
  static let lineWidth: CGFloat = 1.5
  static let dash: CGFloat = 3
  static let gap: CGFloat = 2

  var body: some View {
    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
      .strokeBorder(color, style: StrokeStyle(lineWidth: Self.lineWidth, dash: [Self.dash, Self.gap]))
  }
}

/// The outline of the chart's bar in progress, as marks on the bar's own
/// values: its two sides, then its top and bottom, each the bar less the bar
/// again with those two edges moved in by the line's width, dashed along them,
/// in the bar's colour.
///
/// Swift Charts strokes no mark, and an annotation over the bar is laid out at
/// its own ideal size while the chart animates: on the owner's phone the
/// outline shrank into a dashed circle whenever the tiles switched the chart
/// (2026-12-17). Marks on the bar's values are moved with it, frame by frame,
/// so the outline goes up and down with its bar.
///
/// Each pair of edges is drawn as a mask, the bar white and the bar moved in
/// black over it, and the mask's brightness is where the colour shows: Swift
/// Charts drew a cut-out's blend mode as plain black. The marks span the bar
/// from its foot (`yStart`) to its top (`yEnd`), the form whose ends Swift
/// Charts moves by points; a span is not stacked, so they lie over the bar.
///
/// The opacity is set on the composited pair, never as the chart's: Swift
/// Charts applies a chart opacity to each mark inside a pair, which tinted the
/// bar's inside. A change to it eases with `opacityAnimation`, the selection's.
struct InProgressOutlineMarks: ChartContent {
  let x: PlottableValue<Date>
  let yStart: PlottableValue<Double>
  let yEnd: PlottableValue<Double>
  let color: Color
  let cornerRadius: CGFloat
  let opacity: Double
  let opacityAnimation: Animation?

  var body: some ChartContent {
    InProgressOutlineEdges(x: x, yStart: yStart, yEnd: yEnd, cornerRadius: cornerRadius, isSides: true)
      .compositingLayer { edges in
        color
          .mask { edges.luminanceToAlpha() }
          .mask { InProgressDashes(axis: .vertical) }
          .opacity(opacity)
          .animation(opacityAnimation, value: opacity)
      }
    InProgressOutlineEdges(x: x, yStart: yStart, yEnd: yEnd, cornerRadius: cornerRadius, isSides: false)
      .compositingLayer { edges in
        color
          .mask { edges.luminanceToAlpha() }
          .mask { InProgressDashes(axis: .horizontal) }
          .opacity(opacity)
          .animation(opacityAnimation, value: opacity)
      }
  }
}

/// Two edges of the bar in progress at the line's width, as a mask: the bar in
/// white, and over it in black the bar with those edges moved in. The white and
/// the black are a mask's values, turned into opacity and never drawn; the
/// colour on screen is the bar's ink.
private struct InProgressOutlineEdges: ChartContent {
  let x: PlottableValue<Date>
  let yStart: PlottableValue<Double>
  let yEnd: PlottableValue<Double>
  let cornerRadius: CGFloat
  /// The left and right edges, or the top and bottom.
  let isSides: Bool

  var body: some ChartContent {
    let inset = InProgressOutline.lineWidth
    BarMark(x: x, yStart: yStart, yEnd: yEnd)
      .foregroundStyle(Color.white)
      .cornerRadius(cornerRadius)
    BarMark(x: x, yStart: yStart, yEnd: yEnd)
      .foregroundStyle(Color.black)
      .cornerRadius(max(cornerRadius - inset, 0))
      .offset(
        xStart: isSides ? inset : 0,
        xEnd: isSides ? -inset : 0,
        yStart: isSides ? 0 : inset,
        yEnd: isSides ? 0 : -inset
      )
  }
}

/// The outline's dashes as a mask over the plot: `dash` points shown in every
/// `dash + gap`, in rows for the sides (`.vertical`, dashes running down) or in
/// columns for the top and bottom. Fixed to the plot, so the dashes hold still
/// while a bar's edge moves past them.
private struct InProgressDashes: View {
  let axis: Axis

  var body: some View {
    Canvas { context, size in
      let period = InProgressOutline.dash + InProgressOutline.gap
      var dashes = Path()
      switch axis {
      case .vertical:
        for y in stride(from: 0, to: size.height, by: period) {
          dashes.addRect(CGRect(x: 0, y: y, width: size.width, height: InProgressOutline.dash))
        }
      case .horizontal:
        for x in stride(from: 0, to: size.width, by: period) {
          dashes.addRect(CGRect(x: x, y: 0, width: InProgressOutline.dash, height: size.height))
        }
      }
      context.fill(dashes, with: .color(.black))
    }
  }
}

/// The key's swatch for the bar in progress, a small square drawn the way
/// the bar is.
struct InProgressSwatch: View {
  let color: Color

  /// caption2's x-height and a little more, scaled with the key's text.
  @ScaledMetric(relativeTo: .caption2) private var side: CGFloat = 10

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 2, style: .continuous).fill(color.opacity(InProgressOutline.fillOpacity))
      InProgressOutline(color: color, cornerRadius: 2)
    }
    .frame(width: side, height: side)
    .accessibilityHidden(true)
  }
}

/// Spending as the chart card reads it while Track spending is on: the range's
/// fold, the currency the tile and the chart show, its bars and average, and
/// what the other currencies hold, for a pressed bar's "+" and its spoken list.
struct SpendingChart {
  let isUnreadable: Bool
  let fold: SpendingFold
  /// The currency the tile and the chart show, the reader's own first
  /// (`SpendingMoney.ordered`), or nil when nothing was recorded in the window.
  let currencyCode: String?
  /// The tile's figure: that currency's sum, "+" when another currency has
  /// spending in the window too, never added in (ADR-0067); the calendar's rule.
  let figure: String?
  /// Every currency's sum, for VoiceOver: "$24 and £10".
  let spokenTotal: String?
  /// `currencyCode`'s bars at the chart's grain, nil where nothing was recorded.
  let bars: [SpendingBar]
  let average: SpendingAverage?
  /// Each bar start's sums in the other currencies, where there are any.
  let others: [Date: [(currencyCode: String, amount: Decimal)]]

  func bar(at start: Date) -> SpendingBar? { bars.first { $0.start == start } }

  /// Whether the bar still in progress has something recorded, which is
  /// when it is drawn, and so when the key names it.
  func hasInProgressBar(at start: Date?) -> Bool {
    guard let start else { return false }
    return bar(at: start)?.total != nil
  }
}

/// `SpendingChart`, derived once per change of its inputs rather than on
/// every body pass: the body runs on every frame of a scrub (the drink
/// chart's `TrendsChartCache` is the precedent).
@MainActor
final class SpendingChartCache {
  struct Inputs: Equatable {
    let range: TrendRange
    let grain: TrendGrain
    let today: Date
    let records: [SpendingRecord]
    let isUnreadable: Bool
    let calendar: Calendar
  }

  private var derived: (inputs: Inputs, chart: SpendingChart)?

  func chart(for inputs: Inputs) -> SpendingChart {
    if let derived, derived.inputs == inputs { return derived.chart }
    let fold = SpendingSummary.fold(inputs.records, range: inputs.range, endingOn: inputs.today, calendar: inputs.calendar)
    let ordered = SpendingMoney.ordered(fold.totals)
    let shown = ordered.first
    var others: [Date: [(currencyCode: String, amount: Decimal)]] = [:]
    for total in ordered.dropFirst() {
      for bar in fold.bars(currencyCode: total.currencyCode, grain: inputs.grain) {
        if let amount = bar.total { others[bar.start, default: []].append((total.currencyCode, amount)) }
      }
    }
    let chart = SpendingChart(
      isUnreadable: inputs.isUnreadable,
      fold: fold,
      currencyCode: shown?.currencyCode,
      figure: CalendarDaySpending(fold.totals)?.figure,
      spokenTotal: ordered.isEmpty ? nil : SpendingMoney.spokenList(ordered),
      bars: shown.map { fold.bars(currencyCode: $0.currencyCode, grain: inputs.grain) } ?? [],
      average: shown.flatMap { fold.average(currencyCode: $0.currencyCode, grain: inputs.grain) },
      others: others
    )
    derived = (inputs, chart)
    return chart
  }
}
