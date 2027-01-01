import Accessibility
import Charts
import ComponentsKit
import DrinkTrackerCore
import SwiftData
import SwiftUI

/// Trends across four ranges: rolling 7- and 30-day windows with daily bars,
/// and calendar-bucketed quarter (13 weeks) and year (12 months) views.
///
/// The chart is real Swift Charts — `BarMark` plus a dashed `RuleMark` for the
/// average — deliberately staying inside the mark set Swift Charts renders well
/// natively. The surrounding KPI cards and progress bars are ComponentsKit,
/// themed to sit inside the same Liquid Glass material as everything else.
///
/// Drag across the bars to read one (ADR-0028 and its 2026-09-05 amendment):
/// the touched bar keeps its accent, the rest dim, and the card's header —
/// above the plot, so nothing appears under the reading hand — reports that
/// bar's own facts, never its distance from the average line. A touch
/// selection lasts the touch; a stepped selection persists and keeps the
/// shipped block below the chart. The selection is view state only: nothing
/// about it is persisted, synced, or logged.
///
/// Tone: the average line is described as "your average", never as a target,
/// and nothing here congratulates or warns. It reports, and stops.
struct TrendsView: View {
  @Environment(AppSettings.self) private var settings
  @Environment(HealthKitService.self) private var health
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var colorSchemeContrast
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  @State private var range: TrendRange = .week
  /// The chart's grain when the reader has chosen one at Quarter or Year
  /// (ADR-0059); nil is the range's own (`TrendRange.defaultGrain`). View
  /// state, never stored, and shorter-lived than the range: a range change
  /// clears it, so every range opens on its own default, and so does leaving
  /// Trends, so each visit opens on the range's own bars.
  @State private var chosenGrain: TrendGrain?
  /// What the chart shows while Track spending is on (ADR-0069, the owner's
  /// option D): standard drinks or spending, picked by the tiles over it.
  /// View state, never stored, and it lasts the visit as the grain does; with
  /// spending off the chart is the drinks' and the card the one that shipped.
  /// The tile picked: its ring and the bars' colour follow it at once.
  @State private var chosenSeries: TrendSeries = .drinks
  /// The series the chart has drawn: its bars' heights, its axis, its key.
  /// It follows `chosenSeries` an update later, eased (`pick`).
  @State private var drawnSeries: TrendSeries = .drinks
  /// The reader's spending, for the tile and the chart (ADR-0069). The
  /// spending card below the chart keeps its own query.
  @Query private var spendingEntries: [SpendingEntry]
  @State private var spendingCache = SpendingChartCache()
  @Query(sort: \DrinkEntry.loggedAt, order: .reverse) private var allEntries: [DrinkEntry]
  // Read here for the first time: a zero bar has to say whether it is a day
  // recorded as no alcohol or a day with nothing logged, the distinction
  // ADR-0006 and the calendar's five-case DayIntensity exist to keep.
  @Query(sort: \AlcoholFreeDay.day, order: .forward) private var alcoholFreeDays: [AlcoholFreeDay]

  /// The Apple Health pairing's figures for this render (ADR-0050), read by
  /// the `.task` below and drawn by `HealthPairingSection`. Owned here rather
  /// than by the section because the section renders nothing at all when it
  /// has nothing to show, and a task needs a view to hang off.
  @State private var pairing = HealthPairingModel()
  /// The chart's selection-independent parts, derived once per change of
  /// their inputs (`TrendsChartCache`).
  @State private var chartCache = TrendsChartCache()
  /// The pairing metrics this visit has asked HealthKit about — each once
  /// per visit (reset when the tab is left), so a sheet a reader sent away
  /// does not return on the next range change (ADR-0051). Per metric, not
  /// one flag for the visit: the floors differ (ADR-0052), so a metric can
  /// become askable at Year after the others were asked at Quarter, and one
  /// flag set there would have kept it from ever being asked — a review
  /// catch.
  @State private var askedPairingMetrics: Set<PairedMetric> = []
  /// The same, for heart rate around a first drink (ADR-0073).
  @State private var hasAskedForHeartRate = false
  /// The asking under way, apart from the read that began it, because a range
  /// change ends that read and not the sheet it asked for (`askForReads`).
  @State private var asking: Task<Void, Never>?

  /// The raw x value the selection gesture hands back — a Date, never an index
  /// and never a `PeriodDetail` snapshot. A Date survives inserts, re-sorts,
  /// and data changes; a snapshot goes stale the moment a drink is logged.
  @State private var selectedDate: Date?

  /// True only for a selection the accessibility stepper put there. The touch
  /// gesture never sets it: on iOS 26 `chartXSelection` writes nil itself the
  /// moment the finger lifts, so a scrub is over before a control could be
  /// reached, and the ✕ belongs to the selection that actually persists.
  @State private var selectionIsHeld = false

  /// The last bar the readout showed, kept only so the outgoing half of the
  /// crossfade still has something to draw.
  ///
  /// Without it the live readout is *removed* from the hierarchy the instant
  /// the finger lifts, and a removal transition animates a view whose content
  /// has already gone — which is what made the text jump and flicker on
  /// release. Never read as truth: every figure comes from
  /// `snapshot.selection`, and this only stands in while the old state fades.
  @State private var fadingSelection: PeriodDetail?

  /// The readout's floor. A scaled metric, not a fixed height: the card must
  /// not change height with the selection, which this delivers at the sizes the
  /// design was drawn at — but a fixed height clips (design-system §3, and the
  /// fault that disqualified `SUSegmentedControl` in ADR-0026).
  ///
  /// 80: the measured height of the taller of the two states, not the design's
  /// 76 and not a guess.
  ///
  /// The design's 76 is the *idle* state's own content height, and it was drawn
  /// before the scrub row carried rounded numerals. Measured on a 402pt screen
  /// at the default text size, by finding the card's bottom edge in a frame of
  /// each state: idle 76.0pt, scrub 79.7pt. The 3.7pt is the facts row — a
  /// rounded-semibold numeral concatenated into a caption2 line takes the
  /// taller of the two fonts' metrics. At 76 the floor bound only the idle
  /// state and the card grew 3.7pt on every selection; at 80 it binds both and
  /// the card's height is identical, which is the property the design is
  /// actually asking for. A floor, never a fixed height (design-system §3): at
  /// the accessibility sizes the box grows rather than clipping, and there the
  /// two states may differ again.
  @ScaledMetric(relativeTo: .footnote) private var readoutHeight: CGFloat = 80

  /// The grain menu's glyph, and the card title's first line it is centred
  /// on: footnote's 18pt line at the default size, scaled with it (ADR-0059).
  @ScaledMetric(relativeTo: .footnote) private var grainGlyphSize: CGFloat = 20
  @ScaledMetric(relativeTo: .footnote) private var titleLineHeight: CGFloat = 18
  /// The first line of the chart's key, where the grain menu sits while the
  /// tiles stand over the chart: caption2's 13pt line, scaled with it.
  @ScaledMetric(relativeTo: .caption2) private var keyLineHeight: CGFloat = 13

  /// The menu's touch target: 44pt, or the glyph itself once the largest text
  /// sizes draw it bigger than that (51pt at AX4, 58 at AX5), so the whole
  /// visible circle takes a tap.
  private var grainTargetSide: CGFloat {
    max(GlassTokens.Layout.minimumTouchTarget, grainGlyphSize)
  }

  /// The room the title row leaves the menu: the glyph and a gap of 6. None
  /// at Week and Month, which have no menu.
  private var grainMenuReserve: CGFloat { offersGrainMenu ? grainGlyphSize + 6 : 0 }

  /// The clock the chart is drawn against, refreshed on the day-change
  /// notification and on every foregrounding (the calendar's pattern,
  /// ADR-0026). Read for the range's end, the selected bar, and "Today", so
  /// a screen left open across midnight moves its window, re-resolves its
  /// selection, and drops a stale "Today" together.
  @State private var today = Date()
  /// Spending's untagged entries, opened from its "Not tagged" line. Held by
  /// the page, outside the split, so the page changing between one column
  /// and two, which builds the spending section again, does not close it
  /// (the review of 2026-12-14).
  @State private var untaggedSpending: UntaggedSpendingRequest?

  private var calendar: Calendar { .current }


  var body: some View {
    // Everything a render needs, derived once. The selection in particular
    // is a pass over the whole log; deriving it per bar (once for every
    // dimming decision) would multiply that by the bar count on every frame
    // of a scrub.
    let snapshot = snapshot()
    // After the snapshot, which reads both queries: see `isLogUnreadable`.
    let isUnreadable = isLogUnreadable

    Group {
      if isUnreadable {
        UnreadableLogView()
      } else {
        // The chart beside the cards under it on a window wider than tall —
        // iPhone Duo open or half open, iPad in landscape — so a half-open
        // Duo's fold runs between them rather than through the chart
        // (ADR-0065). In a tall window, every iPhone included, the page is the
        // one scroll it always was.
        SideBySidePage { isSideBySide in
          ScrollView {
            VStack(spacing: GlassTokens.Spacing.section) {
              rangePicker
              chartCard(snapshot)
              if !isSideBySide {
                belowTheChart(snapshot)
              }
            }
            .screenMargin()
            .padding(.vertical, GlassTokens.Spacing.section)
          }
        } secondary: {
          ScrollView {
            VStack(spacing: GlassTokens.Spacing.section) {
              belowTheChart(snapshot)
            }
            .screenMargin()
            .padding(.vertical, GlassTokens.Spacing.section)
          }
        }
        // On the page rather than on either scroll, so a split or an unsplit
        // window reads Health and resets a visit the same way (ADR-0065).
        //
        // Re-read exactly when the range, the day, the buckets or a switch
        // change, and on every return to this tab — there is no cache to make
        // the second read cheaper than the first (ADR-0049). With every switch
        // off the model is cleared, so nothing is drawn from a stale read.
        // Before the first read of a visit that could show a row — the log
        // clearing a metric's own floor at this range (two nights a bucket
        // at Week, seven at Month, fourteen at Quarter and Year; heart rate
        // variability's twenty-eight where it is shown) — a switched-on type
        // that has never been asked for gets its sheet here, beside the
        // table it feeds, and only for the metrics whose switches are on at
        // this range: how a metric that arrived switched on (Phase 4's
        // sleep, Phase 5's heart rate variability, for anyone who accepted
        // the offer) is asked for (the design's decision 1, ADR-0051,
        // ADR-0052; the floors, ADR-0048's 2026-09-22 amendment). Heart rate
        // around a first drink is asked for the same way (ADR-0073).
        .task(id: pairingRead(for: snapshot)) {
          if let read = pairingRead(for: snapshot) {
            await askForReads(of: read)
            // Another read may have taken over while a sheet was up.
            guard !Task.isCancelled else { return }
            await pairing.load(read, health: health)
          } else {
            pairing.clear()
          }
        }
        .onDisappear {
          // A sheet that hasn't come up yet would come up over another tab.
          // The next visit still waits for one that already has.
          asking?.cancel()
          askedPairingMetrics = []
          hasAskedForHeartRate = false
          // The tile picked lasts the visit too (ADR-0069).
          chosenSeries = .drinks
          drawnSeries = .drinks
          // A visit, as for the pairing's ask: the grain the reader chose
          // lasts while they stay on Trends, and the next visit opens on the
          // range's own bars (ADR-0059, the owner's "Reset each visit"). A
          // selection made under the old grain goes with it, for
          // `grainBinding`'s reason.
          if chosenGrain != nil {
            chosenGrain = nil
            selectedDate = nil
            selectionIsHeld = false
          }
        }
      }
    }
    .sheet(item: $untaggedSpending) { request in
      UntaggedSpendingSheet(request: request)
    }
    .navigationTitle("Trends")
    .tabRootTitle()
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { today = Date() }
    }
    .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
      today = Date()
    }
  }

  /// Everything under the chart: under it in a tall window, in the pane
  /// beside it in a wide one (ADR-0065).
  @ViewBuilder
  private func belowTheChart(_ snapshot: Snapshot) -> some View {
    summaryCards(snapshot)
    // The reader's own log by weekday — outside the Comparisons section
    // below it, and gated by nothing (ADR-0038's 2026-09-10 amendment)
    // — over the window, so each row's "of N" counts no day before the
    // first record (ADR-0058).
    WeekdayCard(
      totals: snapshot.fold.weekdays,
      region: settings.effectiveRegion,
      calendar: calendar
    )
    // Spending over the same range and grain, while Track spending is on
    // (ADR-0066): the reader's own record, so before the published
    // comparisons, like the weekday rows above it. Its own query and its own
    // window, cut at spending's first entry.
    if settings.tracksSpending {
      SpendingTrendsSection(
        range: range,
        grain: grain,
        today: today,
        calendar: calendar,
        monthAxisDates: monthAxisDates,
        yearAxisDates: yearAxisDates,
        chartedCurrency: snapshot.spending?.currencyCode,
        onUntagged: { untaggedSpending = $0 }
      )
    }
    // The three published comparisons under one heading that names them,
    // over the same fold as the cards above. The section owns all three
    // gates, so it renders nothing at all when the reader has turned
    // every comparison off or the record is under the floor.
    ComparisonsSection(
      fold: snapshot.comparisons,
      region: settings.effectiveRegion
    )
    // Apple Health beside the log, last on the screen (ADR-0050). The
    // section owns the row's gate and the offer's, and renders nothing
    // when neither holds; the read that feeds it is the task in `body`.
    HealthPairingSection(
      request: snapshot.pairing,
      loaded: pairing.loaded,
      onAcceptOffer: acceptHealthPairingOffer,
      onDeclineOffer: declineHealthPairingOffer
    )
  }

  // MARK: - Data

  /// Whether either query last failed to read. A failed first fetch hands
  /// back no rows, and every chart, card and comparison here folded them into
  /// a range of zeros; a failed later fetch keeps old rows, a picture from
  /// before whatever change asked for the new read. Values first, then
  /// `fetchError` (`TodayView.isTodayUnreadable` has why).
  private var isLogUnreadable: Bool {
    _ = allEntries
    _ = alcoholFreeDays
    return _allEntries.fetchError != nil || _alcoholFreeDays.fetchError != nil
  }

  /// One render's worth of figures, computed from the store once.
  private struct Snapshot {
    /// The bars on daily charts — the range's days, whatever the window: the
    /// picker's promise is the span of the x axis (ADR-0058).
    let totals: [DayTotal]
    /// Chart bars when the grain is a week or a month — Quarter's and Year's
    /// own, or the reader's choice at Year (ADR-0059).
    let buckets: [PeriodTotal]
    /// The selected bar's facts, or nil when nothing is selected or the
    /// selected date no longer falls on a bar (a rolling window has moved on).
    let selection: PeriodDetail?
    /// Every figure whose denominator is a count of days, over the window:
    /// the range's days, or the days since the first record while the log is
    /// younger than the range (ADR-0058) — the dashed line, the per-day card,
    /// the days with no drinks logged, the weekday rows and the comparisons.
    let fold: TrendWindowFold
    /// ADR-0006's figures over the whole range — the header's idle line. Read
    /// only for `daysWithDrinks`: the printed total stays `sum`, the fold the
    /// StatCard below already prints, so one number has one source. Both are
    /// counts, and no day before the first record holds anything, so neither
    /// moves with the window.
    let rangeSummary: RecentSummary
    /// The longest run of days recorded as no alcohol across the whole range
    /// (ADR-0033) — folded from the same classified days as `rangeSummary`.
    let longestAlcoholFreeRun: Int
    /// The Apple Health pairing's nights and buckets for the range, from the
    /// same log and markers as everything above (ADR-0048) — or nil when
    /// nothing could be shown, so a reader who declined the offer and keeps
    /// the switch off never pays for deriving it.
    let pairing: HealthPairingRequest?

    /// The dashed line's value, on the bars' scale — per day over daily bars,
    /// the window's weekly figure over weekly bars, the mean of its complete
    /// months over monthly bars — or nil when there is none to draw (ADR-0028,
    /// ADR-0058, ADR-0059).
    let averageLine: Double?
    /// The start of the bar still in progress, the one holding today, which
    /// the chart outlines (ADR-0028's amendment of 2026-12-16).
    let inProgressStart: Date?
    /// Spending for the tiles and the chart while Track spending is on, or nil
    /// with it off, when the card is the one that shipped (ADR-0069).
    let spending: SpendingChart?

    var sum: Double { TrendSummary.sum(totals) }

    /// The fold the published comparisons may read, or nil while the record
    /// is under their floor (`TrendWindow.comparisonFloor`, ADR-0058).
    var comparisons: TrendWindowFold? { fold.window.clearsComparisonFloor ? fold : nil }
  }

  private func snapshot() -> Snapshot {
    let drinks = allEntries.loggedDrinks
    let region = settings.effectiveRegion
    let marked = markedDays
    // The window the figures divide by (ADR-0058) starts at the first record:
    // the entry query runs newest first, so the first entry is the last row;
    // the marker query runs oldest first.
    let firstRecord = [allEntries.last?.loggedAt, alcoholFreeDays.first?.start(in: calendar)]
      .compactMap { $0 }.min()
    let parts = chartCache.parts(
      for: TrendsChartCache.Inputs(
        range: range, grain: grain, today: today, drinks: drinks,
        markedDays: marked, firstRecord: firstRecord, region: region, calendar: calendar
      )
    )
    // Derived, never stored: a drink logged from Today, a marker arriving
    // over CloudKit, an undo, or a region change all re-express it on the
    // next render.
    let selection = selectedDate.flatMap { date in
      TrendSummary.periodDetail(
        containing: date,
        range: range,
        grain: grain,
        endingOn: today,
        drinks: drinks,
        alcoholFreeDays: marked,
        healthMarkedDays: healthMarkedDays,
        region: region,
        calendar: calendar
      )
    }
    return Snapshot(
      totals: parts.totals,
      buckets: parts.buckets,
      selection: selection,
      fold: parts.fold,
      rangeSummary: parts.rangeSummary,
      longestAlcoholFreeRun: parts.longestAlcoholFreeRun,
      pairing: pairingRequest(drinks: drinks, markedDays: marked),
      averageLine: parts.averageLine,
      inProgressStart: parts.inProgressStart,
      spending: showsTiles ? spendingChart() : nil
    )
  }

  /// Spending for the chart card, through its cache. Values first, then the
  /// fetch error (`TodayView.isTodayUnreadable` has why).
  private func spendingChart() -> SpendingChart {
    let rows = spendingEntries
    let isUnreadable = _spendingEntries.fetchError != nil
    return spendingCache.chart(for: SpendingChartCache.Inputs(
      range: range, grain: grain, today: today,
      records: isUnreadable ? [] : rows.compactMap(\.record),
      isUnreadable: isUnreadable, calendar: calendar
    ))
  }

  /// The tiles stand where the header was while Track spending is on
  /// (ADR-0069); with it off the card is the one that shipped.
  private var showsTiles: Bool { settings.tracksSpending }

  /// What the chart draws: the tile picked, or standard drinks with spending
  /// off. A switch reaches it an update after `pickedSeries` (`pick`).
  private var series: TrendSeries { showsTiles ? drawnSeries : .drinks }

  /// The tile picked, which the tiles' rings and the bars' colour follow.
  private var pickedSeries: TrendSeries { showsTiles ? chosenSeries : .drinks }

  // MARK: - Apple Health pairing (ADR-0050)

  /// The pairing's request for this render, through the model's memo — it is
  /// derived once per change of range, day, log or markers, not once per
  /// frame — and only when the section could show something: a switch on,
  /// or the offer still unanswered. The section itself decides *what* is
  /// drawn; this decides whether there is anything to derive.
  private func pairingRequest(drinks: [LoggedDrink], markedDays: Set<Date>) -> HealthPairingRequest? {
    let aroundFirstDrink = settings.showsHeartRateAroundFirstDrink
    guard
      settings.isAnyHealthPairingOn || aroundFirstDrink || !settings.hasAnsweredHealthPairingOffer
    else { return nil }
    return pairing.request(
      range: range, endingOn: today, drinks: drinks, alcoholFreeDays: markedDays,
      aroundFirstDrink: aroundFirstDrink, calendar: calendar)
  }

  /// The read the task should make — the request and the metrics whose
  /// switches are on and that can have a row at this range (heart rate
  /// variability at Quarter and Year only, ADR-0052), with heart rate around
  /// a first drink where the request holds its days — or nil when there is
  /// neither. The model skips a row whose floor the log alone cannot clear,
  /// so a switch left on over a short log reads nothing.
  private func pairingRead(for snapshot: Snapshot) -> HealthPairingRead? {
    guard let request = snapshot.pairing else { return nil }
    let metrics = settings.pairingMetricsOn.filter { $0.isShown(at: request.range) }
    guard !metrics.isEmpty || request.firstDrinkDays != nil else { return nil }
    return HealthPairingRead(request: request, metrics: metrics)
  }

  /// Health's own sheet, for each kind of reading this visit could draw and
  /// has never been asked for: once a visit each, and only where the log by
  /// itself holds enough for a row.
  ///
  /// First it waits for the asking under way, whichever range's read began it.
  /// A read made before the answer finds nothing, and nothing would read again
  /// once the reader said yes. Waiting also keeps two requests from standing at
  /// once, of which Apple says nothing.
  private func askForReads(of read: HealthPairingRead) async {
    await asking?.value
    guard !Task.isCancelled else { return }

    let askable = read.metrics.filter {
      read.request.buckets.clearsGate(minimumNights: $0.minimumNights(at: read.request.range))
    }
    let unasked = askable.subtracting(askedPairingMetrics)
    let asksForHeartRate = read.request.firstDrinkMinimum != nil && !hasAskedForHeartRate
    guard !unasked.isEmpty || asksForHeartRate else { return }

    askedPairingMetrics.formUnion(unasked)
    if asksForHeartRate { hasAskedForHeartRate = true }
    let ask = Task {
      if !unasked.isEmpty, await health.pairingReadsNeedAsking(for: unasked), !Task.isCancelled {
        await health.requestPairingAuthorization(for: unasked)
      }
      if asksForHeartRate, await health.heartRateNeedsAsking(), !Task.isCancelled {
        await health.requestHeartRateAuthorization()
      }
    }
    asking = ask
    await ask.value
  }

  /// "Show these on Trends": the offer is answered, the system's sheet asks
  /// for the reads, and then the four overnight switches turn on — in that order,
  /// so the read the switches trigger happens after the sheet has been
  /// answered rather than before it (the owner's decision: accepting turns
  /// on everything the offer lists, and the ones not wanted come off in Settings).
  /// Both answers are final; nothing asks again.
  private func acceptHealthPairingOffer() {
    withAnimation(.smooth(duration: 0.25)) {
      settings.hasAnsweredHealthPairingOffer = true
    }
    Task {
      await health.requestPairingAuthorization(for: Set(PairedMetric.allCases))
      for metric in PairedMetric.allCases {
        settings.setShowsPairing(metric, true)
      }
    }
  }

  /// "Not now": answered, and gone. The switch stays in Settings for anyone
  /// who changes their mind; the app never mentions it again.
  private func declineHealthPairingOffer() {
    withAnimation(.smooth(duration: 0.25)) {
      settings.hasAnsweredHealthPairingOffer = true
    }
  }

  /// The chart's grain: the reader's choice where the range offers one, the
  /// range's own otherwise (ADR-0059).
  private var grain: TrendGrain {
    guard let chosenGrain, range.grains.contains(chosenGrain) else { return range.defaultGrain }
    return chosenGrain
  }

  private var isBucketed: Bool { grain != .day }

  private var markedDays: Set<Date> {
    let calendar = calendar
    return Set(alcoholFreeDays.map { $0.start(in: calendar) })
  }

  /// The subset another app's Health zero put there (ADR-0025).
  private var healthMarkedDays: Set<Date> {
    let calendar = calendar
    return Set(alcoholFreeDays.filter(\.isImportedFromHealth).map { $0.start(in: calendar) })
  }

  // MARK: - Selection state

  /// Selection changes animate explicitly — the dimming and the block's
  /// transition — rather than through an `.animation(value:)` on the card,
  /// which would also put the chart's data change inside the animation when
  /// the range switches and morph the bars from one range into the next.
  private var selectionBinding: Binding<Date?> {
    Binding(
      get: { selectedDate },
      set: { newValue in
        // Framework writes — including the nil it writes on release — are the
        // touch path, which is never "held". Cleared before the assignment so
        // the stepper's own write can set it afterwards and win.
        selectionIsHeld = false
        withAnimation(.smooth(duration: 0.22)) { selectedDate = newValue }
      }
    )
  }

  private func clearSelection() {
    withAnimation(.smooth(duration: 0.22)) {
      selectedDate = nil
      selectionIsHeld = false
    }
  }

  /// The range picker clears the selection in the same update it changes
  /// the range: a day selected on Week would otherwise be resolved as a whole
  /// week on Quarter for one render — the app choosing which bucket the user
  /// meant. It clears the grain too, so a range always opens on its own
  /// default (ADR-0059).
  private var rangeBinding: Binding<TrendRange> {
    Binding(
      get: { range },
      set: { newRange in
        selectedDate = nil
        selectionIsHeld = false
        chosenGrain = nil
        range = newRange
      }
    )
  }

  /// The grain picker clears the selection for the range picker's reason: a
  /// week selected under weekly bars would otherwise be resolved as one of
  /// its days for a render.
  private var grainBinding: Binding<TrendGrain> {
    Binding(
      get: { grain },
      set: { newGrain in
        selectedDate = nil
        selectionIsHeld = false
        chosenGrain = newGrain
      }
    )
  }

  // MARK: - Range picker

  /// The four ranges as a native segmented control on plain glass, the shape of
  /// the calendar's Month | Year switch, for ADR-0026's reasons (a button and a
  /// selected trait for VoiceOver, titles the catalog sees, a height that
  /// follows Dynamic Type) and for the owner's device report of 2026-09-22: the
  /// ComponentsKit control this replaced was a row of `Text`s with tap gestures,
  /// and on hardware it missed single taps. The Picker's title is its VoiceOver
  /// label; the segmented style hides it. How finely the chart cuts the range
  /// is not chosen here but in the chart card itself (`grainMenu`, ADR-0059).
  private var rangePicker: some View {
    Picker("Range", selection: rangeBinding) {
      ForEach(TrendRange.allCases) { range in
        rangeTitle(range).tag(range)
      }
    }
    .pickerStyle(.segmented)
    .padding(GlassTokens.Spacing.tight)
    // Plain glass, never interactive: on iOS 27 an interactive glass surface
    // takes a segmented control's taps for itself — the owner's device report of
    // 2026-09-22, reproduced on the iOS 27 simulator, where plain glass, glass
    // drawn behind the control and no glass all switched on one tap, as all four
    // did on iOS 26.5. The rule this used to cite, that a control on
    // non-interactive glass loses taps, came from synthetic taps, which flip no
    // Toggle on any glass.
    .glassSurface(cornerRadius: GlassTokens.Radius.control)
  }

  /// The range's name as a catalog key. `TrendRange.title` is a `String` the
  /// package prints, and `Text(String)` is the verbatim initializer — the
  /// four names never reached the catalog through the old control.
  private func rangeTitle(_ range: TrendRange) -> Text {
    switch range {
    case .week: Text("Week")
    case .month: Text("Month")
    case .quarter: Text("Quarter")
    case .year: Text("Year")
    }
  }

  /// The grain's name as a catalog key, for `rangeTitle`'s reason.
  private func grainTitle(_ grain: TrendGrain) -> Text {
    switch grain {
    case .day: Text("Daily")
    case .week: Text("Weekly")
    case .month: Text("Monthly")
    }
  }

  /// Whether the chart card offers the grain menu: at Quarter and Year, the
  /// two ranges with more than one way to cut their bars (ADR-0059).
  private var offersGrainMenu: Bool { range.grains.count > 1 }

  /// How finely the chart cuts the range, and so what its dashed line
  /// averages (ADR-0059): the system's circular filter glyph at the trailing
  /// end of the card's title row, beside the legend it changes, opening a menu
  /// of the range's grains with a check on the current one. The owner's
  /// choice of 2026-10-01 over a second segmented control under the range
  /// picker, to keep the screen to one row of controls.
  ///
  /// The glyph is drawn at the title line's size and its target, 44pt or the
  /// glyph if larger, is centred on it, so the menu changes nothing in the
  /// readout's measured height (the 80pt floor). Accent ink because it is a control, the role
  /// the accent has everywhere in the app; its state is the legend beside it,
  /// never a fill or a colour (invariant 10).
  private var grainMenu: some View {
    Menu {
      Picker("Average", selection: grainBinding) {
        ForEach(range.grains) { grain in
          grainTitle(grain).tag(grain)
        }
      }
      .pickerStyle(.inline)
    } label: {
      Image(systemName: "line.3.horizontal.decrease.circle")
        .font(.system(size: grainGlyphSize))
        .foregroundStyle(Color.accentColor)
        .frame(width: grainTargetSide, height: grainTargetSide)
        .contentShape(Rectangle())
    }
    // The glyph says nothing to VoiceOver; the control says what it sets and
    // where it is set to, as the segmented control it replaced did.
    .accessibilityLabel(Text("Average"))
    .accessibilityValue(grainTitle(grain))
  }

  // MARK: - Chart

  private func chartCard(_ snapshot: Snapshot) -> some View {
    SUCard(model: .glass) {
      VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
        // While Track spending is on, two tiles stand where the header was:
        // the range's standard drinks and its spending, or the bar being
        // read, the picked one what the chart draws (ADR-0069). The chart's
        // key moves under it. With spending off, the card that shipped.
        if let spending = snapshot.spending {
          tiles(snapshot, spending: spending)
        } else {
          readout(snapshot)

          Divider().opacity(0.5)
        }

        chart(snapshot)

        if let spending = snapshot.spending {
          chartKey(snapshot, spending: spending)
        } else if hasInProgressBar(snapshot) {
          // The outline's key, with spending off too: the owner's answer of
          // 2026-12-16 was every range, always.
          inProgressKey(color: .accentColor)
        }

        // A stepped selection holds between actions, so it keeps the fuller
        // block: composition rows by kind and the named unlogged count, neither
        // of which fits the header's one line. It carries no dismiss control —
        // the escape gesture and the chart's named "Clear selection" action are
        // the way out, and both are reachable by anything that can reach the
        // stepper. A touch never arrives here: it ends when the finger lifts.
        // The drinks' own: spending's bar is in its tile.
        if selectionIsHeld, series == .drinks, let selection = snapshot.selection {
          Divider().opacity(0.5)
          PeriodDetailView(
            detail: selection,
            region: settings.effectiveRegion,
            isToday: selection.unit == .day && calendar.isDate(selection.start, inSameDayAs: today),
            calendar: calendar
          )
          .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
        }
      }
    }
  }

  // MARK: - Readout

  /// The card's header: the range's own figures when nothing is being scrubbed,
  /// the touched bar's while a finger is on the chart (ADR-0028 amendment).
  ///
  /// Both states share one box with a floor, so the card's height does not
  /// change with the selection — the property the design asked a fixed 76
  /// points for, without the fixed height Dynamic Type rules out. The header
  /// stays idle for a stepped selection, because the block below the chart
  /// already says all of it and more.
  @ViewBuilder
  private func readout(_ snapshot: Snapshot) -> some View {
    let live = selectionIsHeld ? nil : snapshot.selection
    // The bar to draw in the live half: the current one, or the one just
    // released, so the fading half is never empty.
    let drawn = live ?? fadingSelection
    let offset: CGFloat = reduceMotion ? 0 : 6

    ZStack(alignment: .topLeading) {
      idleReadout(snapshot)
        .opacity(live == nil ? 1 : 0)
        .offset(y: live == nil ? 0 : -offset)
        .accessibilityHidden(live != nil)

      if let drawn {
        PeriodReadout(
          detail: drawn,
          region: settings.effectiveRegion,
          isToday: drawn.unit == .day && calendar.isDate(drawn.start, inSameDayAs: today),
          calendar: calendar
        )
        .opacity(live == nil ? 0 : 1)
        .offset(y: live == nil ? offset : 0)
        .accessibilityHidden(live == nil)
      }
    }
    // Both halves are laid out at all times and only their opacity moves, so
    // nothing is inserted or removed mid-animation — the fault behind the text
    // flickering on release.
    .allowsHitTesting(false)
    .frame(maxWidth: .infinity, minHeight: readoutHeight, alignment: .topLeading)
    // The grain menu, over the box rather than in it: the box takes no touches
    // and reads as one VoiceOver element, and the menu needs both. Its target
    // is centred on the title's first line, so the glyph sits beside
    // the legend while the target reaches into the card's padding; it fades
    // with the idle half while a bar is read, where the period's day count
    // takes that corner.
    .overlay(alignment: .topTrailing) {
      if offersGrainMenu {
        grainMenu
          .offset(
            x: (grainTargetSide - grainGlyphSize) / 2,
            y: (titleLineHeight - grainTargetSide) / 2
          )
          .opacity(live == nil ? 1 : 0)
          .allowsHitTesting(live == nil)
          .accessibilityHidden(live != nil)
      }
    }
    // Held one animation past the fade so the outgoing half has content for its
    // whole duration, then dropped: it must never outlive the crossfade and be
    // mistaken for a selection.
    .onChange(of: snapshot.selection) { _, new in
      if let new {
        fadingSelection = new
      } else {
        let released = fadingSelection
        Task { @MainActor in
          try? await Task.sleep(for: .milliseconds(260))
          if selectedDate == nil, fadingSelection == released { fadingSelection = nil }
        }
      }
    }
  }

  private func idleReadout(_ snapshot: Snapshot) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      idleTitleRow(snapshot)

      HStack(alignment: .firstTextBaseline, spacing: 5) {
        Text(StandardDrink.formatted(snapshot.sum))
          .font(GlassTokens.Typography.cardValue)
          .monospacedDigit()
          .foregroundStyle(.primary)
          .contentTransition(.opacity)
        rangeCaption(snapshot)
          .font(GlassTokens.Typography.cardLabel)
          .foregroundStyle(.secondaryInk)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.top, 5)

      // Discoverability for a gesture with no visible affordance — the
      // calendar's own precedent. One line, one key for all four ranges.
      // "tap" is gone because on iOS 26 an instantaneous tap does not select:
      // selection needs the short dwell that begins a scrub. Secondary ink,
      // not the design's tertiary: this line is the only place a sighted
      // reader learns the scrub exists, and tertiary measured 1.72:1 on the
      // card's white and 2.23:1 on its black (design-system §2, 2026-09-26).
      Text("Tip: drag across the bars to see what each one holds")
        .font(.caption2)
        .foregroundStyle(.secondaryInk)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 6)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  /// The range name with the average legend beside it — or under it at
  /// accessibility sizes, where the two no longer share a line.
  ///
  /// The legend used to be `fixedSize()` in both axes, so it took its whole
  /// width first and left the title whatever remained: at accessibility sizes
  /// that was a column some 60pt wide, and "Last 7 days" reached the screen as
  /// three lines of one word each (the 1.3 release review). Now the title has
  /// the layout priority, the legend may wrap, and above the accessibility
  /// threshold the row folds into a stack — the fold `PeriodReadout`'s facts
  /// row, `WeekdayCard` and `PlusModePill` already make. The box keeps its
  /// floor: a taller header only makes it grow, which is what a floor allows
  /// and a fixed height would not (ADR-0028 amendment, "named consequences").
  @ViewBuilder
  private func idleTitleRow(_ snapshot: Snapshot) -> some View {
    let title = Text(chartTitle)
      .font(GlassTokens.Typography.cardLabel)
      .foregroundStyle(.secondaryInk)
      .fixedSize(horizontal: false, vertical: true)
      .layoutPriority(1)

    if dynamicTypeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: 2) {
        title
        if let line = averageLineValue(snapshot) { averageLegend(line) }
      }
      .padding(.trailing, grainMenuReserve)
    } else {
      HStack(alignment: .firstTextBaseline) {
        title
        Spacer(minLength: GlassTokens.Spacing.tight)
        if let line = averageLineValue(snapshot) { averageLegend(line) }
      }
      .padding(.trailing, grainMenuReserve)
    }
  }

  /// "standard drinks · 30 days with drinks" — the noun from the package and
  /// the count from the calendar card's own count-bearing key, joined as
  /// separate `Text` values. A key made of a placeholder and punctuation is
  /// never looked up (ADR-0020), so the middle dot is never part of one.
  private func rangeCaption(_ snapshot: Snapshot) -> Text {
    Text(verbatim: settings.effectiveRegion.unitName(for: snapshot.sum))
      + Text(verbatim: " · ")
      + RecentSummaryCaptions.daysWithDrinksPhrase(snapshot.rangeSummary.daysWithDrinks)
  }

  /// The dashed line's own value, beside the range's own — an independent fact,
  /// never a delta, never signed, no direction word (ADR-0028). Drawn only when
  /// the line is: a legend for a line that is not there is a caption for
  /// nothing (ADR-0029's rule for the year in review's legend).
  private func averageLegend(_ value: Double) -> some View {
    HStack(spacing: 6) {
      DashedRule()
        .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        .foregroundStyle(.secondaryInk)
        .frame(width: 14, height: 1)
      (Text(averageLineLabel)
        + Text(verbatim: " · ")
        + Text(verbatim: StandardDrink.formatted(value)))
        .font(.caption2)
        .foregroundStyle(.secondaryInk)
    }
    // Vertical only: the legend yields width to the title beside it and wraps
    // rather than taking its full width first (see `idleTitleRow`).
    .fixedSize(horizontal: false, vertical: true)
    .accessibilityElement(children: .combine)
  }

  /// One expression behind both the `RuleMark` and the header legend, so the
  /// legend can never describe a line that is not drawn. The gate is `> 0`,
  /// never `!= nil`: an empty log folds to `Optional(0.0)` at every range but
  /// Year's no-complete-month case, so nil alone would draw a line at zero.
  ///
  /// Over weekly bars, Quarter's own or a weekly Year's, the value is the
  /// window's weekly figure (ADR-0058, decision 3; ADR-0059) where Quarter's
  /// was the mean of the completed weeks: the same number the weekly-average
  /// comparison prints, and seven times the per-day average before either is
  /// rounded, so the screen prints one weekly average. It dips a little in a
  /// week that has not reached its weekend yet, and on a log under a week old
  /// it projects that log's days to a week and stands above every bar
  /// (ADR-0058's consequences); the per-completed-month line over monthly bars
  /// does neither.
  private func averageLineValue(_ snapshot: Snapshot) -> Double? {
    guard let value = snapshot.averageLine, value > 0 else { return nil }
    return value
  }

  private func chart(_ snapshot: Snapshot) -> some View {
    let selectedStart = snapshot.selection?.start
    func isDimmed(_ barStart: Date) -> Bool {
      selectedStart.map { $0 != barStart } ?? false
    }
    // Both axes' labels, resolved here rather than by the chart: on iOS 27 the
    // y axis resolves a dynamic colour against the previous appearance, and
    // after a live switch to dark drew its labels at 1.36:1
    // (`Color.chartAxisInk`).
    let axisInk = Color.chartAxisInk(colorScheme, contrast: colorSchemeContrast)

    // Drinks in the accent; spending, one currency's bars, the tile's
    // (ADR-0067), in a neutral ink: money never gets a colour (ADR-0066). The
    // colour is the tile picked's, ahead of the heights (`pick`).
    let ink: Color = pickedSeries == .spending ? .secondaryInk : .accentColor
    let solid = pickedSeries == .spending ? AnyShapeStyle(Color.secondaryInk) : AnyShapeStyle(Color.accentColor.gradient)
    // A bar per day, or per calendar week or month — Quarter's and Year's own,
    // or the reader's choice (ADR-0059). The trailing bar is the one still in
    // progress, drawn in a slot of its own so it stays one mark whatever it
    // shows: switching between the tiles then moves it up or down to its new
    // height, its outline with it, where swapping it for another mark drew the
    // outline shrinking into a circle (the owner's phone, 2026-12-17).
    let bars = chartBars(snapshot)
    let current = bars.last.flatMap { $0.start == snapshot.inProgressStart ? $0 : nil }
    let finished = current == nil ? bars[...] : bars.dropLast()

    return Chart {
      ForEach(finished, id: \.start) { bar in
        BarMark(
          x: .value("Period", bar.start, unit: grain.component),
          y: .value(Self.barValueLabel, bar.value)
        )
        .foregroundStyle(solid)
        .cornerRadius(barCornerRadius)
        .opacity(isDimmed(bar.start) ? 0.35 : 1)
      }

      // The bar still in progress is outlined over a light fill, every other
      // bar filled: a fill is a final total (the owner, 2026-12-16; ADR-0028's
      // amendment). The one being read is drawn solid. Its light fill, its solid
      // fill and its outline trade places by opacity, which Swift Charts
      // animates, never by colour, which it changes only once an animation has
      // ended. The outline is marks on the bar's own values, so it is wherever
      // the bar is mid-animation (`InProgressOutlineMarks`); the marks lie over
      // one another, unstacked.
      if let current {
        let isRead = selectedStart == current.start
        let opacity = isDimmed(current.start) ? 0.35 : 1
        BarMark(
          x: .value("Period", current.start, unit: grain.component),
          y: .value(Self.barValueLabel, current.value),
          stacking: .unstacked
        )
        .foregroundStyle(ink.opacity(InProgressOutline.fillOpacity))
        .cornerRadius(barCornerRadius)
        .opacity(isRead ? 0 : opacity)
        BarMark(
          x: .value("Period", current.start, unit: grain.component),
          y: .value(Self.barValueLabel, current.value),
          stacking: .unstacked
        )
        .foregroundStyle(solid)
        .cornerRadius(barCornerRadius)
        .opacity(isRead ? 1 : 0)
        InProgressOutlineMarks(
          x: .value("Period", current.start, unit: grain.component),
          yStart: .value(Self.barValueLabel, 0.0),
          yEnd: .value(Self.barValueLabel, current.value),
          color: ink,
          cornerRadius: barCornerRadius,
          opacity: isRead ? 0 : opacity,
          opacityAnimation: .smooth(duration: 0.22)
        )
      }

      // The line matches the bars' scale: per day over daily bars, the
      // window's weekly figure over weekly ones, the mean of the completed
      // months over monthly ones — a daily line under weekly bars would hug the
      // floor and read as meaningless (ADR-0028, ADR-0058, ADR-0059). Never dimmed, never
      // annotated relative to the selection — and no longer annotated at all:
      // its label is the header legend, where it reads at a glance instead of
      // colliding with the bars.
      if series == .drinks, let lineValue = averageLineValue(snapshot) {
        RuleMark(y: .value("Average", lineValue))
          .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
          .foregroundStyle(.secondaryInk)
      }
    }
    // Tap selects, drag scrubs; the value is the continuous x under the
    // finger, and the domain resolves it to the bar it lands on — a touch on
    // any part of a drawn bar, including a trailing bar's days after today.
    // Only opacity changes inside the plot — no annotation, no second rule,
    // no colour (invariant 10).
    .chartXSelection(value: selectionBinding)
    // A rail behind the bars and a hairline in front of them — the two marks
    // that say where the finger is. Neither encodes anything about the data,
    // which is why they are a selected state (design-system §2) rather than a
    // second colour role, and why no annotation, no second rule and no colour
    // on the bars themselves is needed (invariant 10). Their slide from bar
    // to bar is movement, so it is behind Reduce Motion like the readout's
    // 6pt offset: with it on they jump to the touched bar and only fade.
    .chartBackground { proxy in
      GeometryReader { geo in
        // Not while the tiles stand over the chart: on the design's boards a
        // column behind a tapped month read as a bar, a phantom one over a
        // month with nothing recorded (the corrected D, ADR-0069). The dimmed
        // bars and the tiles say which bar is read.
        if !showsTiles,
          let selection = snapshot.selection,
          let anchor = proxy.plotFrame,
          let slot = selectedBarSlot(selection, proxy: proxy) {
          let plot = geo[anchor]
          UnevenRoundedRectangle(
            topLeadingRadius: 9,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 9,
            style: .continuous
          )
          .fill(
            LinearGradient(
              colors: [
                Color.accentColor.opacity(colorScheme == .dark ? 0.22 : 0.14),
                Color.accentColor.opacity(colorScheme == .dark ? 0.04 : 0.03),
              ],
              startPoint: .top,
              endPoint: .bottom
            )
          )
          .frame(width: slot.width, height: plot.height)
          .position(x: plot.minX + slot.railCentre, y: plot.midY)
          .animation(reduceMotion ? nil : .smooth(duration: 0.16), value: selection.start)
        }
      }
      .allowsHitTesting(false)
    }
    .chartOverlay { proxy in
      GeometryReader { geo in
        if !showsTiles,
          let selection = snapshot.selection,
          let anchor = proxy.plotFrame,
          let slot = selectedBarSlot(selection, proxy: proxy),
          let barTop = proxy.position(forY: selection.standardDrinks) {
          let plot = geo[anchor]
          let height = max(0, barTop)
          Rectangle()
            .fill(
              LinearGradient(
                colors: [Color.accentColor.opacity(0), Color.accentColor.opacity(0.5)],
                startPoint: .top,
                endPoint: .bottom
              )
            )
            .frame(width: 1, height: height)
            .position(x: plot.minX + slot.centre, y: plot.minY + height / 2)
            .animation(reduceMotion ? nil : .smooth(duration: 0.16), value: selection.start)
        }
      }
      // Mandatory: without it the overlay's content intercepts the touch that
      // drives `chartXSelection`.
      .allowsHitTesting(false)
    }
    .chartYAxis {
      // Labels only, plus the zero rule. The zero baseline *is* a y-axis grid
      // line, so dropping the grid wholesale would leave the plot with no
      // floor at all — measured, not assumed.
      if series == .spending, let currencyCode = snapshot.spending?.currencyCode {
        // Spending's labels in its currency, whole amounts with no decimals
        // and fewer at the accessibility sizes, as on the spending card.
        AxisMarks(
          position: .leading,
          values: .automatic(desiredCount: dynamicTypeSize.isAccessibilitySize ? 2 : 4)
        ) { value in
          AxisValueLabel {
            if let amount = value.as(Double.self) {
              Text(verbatim: SpendingAxis.label(amount, currencyCode: currencyCode))
            }
          }
          .foregroundStyle(axisInk)
          if let raw = value.as(Double.self), raw == 0 { AxisGridLine() }
        }
      } else {
        AxisMarks(position: .leading) { value in
          AxisValueLabel().foregroundStyle(axisInk)
          if let raw = value.as(Double.self), raw == 0 { AxisGridLine() }
        }
      }
    }
    .chartXAxis {
      // Labels only. With the grid gone the dashed average is the single
      // reference behind the bars instead of one line among a dozen.
      //
      // Greedy: a label that would overlap the one before it is left out.
      // Nothing overlaps at the default text sizes, so nothing is left out
      // there. At accessibility-extra-large on a 440pt screen, Month's four
      // dates grew into one run ("Aug 30Sep 6Sep 13Sep 20") and greedy keeps
      // every other one; Week, Quarter and Year kept all of theirs.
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
    // No modifier here may be added for one series alone: wrapping the chart
    // in an `if` makes the switch between the tiles a different chart, which
    // SwiftUI cross-fades with the old one instead of moving the bars. Both
    // series draw a bar for every period, so the axis spans the range either
    // way.
    .frame(height: GlassTokens.Layout.chartHeight)
    // A tick as the selection crosses a bar, as the calendar drag does.
    // At the range's own grain, whatever the bars are cut into (ADR-0059): a
    // tick for every one of Year's 365 daily bars would buzz at the frame
    // rate, so a finer grain ticks where the range's own bars change, a week
    // at Quarter and a month at Year, as the default chart does.
    .sensoryFeedback(.selection, trigger: selectionTick(selectedStart))
    // One adjustable VoiceOver element — the CountStepper pattern, and the
    // year view's "twelve summaries, not 365 stops" applied to bars. Swipe
    // up and down step through the bars via the same selection sighted
    // users see, so the accessible path never depends on whether a
    // double-tap on a mark reaches the selection gesture.
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(series == .spending ? spendingChartLabel : Text(chartAccessibilityLabel))
    .accessibilityValue(series == .spending ? spokenSpendingSelection(snapshot) : spokenSelection(snapshot.selection))
    // Every drawn bar for VoiceOver's audio graph, as the spending card's
    // chart had before it moved here (Phase 3's review): the drinks' bars too,
    // since the graph stays attached whatever the series.
    .accessibilityChartDescriptor(audioGraph(snapshot, bars: bars))
    .accessibilityAdjustableAction { direction in step(direction) }
    .accessibilityAction(.escape) { clearSelection() }
    .accessibilityAction(named: Text("Clear selection")) { clearSelection() }
  }

  /// Month's four date labels, a week apart and counted back from today:
  /// today − 27, − 20, − 13 and − 6.
  ///
  /// A label is drawn from its tick to the right, so the last one needs room
  /// after it. `.stride(by: .day, count: 7)` counts forward from the range's
  /// first day, which puts its fifth label on yesterday, two bars from the end.
  /// In the renders Swift Charts drew a label whose middle fell inside the plot
  /// and left out one whose middle fell past it, so a drawn label can run half
  /// its width past the plot: on a 440pt screen that fifth label ran to the
  /// card's border (the plot ends at 403.6pt, "Sep 25" at 420.7pt, the border
  /// at 420), and on a 375pt screen it was left out. Counted back from today,
  /// the last label always has a week of bars after it. Quarter keeps its
  /// monthly stride and Year names every other month (`yearAxisDates`): a
  /// month's name is half as wide, so the most it can run past the plot is
  /// about 10pt, inside the card's padding.
  private var monthAxisDates: [Date] {
    let lastDay = calendar.startOfDay(for: today)
    return [-27, -20, -13, -6].compactMap {
      calendar.date(byAdding: .day, value: $0, to: lastDay)
    }
  }

  /// Year's six month labels, every other month from the range's first:
  /// the dates a two-month stride gave under monthly bars, named outright
  /// because under weekly bars the chart's domain begins with the week holding
  /// that 1st, a few days earlier, and the stride then counted from the next
  /// month and labelled Dec, Feb… where the monthly chart says Nov, Jan…
  /// (ADR-0059). Every grain names the same months.
  private var yearAxisDates: [Date] {
    let first = TrendRange.year.startDate(endingOn: today, calendar: calendar)
    return stride(from: 0, to: 12, by: 2).compactMap {
      calendar.date(byAdding: .month, value: $0, to: first)
    }
  }

  /// The selected bar's slot inside the plot, in the plot's own coordinates:
  /// the two edges of its bucket, and the centre between them.
  ///
  /// `position(forX:)` returns the position of that *instant*, and a bar is
  /// drawn centred on its bin — so the bucket's start alone lands half a bucket
  /// to the left of the bar it names (measured at 21.9 of a 44.1pt weekly
  /// pitch, which puts a rail almost entirely over the previous bar). The last
  /// bar has no adjacent start, so its trailing edge comes from the calendar.
  /// These are plot coordinates: callers add `plotFrame`'s minX, because the
  /// y-label gutter widens with the digits and is not a constant.
  ///
  /// The width is the slot's own, not the design's literal 26 points. That
  /// number was drawn against 13 weekly bars, where it is slightly *wider* than
  /// the 24.7pt pitch — the rail fills the slot, which is what makes it read as
  /// a column behind the bar. Fixed at 26 it would be narrower than a Week
  /// bar and read as a stripe inside one instead.
  ///
  /// The bar's end is its calendar unit's end, the next bar's start wherever
  /// there is one, and no walk of the range: at Year by day that walk was 365
  /// days on every frame of a scrub (ADR-0059). The rail keeps a 12pt floor so
  /// a bar about a point wide still shows where the finger is, clamped to the
  /// plot so the first and last bars' rails stay inside it; the centre, which
  /// the hairline reads, is the bar's own.
  private func selectedBarSlot(_ detail: PeriodDetail, proxy: ChartProxy) -> (centre: CGFloat, width: CGFloat, railCentre: CGFloat)? {
    guard let next = calendar.dateInterval(of: grain.component, for: detail.start)?.end,
      let leading = proxy.position(forX: detail.start),
      let trailing = proxy.position(forX: next)
    else { return nil }
    let centre = (leading + trailing) / 2
    let width = min(max(12, abs(trailing - leading)), proxy.plotSize.width)
    let railCentre = min(max(centre, width / 2), proxy.plotSize.width - width / 2)
    return (centre, width, railCentre)
  }

  /// The selection's tick key: the start of the range's own bar holding the
  /// selected one, so a finer grain ticks as often as the default chart does.
  private func selectionTick(_ start: Date?) -> Date? {
    start.flatMap { calendar.dateInterval(of: range.defaultGrain.component, for: $0)?.start ?? $0 }
  }

  // MARK: - Selection accessibility

  /// The selected bar, spoken: composed verbatim from parts that arrive
  /// localized (the IntensityCell precedent) — a locale date, the day-count
  /// caption, and either the amount phrase or the legend's description of a
  /// zero day.
  private func spokenSelection(_ selection: PeriodDetail?) -> Text {
    guard let selection else { return Text("No bar selected") }
    let title = PeriodDetailView.titleString(for: selection, calendar: calendar)
    let amount: String
    switch selection.dayRecord {
    case .alcoholFree?: amount = DayIntensity.alcoholFree.accessibilityDescription
    case .unlogged?: amount = DayIntensity.unlogged.accessibilityDescription
    case .drinks?, nil: amount = StandardDrink.amountPhrase(selection.standardDrinks, region: settings.effectiveRegion)
    }
    if selection.unit == .day, calendar.isDate(selection.start, inSameDayAs: today) {
      return Text("Today, \(title), \(amount)")
    }
    var parts = [title]
    if selection.unit != .day {
      let days = selection.summary.dayCount
      parts.append(days == 1 ? String(localized: "1 day") : String(localized: "\(days) days"))
    }
    parts.append(amount)
    return Text(verbatim: parts.joined(separator: ", "))
  }

  /// Swipe up (`.increment`) moves to the next bar in time, swipe down to the
  /// previous; from nothing selected, down lands on the newest bar and up on
  /// the oldest. Ends clamp, never wrap. Runs on an event, so deriving a
  /// snapshot here is one pass, not one per frame.
  private func step(_ direction: AccessibilityAdjustmentDirection) {
    let snapshot = snapshot()
    let forward = direction == .increment
    let next: Date?
    if let current = snapshot.selection?.start {
      next = TrendSummary.adjacentBucketStart(
        from: current, direction: forward ? 1 : -1, range: range, grain: grain, endingOn: today, calendar: calendar
      )
    } else if isBucketed {
      next = forward ? snapshot.buckets.first?.start : snapshot.buckets.last?.start
    } else {
      next = forward ? snapshot.totals.first?.date : snapshot.totals.last?.date
    }
    guard let next else { return }
    withAnimation(.smooth(duration: 0.22)) {
      selectedDate = next
      selectionIsHeld = true
    }
  }

  // LocalizedStringKey, not String: `Text(String)` is the *verbatim*
  // initializer, so a String-returning helper is invisible to the extractor
  // and never reaches the catalog. Returning the key type puts these literals
  // back in front of the translator (ADR-0020's step 2).
  private var chartTitle: LocalizedStringKey {
    switch range {
    case .week: "Last 7 days"
    case .month: "Last 30 days"
    case .quarter: "Last 13 weeks"
    case .year: "Last 12 months"
    }
  }

  /// The line named by its scale at every range, the bars' own: "Your daily
  /// average" over daily bars, Week's and Month's included, where it said
  /// "Your average" until the owner asked for one wording with Quarter and
  /// Year (ADR-0059).
  private var averageLineLabel: LocalizedStringKey {
    switch grain {
    case .day: "Your daily average"
    case .week: "Your weekly average"
    case .month: "Your monthly average"
    }
  }

  /// Whole phrases with the unit interpolated, so a translation controls
  /// word order rather than inheriting English's.
  private var chartAccessibilityLabel: LocalizedStringKey {
    switch grain {
    case .day: "\(unitNounPlural) per day"
    case .week: "\(unitNounPlural) per week"
    case .month: "\(unitNounPlural) per month"
    }
  }

  /// The bars' corners: the drawn 6 while a bar is wide enough to carry it,
  /// smaller as the grain packs more bars into the plot, so 88 or 365 daily
  /// bars read as bars rather than as a row of rounded ends.
  private var barCornerRadius: CGFloat {
    switch (range, grain) {
    case (.year, .day): return 1
    case (.quarter, .day), (.year, .week): return 2
    default: return 6
    }
  }

  // MARK: - Tiles and the chart's key (ADR-0069)

  /// The two tiles where the header was: the range's standard drinks and its
  /// spending, or the bar being read while a finger is on the chart, the
  /// picked one what the chart draws. Side by side, and stacked at the
  /// accessibility sizes, where two half-width figures would shrink to fit.
  private func tiles(_ snapshot: Snapshot, spending: SpendingChart) -> some View {
    let layout = dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: GlassTokens.Spacing.tight))
      : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
    return layout {
      drinksTile(snapshot)
      spendingTile(snapshot, spending: spending)
    }
    // The ring moves to the tile picked in its own short ease: the pick's
    // first update carries no animation, so the bars change colour at once
    // (`pick`).
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: chosenSeries)
  }

  /// The range's total and its span, or the bar read and its period. A day
  /// recorded as no alcohol prints its zero and says so; a day, or a bar,
  /// with nothing recorded prints a dash, never a zero (ADR-0028's owner
  /// ruling of 2026-09-05).
  private func drinksTile(_ snapshot: Snapshot) -> some View {
    let region = settings.effectiveRegion
    let figure: String?
    let caption: String
    let spoken: String
    if let selection = snapshot.selection {
      let period = TrendTileCaption.period(selection, isToday: isToday(selection), calendar: calendar)
      if case .alcoholFree? = selection.dayRecord {
        figure = StandardDrink.formatted(0)
        caption = String(localized: "Recorded as no alcohol")
        spoken = "\(period), \(DayIntensity.alcoholFree.accessibilityDescription)"
      } else if selection.summary.daysUnlogged == selection.summary.dayCount {
        figure = nil
        // The calendar legend's word, so a blank bar and a blank cell read the same.
        caption = String(localized: "Not logged")
        spoken = "\(period), \(DayIntensity.unlogged.accessibilityDescription)"
      } else {
        figure = StandardDrink.formatted(selection.standardDrinks)
        caption = period
        spoken = "\(StandardDrink.amountPhrase(selection.standardDrinks, region: region)), \(period)"
      }
    } else {
      // Over the range, which a window cut at the first record does not
      // change; the span says "Since Aug 12" while it is cut (ADR-0058).
      figure = StandardDrink.formatted(snapshot.sum)
      caption = spanString(snapshot.fold.window)
      spoken = "\(StandardDrink.amountPhrase(snapshot.sum, region: region)), \(caption)"
    }
    return TrendTile(
      title: unitTitle,
      value: figure,
      caption: Text(verbatim: caption),
      isSelected: pickedSeries == .drinks,
      spokenValue: Text(verbatim: spoken)
    ) { pick(.drinks) }
  }

  /// One currency's sum, the reader's own first, with "+" when another
  /// currency has spending too, never added in (ADR-0067; the calendar's
  /// rule); over the range from spending's first entry, or over the bar read.
  /// A dash and "Nothing recorded" where there is none, never $0.
  private func spendingTile(_ snapshot: Snapshot, spending: SpendingChart) -> some View {
    let figure: String?
    let caption: String
    let spoken: String
    if spending.isUnreadable {
      figure = nil
      caption = String(localized: "Couldn't be read")
      spoken = String(localized: "Spending couldn't be read.")
    } else if let selection = snapshot.selection {
      let period = TrendTileCaption.period(selection, isToday: isToday(selection), calendar: calendar)
      let amounts = periodAmounts(spending, at: selection.start)
      if let first = amounts.first {
        figure = SpendingMoney.text(first.amount, currencyCode: first.currencyCode) + (amounts.count > 1 ? "+" : "")
        caption = period
      } else {
        figure = nil
        caption = String(localized: "Nothing recorded")
      }
      spoken = "\(spokenAmounts(amounts)), \(period)"
    } else if let total = spending.figure {
      figure = total
      caption = spanString(spending.fold.window)
      spoken = "\(spending.spokenTotal ?? total), \(caption)"
    } else {
      figure = nil
      caption = String(localized: "Nothing recorded")
      spoken = caption
    }
    return TrendTile(
      title: Text("Spending"),
      value: figure,
      caption: Text(verbatim: caption),
      isSelected: pickedSeries == .spending,
      spokenValue: Text(verbatim: spoken)
    ) { pick(.spending) }
  }

  /// A bar's sums, one per currency with something recorded, the tile's
  /// currency first.
  private func periodAmounts(_ spending: SpendingChart, at start: Date) -> [(currencyCode: String, amount: Decimal)] {
    var amounts: [(currencyCode: String, amount: Decimal)] = []
    if let code = spending.currencyCode, let total = spending.bar(at: start)?.total {
      amounts.append((code, total))
    }
    return amounts + (spending.others[start] ?? [])
  }

  /// "$24 and £10", or "Nothing recorded".
  private func spokenAmounts(_ amounts: [(currencyCode: String, amount: Decimal)]) -> String {
    guard !amounts.isEmpty else { return String(localized: "Nothing recorded") }
    return amounts
      .map { SpendingMoney.text($0.amount, currencyCode: $0.currencyCode) }
      .formatted(.list(type: .and))
  }

  /// The tile picked takes its ring and the bars their colour at once, then
  /// the chart eases in and out of the other series, each bar moving up or
  /// down to its new height, the outlined one with it (the owner's ask of
  /// 2026-12-17). Swift Charts does not animate a mark's colour: inside the
  /// move it kept the old one and changed it at the end, so the colour goes
  /// first, in an update of its own, and the heights follow in the next.
  /// Movement, so under Reduce Motion the chart switches at once, as it does
  /// for the range picker.
  private func pick(_ picked: TrendSeries) {
    guard chosenSeries != picked else { return }
    chosenSeries = picked
    guard !reduceMotion else {
      drawnSeries = picked
      return
    }
    // A frame later, when the colour has been drawn. An animation's completion
    // came half a second late or more, which read as the chart not answering.
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(20))
      withAnimation(.easeInOut(duration: 0.35)) { drawnSeries = chosenSeries }
    }
  }

  private func isToday(_ selection: PeriodDetail) -> Bool {
    selection.unit == .day && calendar.isDate(selection.start, inSameDayAs: today)
  }

  /// The drinks tile's title: the region's unit, as the chart counts it.
  private var unitTitle: Text {
    switch settings.effectiveRegion {
    case .unitedKingdom: Text("Units")
    case .unitedStates, .australia: Text("Standard drinks")
    }
  }

  /// The span a range's figure covers, as the comparisons' headers name it
  /// (`PopulationReferenceCopy.spanTitle`), as a string for the tiles.
  private func spanString(_ window: TrendWindow) -> String {
    if let since = window.sinceText { return String(localized: "Since \(since)") }
    switch window.range {
    case .week: return String(localized: "Last 7 days")
    case .month: return String(localized: "Last 30 days")
    case .quarter: return String(localized: "Last 13 weeks")
    case .year: return String(localized: "Last 12 months")
    }
  }

  /// What the chart's marks mean, under it while the tiles stand over it:
  /// for spending, why a bar is missing; the bar in progress; the average,
  /// the drinks' dashed line or spending's sentence; and the scrub's tip.
  /// The grain menu sits at the trailing end of the first line, beside the
  /// average it changes (ADR-0059's rule, the legend having moved here).
  private func chartKey(_ snapshot: Snapshot, spending: SpendingChart) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      if series == .spending {
        if spending.isUnreadable {
          keyLine(Text("Spending couldn't be read."))
        } else if spending.currencyCode == nil {
          keyLine(Text(SpendingTrendsSection.noSpending(in: spending.fold.window)))
        } else if spending.bars.contains(where: { $0.total == nil }) {
          keyLine(Text(noBarCaption))
        }
        if spending.hasInProgressBar(at: snapshot.inProgressStart) {
          inProgressKey(color: .secondaryInk)
        }
        if let average = spending.average {
          keyLine(averageSentence(average))
        }
      } else {
        if hasInProgressBar(snapshot) {
          inProgressKey(color: .accentColor)
        }
        if let line = averageLineValue(snapshot) {
          averageLegend(line)
        }
      }
      // The header's tip, which went with the header: the one place a sighted
      // reader learns the scrub exists.
      keyLine(Text("Tip: drag across the bars to see what each one holds"))
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.trailing, grainMenuReserve)
    .overlay(alignment: .topTrailing) {
      if offersGrainMenu {
        grainMenu
          .offset(
            x: (grainTargetSide - grainGlyphSize) / 2,
            y: (keyLineHeight - grainTargetSide) / 2
          )
      }
    }
  }

  private func keyLine(_ text: Text) -> some View {
    text
      .font(.caption2)
      .foregroundStyle(.secondaryInk)
      .fixedSize(horizontal: false, vertical: true)
  }

  /// The outline's key, its swatch drawn as the bar is: "December is still in
  /// progress.", "This week…" or "Today…", by the bars' grain.
  private func inProgressKey(color: Color) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      InProgressSwatch(color: color)
      keyLine(inProgressText)
    }
    .accessibilityElement(children: .combine)
  }

  private var inProgressText: Text {
    switch grain {
    case .day: Text("Today is still in progress.")
    case .week: Text("This week is still in progress.")
    case .month: Text("\(today.formatted(.dateTime.month(.wide))) is still in progress.")
    }
  }

  /// Whether the drinks' bar in progress has a value, which is when it is
  /// drawn and so when the key names it: the last bar, which holds today.
  private func hasInProgressBar(_ snapshot: Snapshot) -> Bool {
    guard let start = snapshot.inProgressStart else { return false }
    if isBucketed {
      guard let last = snapshot.buckets.last else { return false }
      return last.start == start && last.standardDrinks > 0
    }
    guard let last = snapshot.totals.last else { return false }
    return last.date == start && last.standardDrinks > 0
  }

  /// "Average $152.25 a month, from 8 months with spending.": the finished
  /// bars with something recorded, never the one in progress, never a bar
  /// with nothing (ADR-0069). A sentence, never a line across the bars, which
  /// on money could read as a limit (ADR-0066).
  private func averageSentence(_ average: SpendingAverage) -> Text {
    let shown = average.shown(digits: CurrencyDigits.digits(for: average.currencyCode) ?? 2)
    let amount = SpendingMoney.text(shown, currencyCode: average.currencyCode)
    switch grain {
    case .day: return Text("Average \(amount) a day, from \(average.periodCount) days with spending.")
    case .week: return Text("Average \(amount) a week, from \(average.periodCount) weeks with spending.")
    case .month: return Text("Average \(amount) a month, from \(average.periodCount) months with spending.")
    }
  }

  private var noBarCaption: LocalizedStringKey {
    switch grain {
    case .day: "No bar: nothing recorded that day."
    case .week: "No bar: nothing recorded that week."
    case .month: "No bar: nothing recorded that month."
    }
  }

  private var spendingChartLabel: Text {
    switch grain {
    case .day: Text("Spending by day")
    case .week: Text("Spending by week")
    case .month: Text("Spending by month")
    }
  }

  /// The bar read, spoken: its period, then every currency's sum or
  /// "Nothing recorded".
  private func spokenSpendingSelection(_ snapshot: Snapshot) -> Text {
    guard let selection = snapshot.selection, let spending = snapshot.spending else {
      return Text("No bar selected")
    }
    let title = PeriodDetailView.titleString(for: selection, calendar: calendar)
    return Text(verbatim: "\(title), \(spokenAmounts(periodAmounts(spending, at: selection.start)))")
  }

  /// The chart's audio graph, whichever series it draws: every spending bar
  /// with something recorded in the tile's currency, or every drinks bar.
  /// With nothing recorded the spending graph has no points, as the chart has
  /// no bars.
  private func audioGraph(_ snapshot: Snapshot, bars: [ChartBar]) -> BarChartDescriptor {
    let format: Date.FormatStyle = grain == .month ? .dateTime.month(.wide) : .dateTime.month(.abbreviated).day()
    if series == .spending, let spending = snapshot.spending {
      let title: String
      switch grain {
      case .day: title = String(localized: "Spending by day")
      case .week: title = String(localized: "Spending by week")
      case .month: title = String(localized: "Spending by month")
      }
      let code = spending.currencyCode ?? Locale.current.currency?.identifier ?? "USD"
      return .spending(
        title: title,
        points: spending.currencyCode == nil ? [] : spending.bars.compactMap { bar in
          bar.total.map { (period: bar.start.formatted(format), value: Self.double($0)) }
        },
        currencyCode: code
      )
    }
    let title: String
    switch grain {
    case .day: title = String(localized: "\(unitNounPlural) per day")
    case .week: title = String(localized: "\(unitNounPlural) per week")
    case .month: title = String(localized: "\(unitNounPlural) per month")
    }
    let valueTitle: String
    switch settings.effectiveRegion {
    case .unitedKingdom: valueTitle = String(localized: "Units")
    case .unitedStates, .australia: valueTitle = String(localized: "Standard drinks")
    }
    return BarChartDescriptor(
      title: title,
      valueTitle: valueTitle,
      points: bars.map { (period: $0.start.formatted(format), value: $0.value) }
    ) { value in
      StandardDrink.formatted(value)
    }
  }

  /// One bar of the chart, whichever series it draws: the period it covers
  /// and its height.
  private struct ChartBar {
    let start: Date
    let value: Double
  }

  /// The y value's name inside the chart. Never shown or spoken: the chart is
  /// one VoiceOver element with its own label and audio graph. One name for
  /// both series, so a switch between the tiles reads as the same bars moving.
  private static let barValueLabel: String = "Value"

  /// The bars the chart draws: one for every period of the range, in both
  /// series, so switching between the tiles moves each bar up or down to its
  /// new height rather than swapping one chart for another. A period with no
  /// spending in the tile's currency gets a bar of no height, which draws
  /// nothing: a bar with nothing recorded is still never drawn as zero
  /// (ADR-0066), and the axis still spans the range, as the drinks' does.
  private func chartBars(_ snapshot: Snapshot) -> [ChartBar] {
    let periods: [ChartBar] = isBucketed
      ? snapshot.buckets.map { ChartBar(start: $0.start, value: $0.standardDrinks) }
      : snapshot.totals.map { ChartBar(start: $0.date, value: $0.standardDrinks) }
    guard series == .spending, let spending = snapshot.spending else { return periods }
    var totals: [Date: Decimal] = [:]
    for bar in spending.bars {
      if let total = bar.total { totals[bar.start] = total }
    }
    return periods.map { ChartBar(start: $0.start, value: totals[$0.start].map(Self.double) ?? 0) }
  }

  private static func double(_ value: Decimal) -> Double {
    NSDecimalNumber(decimal: value).doubleValue
  }

  // MARK: - Summary cards

  private func summaryCards(_ snapshot: Snapshot) -> some View {
    VStack(spacing: GlassTokens.Spacing.regular) {
      HStack(spacing: GlassTokens.Spacing.regular) {
        // The range's total is the drinks tile's while Track spending is on
        // (ADR-0069, the owner's answer of 2026-12-16).
        if !showsTiles {
          StatCard(
            value: StandardDrink.formatted(snapshot.sum),
            label: sumLabel(snapshot.fold.window)
          )
        }
        // Over the window: a day before the first record is not a day
        // without a drink (ADR-0058).
        StatCard(
          value: StandardDrink.formatted(snapshot.fold.dailyAverage),
          label: "per day on average"
        )
      }

      // No progress bar here, deliberately.
      //
      // It used to carry one, filling as the count rose toward the whole period.
      // A bar that fills has a full state, a full state is a target, and a target
      // for "days you didn't drink" is a goal — which is the thing this app says
      // in its own About screen that it doesn't do. The count says everything the
      // bar said, without implying a direction to move in.
      //
      // "No drinks logged", not "nothing logged": `daysWithoutDrinks` counts
      // every zero-total day, markers included, and once the block above can
      // say "Recorded as no alcohol" for such a day the old label
      // contradicted it on one screen. The new one is literally what is
      // counted (ADR-0028).
      SUCard(model: .glass) {
        VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
          Text("Days with no drinks logged")
            .font(GlassTokens.Typography.cardLabel)
            .foregroundStyle(.secondaryInk)

          // Both counts over the window (ADR-0058): while the log is younger
          // than the range, the days before its first record are in neither.
          Text("\(snapshot.fold.daysWithoutDrinks) of \(snapshot.fold.window.dayCount)")
            .font(GlassTokens.Typography.cardValue)
            .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
      }

      // ADR-0033. Counted from the record and not from silence: only days
      // explicitly recorded as having no alcohol extend it, so the figure rises
      // when the user logs more, never when they stop. It takes the shape of
      // the card above rather than a StatCard so the two figures about days
      // without drinks read as a pair — and it names the statistic ("longest
      // run") with no verb that praises it and no comparison to another window.
      SUCard(model: .glass) {
        VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
          Text("Longest run with none")
            .font(GlassTokens.Typography.cardLabel)
            .foregroundStyle(.secondaryInk)

          runFigure(snapshot.longestAlcoholFreeRun)
            .font(GlassTokens.Typography.cardValue)
            .foregroundStyle(.primary)
            .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
      }
    }
  }

  /// "9 days", or "None recorded" at zero — never a bare 0, which would read as
  /// a run of length nothing rather than as an absence of records. A user who
  /// marks no days sees the second, and that is the honest reading: the figure
  /// counts what was recorded (ADR-0033).
  private func runFigure(_ run: Int) -> Text {
    switch run {
    case 0: Text("None recorded")
    case 1: Text("1 day")
    default: Text("\(run) days")
    }
  }

  /// The window the total covers, in `chartTitle`'s words, lowercased to read
  /// under the figure. Week and Month are the trailing 7 and 30 days
  /// (`TrendRange.startDate`), not the calendar's week or month. These labels
  /// once said "this week" and "this month", and at Month that put a total
  /// reaching back into the previous month beside the calendar's card for the
  /// month, which counts from the 1st.
  ///
  /// While the log is younger than the range it reads "since Aug 12", the
  /// comparisons' own date (ADR-0058): the figure is the same either way, but
  /// the cards around it divide by those days, and this is the one label on the
  /// range's cards that says so.
  private func sumLabel(_ window: TrendWindow) -> LocalizedStringKey {
    if let since = window.sinceText {
      return "since \(since)"
    }
    switch window.range {
    case .week: return "last 7 days"
    case .month: return "last 30 days"
    case .quarter: return "last 13 weeks"
    case .year: return "last 12 months"
    }
  }

  private var unitNounPlural: String {
    settings.effectiveRegion.unitNamePlural
  }
}

/// A single KPI figure. Neutral by construction: a number and a noun, no verdict.
private struct StatCard: View {
  let value: String
  let label: LocalizedStringKey

  var body: some View {
    SUCard(model: .glass) {
      VStack(alignment: .leading, spacing: 2) {
        Text(value)
          .font(GlassTokens.Typography.cardValue)
          .foregroundStyle(.primary)
        Text(label)
          .font(GlassTokens.Typography.cardLabel)
          .foregroundStyle(.secondaryInk)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
  }
}

/// The parts of a Trends render that do not depend on the selection: the bars,
/// the window's fold, the range's own figures and the line. Derived once per
/// change of their inputs rather than on every body pass, because the body
/// runs on every frame of a scrub and a scrub across Year's daily bars crosses
/// 365 of them (ADR-0059); the inputs compare in far less time than the fold
/// takes. `HealthPairingModel`'s request memo is the precedent. Not observed:
/// refreshing it during a body pass changes nothing the view watches.
@MainActor
private final class TrendsChartCache {
  struct Inputs: Equatable {
    let range: TrendRange
    let grain: TrendGrain
    let today: Date
    let drinks: [LoggedDrink]
    let markedDays: Set<Date>
    let firstRecord: Date?
    let region: Region
    let calendar: Calendar
  }

  struct Parts {
    let totals: [DayTotal]
    let buckets: [PeriodTotal]
    let fold: TrendWindowFold
    let rangeSummary: RecentSummary
    let longestAlcoholFreeRun: Int
    let averageLine: Double?
    let inProgressStart: Date?
  }

  private var derived: (inputs: Inputs, parts: Parts)?

  func parts(for inputs: Inputs) -> Parts {
    if let derived, derived.inputs == inputs { return derived.parts }
    let totals = TrendSummary.dailyTotals(
      range: inputs.range, endingOn: inputs.today, drinks: inputs.drinks,
      region: inputs.region, calendar: inputs.calendar
    )
    // One classification of the range's days, folded for the header, the
    // longest run and the window, so none of them can disagree about what a
    // day is.
    let rangeDays = TrendSummary.rangeDays(
      range: inputs.range, endingOn: inputs.today, drinks: inputs.drinks,
      alcoholFreeDays: inputs.markedDays, region: inputs.region, calendar: inputs.calendar
    )
    let window = TrendSummary.trendWindow(
      range: inputs.range, endingOn: inputs.today, firstRecord: inputs.firstRecord,
      calendar: inputs.calendar
    )
    let fold = TrendSummary.windowFold(of: rangeDays, in: window, calendar: inputs.calendar)
    let parts = Parts(
      totals: totals,
      buckets: TrendSummary.bucketed(totals, by: inputs.grain.component, calendar: inputs.calendar),
      fold: fold,
      rangeSummary: TrendSummary.summary(of: rangeDays),
      longestAlcoholFreeRun: TrendSummary.longestAlcoholFreeRun(of: rangeDays),
      averageLine: fold.averageLine(grain: inputs.grain, calendar: inputs.calendar),
      inProgressStart: TrendSummary.inProgressStart(
        range: inputs.range, grain: inputs.grain, endingOn: inputs.today, calendar: inputs.calendar
      )
    )
    derived = (inputs, parts)
    return parts
  }
}
