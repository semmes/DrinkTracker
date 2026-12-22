import ComponentsKit
import DrinkTrackerCore
import SwiftData
import SwiftUI

/// Records a past day from the calendar: how many drinks, or none at all.
///
/// This is a *backfill* surface, not the fast path. Today's logging stays one tap
/// through `TodayView`'s counter; this exists for the evening you didn't log at the
/// time, and for saying out loud that a day had nothing in it.
///
/// **The counter is the day's log, same as Today's (ADR-0013).** Plus logs a seeded
/// drink dated this day the moment it is tapped; minus removes the day's most recent
/// entry through the same path as a swipe-delete, undo bar included. The number can
/// never disagree with the list above because they are the same data.
///
/// Deliberately coarser than `DrinkDetailSheet`: a count, not a size and a strength.
/// Reconstructing exact volumes days later is guesswork, and asking for precision
/// the user doesn't have produces worse data than asking for the number they do
/// remember. Anything logged here stays individually editable afterwards.
///
/// **Zero is a statement, not a resting value.** An empty day shows "Record no
/// alcohol" below the counter — the marker stays an explicit claim, and minus-to-zero
/// deliberately does not make it (deleting your last entry says nothing about
/// abstinence, same rule as Today).
struct DayLogSheet: View {
  let day: Date
  let existingDrinks: [LoggedDrink]
  let isMarkedAlcoholFree: Bool
  /// True when another app's Health zero put the marker there (ADR-0025). The
  /// sheet then says so and offers no remove control.
  let markerIsFromHealth: Bool
  /// Type and defaults seeded from what's usually logged.
  let seed: LoggedDrink?
  /// Owned by the calendar so an undo stays available after this sheet closes.
  let deletion: DeletionCoordinator
  /// The same for a spending entry removed here (Phase 3's review).
  let spendingRemoval: SpendingRemoval

  var onAddDrink: () -> Void
  /// The way back to plain standard drinks after this day has a described
  /// drink for ＋ to follow (ADR-0023 revision) — records one, dated this day.
  var onAddStandardDrink: () -> Void
  var onRemoveMostRecent: () -> Void
  /// A drink's swipe: removes that drink, by the same path as minus, so the
  /// presenter chains it with the counter and the undo bar appears.
  var onRemoveDrink: (LoggedDrink) -> Void
  var onUndoDelete: () -> Void
  var onMarkAlcoholFree: () -> Void
  var onClearAlcoholFree: () -> Void
  var onEditDrink: (LoggedDrink) -> Void
  /// Opens full height, scrolled to the day's spending: Today's "Spent today"
  /// line opens the sheet for what is under that heading, which at the medium
  /// detent sat below the fold (rendered on the iPhone 17 Pro simulator).
  var opensAtSpending = false
  /// Off when what ＋ logs could not be read: the caption would describe a
  /// drink ＋ will not log, since a failed read logs nothing (Today's sheet
  /// under the usual-drink seed).
  var showsSeedCaption = true

  @Environment(AppSettings.self) private var settings
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      ScrollViewReader { proxy in
        ScrollView {
          // Counter first, list second: the sheet opens to change the day, so the
          // controls sit where the thumb already is and the record reads below.
          VStack(alignment: .leading, spacing: GlassTokens.Spacing.section) {
            counterSection
            if existingDrinks.isEmpty {
              zeroState
            } else {
              loggedSection
            }
            // The day's spending, after its drinks (the design's day sheet,
            // 2026-12-13), only while Track spending is on.
            if settings.tracksSpending {
              SpendingDaySection(day: day, removal: spendingRemoval)
                .id(Self.spendingAnchor)
            }
          }
          .screenMargin()
          .padding(.vertical, GlassTokens.Spacing.section)
        }
        // The rows' swipes, the drinks' and the spending's, which outside a
        // List take effect only in a scroll view marked as their container.
        .rowSwipesContainer()
        .onAppear {
          if opensAtSpending, settings.tracksSpending {
            proxy.scrollTo(Self.spendingAnchor, anchor: .top)
          }
        }
      }
      .navigationTitle(day.formatted(.dateTime.weekday(.wide).month().day()))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Done") { dismiss() }
        }
      }
      .safeAreaInset(edge: .bottom) {
        // Gated to this sheet's own day: the coordinator is calendar-scoped, and
        // a bar for another day's removal would read as a failed undo here.
        if let drink = deletion.recentlyDeleted,
           Calendar.current.isDate(drink.loggedAt, inSameDayAs: day) {
          UndoDeleteBar(drink: drink, onUndo: onUndoDelete)
            .padding(.bottom, GlassTokens.Spacing.tight)
        }
      }
      .animation(.smooth(duration: 0.25), value: deletion.recentlyDeleted)
    }
    .presentationDetents(opensAtSpending ? [.large] : [.medium, .large])
  }

  private static let spendingAnchor = "spending"

  // MARK: - Counter

  private var counterSection: some View {
    VStack(spacing: GlassTokens.Spacing.regular) {
      // The stepper below carries the accessible name; reading the label too
      // would announce it twice back-to-back.
      SectionLabel("Drinks")
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)

      // Upper bound keeps one tap of headroom past the count, so the thirteenth
      // drink of a heavy night is still recordable (12 is a soft floor, not a cap).
      CountStepper(
        value: liveCount,
        range: 0...max(12, existingDrinks.count + 1),
        style: .prominent,
        unitLabel: "Drinks on this day"
      )

      // The precise figure, one line down — same demotion as Today's counter.
      if total > 0 {
        Text(verbatim: StandardDrink.liveEstimate(total, region: settings.effectiveRegion))
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
          // Its own element in this stack, so the label is what VoiceOver
          // speaks — "Approximately 2.6 standard drinks" rather than the "≈"
          // symbol, which has no reading. Composed verbatim because the
          // package already translated it (same as `DrinkDetailSheet`).
          .accessibilityLabel(
            Text(verbatim: StandardDrink.accessibleEstimate(total, region: settings.effectiveRegion))
          )
      }

      if showsSeedCaption {
        CounterSeedCaption(seed: seed, includesMinus: !existingDrinks.isEmpty)
          .font(.caption)
          .foregroundStyle(.secondaryInk)
          .multilineTextAlignment(.center)
          .frame(maxWidth: .infinity)
          .fixedSize(horizontal: false, vertical: true)
          .animation(nil, value: existingDrinks.count)
      }

      // Same control as Today's, for the same reason: while ＋ follows a
      // described drink, the alternative is one tap away and the caption
      // above says which drink ＋ would log (ADR-0023 revision).
      if settings.counterSeed == .standardDrink, let seed, !seed.isTypeUnspecified {
        Button("Record a standard drink instead") {
          onAddStandardDrink()
        }
        .font(.footnote)
        .frame(maxWidth: .infinity)
      }
    }
  }

  /// The counter's binding writes straight to the log, exactly as on Today: an
  /// increment logs a seeded drink dated this day, a decrement removes the day's
  /// most recent entry. The getter re-reads what the calendar's query passed in,
  /// so there is no separate counter state to fall out of sync.
  private var liveCount: Binding<Int> {
    Binding(
      get: { existingDrinks.count },
      set: { newValue in
        let current = existingDrinks.count
        if newValue > current {
          onAddDrink()
        } else if newValue < current {
          onRemoveMostRecent()
        }
      }
    )
  }

  private var total: Double {
    existingDrinks.reduce(0) { $0 + $1.standardDrinks(in: settings.effectiveRegion) }
  }

  // MARK: - The empty day

  /// Factual in both directions. "Record no alcohol" states what happened; it
  /// doesn't congratulate anyone for it.
  @ViewBuilder
  private var zeroState: some View {
    if isMarkedAlcoholFree {
      markedState
    } else {
      SUButton(model: .primary("Record no alcohol")) {
        onMarkAlcoholFree()
      }
    }
  }

  private var markedState: some View {
    VStack(spacing: GlassTokens.Spacing.tight) {
      Label("Recorded as no alcohol", image: DrinkType.Symbol.alcoholFree)
        .font(.subheadline)
        .foregroundStyle(.secondaryInk)
      if markerIsFromHealth {
        // Another app's record, mirrored. Read-only here for the reason an
        // imported drink is (ADR-0014): HealthKit will not let this app
        // delete that sample, so a removal could never propagate. Change it
        // where it was recorded — or log a drink, which clears it.
        Text("From Apple Health")
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
      } else {
        Button("Remove that record") {
          onClearAlcoholFree()
        }
        .font(.footnote)
      }
    }
    .frame(maxWidth: .infinity)
  }

  // MARK: - Already has entries

  /// Today's rows, not History's (owner's review, 2026-09-09): this sheet is
  /// Today for another day (ADR-0013), and its rows should say what Today's
  /// say — an untyped drink invites the tap with "Tap to say what it was",
  /// the trailing pair is the time and a chevron, and the per-entry figure
  /// stays in the spoken label. The day's total is already printed above the
  /// list, twice, which is the argument `TodayDrinkRow` was built on.
  private var loggedSection: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      SectionLabel("Logged that day")
      VStack(spacing: GlassTokens.Spacing.tight) {
        ForEach(existingDrinks) { drink in
          // Imported Health entries are read-only (ADR-0014); only the app's
          // own entries open the editor. No chevron and no button trait on
          // a row nothing opens, and no swipe: removing one would reach
          // `health.retireSample` on another app's sample.
          if drink.isImportedFromHealth {
            TodayDrinkRow(drink: drink, region: settings.effectiveRegion, isTappable: false)
          } else {
            Button {
              onEditDrink(drink)
            } label: {
              TodayDrinkRow(drink: drink, region: settings.effectiveRegion)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            // Today's swipes, in Today's words (the owner, 2026-12-17, once the
            // spending rows below swiped): they swipe here because this sheet's
            // scroll view is their container (`rowSwipesContainer`), and the
            // removal's Undo is the bar at the bottom of the sheet.
            .swipeActions(edge: .trailing) {
              Button(role: .destructive) {
                onRemoveDrink(drink)
              } label: {
                Label("Remove", systemImage: "trash")
              }
            }
            .swipeActions(edge: .leading) {
              Button {
                onEditDrink(drink)
              } label: {
                // Adoption's word for a drink with nothing recorded to
                // correct, as on Today (ADR-0016, ADR-0023).
                drink.isTypeUnspecified
                  ? Label("Add details", systemImage: "square.and.pencil")
                  : Label("Edit", systemImage: "pencil")
              }
              .tint(.accentColor)
            }
            // VoiceOver reads the swipes as the row's actions. Where rows
            // outside a List cannot swipe (`RowSwipes`) the row offers the same
            // two itself, never both; written in the reverse of the order
            // VoiceOver gives them (`SpendingDaySection` has why).
            .accessibilityActions {
              if !RowSwipes.workOutsideLists {
                Button("Remove") {
                  onRemoveDrink(drink)
                }
                if drink.isTypeUnspecified {
                  Button("Add details") {
                    onEditDrink(drink)
                  }
                } else {
                  Button("Edit") {
                    onEditDrink(drink)
                  }
                }
              }
            }
          }
        }
      }
      // Rebuilt from the data after a removal that wrote nothing, whose swipe
      // had already slid its row away (`DeletionCoordinator.failedRemovals`).
      .id(deletion.failedRemovals)
    }
  }
}
