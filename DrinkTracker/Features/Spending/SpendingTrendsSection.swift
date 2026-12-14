import Accessibility
import Charts
import ComponentsKit
import DrinkTrackerCore
import SwiftData
import SwiftUI

/// Spending on Trends (ADR-0066, the design's Trends with bars by month,
/// picked 2026-12-13): one card for the range picked, over ADR-0058's window
/// cut at spending's own first entry, so a reader who started mid-quarter
/// reads "Since Nov 3".
///
/// For each currency, the reader's own first: its total and how many entries
/// made it, bars at the chart's grain, and the split by place with untagged
/// money its own line. Never a sum across currencies (ADR-0067), never a $0
/// where nothing was recorded (a bar with nothing is not drawn, a place with
/// nothing has no line), and no colour: the bars are a neutral ink.
///
/// Its own query, so the drink figures' snapshot does not change; drawn only
/// while Track spending is on (the caller decides that).
struct SpendingTrendsSection: View {
  let range: TrendRange
  let grain: TrendGrain
  let today: Date
  let calendar: Calendar
  /// The drink chart's own x-axis dates at Month and Year, so both charts name
  /// the same days.
  let monthAxisDates: [Date]
  let yearAxisDates: [Date]

  @Query private var entries: [SpendingEntry]

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var colorSchemeContrast
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  init(
    range: TrendRange,
    grain: TrendGrain,
    today: Date,
    calendar: Calendar,
    monthAxisDates: [Date],
    yearAxisDates: [Date]
  ) {
    self.range = range
    self.grain = grain
    self.today = today
    self.calendar = calendar
    self.monthAxisDates = monthAxisDates
    self.yearAxisDates = yearAxisDates
  }

  var body: some View {
    // Value first, then the error (`TodayView.isTodayUnreadable` has why).
    let rows = entries
    let isUnreadable = _entries.fetchError != nil
    let records = rows.compactMap(\.record)
    let fold = SpendingSummary.fold(records, range: range, endingOn: today, calendar: calendar)

    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      SectionLabel("Spending")
      SUCard(model: .glass) {
        VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
          titleRow(fold.window)
          if isUnreadable {
            Text("Spending couldn't be read.")
              .font(.subheadline)
              .foregroundStyle(.secondaryInk)
              .fixedSize(horizontal: false, vertical: true)
          } else if fold.isEmpty {
            Text(records.isEmpty ? "No spending recorded yet." : noSpending(in: fold.window))
              .font(.subheadline)
              .foregroundStyle(.secondaryInk)
              .fixedSize(horizontal: false, vertical: true)
          } else {
            let totals = SpendingMoney.ordered(fold.totals)
            ForEach(Array(totals.enumerated()), id: \.element.currencyCode) { index, total in
              if index > 0 { Divider() }
              currencyBlock(total, fold: fold)
            }
            if totals.count > 1 {
              Text("Each currency has its own total. Amounts are never converted.")
                .font(.caption)
                .foregroundStyle(.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The range changed, not the money: the figures crossfade, never roll
        // (design-system §5).
        .animation(.smooth(duration: 0.25), value: fold.totals)
      }
    }
  }

  // MARK: - Pieces

  /// The card's title and its span, on one row or stacked where they do not
  /// fit, as the calendar's summary card does.
  private func titleRow(_ window: TrendWindow) -> some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .firstTextBaseline) {
        CardTitle("Spending recorded")
        Spacer(minLength: GlassTokens.Spacing.regular)
        span(window)
      }
      VStack(alignment: .leading, spacing: 2) {
        CardTitle("Spending recorded")
        span(window)
      }
    }
  }

  private func span(_ window: TrendWindow) -> some View {
    PopulationReferenceCopy.spanTitle(window)
      .font(.caption)
      .foregroundStyle(.secondaryInk)
      .fixedSize(horizontal: false, vertical: true)
  }

  private func currencyBlock(_ total: SpendingTotal, fold: SpendingFold) -> some View {
    let lines = placeLines(total)
    // One precision for the block's figures, so "$92" never sits over
    // "$14.50": whole amounts stay whole, and a cent anywhere shows everywhere.
    let digits = SpendingMoney.fractionDigits(
      [total.total] + lines.map(\.amount), currencyCode: total.currencyCode)
    return VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .firstTextBaseline, spacing: GlassTokens.Spacing.tight) {
          figure(total, digits: digits)
        }
        VStack(alignment: .leading, spacing: 2) {
          figure(total, digits: digits)
        }
      }
      .accessibilityElement(children: .combine)

      let bars = fold.bars(currencyCode: total.currencyCode, grain: grain)
      chart(bars, currencyCode: total.currencyCode)
      if bars.contains(where: { $0.total == nil }) {
        Text(noBarCaption)
          .font(.caption)
          .foregroundStyle(.secondaryInk)
          .fixedSize(horizontal: false, vertical: true)
      }

      VStack(spacing: 0) {
        ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
          if index > 0 { Divider().opacity(0.7) }
          HStack(alignment: .firstTextBaseline) {
            Text(line.title)
              .font(.subheadline)
              .foregroundStyle(.primary)
            Spacer(minLength: GlassTokens.Spacing.tight)
            Text(verbatim: SpendingMoney.text(line.amount, currencyCode: total.currencyCode, fractionDigits: digits))
              .font(GlassTokens.Typography.rowFigure)
              .monospacedDigit()
              .foregroundStyle(.primary)
          }
          .padding(.vertical, GlassTokens.Spacing.tight)
          .accessibilityElement(children: .combine)
        }
      }
    }
  }

  /// A currency's sum and how many entries made it.
  @ViewBuilder
  private func figure(_ total: SpendingTotal, digits: Int) -> some View {
    Text(verbatim: SpendingMoney.text(total.total, currencyCode: total.currencyCode, fractionDigits: digits))
      .font(GlassTokens.Typography.cardValue)
      .monospacedDigit()
      .foregroundStyle(.primary)
      .contentTransition(.opacity)
    Text(total.entryCount == 1 ? "1 entry" : "\(total.entryCount) entries")
      .font(.subheadline)
      .foregroundStyle(.secondaryInk)
  }

  /// The split by place, untagged money its own line, and no line for a
  /// place with nothing recorded (ADR-0068).
  private func placeLines(_ total: SpendingTotal) -> [(title: LocalizedStringKey, amount: Decimal)] {
    var lines: [(title: LocalizedStringKey, amount: Decimal)] = []
    if let out = total.out { lines.append(("Out", out)) }
    if let home = total.home { lines.append(("Home", home)) }
    if let untagged = total.untagged { lines.append(("Not tagged", untagged)) }
    return lines
  }

  private func chart(_ bars: [SpendingBar], currencyCode: String) -> some View {
    let axisInk = Color.chartAxisInk(colorScheme, contrast: colorSchemeContrast)
    let drawn = bars.compactMap { bar in bar.total.map { (start: bar.start, value: Self.double($0)) } }
    return Chart {
      ForEach(drawn, id: \.start) { bar in
        BarMark(
          x: .value("Period", bar.start, unit: grain.component),
          y: .value("Spent", bar.value)
        )
        // A neutral ink: money never gets a colour (ADR-0066).
        .foregroundStyle(Color.secondaryInk)
        .cornerRadius(3)
      }
    }
    .chartXScale(domain: domain(bars))
    .chartYAxis {
      // Fewer labels at accessibility sizes, where four piled into one another
      // (rendered 2026-12-13).
      AxisMarks(
        position: .trailing,
        values: .automatic(desiredCount: dynamicTypeSize.isAccessibilitySize ? 2 : 4)
      ) { value in
        AxisValueLabel {
          if let amount = value.as(Double.self) {
            // Whole amounts with no decimals, and a tick between them with the
            // currency's digits, so 0.5 never reads "$0" (Phase 3's review).
            Text(verbatim: SpendingAxis.label(amount, currencyCode: currencyCode))
          }
        }
        .foregroundStyle(axisInk)
        if let raw = value.as(Double.self), raw == 0 { AxisGridLine() }
      }
    }
    .chartXAxis {
      switch range {
      case .week:
        AxisMarks(values: .stride(by: .day, count: 1)) { _ in
          AxisValueLabel(format: .dateTime.weekday(.narrow), collisionResolution: .greedy)
            .foregroundStyle(axisInk)
        }
      case .month:
        AxisMarks(values: monthAxisDates) { _ in
          AxisValueLabel(format: .dateTime.month(.abbreviated).day(), collisionResolution: .greedy)
            .foregroundStyle(axisInk)
        }
      case .quarter:
        AxisMarks(values: .stride(by: .month, count: 1)) { _ in
          AxisValueLabel(format: .dateTime.month(.abbreviated), collisionResolution: .greedy)
            .foregroundStyle(axisInk)
        }
      case .year:
        AxisMarks(values: yearAxisDates) { _ in
          AxisValueLabel(format: .dateTime.month(.abbreviated), collisionResolution: .greedy)
            .foregroundStyle(axisInk)
        }
      }
    }
    .frame(height: 140)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(chartTitle)
    .accessibilityValue(Text(verbatim: spokenBars(bars, currencyCode: currencyCode)))
    // Every drawn bar for VoiceOver's audio graph, which reads a long chart
    // one point at a time (Phase 3's review).
    .accessibilityChartDescriptor(SpendingChartDescriptor(
      title: chartTitleString,
      points: bars.compactMap { bar in
        bar.total.map { (period: bar.start.formatted(spokenFormat), value: Self.double($0)) }
      },
      currencyCode: currencyCode
    ))
  }

  /// The whole range, empty bars included: a bar with nothing recorded is not
  /// drawn, but its place on the axis stays, as the drink chart's does.
  private func domain(_ bars: [SpendingBar]) -> ClosedRange<Date> {
    guard let first = bars.first?.start, let last = bars.last?.start,
      let end = calendar.date(byAdding: grain.component, value: 1, to: last)
    else { return today...today }
    return first...end
  }

  private var chartTitle: Text {
    switch grain {
    case .day: Text("Spending by day")
    case .week: Text("Spending by week")
    case .month: Text("Spending by month")
    }
  }

  private var noBarCaption: LocalizedStringKey {
    switch grain {
    case .day: "No bar: nothing recorded that day."
    case .week: "No bar: nothing recorded that week."
    case .month: "No bar: nothing recorded that month."
    }
  }

  private var chartTitleString: String {
    switch grain {
    case .day: String(localized: "Spending by day")
    case .week: String(localized: "Spending by week")
    case .month: String(localized: "Spending by month")
    }
  }

  private var spokenFormat: Date.FormatStyle {
    switch grain {
    case .day: .dateTime.month(.abbreviated).day()
    case .week: .dateTime.month(.abbreviated).day()
    case .month: .dateTime.month(.wide)
    }
  }

  /// Every drawn bar, its period and its sum, while there are few enough to
  /// hear in one value; the empty ones go unsaid. Past fourteen the value is
  /// left empty and the audio graph carries the bars: at Year by day the list
  /// ran to hundreds of dates (Phase 3's review). Fourteen keeps every range's
  /// usual bars spoken: a week's days, a quarter's weeks and a year's months.
  private func spokenBars(_ bars: [SpendingBar], currencyCode: String) -> String {
    let drawn = bars.compactMap { bar in
      bar.total.map { "\(bar.start.formatted(spokenFormat)), \(SpendingMoney.text($0, currencyCode: currencyCode))" }
    }
    guard drawn.count <= 14 else { return "" }
    return drawn.joined(separator: "; ")
  }

  /// The range's absence of spending, over its own span.
  private func noSpending(in window: TrendWindow) -> LocalizedStringKey {
    if let since = window.sinceText {
      return "No spending recorded since \(since)."
    }
    switch window.range {
    case .week: return "No spending recorded in the last 7 days."
    case .month: return "No spending recorded in the last 30 days."
    case .quarter: return "No spending recorded in the last 13 weeks."
    case .year: return "No spending recorded in the last 12 months."
    }
  }

  private static func double(_ value: Decimal) -> Double {
    NSDecimalNumber(decimal: value).doubleValue
  }
}

/// The spending chart for VoiceOver's audio graph: one point per drawn bar,
/// its period and its sum, in the order the chart draws them.
private struct SpendingChartDescriptor: AXChartDescriptorRepresentable {
  let title: String
  let points: [(period: String, value: Double)]
  let currencyCode: String

  func makeChartDescriptor() -> AXChartDescriptor {
    let top = max(points.map(\.value).max() ?? 0, 1)
    let currencyCode = currencyCode
    let periods = AXCategoricalDataAxisDescriptor(
      title: String(localized: "Period"),
      categoryOrder: points.map(\.period)
    )
    let amounts = AXNumericDataAxisDescriptor(
      title: String(localized: "Spent"),
      range: 0...top,
      gridlinePositions: []
    ) { value in
      SpendingAxis.label(value, currencyCode: currencyCode)
    }
    let series = AXDataSeriesDescriptor(
      name: title,
      isContinuous: false,
      dataPoints: points.map { AXDataPoint(x: $0.period, y: $0.value) }
    )
    return AXChartDescriptor(
      title: title,
      summary: nil,
      xAxis: periods,
      yAxis: amounts,
      additionalAxes: [],
      series: [series]
    )
  }
}
