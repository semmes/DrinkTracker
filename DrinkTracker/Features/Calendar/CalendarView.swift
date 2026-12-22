import DrinkTrackerCore
import SwiftData
import SwiftUI

/// The calendar: a month, the pattern over weeks and the way to record a day
/// you missed, or that month's year, the shape of twelve months at once.
///
/// Complements Trends rather than duplicating it: the chart answers "how much", the
/// calendar answers "which days". Neither frames an answer as good or bad.
///
/// One switch heads the page (ADR-0064), the way the range picker heads
/// Trends, and everything under it covers what it chose: the grid, the card's
/// four figures and the Share control, which sends exactly the period on
/// screen (ADR-0027).
struct CalendarView: View {
  @Environment(AppSettings.self) private var settings
  @Environment(HealthKitService.self) private var health
  @Environment(\.modelContext) private var context
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.scenePhase) private var scenePhase

  @Query(sort: \DrinkEntry.loggedAt, order: .reverse) private var allEntries: [DrinkEntry]
  @Query private var alcoholFreeDays: [AlcoholFreeDay]
  /// Every spending entry, for the Month and Year cards' "Spending recorded"
  /// line while Track spending is on (ADR-0066).
  @Query private var spendingEntries: [SpendingEntry]

  /// The month shown, and in Year the month whose year is shown: one anchor,
  /// so paging a year and switching back lands on that month in the year just
  /// read (`CalendarNavigation`).
  @State private var visibleMonth: Date = Calendar.current.startOfDay(for: Date())

  /// Which page the switch shows (ADR-0064). Not stored, and back to Month
  /// whenever the tab is left: Month is where days are edited, and a switch
  /// that remembered Year would put that one tap further away on the visit
  /// that wanted it (the owner's "starts on Month each visit", the reset
  /// Trends' grain menu uses, ADR-0059).
  @State private var period: CalendarPeriod = .month

  /// Start of the current calendar day, refreshed on the day-change
  /// notification and on every foregrounding (TodayView's `dayChanged`
  /// pattern). The summary path reads this, never `Date()`, so a card headed
  /// "through today" survives an app left suspended across midnight instead
  /// of keeping yesterday's count until something else re-renders.
  @State private var today: Date = Calendar.current.startOfDay(for: Date())
  @State private var selectedDay: SelectedDay?
  @State private var editingDraft: DrinkDraft?
  @State private var deletion = DeletionCoordinator()
  /// A spending entry removed in the day sheet, recoverable after it closes.
  @State private var spendingRemoval = SpendingRemoval()

  /// The tail of the day sheet's ± operations. Each new one awaits the previous,
  /// so mutations run strictly in order and each resolves its target from the
  /// store at execution time — two minus taps remove two drinks even when the
  /// first is still mid-write, and a minus queued behind a plus removes the drink
  /// that plus created (ADR-0013).
  @State private var counterOps: Task<Void, Never>?

  /// Drag-to-select: the run under the finger, which stays highlighted when it
  /// lifts while the action bar offers what to do with it (Tallyist prototype
  /// handoff).
  @State private var daySelection = DaySelection()
  /// Whether a finger is making a run. A gesture's own state goes back however
  /// the gesture ends, and `onEnded` is not called for one the system takes
  /// away, so this is what ends that run.
  @GestureState private var isSelecting = false
  @State private var bulkSelection: BulkSelection?

  /// Measured width of the grid area, for reserving the grid's height.
  @State private var gridWidth: CGFloat = 0

  /// The grid bleeds this far past the screen margin on each side — cells grow
  /// from ~45pt to ~49pt on a 402pt device while every other element keeps the
  /// 20pt margin (prototype handoff, change 1).
  private let gridBleed: CGFloat = 10

  private var calendar: Calendar { .current }

  var body: some View {
    let isUnreadable = isLogUnreadable
    // The month and the run picked on it, built once for everything in this
    // pass that draws from them (`MonthPageData`).
    let month = isUnreadable || period != .month ? nil : monthPageData
    let selectedDays = month?.selected ?? []

    ZStack(alignment: .bottom) {
      if isUnreadable {
        UnreadableLogView()
      } else {
        // The year's months and figures, built once for both panes when the
        // page is split (`yearPage(_:part:)`).
        let year = period == .year ? yearPageData : nil

        // The grid beside its figures on a window wider than tall — iPhone Duo
        // open or half open, iPad in landscape — where the month drawn across
        // the whole width grew cells past 110pt and no longer fitted, and a
        // half-open Duo's fold ran down its middle column (ADR-0065). In a
        // tall window, every iPhone included, the page is the one scroll it
        // always was.
        SideBySidePage { isSideBySide in
          pageScroll(month: month, year: year, includesFigures: !isSideBySide)
        } secondary: {
          figuresScroll(month: month, year: year)
        }
      }

      // Neither bar over a log that could not be read: each writes to days
      // this screen can no longer say anything about.
      if !isUnreadable {
        VStack(spacing: GlassTokens.Spacing.tight) {
          // The undo bar also renders inside the day sheet; here it covers the
          // window after the sheet closes, so a removal stays recoverable.
          if selectedDay == nil, let drink = deletion.recentlyDeleted {
            UndoDeleteBar(drink: drink) {
              Task { await deletion.undo(using: store) }
            }
            .padding(.bottom, GlassTokens.Spacing.tight)
          }
          if selectedDay == nil, let removed = spendingRemoval.recentlyRemoved {
            UndoSpendingBar(removed: removed) {
              spendingRemoval.undo(using: DrinkRepository(context: context))
            }
            .screenMargin()
            .padding(.bottom, GlassTokens.Spacing.tight)
          }
          if !selectedDays.isEmpty {
            selectionBar(for: selectedDays)
              .transition(.move(edge: .bottom).combined(with: .opacity))
          }
        }
      }
    }
    .animation(.easeOut(duration: 0.3), value: selectedDays.isEmpty)
    .animation(.smooth(duration: 0.25), value: deletion.recentlyDeleted)
    .animation(.smooth(duration: 0.25), value: spendingRemoval.recentlyRemoved)
    // The bar's visibility also flips with sheet presentation; without this value
    // the dismiss-then-appear pops in unanimated.
    .animation(.smooth(duration: 0.25), value: selectedDay)
    .onChange(of: isSelecting) { _, isDown in
      if !isDown { daySelection.cancelDrag() }
    }
    .onDisappear {
      daySelection.clear()
      period = .month
    }
    // The day sheet and the bulk sheet are drawn from this view's queries —
    // the day's rows and count, which days are recorded, the seed — so once a
    // read fails they show a record nobody read, and their controls act on
    // it. A ＋ that then saved would leave the sheet's count where it was,
    // inviting the second tap Today refuses to offer. Both close, and the
    // parked run goes with them; an edit sheet stays, since what it shows is
    // the reader's own draft.
    .onChange(of: isUnreadable) { _, unreadable in
      guard unreadable else { return }
      selectedDay = nil
      bulkSelection = nil
      daySelection.clear()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { today = calendar.startOfDay(for: Date()) }
    }
    .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
      today = calendar.startOfDay(for: Date())
    }
    .navigationTitle("Calendar")
    .tabRootTitle()
    // No toolbar since ADR-0064: Share is a labelled control under each
    // page's card, and the year is the switch's second page rather than a
    // pushed screen behind a toolbar button (ADR-0040's Year button).
    .sheet(item: $selectedDay) { selection in
      DayLogSheet(
        day: selection.date,
        existingDrinks: drinks(on: selection.date),
        isMarkedAlcoholFree: markedDays.contains(calendar.startOfDay(for: selection.date)),
        markerIsFromHealth: healthMarkedDays.contains(calendar.startOfDay(for: selection.date)),
        seed: seedDrink(for: selection.date),
        deletion: deletion,
        spendingRemoval: spendingRemoval,
        onAddDrink: { addOneDrink(on: selection.date) },
        onAddStandardDrink: { addStandardDrink(on: selection.date) },
        onRemoveMostRecent: { removeMostRecent(on: selection.date) },
        onRemoveDrink: removeDrink,
        onUndoDelete: { Task { await deletion.undo(using: store) } },
        onMarkAlcoholFree: { store.markAlcoholFree(selection.date) },
        onClearAlcoholFree: { store.unmarkAlcoholFree(selection.date) },
        onEditDrink: { drink in
          selectedDay = nil
          editingDraft = DrinkDraft(editing: drink)
        }
      )
    }
    .sheet(item: $editingDraft) { draft in
      DrinkDetailSheet(draft: draft, showsTimeControl: true) { _ in
        editingDraft = nil
      } onCancel: {
        editingDraft = nil
      }
    }
    .sheet(item: $bulkSelection) { selection in
      BulkFillSheet(
        days: selection.days,
        seed: bulkFillSeed,
        onApply: { count, dates in
          bulkFill(count, on: dates)
          daySelection.clear()
        }
      )
    }
  }

  // MARK: - Data

  private var store: DrinkStore {
    DrinkStore(context: context, health: health)
  }

  /// Whether either of the log's queries last failed to read — as distinct
  /// from a log with nothing in it, which is what a failed first fetch looks
  /// like here: every day blank, and every one offered to bulk fill.
  ///
  /// The values are read first, and the order is load-bearing: a query
  /// fetches when its value is read, and `fetchError` read before that
  /// answers for the fetch before (TodayView's `isTodayUnreadable`).
  private var isLogUnreadable: Bool {
    _ = allEntries
    _ = alcoholFreeDays
    return _allEntries.fetchError != nil || _alcoholFreeDays.fetchError != nil
  }

  private var markedDays: Set<Date> {
    let calendar = calendar
    return Set(alcoholFreeDays.map { $0.start(in: calendar) })
  }

  /// The subset another app's Health zero put there (ADR-0025). The grid
  /// paints them like any marked day; only the day sheet tells them apart.
  private var healthMarkedDays: Set<Date> {
    let calendar = calendar
    return Set(alcoholFreeDays.filter(\.isImportedFromHealth).map { $0.start(in: calendar) })
  }

  private var totalsByDay: [Date: Double] {
    TrendSummary.totalsByDay(
      allEntries.loggedDrinks,
      region: settings.effectiveRegion,
      calendar: calendar
    )
  }

  /// What the Month page draws. Built once per render and handed to everything
  /// that draws from it, as the year's is, because `totalsByDay` reads the whole
  /// log. When it was a property each of the grid's cells read it again: with
  /// 3,000 drinks logged, one step of a drag held the main thread for more than
  /// a second.
  private struct MonthPageData {
    let grid: MonthGrid
    /// The run the action bar shows and acts on: the one under the finger while
    /// it is down, the one it left after.
    let selected: [CalendarDay]
    let selectedDates: Set<Date>
    let daySpending: [Date: CalendarDaySpending]?
  }

  private var monthPageData: MonthPageData {
    let grid = TrendSummary.monthGrid(
      containing: visibleMonth,
      totalsByDay: totalsByDay,
      alcoholFreeDays: markedDays,
      calendar: calendar
    )
    let selected = daySelection.days(in: grid, through: Date())
    return MonthPageData(
      grid: grid,
      selected: selected,
      selectedDates: Set(selected.map(\.date)),
      daySpending: daySpending(in: grid)
    )
  }

  /// The card covers the month the grid shows (ADR-0026, ADR-0064): whole once
  /// past, the 1st through today while in progress. The fold is the core
  /// package's, the same one the share image calls, so the card, the grid
  /// above it and the picture Share sends cannot disagree; the region is read
  /// at display time (invariant 3). The rolling 30 days it once defaulted to
  /// are Trends' Month range.
  private func monthSummary(of grid: MonthGrid) -> RecentSummary {
    TrendSummary.monthSummary(grid, through: today, calendar: calendar)
  }

  /// The spending over a card's own days, for its "Spending recorded" line:
  /// empty while Track spending is off, nil when spending could not be read.
  private func spending(on days: [CalendarDay]) -> [SpendingTotal]? {
    guard settings.tracksSpending else { return [] }
    let entries = spendingEntries
    guard _spendingEntries.fetchError == nil else { return nil }
    return SpendingSummary.totals(
      of: spendingRecords(entries, within: days), on: Set(days.map(\.date)), calendar: calendar)
  }

  /// The entries dated within `days` (the page's own days, in order), as
  /// records. Filtered first on the stored ISO date, a string compare, so a
  /// pass of the page, each step of a press and drag on the grid included,
  /// builds a record and a day key only for its own days' entries, not for
  /// the whole log (the review of 2026-12-14). Every entry the filter drops is
  /// one the totals would drop by its day.
  private func spendingRecords(_ entries: [SpendingEntry], within days: [CalendarDay]) -> [SpendingRecord] {
    guard let first = days.first.flatMap({ CalendarDate(containing: $0.date, calendar: calendar) }),
      let last = days.last.flatMap({ CalendarDate(containing: $0.date, calendar: calendar) })
    else { return [] }
    let from = first.isoString
    let through = last.isoString
    return entries.compactMap { entry in
      entry.date >= from && entry.date <= through ? entry.record : nil
    }
  }

  /// Each day's spending, for the figure under its date, keyed by the grid's
  /// own days: empty while Track spending is off, nil when spending could not
  /// be read, when the grid draws no figure and the card says it couldn't be
  /// read. The month's every day, like its shades, not only those through
  /// today.
  private func daySpending(in grid: MonthGrid) -> [Date: CalendarDaySpending]? {
    guard settings.tracksSpending else { return [:] }
    let entries = spendingEntries
    guard _spendingEntries.fetchError == nil else { return nil }
    let days = grid.days
    return SpendingSummary.dailyTotals(
      of: spendingRecords(entries, within: days), on: Set(days.map(\.date)), calendar: calendar
    ).compactMapValues(CalendarDaySpending.init)
  }

  /// The year Year shows: the anchor month's. An interval, never the year's
  /// number, which under the Japanese calendar counts within an era
  /// (`CalendarYear`).
  private var shownYear: CalendarYear {
    CalendarYear(containing: visibleMonth, calendar: calendar)
  }

  /// What a calendar log will look like on `day` — and it has to be *what the
  /// ＋ will actually write*, because the day sheet describes it to the user
  /// before they tap (ADR-0023).
  ///
  /// Under the standard-drink seed the memory is day-scoped (ADR-0023
  /// revision): the day's own most recently described drink, else one
  /// standard drink — the same rule `DrinkDraft.quickCount` applies, read
  /// from the same entries. Under the usual-drink seed, the type logged most
  /// often at its last-logged size, falling back to that type's defaults.
  private func seedDrink(for day: Date) -> LoggedDrink? {
    if settings.counterSeed == .standardDrink {
      if let template = DrinkDraft.dayTemplate(
        on: day, in: drinks(on: day), calendar: calendar
      ), !template.isTypeUnspecified {
        return template
      }
      return .standardDrink(in: settings.effectiveRegion)
    }
    let drinks = allEntries.loggedDrinks
    guard let type = TrendSummary.mostLoggedType(in: drinks) else { return nil }
    // The write's rule exactly (`DrinkDraft.quickCount`, ADR-0022): a newest
    // row with no size to repeat is not what ＋ will log, so the caption must
    // not describe it either. Without the check the day sheet said "0oz at
    // 0%" while ＋ wrote the type's defaults.
    if let recent = TrendSummary.mostRecentDrink(ofType: type, in: drinks), recent.isRepeatable {
      return recent
    }
    return DrinkDraft(type: type).makeLoggedDrink(region: settings.effectiveRegion)
  }

  /// The bulk-fill caption's seed. Bulk fill only ever writes to blank days
  /// (ADR-0011), and a blank day has no described drink to follow — so under
  /// the standard-drink seed this is always the standard drink itself.
  private var bulkFillSeed: LoggedDrink? {
    if settings.counterSeed == .standardDrink {
      return .standardDrink(in: settings.effectiveRegion)
    }
    return seedDrink(for: Date())
  }

  private func drinks(on day: Date) -> [LoggedDrink] {
    allEntries.loggedDrinks
      .filter { calendar.isDate($0.loggedAt, inSameDayAs: day) }
      .sorted { $0.loggedAt > $1.loggedAt }
  }

  /// Chains a ± operation behind whatever is already running (see `counterOps`).
  private func enqueueCounterOp(_ op: @escaping @MainActor () async -> Void) {
    let previous = counterOps
    counterOps = Task { @MainActor in
      await previous?.value
      await op()
    }
  }

  /// The day sheet's plus: one drink, seeded by the shared `quickCount` rule.
  ///
  /// The timestamp comes from `TrendSummary.backfillTimestamp`: `now` when the day
  /// is today (Today's own contract), otherwise noon-or-later so the new drink is
  /// always the day's most recent — which is what makes plus-then-minus lossless.
  /// State is read inside the op, after any pending write has committed, never
  /// from the tap-time query snapshot.
  private func addOneDrink(on day: Date) {
    let store = store
    let calendar = calendar
    let region = settings.effectiveRegion
    let seed = settings.counterSeed
    enqueueCounterOp {
      // The counter's one seed rule (ADR-0042), dated into the day shown. A
      // day or a history that cannot be read logs nothing rather than a
      // guessed drink or a guessed time (ADR-0042's and ADR-0004's 2026-09-16
      // amendments); the count does not move.
      let drink: LoggedDrink
      do {
        let stamp = try store.repository.backfillTimestampOrThrow(on: day, calendar: calendar)
        drink = try store.repository.nextQuickDrink(
          seed: seed, region: region, at: stamp, calendar: calendar
        )
      } catch {
        Diagnostics.appendTimeline("day sheet ＋ not saved — history unreadable: \(error)")
        return
      }
      _ = try? await store.save(drink)
    }
  }

  /// The day sheet's way back to standard drinks (ADR-0023 revision): one
  /// untyped standard drink, dated this day, which as the day's newest entry
  /// is what ＋ repeats from here on. Same timestamp rule as the plus.
  private func addStandardDrink(on day: Date) {
    let store = store
    let calendar = calendar
    let region = settings.effectiveRegion
    enqueueCounterOp {
      let stamp: Date
      do {
        stamp = try store.repository.backfillTimestampOrThrow(on: day, calendar: calendar)
      } catch {
        Diagnostics.appendTimeline("day sheet standard drink not saved — day unreadable: \(error)")
        return
      }
      let drink = DrinkDraft.standardDrink(region: region, at: stamp)
        .makeLoggedDrink(region: region)
      _ = try? await store.save(drink)
    }
  }

  /// The day sheet's minus: removes that day's most recent entry through the same
  /// path as a swipe-delete, so the Health sample is retired and undo appears.
  /// The victim is fetched fresh inside the op — after the previous ± has fully
  /// committed — so rapid taps each remove a different drink.
  private func removeMostRecent(on day: Date) {
    let store = store
    let calendar = calendar
    let deletion = deletion
    enqueueCounterOp {
      // Same skip as Today's minus: imported Health entries are read-only
      // mirrors, so the victim is the day's newest drink the app owns (ADR-0014).
      let drinks: [LoggedDrink]
      do {
        drinks = try store.repository.drinksOrThrow(on: day, calendar: calendar)
      } catch {
        Diagnostics.appendTimeline("day sheet − not saved — day unreadable: \(error)")
        return
      }
      guard let recent = drinks.first(where: { !$0.isImportedFromHealth }) else { return }
      await deletion.delete(recent, using: store)
    }
  }

  /// The day sheet's swipe: removes that drink by the swipe-delete's path,
  /// chained behind any ± still writing, as the minus is.
  private func removeDrink(_ drink: LoggedDrink) {
    let store = store
    let deletion = deletion
    enqueueCounterOp {
      await deletion.delete(drink, using: store)
    }
  }

  /// One answer, applied to every date the bulk sheet decided to write.
  ///
  /// The sheet has already dropped days with any record — but it read them
  /// from this view's query, which hands back no rows when its first fetch
  /// fails, so the repository checks each day again as it writes:
  /// `markAlcoholFree` refuses a day with entries, and `bulkFillDrinks` skips
  /// a day with any record, both through reads that throw. Seeding is read
  /// once before the loop, from the store rather than the query (ADR-0011's
  /// 2026-09-16 amendment): "the same value" on every day means the same
  /// drink, not a seed that drifts as the loop's own writes change what's most
  /// recent — and not the beer at beer's defaults an empty query seeds under
  /// the usual-drink setting.
  private func bulkFill(_ count: Int, on dates: [Date]) {
    if count == 0 {
      for date in dates { store.markAlcoholFree(date) }
      return
    }
    let region = settings.effectiveRegion
    let seed = settings.counterSeed
    let store = store
    let calendar = calendar
    Task {
      do {
        let history = try store.repository.historyOrThrow()
        for date in dates {
          let drinks = try store.repository.bulkFillDrinks(
            count, on: date, from: history, seed: seed, region: region, calendar: calendar
          )
          // One drink at a time, not `store.save(_ drinks:)`: that form
          // reports a partial batch as success, which here moved on to the
          // next day and left this one short in silence.
          for drink in drinks {
            try await store.save(drink)
          }
        }
      } catch {
        // The days before this one are written, the rest are not, and this
        // one may hold fewer than asked — a record now, so a second fill
        // skips it; the day sheet is the way to finish it.
        Diagnostics.appendTimeline("bulk fill stopped: \(error)")
      }
    }
  }

  // MARK: - Header

  private var monthHeader: some View {
    HStack {
      Button {
        shiftMonth(by: -1)
      } label: {
        Image(systemName: "chevron.left")
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .accessibilityLabel("Previous month")

      Spacer()

      Text(visibleMonth.formatted(.dateTime.month(.wide).year()))
        .font(GlassTokens.Typography.sheetTitle)
        .contentTransition(.numericText())

      Spacer()

      Button {
        shiftMonth(by: 1)
      } label: {
        Image(systemName: "chevron.right")
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .accessibilityLabel("Next month")
      .disabled(isShowingCurrentMonth)
      .opacity(isShowingCurrentMonth ? 0.3 : 1)
    }
    .buttonStyle(.plain)
    .foregroundStyle(Color.accentColor)
  }

  /// There is nothing to see in the future, and a calendar that scrolls into it
  /// invites logging drinks that haven't happened.
  private var isShowingCurrentMonth: Bool {
    CalendarNavigation.isCurrentMonth(visibleMonth, today: today, calendar: calendar)
  }

  private func shiftMonth(by months: Int) {
    // A selection is a run of days in the visible month; the bar acting on days
    // that scrolled out of sight would be an invisible write.
    daySelection.clear()
    withAnimation(.snappy(duration: 0.2)) {
      visibleMonth = CalendarNavigation.month(
        visibleMonth, shiftedBy: months, today: today, calendar: calendar
      )
    }
  }

  /// Year's arrows: the same month a year away, never past today's month.
  private func shiftYear(by years: Int) {
    withAnimation(.snappy(duration: 0.2)) {
      visibleMonth = CalendarNavigation.month(
        visibleMonth, shiftedByYears: years, today: today, calendar: calendar
      )
    }
  }

  /// A month tapped in Year opens in Month.
  private func openMonth(_ month: Date) {
    visibleMonth = month
    withAnimation(.smooth(duration: 0.25)) { period = .month }
  }

  private var weekdayHeader: some View {
    HStack(spacing: 0) {
      // Identity is the column position, not the letter: very-short weekday
      // symbols repeat ("S", "T"), and `id: \.self` over them made SwiftUI log
      // duplicate-ID warnings with undefined-results semantics.
      ForEach(Array(orderedWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
        Text(symbol)
          .font(.caption.weight(.medium))
          .foregroundStyle(.secondaryInk)
          .frame(maxWidth: .infinity)
      }
    }
    .accessibilityHidden(true)
  }

  /// Rotated to the locale's first weekday, so the labels line up with the grid's
  /// own leading blanks.
  private var orderedWeekdaySymbols: [String] {
    let symbols = calendar.veryShortStandaloneWeekdaySymbols
    let offset = calendar.firstWeekday - 1
    return Array(symbols[offset...] + symbols[..<offset])
  }

  // MARK: - Grid

  /// The month's days, each with its shade, and, while Track spending is on,
  /// the day's spending under its date.
  private func monthGrid(_ month: MonthPageData) -> some View {
    let grid = month.grid
    let spending = month.daySpending ?? [:]
    return GeometryReader { proxy in
      let spacing: CGFloat = 6
      let side = (proxy.size.width - spacing * 6) / 7

      LazyVGrid(
        columns: Array(repeating: GridItem(.fixed(side), spacing: spacing), count: 7),
        spacing: spacing
      ) {
        ForEach(0..<grid.leadingBlanks, id: \.self) { _ in
          Color.clear.frame(width: side, height: side)
        }
        ForEach(grid.days) { day in
          IntensityCell(
            day: day,
            side: side,
            isToday: calendar.isDateInToday(day.date),
            isSelected: month.selectedDates.contains(day.date),
            region: settings.effectiveRegion,
            spending: spending[day.date]
          )
          .onTapGesture {
            guard day.date <= Date() else { return }
            selectedDay = SelectedDay(date: day.date)
          }
          .opacity(day.date > Date() ? 0.3 : 1)
        }
      }
      .coordinateSpace(.named("monthGrid"))
      .gesture(dragSelectGesture(on: grid, side: side, spacing: spacing))
      // A tick as the selection grows or shrinks a cell, so the finger can feel
      // the extent without the eye leaving the far end of the run.
      .sensoryFeedback(.selection, trigger: daySelection.current)
    }
    .onGeometryChange(for: CGFloat.self) { proxy in
      proxy.size.width
    } action: { width in
      gridWidth = width
    }
    .frame(height: gridHeight(of: grid))
  }

  // MARK: - The switch and its pages

  /// Where `scrollTo` puts a new page: the top of the page's scroll content.
  private static let pageTop = "calendarPageTop"

  /// Month or Year (ADR-0064), in the range picker's shape: a native segmented
  /// control on plain glass, 8pt padding inside `Radius.control`. Native
  /// rather than a drawn control for the reasons ADR-0026 gave on this same
  /// spot, VoiceOver's traits, catalog titles and Dynamic Type. "Period", the
  /// Picker's title, is its VoiceOver label; the segmented style hides it.
  private var periodPicker: some View {
    Picker("Period", selection: periodBinding) {
      Text("Month").tag(CalendarPeriod.month)
      Text("Year").tag(CalendarPeriod.year)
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

  /// A switch drops a parked run of days, which belongs to the month grid the
  /// new page no longer shows: the bar acting on days out of sight would be an
  /// invisible write, the reason a month change drops it too.
  private var periodBinding: Binding<CalendarPeriod> {
    Binding {
      period
    } set: { newValue in
      daySelection.clear()
      withAnimation(.smooth(duration: 0.25)) { period = newValue }
    }
  }

  /// The page's one scroll: the switch, then the period's grid, and — unless
  /// they have the pane beside it (ADR-0065) — its card and Share, and an
  /// ended year's comparison, beneath.
  private func pageScroll(month: MonthPageData?, year: YearPageData?, includesFigures: Bool) -> some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(spacing: GlassTokens.Spacing.section) {
          periodPicker
          switch period {
          case .month:
            if let month {
              monthPage(month, includesCard: includesFigures)
            }
          case .year:
            if let year {
              yearPage(year, part: includesFigures ? .whole : .months)
            }
          }
        }
        .screenMargin()
        .padding(.vertical, GlassTokens.Spacing.section)
        // On the padded stack, so the scroll lands on the page's own top
        // and not 24pt into it.
        .id(Self.pageTop)
      }
      // A switch, or a tapped month in Year, starts the new page at its
      // top: the year runs a screen and a half, and opening December from
      // the bottom of it would otherwise land below December's grid.
      .onChange(of: period) { _, _ in
        proxy.scrollTo(Self.pageTop, anchor: .top)
      }
    }
  }

  /// The pane beside the grid on a wide window (ADR-0065): the period's card
  /// and Share, and an ended year's comparison. A new period starts it at its
  /// top, as the switch starts the page beside it.
  private func figuresScroll(month: MonthPageData?, year: YearPageData?) -> some View {
    ScrollView {
      VStack(spacing: GlassTokens.Spacing.section) {
        switch period {
        case .month:
          if let month {
            monthCard(month.grid)
          }
        case .year:
          if let year {
            yearPage(year, part: .figures)
          }
        }
      }
      .screenMargin()
      .padding(.vertical, GlassTokens.Spacing.section)
    }
    .id(period)
  }

  /// Month: the grid, its legend and tip, then — unless it has the pane beside
  /// the grid — the card and Share.
  @ViewBuilder
  private func monthPage(_ month: MonthPageData, includesCard: Bool) -> some View {
    monthHeader
    weekdayHeader
      .padding(.horizontal, -gridBleed)
    monthGrid(month)
      .padding(.horizontal, -gridBleed)
    IntensityLegend()
    if settings.tracksSpending, let daySpending = month.daySpending,
       daySpending.values.contains(where: \.hasOtherCurrencies) {
      otherCurrencyKey
    }
    selectionHint
    if includesCard {
      monthCard(month.grid)
    }
  }

  /// The month's figures and the control that sends them, as one block: a
  /// 12pt gap inside, the 24pt section gap outside, so Share visibly belongs
  /// to the card it sits under.
  private func monthCard(_ grid: MonthGrid) -> some View {
    let summary = monthSummary(of: grid)
    return VStack(spacing: GlassTokens.Spacing.regular) {
      RecentSummaryCard(
        summary: summary,
        region: settings.effectiveRegion,
        // "Clipped" is read off the data, not off the calendar: on the last
        // day of a month nothing was cut short and the plain name shows.
        heading: .month(grid.month, isClipped: summary.dayCount < grid.days.count),
        spending: spending(on: grid.days(through: today, calendar: calendar))
      )
      monthShareLink(grid)
    }
  }

  /// Share the month (1.2 spec, Feature D; ADR-0027): user-initiated, every
  /// time — this control is the feature's only entrance, labelled with the
  /// month it sends since ADR-0064 moved it out of the toolbar. The image
  /// renders at share time from the visible month's data; nothing is
  /// persisted and nothing is recorded about whether or where it went. Not
  /// drawn over a log that cannot be read: the whole page is the unreadable
  /// state then, so no blank month nobody read can be sent.
  private func monthShareLink(_ grid: MonthGrid) -> some View {
    let name = grid.month.formatted(.dateTime.month(.wide).year())
    return ShareLink(
      item: MonthShareImage(
        grid: grid,
        region: settings.effectiveRegion,
        colorScheme: colorScheme,
        calendar: calendar
      ),
      preview: SharePreview(name)
    ) {
      CalendarShareLabel(name: name)
    }
    .calendarShareControl()
  }

  /// What the Year page draws: the anchor's twelve months and the year's
  /// figures, built from the totals the month already reads, only while Year
  /// is shown, and once per render for whichever panes show them.
  private struct YearPageData {
    let grids: [MonthGrid]
    let summary: RecentSummary
    let spending: [SpendingTotal]?
  }

  private var yearPageData: YearPageData {
    let grids = TrendSummary.yearGrids(
      shownYear,
      totalsByDay: totalsByDay,
      alcoholFreeDays: markedDays,
      calendar: calendar
    )
    return YearPageData(
      grids: grids,
      summary: TrendSummary.yearSummary(grids, through: today, calendar: calendar),
      spending: spending(on: grids.flatMap { $0.days(through: today, calendar: calendar) })
    )
  }

  /// Year (`CalendarYearContent`): all of it in a tall window, or one of its
  /// two halves in each pane of a wide one (ADR-0065).
  private func yearPage(_ data: YearPageData, part: CalendarYearContent.Part) -> some View {
    CalendarYearContent(
      year: shownYear,
      grids: data.grids,
      summary: data.summary,
      spending: data.spending,
      today: today,
      isCurrentYear: CalendarNavigation.isCurrentYear(visibleMonth, today: today, calendar: calendar),
      onPreviousYear: { shiftYear(by: -1) },
      onNextYear: { shiftYear(by: 1) },
      onOpenMonth: { month in openMonth(month) },
      part: part
    )
  }

  /// Discoverability for a gesture with no visible affordance. One quiet line —
  /// the tap path works without ever reading it. Quiet by its size, not its
  /// ink: tertiary measured 1.72:1 on the screen's white and 2.23:1 on its
  /// black, too faint for the one place the drag is explained, so it takes
  /// secondary like Trends' tip (design-system §2, 2026-09-26). After "Tip: "
  /// its sentence is the one on the website's home page and in the App Store
  /// description, so the three say one thing (copy review, 2026-09-26).
  private var selectionHint: some View {
    Text("Tip: Press and drag across the calendar to fill several days at once.")
      .font(.caption2)
      .foregroundStyle(.secondaryInk)
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// What a "+" after a day's figure means, under the legend while Track
  /// spending is on, and only in a month with a day spent in two currencies
  /// (ADR-0067). The figure itself needs no key: the owner removed the line
  /// that explained it on 2026-12-16, since the figure under a date reads on
  /// its own.
  private var otherCurrencyKey: some View {
    Text("A + means spending in another currency too.")
      .font(.caption)
      .foregroundStyle(.secondaryInk)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  // MARK: - Drag selection

  /// Long-press first, so the drag doesn't fight the scroll view: a pan scrolls,
  /// a still quarter-second claims the gesture for selection. The drag then takes
  /// zero further movement to start, because the press point itself is the anchor.
  private func dragSelectGesture(on grid: MonthGrid, side: CGFloat, spacing: CGFloat) -> some Gesture {
    func index(at point: CGPoint) -> Int? {
      dayIndex(at: point, on: grid, side: side, spacing: spacing)
    }
    return LongPressGesture(minimumDuration: 0.25)
      .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("monthGrid")))
      .updating($isSelecting) { value, isSelecting, _ in
        if case .second(true, _) = value { isSelecting = true }
      }
      .onChanged { value in
        guard case .second(true, let drag?) = value else { return }
        daySelection.drag(from: index(at: drag.startLocation), to: index(at: drag.location))
      }
      .onEnded { _ in
        daySelection.release(in: grid, through: Date())
      }
  }

  // MARK: - Selection action bar

  /// Bottom-pinned bar from the prototype handoff, carrying PR #12's two-way
  /// semantics: the common answer ("no drinks") is one tap, the counted answer
  /// opens the existing bulk sheet. Appears as soon as a drag selects a day,
  /// live count while the finger moves, and stays up after release until acted
  /// on or dismissed.
  private func selectionBar(for days: [CalendarDay]) -> some View {
    // Days a bulk action can actually write to (ADR-0011).
    let fillableCount = days.count { !$0.hasEntries && !$0.isMarkedAlcoholFree }
    return VStack(spacing: GlassTokens.Spacing.regular) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(days.count == 1 ? "1 day selected" : "\(days.count) days selected")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
            .contentTransition(.numericText(value: Double(days.count)))
            .animation(.snappy, value: days.count)
          Text(
            fillableCount == 0
              ? "Every selected day already has a record"
              : "Days that already have a record are kept"
          )
          .font(.caption)
          .foregroundStyle(.secondaryInk)
        }
        Spacer()
        Button {
          daySelection.clear()
        } label: {
          Image(systemName: "xmark")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondaryInk)
            .frame(width: 32, height: 32)
            .background(Circle().fill(Color.primary.opacity(0.06)))
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clear selection")
      }

      HStack(spacing: GlassTokens.Spacing.tight) {
        Button {
          guard !daySelection.isEmpty else { return }
          bulkSelection = BulkSelection(days: days)
        } label: {
          Text("Log drinks…")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 40)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .glassSurface(cornerRadius: GlassTokens.Radius.control, interactive: true)

        Button { markNoDrinks(on: days) } label: {
          Text("Mark no drinks")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 40)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background(
          // AccentFill, not accentColor: white label on a fill — review R2.
          RoundedRectangle(cornerRadius: GlassTokens.Radius.control, style: .continuous)
            .fill(Color("AccentFill"))
        )
      }
      .disabled(fillableCount == 0)
      .opacity(fillableCount == 0 ? 0.4 : 1)
    }
    .padding(GlassTokens.Spacing.cardPadding)
    .glassSurface(cornerRadius: GlassTokens.Radius.pill)
    .padding(.horizontal, GlassTokens.Spacing.cardPadding)
    .padding(.bottom, GlassTokens.Spacing.section)
  }

  /// The bar's one-tap answer. Same rule as the sheet: only days with no record
  /// in either direction are touched, and the repository's own guard backstops
  /// even that (ADR-0011).
  private func markNoDrinks(on days: [CalendarDay]) {
    guard !daySelection.isEmpty else { return }
    for day in days where !day.hasEntries && !day.isMarkedAlcoholFree {
      store.markAlcoholFree(day.date)
    }
    daySelection.clear()
  }

  /// Point → (row, column) → day index, using the same `side` and `spacing` the
  /// grid was laid out with. The arithmetic that decides which day that is lives
  /// in `MonthGrid.dayIndex(row:column:)`, where it has tests.
  private func dayIndex(at point: CGPoint, on grid: MonthGrid, side: CGFloat, spacing: CGFloat) -> Int? {
    guard point.x >= 0, point.y >= 0 else { return nil }
    let column = Int(point.x / (side + spacing))
    let row = Int(point.y / (side + spacing))
    return grid.dayIndex(row: row, column: column)
  }

  private func gridHeight(of grid: MonthGrid) -> CGFloat {
    let rows = ceil(Double(grid.leadingBlanks + grid.days.count) / 7.0)
    let spacing: CGFloat = 6
    // Cells are square and sized off the width, so the height has to be reserved
    // ahead of layout. Computed from the measured width — the same formula the
    // grid itself uses — because the old hardcoded 52pt bound stopped covering
    // the widest iPhones once the grid gained its 10pt bleed. First layout pass
    // (width not yet measured) falls back to the old bound.
    let side = gridWidth > 0 ? (gridWidth - spacing * 6) / 7 : 52
    return CGFloat(rows) * side + CGFloat(max(0, rows - 1)) * spacing
  }
}

// MARK: - The switch

/// The calendar's two pages (ADR-0064): the month shown, or its year.
enum CalendarPeriod: Hashable {
  case month
  case year
}

// MARK: - Sheet presentation

/// Wraps the tapped date for `.sheet(item:)`.
///
/// A retroactive `Identifiable` on `Date` would be the shorter route and the wrong
/// one: it is a conformance on a type this app doesn't own, visible everywhere it
/// imports Foundation, to satisfy one sheet.
struct SelectedDay: Identifiable, Hashable {
  let date: Date
  var id: TimeInterval { date.timeIntervalSince1970 }
}

/// Wraps a drag-selected run of days for `.sheet(item:)`, same reasoning as above.
struct BulkSelection: Identifiable, Hashable {
  /// Chronological, past days only — filtered before the sheet is presented.
  let days: [CalendarDay]
  var id: Date { days.first?.date ?? .distantPast }
}
