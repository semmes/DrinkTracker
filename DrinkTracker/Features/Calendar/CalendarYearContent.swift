import DrinkTrackerCore
import SwiftUI

/// The calendar's Year page (ADR-0064): twelve months at once, the shape of a
/// year rather than any single day. It was a pushed screen behind a toolbar
/// button until the Month | Year switch put it on the calendar itself.
///
/// This is the view the single-hue ramp exists for. At this density hue is
/// nearly useless — the eye is reading lightness, and lightness is the channel
/// that survives every form of colour vision deficiency.
///
/// A day here is a few points across, far below a touch target, so no day is
/// tappable: a month is. Tapping one opens it in Month, which is where days
/// are edited.
///
/// The page ends on the same four figures the month's card carries, for the
/// year shown (ADR-0026): whole for a past year, January 1 through today for
/// the current one. Then Share, which sends this year (ADR-0027), and, for a
/// year that has ended with something recorded in it, the comparison
/// (ADR-0030).
struct CalendarYearContent: View {
  /// The year shown, never its number (`CalendarYear`): under the Japanese
  /// calendar 2026's own number is 8.
  let year: CalendarYear
  let grids: [MonthGrid]
  let summary: RecentSummary
  /// The year's spending for its card's line (`RecentSummaryCard.spending`).
  let spending: [SpendingTotal]?
  let today: Date
  let isCurrentYear: Bool
  let onPreviousYear: () -> Void
  let onNextYear: () -> Void
  let onOpenMonth: (Date) -> Void

  /// The whole page, one half above the other, in a tall window; one half in
  /// each pane of a wide one, the months beside the figures (ADR-0065).
  var part: Part = .whole

  enum Part {
    /// The header, the twelve months, the legend and the note on blank days,
    /// then the card, Share and an ended year's comparison.
    case whole
    /// The header, the twelve months, the legend and the note.
    case months
    /// The card, Share and an ended year's comparison.
    case figures
  }

  @Environment(AppSettings.self) private var settings
  @Environment(\.colorScheme) private var colorScheme

  /// Measured width of the twelve months, for their cell size.
  @State private var gridWidth: CGFloat = 0

  private var calendar: Calendar { .current }

  /// What the reader's calendar calls the year: "2026", or "Reiwa 8".
  private var name: String { year.name(calendar: calendar) }

  var body: some View {
    VStack(spacing: GlassTokens.Spacing.section) {
      if part != .figures {
        yearHeader
        monthsGrid
        IntensityLegend(isCompact: true)

        // A year grid that is mostly blank looks like a year of not drinking.
        // At these sizes the legend's "Not logged" swatch needs the words, and
        // the card below names how many days that is.
        Text("Blank days are days without a record, not days without alcohol.")
          .font(.caption)
          .foregroundStyle(.secondaryInk)
          .frame(maxWidth: .infinity, alignment: .leading)
          .fixedSize(horizontal: false, vertical: true)
      }

      if part != .months {
        VStack(spacing: GlassTokens.Spacing.regular) {
          RecentSummaryCard(
            summary: summary,
            region: settings.effectiveRegion,
            heading: .year(name, isClipped: summary.dayCount < yearDayCount),
            spending: spending
          )
          shareControl
        }

        // A year that has ended, with a record, is compared to the same
        // published distribution as Trends, by the same rule, in the same
        // words (ADR-0030). Never for the year in progress: its weekly average
        // would be a partial year's, and Trends already covers that window.
        if isReviewable {
          YearComparisonCard(yearName: name, summary: summary, region: settings.effectiveRegion)
        }
      }
    }
  }

  private var yearDayCount: Int {
    grids.reduce(0) { $0 + $1.days.count }
  }

  /// The review's gate (ADR-0029): the year has ended, and something was
  /// recorded in it — the package's own predicate, read off the summary the
  /// page already computed, so the gate costs no second walk over the log.
  private var isReviewable: Bool {
    TrendSummary.isComplete(year, today: today)
      && YearInReview.isOnRecord(summary)
  }

  // MARK: - Header

  private var yearHeader: some View {
    HStack {
      Button(action: onPreviousYear) {
        Image(systemName: "chevron.left")
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .accessibilityLabel("Previous year")

      Spacer()

      Text(verbatim: name)
        .font(GlassTokens.Typography.sheetTitle)
        .contentTransition(.numericText(value: year.interval.start.timeIntervalSinceReferenceDate))

      Spacer()

      Button(action: onNextYear) {
        Image(systemName: "chevron.right")
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .accessibilityLabel("Next year")
      .disabled(isCurrentYear)
      .opacity(isCurrentYear ? 0.3 : 1)
    }
    .buttonStyle(.plain)
    .foregroundStyle(Color.accentColor)
    .animation(.snappy(duration: 0.2), value: year)
  }

  // MARK: - Months

  /// Three columns of four (`YearGridLayout`), each month's cells sized from
  /// the measured width, so a phone draws them at 12.5 to 15.5pt where the
  /// old year page drew 11.
  private var monthsGrid: some View {
    let side = CGFloat(YearGridLayout.cellSide(forWidth: Double(gridWidth)))
    let columns = Array(
      repeating: GridItem(.flexible(), spacing: CGFloat(YearGridLayout.columnGap), alignment: .topLeading),
      count: YearGridLayout.columns
    )
    return LazyVGrid(columns: columns, alignment: .leading, spacing: CGFloat(YearGridLayout.rowGap)) {
      ForEach(grids) { grid in
        MiniMonth(grid: grid, side: side, region: settings.effectiveRegion) {
          onOpenMonth(grid.month)
        }
      }
    }
    .onGeometryChange(for: CGFloat.self) { proxy in
      proxy.size.width
    } action: { width in
      gridWidth = width
    }
  }

  // MARK: - Sharing

  /// Share, under the card, naming the year (ADR-0027, ADR-0064). A year that
  /// has ended with something recorded in it has two pictures (ADR-0029), the
  /// calendar and the year in review, so its control opens a two-item menu
  /// naming both; the year in progress keeps its one tap. Built at share time
  /// from the same grids the page draws. Never a prompt, a badge, or a
  /// banner: the control is the only entrance.
  @ViewBuilder
  private var shareControl: some View {
    if isReviewable {
      Menu {
        yearShareLink {
          Label("Share as a calendar", systemImage: "calendar")
        }
        ShareLink(
          item: YearInReviewImage(
            year: year,
            grids: grids,
            region: settings.effectiveRegion,
            colorScheme: colorScheme,
            calendar: calendar
          ),
          preview: SharePreview("\(name) in review")
        ) {
          Label("Share as a year in review", systemImage: "chart.bar")
        }
      } label: {
        CalendarShareLabel(name: name)
      }
      .menuStyle(.button)
      .calendarShareControl()
    } else {
      yearShareLink {
        CalendarShareLabel(name: name)
      }
      .calendarShareControl()
    }
  }

  /// The year card's link, whichever control holds it.
  private func yearShareLink<L: View>(@ViewBuilder label: () -> L) -> some View {
    ShareLink(
      item: YearShareImage(
        year: year,
        grids: grids,
        region: settings.effectiveRegion,
        colorScheme: colorScheme,
        calendar: calendar
      ),
      preview: SharePreview(name),
      label: label
    )
  }
}

/// One month of the year, and the way into it.
private struct MiniMonth: View {
  let grid: MonthGrid
  let side: CGFloat
  /// Passed in rather than read from the environment, as `IntensityCell`
  /// takes it: the year draws 365 cells.
  let region: Region
  let action: () -> Void

  private let spacing = CGFloat(YearGridLayout.cellSpacing)

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
        Text(grid.month.formatted(.dateTime.month(.abbreviated)))
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondaryInk)

        LazyVGrid(
          columns: Array(repeating: GridItem(.fixed(side), spacing: spacing), count: 7),
          alignment: .leading,
          spacing: spacing
        ) {
          ForEach(0..<grid.leadingBlanks, id: \.self) { _ in
            Color.clear.frame(width: side, height: side)
          }
          ForEach(grid.days) { day in
            IntensityCell(day: day, showsDayNumber: false, side: side, region: region)
          }
        }
        .frame(width: CGFloat(YearGridLayout.monthWidth(cellSide: Double(side))), alignment: .leading)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    // One element per month rather than 31: swiping through 365 individually
    // labelled cells to cross a year is not navigation, it's an obstacle. The
    // button trait says the month opens.
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(monthDescription)
    .accessibilityAddTraits(.isButton)
  }

  private var monthDescription: String {
    let name = grid.month.formatted(.dateTime.month(.wide))
    let counts = Dictionary(grouping: grid.days, by: \.intensity).mapValues(\.count)
    let recorded = grid.recordedDayCount
    guard recorded > 0 else { return "\(name), nothing recorded" }

    // Deliberately a String, not a key: the fragments are joined into a list,
    // so the only key it could produce is "%@: %@" — punctuation with nothing
    // to translate. Making this properly translatable means building the list
    // differently, which is a copy change rather than a type change.
    //
    // Driven off `legendOrder` with an exhaustive switch rather than a list of
    // `if let counts[...]` lookups. The lookups were a dictionary subscript, so
    // when the ramp gained `.veryHigh` (ADR-0034) nothing warned and this label
    // silently dropped every 10+ day — a month of nothing but heavy days read
    // "January: " and stopped. A switch makes the next band a build error here,
    // which is the same argument `legendOrder` already makes for the legends.
    var parts: [String] = []
    for intensity in DayIntensity.legendOrder where intensity.isRecorded {
      guard let count = counts[intensity], count > 0 else { continue }
      let phrase: String
      switch intensity {
      case .alcoholFree: phrase = "with no alcohol"
      case .low: phrase = "with 1 to 2 drinks"
      case .medium: phrase = "with 3 to 5"
      case .high: phrase = "with 6 to 9"
      case .veryHigh: phrase = "with 10 or more"
      case .unlogged: continue
      }
      parts.append("\(count) \(phrase)")
    }
    return "\(name): \(parts.joined(separator: ", "))"
  }
}

/// What every Share control on the calendar wears (ADR-0064): the system's
/// share glyph and "Share" with the period's name, in accent ink, the page's
/// full width. The visible words are the accessible name, so VoiceOver says
/// what a sighted reader reads.
struct CalendarShareLabel: View {
  let name: String

  var body: some View {
    HStack(spacing: GlassTokens.Spacing.tight) {
      Image(systemName: "square.and.arrow.up")
        .accessibilityHidden(true)
      Text("Share \(name)")
        .multilineTextAlignment(.center)
    }
    .font(.body.weight(.semibold))
    .foregroundStyle(Color.accentColor)
    .frame(maxWidth: .infinity)
  }
}

extension View {
  /// The Share control's surface: the system's own glass button style, a
  /// capsule. Not `glassSurface(interactive: true)` around a plain-styled
  /// `ShareLink`: on the iOS 27 simulator that took the tap for its press
  /// highlight and the share sheet never opened, the segmented control's
  /// failure on interactive glass (the range picker's row in
  /// `docs/design-system.md`) in another control.
  func calendarShareControl() -> some View {
    buttonStyle(.glass)
      .buttonBorderShape(.capsule)
      .controlSize(.large)
  }
}
