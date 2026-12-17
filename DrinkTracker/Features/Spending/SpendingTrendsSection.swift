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
///
/// The owner's phone test (2026-12-14) added two things. Press and drag on a
/// chart reads one bar, as the drink chart does (ADR-0028), in each
/// currency's `SpendingCurrencyBlock`. And "Not tagged" opens that range's
/// untagged entries, to give each a place, through `onUntagged`: the page
/// presents that sheet, so a change between one column and two, which builds
/// this section again, does not close it (the review of 2026-12-14).
struct SpendingTrendsSection: View {
  let range: TrendRange
  let grain: TrendGrain
  let today: Date
  let calendar: Calendar
  /// The drink chart's own x-axis dates at Month and Year, so both charts name
  /// the same days.
  let monthAxisDates: [Date]
  let yearAxisDates: [Date]
  /// The currency the chart card above draws, whose block here keeps its
  /// figures and its split but not a second chart (ADR-0069, the owner's
  /// option D); nil draws every currency's chart.
  let chartedCurrency: String?
  /// Opens a currency's untagged entries; the page presents them.
  var onUntagged: (UntaggedSpendingRequest) -> Void

  @Query private var entries: [SpendingEntry]

  init(
    range: TrendRange,
    grain: TrendGrain,
    today: Date,
    calendar: Calendar,
    monthAxisDates: [Date],
    yearAxisDates: [Date],
    chartedCurrency: String? = nil,
    onUntagged: @escaping (UntaggedSpendingRequest) -> Void
  ) {
    self.range = range
    self.grain = grain
    self.today = today
    self.calendar = calendar
    self.monthAxisDates = monthAxisDates
    self.yearAxisDates = yearAxisDates
    self.chartedCurrency = chartedCurrency
    self.onUntagged = onUntagged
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
            Text(records.isEmpty ? "No spending recorded yet." : Self.noSpending(in: fold.window))
              .font(.subheadline)
              .foregroundStyle(.secondaryInk)
              .fixedSize(horizontal: false, vertical: true)
          } else {
            let totals = SpendingMoney.ordered(fold.totals)
            let bounds = windowBounds(fold.window)
            ForEach(Array(totals.enumerated()), id: \.element.currencyCode) { index, total in
              if index > 0 { Divider() }
              // A view of its own holding its own press, so a press redraws
              // one chart and never folds the card again (the review of
              // 2026-12-14). Its identity carries the range and the grain, so
              // a change to either lets go of the press, as the drink chart's
              // range picker does.
              SpendingCurrencyBlock(
                total: total,
                bars: fold.bars(currencyCode: total.currencyCode, grain: grain),
                range: range,
                grain: grain,
                today: today,
                calendar: calendar,
                monthAxisDates: monthAxisDates,
                yearAxisDates: yearAxisDates,
                showsChart: total.currencyCode != chartedCurrency,
                untagged: bounds.map {
                  UntaggedSpendingRequest(currencyCode: total.currencyCode, first: $0.first, last: $0.last)
                },
                onUntagged: onUntagged
              )
              .id("\(total.currencyCode)-\(range)-\(grain)")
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

  /// The window's first and last dates: the dates the "Not tagged" figures
  /// added up, which their list reads.
  private func windowBounds(_ window: TrendWindow) -> (first: CalendarDate, last: CalendarDate)? {
    guard let firstDay = window.days.first, let lastDay = window.days.last,
      let first = CalendarDate(containing: firstDay, calendar: calendar),
      let last = CalendarDate(containing: lastDay, calendar: calendar)
    else { return nil }
    return (first, last)
  }

  /// The range's absence of spending, over its own span. The chart card's key
  /// says it too, with spending picked and nothing recorded (ADR-0069).
  static func noSpending(in window: TrendWindow) -> LocalizedStringKey {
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
}

/// One currency's block on the spending card: its sum and entries, its chart,
/// and the split by place.
///
/// Press and drag on the chart reads one bar (the owner's phone test,
/// 2026-12-14), as the drink chart does (ADR-0028): the other bars dim, a tick
/// marks each bar of the range's own grain the finger crosses (ADR-0059's
/// rule, so Year by day ticks by month), and the bar's sum, or "Nothing
/// recorded" where there is none, takes the figures' place with its period
/// while the press lasts. The review of the same day shaped it:
/// - the press is resolved to its bar as it moves and kept only when the bar
///   changes, so a drag within a bar redraws nothing;
/// - the figures and the readout share one layout chosen by text size, never
///   by the bar, one line each at the standard sizes, and the figures always
///   lay out, so the card keeps its height whatever bar is pressed;
/// - on release the readout fades out still showing the bar let go.
private struct SpendingCurrencyBlock: View {
  let total: SpendingTotal
  let bars: [SpendingBar]
  let range: TrendRange
  let grain: TrendGrain
  let today: Date
  let calendar: Calendar
  let monthAxisDates: [Date]
  let yearAxisDates: [Date]
  /// False for the currency the chart card above draws (ADR-0069): its sum,
  /// entries and split stay here, its bars are up there.
  let showsChart: Bool
  /// This currency's untagged entries over the window, when it has bounds.
  let untagged: UntaggedSpendingRequest?
  var onUntagged: (UntaggedSpendingRequest) -> Void

  /// The start of the bar under the finger, or nil.
  @State private var pressedStart: Date?
  /// The last bar pressed, which the readout shows while it fades out.
  @State private var shownStart: Date?

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var colorSchemeContrast
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    let lines = placeLines
    // One precision for the block's figures, so "$92" never sits over
    // "$14.50": whole amounts stay whole, and a cent anywhere shows everywhere.
    let digits = SpendingMoney.fractionDigits(
      [total.total] + lines.map(\.amount), currencyCode: total.currencyCode)
    let pressed = pressedStart.flatMap(bar(starting:))
    let shown = shownStart.flatMap(bar(starting:))

    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      ZStack(alignment: .topLeading) {
        pairLayout {
          figureParts(digits: digits)
        }
        .accessibilityElement(children: .combine)
        .opacity(pressed == nil ? 1 : 0)
        .accessibilityHidden(pressed != nil)

        if let shown {
          pairLayout {
            readoutParts(shown)
          }
          .accessibilityElement(children: .combine)
          .opacity(pressed == nil ? 0 : 1)
          .accessibilityHidden(pressed == nil)
        }
      }

      if showsChart {
        chart(pressed: pressed)
        if bars.contains(where: { $0.total == nil }) {
          Text(noBarCaption)
            .font(.caption)
            .foregroundStyle(.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      VStack(spacing: 0) {
        ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
          if index > 0 { Divider().opacity(0.7) }
          if line.isUntagged, let untagged {
            // The untagged entries, to give each a place (the owner's phone
            // test, 2026-12-14).
            Button {
              onUntagged(untagged)
            } label: {
              placeLine(line, digits: digits, opens: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows these entries, to choose Out or Home")
          } else {
            placeLine(line, digits: digits, opens: false)
          }
        }
      }
    }
  }

  // MARK: - The figures and the readout

  private func bar(starting start: Date) -> SpendingBar? {
    bars.first { $0.start == start }
  }

  /// Side by side at the standard text sizes, stacked at accessibility sizes:
  /// one rule for the figures and the readout, so they are the same height.
  private var pairLayout: AnyLayout {
    dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: GlassTokens.Spacing.tight))
  }

  /// The currency's sum and how many entries made it.
  @ViewBuilder
  private func figureParts(digits: Int) -> some View {
    Text(verbatim: SpendingMoney.text(total.total, currencyCode: total.currencyCode, fractionDigits: digits))
      .font(GlassTokens.Typography.cardValue)
      .monospacedDigit()
      .foregroundStyle(.primary)
      .lineLimit(1)
      .minimumScaleFactor(0.6)
      .layoutPriority(1)
      .contentTransition(.opacity)
    Text(total.entryCount == 1 ? "1 entry" : "\(total.entryCount) entries")
      .font(.subheadline)
      .foregroundStyle(.secondaryInk)
      .lineLimit(1)
      .minimumScaleFactor(0.8)
  }

  /// The pressed bar: its sum, or "Nothing recorded" where there is none,
  /// never $0, and its period.
  @ViewBuilder
  private func readoutParts(_ bar: SpendingBar) -> some View {
    if let sum = bar.total {
      Text(verbatim: SpendingMoney.text(sum, currencyCode: total.currencyCode))
        .font(GlassTokens.Typography.cardValue)
        .monospacedDigit()
        .foregroundStyle(.primary)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .layoutPriority(1)
    } else {
      Text("Nothing recorded")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.primary)
        .lineLimit(1)
        .layoutPriority(1)
    }
    Text(verbatim: periodTitle(bar.start))
      .font(.subheadline)
      .foregroundStyle(.secondaryInk)
      .lineLimit(1)
      .minimumScaleFactor(0.8)
  }

  /// A day, a week's days in the range (Year's first week names only the days
  /// it counts, ADR-0059), or a month, "through today" while it is in
  /// progress: the drink chart's readout's periods, in their short forms so
  /// the readout keeps to one line beside its sum.
  private func periodTitle(_ start: Date) -> String {
    switch grain {
    case .day:
      return start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    case .week:
      let rangeStart = range.startDate(endingOn: today, calendar: calendar)
      let first = max(start, rangeStart)
      let weekEnd = calendar.date(byAdding: .day, value: 6, to: start) ?? start
      let last = min(weekEnd, calendar.startOfDay(for: today))
      // Noon of the last day, which is inside it in every zone.
      let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: last) ?? last
      return (first..<max(noon, first)).formatted(date: .abbreviated, time: .omitted)
    case .month:
      let name = start.formatted(.dateTime.month(.abbreviated).year())
      return isMonthInProgress(start) ? String(localized: "\(name), through today") : name
    }
  }

  /// The current month before its last day: the drink chart's readout says
  /// "through today" only then, not on the month's last day
  /// (`PeriodDetail.isPartial`; the review of 2026-12-14).
  private func isMonthInProgress(_ start: Date) -> Bool {
    guard calendar.isDate(start, equalTo: today, toGranularity: .month),
      let end = calendar.dateInterval(of: .month, for: start)?.end,
      let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today))
    else { return false }
    return tomorrow < end
  }

  /// The press, resolved to the start of its bar as it moves and written only
  /// when the bar changes; a press outside the drawn bars reads none.
  private var selection: Binding<Date?> {
    Binding(
      get: { pressedStart },
      set: { newValue in
        let start = newValue
          .flatMap { SpendingBar.start(of: $0, grain: grain, calendar: calendar) }
          .flatMap { start in bars.contains { $0.start == start } ? start : nil }
        guard start != pressedStart else { return }
        if let start { shownStart = start }
        withAnimation(.smooth(duration: 0.22)) { pressedStart = start }
      }
    )
  }

  /// The tick's key: the bar of the range's own grain the press is in, so a
  /// sweep across Year by day ticks once a month, as the drink chart does.
  private func tick(_ start: Date?) -> Date? {
    start.flatMap { calendar.dateInterval(of: range.defaultGrain.component, for: $0)?.start ?? $0 }
  }

  // MARK: - The split by place

  private struct PlaceLine {
    let title: LocalizedStringKey
    let amount: Decimal
    var isUntagged = false
  }

  /// The split by place, untagged money its own line, and no line for a
  /// place with nothing recorded (ADR-0068).
  private var placeLines: [PlaceLine] {
    var lines: [PlaceLine] = []
    if let out = total.out { lines.append(PlaceLine(title: "Out", amount: out)) }
    if let home = total.home { lines.append(PlaceLine(title: "Home", amount: home)) }
    if let untagged = total.untagged {
      lines.append(PlaceLine(title: "Not tagged", amount: untagged, isUntagged: true))
    }
    return lines
  }

  private func placeLine(_ line: PlaceLine, digits: Int, opens: Bool) -> some View {
    HStack(alignment: .firstTextBaseline) {
      Text(line.title)
        .font(.subheadline)
        .foregroundStyle(.primary)
      Spacer(minLength: GlassTokens.Spacing.tight)
      Text(verbatim: SpendingMoney.text(line.amount, currencyCode: total.currencyCode, fractionDigits: digits))
        .font(GlassTokens.Typography.rowFigure)
        .monospacedDigit()
        .foregroundStyle(.primary)
      if opens {
        Image(systemName: "chevron.right")
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.secondaryInk)
          .accessibilityHidden(true)
      }
    }
    .padding(.vertical, GlassTokens.Spacing.tight)
    .frame(minHeight: opens ? GlassTokens.Layout.minimumTouchTarget : nil)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
  }

  // MARK: - The chart

  private func chart(pressed: SpendingBar?) -> some View {
    let currencyCode = total.currencyCode
    let axisInk = Color.chartAxisInk(colorScheme, contrast: colorSchemeContrast)
    let drawn = bars.compactMap { bar in bar.total.map { (start: bar.start, value: Self.double($0)) } }
    return Chart {
      ForEach(drawn, id: \.start) { bar in
        BarMark(
          x: .value("Period", bar.start, unit: grain.component),
          y: .value("Spent", bar.value)
        )
        // A neutral ink: money never gets a colour (ADR-0066). The bars the
        // finger is not on dim, as the drink chart's do; nothing else moves.
        .foregroundStyle(Color.secondaryInk)
        .cornerRadius(3)
        .opacity(pressed.map { $0.start == bar.start ? 1 : 0.35 } ?? 1)
      }
    }
    .chartXScale(domain: domain)
    .chartXSelection(value: selection)
    .sensoryFeedback(.selection, trigger: tick(pressed?.start)) { _, new in new != nil }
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
    .accessibilityValue(Text(verbatim: spokenBars))
    // Every drawn bar for VoiceOver's audio graph, which reads a long chart
    // one point at a time (Phase 3's review).
    .accessibilityChartDescriptor(BarChartDescriptor.spending(
      title: chartTitleString,
      points: bars.compactMap { bar in
        bar.total.map { (period: bar.start.formatted(spokenFormat), value: Self.double($0)) }
      },
      currencyCode: currencyCode
    ))
  }

  /// The whole range, empty bars included: a bar with nothing recorded is not
  /// drawn, but its place on the axis stays, as the drink chart's does.
  private var domain: ClosedRange<Date> {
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
  private var spokenBars: String {
    let drawn = bars.compactMap { bar in
      bar.total.map { "\(bar.start.formatted(spokenFormat)), \(SpendingMoney.text($0, currencyCode: total.currencyCode))" }
    }
    guard drawn.count <= 14 else { return "" }
    return drawn.joined(separator: "; ")
  }

  private static func double(_ value: Decimal) -> Double {
    NSDecimalNumber(decimal: value).doubleValue
  }
}

/// A bar chart for VoiceOver's audio graph: one point per drawn bar, its
/// period and its value, in the order the chart draws them. The spending
/// card's chart reads it, and the Trends chart card for whichever series it
/// draws (ADR-0069).
struct BarChartDescriptor: AXChartDescriptorRepresentable {
  let title: String
  /// The value axis's name: "Spent", or the region's unit.
  let valueTitle: String
  /// Each drawn bar's period and value, worked out only when VoiceOver asks for
  /// the graph: a chart's body runs on every frame of a scrub, and Trends' can
  /// hold 365 bars.
  let points: () -> [(period: String, value: Double)]
  /// A value as VoiceOver speaks it.
  let describe: (Double) -> String

  init(
    title: String,
    valueTitle: String,
    points: @escaping @autoclosure () -> [(period: String, value: Double)],
    describe: @escaping (Double) -> String
  ) {
    self.title = title
    self.valueTitle = valueTitle
    self.points = points
    self.describe = describe
  }

  /// Spending's: each bar's sum in its currency.
  static func spending(
    title: String,
    points: @escaping @autoclosure () -> [(period: String, value: Double)],
    currencyCode: String
  ) -> Self {
    Self(title: title, valueTitle: String(localized: "Spent"), points: points()) { value in
      SpendingAxis.label(value, currencyCode: currencyCode)
    }
  }

  func makeChartDescriptor() -> AXChartDescriptor {
    let points = points()
    let top = max(points.map(\.value).max() ?? 0, 1)
    let describe = describe
    let periods = AXCategoricalDataAxisDescriptor(
      title: String(localized: "Period"),
      categoryOrder: points.map(\.period)
    )
    let amounts = AXNumericDataAxisDescriptor(
      title: valueTitle,
      range: 0...top,
      gridlinePositions: []
    ) { value in
      describe(value)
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
