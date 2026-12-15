import DrinkTrackerCore
import SwiftData
import SwiftUI

/// Every logged drink, grouped by day.
///
/// This is where a mistake gets corrected: swipe to remove, tap to edit, or add a
/// drink you forgot at the time it actually happened. Deleting is undoable for a
/// few seconds, because "I tapped the wrong thing" applies to deleting too.
struct HistoryView: View {
  @Environment(AppSettings.self) private var settings
  @Environment(HealthKitService.self) private var health
  @Environment(\.modelContext) private var context

  @Query(sort: \DrinkEntry.loggedAt, order: .reverse) private var entries: [DrinkEntry]
  /// Every spending entry, newest day first and newest recorded first within
  /// it (ADR-0066), shown among each day's drinks while Track spending is on.
  @Query(sort: [
    SortDescriptor(\SpendingEntry.date, order: .reverse),
    SortDescriptor(\SpendingEntry.recordedAt, order: .reverse),
  ])
  private var spendingEntries: [SpendingEntry]

  @State private var draft: DrinkDraft?
  @State private var adopting: LoggedDrink?
  @State private var deletion = DeletionCoordinator()
  @State private var spendingRequest: SpendingSheetRequest?
  @State private var spendingRemoval = SpendingRemoval()

  private var groups: [DayGroup] {
    TrendSummary.groupedByDay(entries.loggedDrinks)
  }

  /// One day of History: its drinks, if it has any, then its spending (the
  /// design's History, rows among the drinks, picked 2026-12-13). A day with
  /// spending and no drinks is a day too; its heading prints no drink figure,
  /// since no drinks logged is not none drunk.
  private struct HistoryDay: Identifiable {
    let day: Date
    let drinks: DayGroup?
    let spending: [SpendingRecord]
    var id: Date { day }
  }

  private var days: [HistoryDay] {
    let drinkGroups = groups
    guard settings.tracksSpending else {
      return drinkGroups.map { HistoryDay(day: $0.day, drinks: $0, spending: []) }
    }
    let calendar = Calendar.current
    var spendingByDay: [Date: [SpendingRecord]] = [:]
    for record in spendingEntries.compactMap(\.record) {
      guard let key = record.date.dayKey(in: calendar) else { continue }
      spendingByDay[key, default: []].append(record)
    }
    var byDay: [Date: HistoryDay] = [:]
    for group in drinkGroups {
      byDay[group.day] = HistoryDay(day: group.day, drinks: group, spending: spendingByDay[group.day] ?? [])
    }
    for (day, records) in spendingByDay where byDay[day] == nil {
      byDay[day] = HistoryDay(day: day, drinks: nil, spending: records)
    }
    return byDay.values.sorted { $0.day > $1.day }
  }

  /// Whether the log's last read failed. A failed first fetch hands back no
  /// rows, and this screen said "Nothing logged yet" over them; a failed later
  /// one keeps old rows, whose swipes act on entries it did not read. Value
  /// first, then `fetchError` (`TodayView.isTodayUnreadable` has why).
  private var isLogUnreadable: Bool {
    _ = entries
    // Spending is read only while its rows are shown: off, nothing on this
    // screen draws from it, and the read is a fetch of its own (Phase 3's
    // review).
    guard settings.tracksSpending else { return _entries.fetchError != nil }
    _ = spendingEntries
    return _entries.fetchError != nil || _spendingEntries.fetchError != nil
  }

  var body: some View {
    let isUnreadable = isLogUnreadable

    Group {
      if isUnreadable {
        UnreadableLogView()
      } else {
        // Folded once per pass and handed to the list, which folded it again.
        let days = self.days
        if days.isEmpty {
          emptyState
        } else {
          list(days)
        }
      }
    }
    .navigationTitle("History")
    .tabRootTitle()
    .toolbar {
      // Not over a log that could not be read: this screen offers nothing
      // that writes to it then, as Today does not.
      if !isUnreadable {
        ToolbarItem(placement: .topBarTrailing) {
          if settings.tracksSpending {
            // ＋ becomes a menu of the two adds while Track spending is on
            // (the design's History, 2026-12-13).
            Menu {
              Button {
                draft = DrinkDraft(type: .beer)
              } label: {
                Label("Add a drink", image: DrinkType.Symbol.beer)
              }
              Button {
                if let today = CalendarDate(containing: Date(), calendar: .current) {
                  spendingRequest = .new(today)
                }
              } label: {
                Label("Add spending", image: SpendingGlyph.spending)
              }
            } label: {
              Image(systemName: "plus")
            }
            .accessibilityLabel("Add")
          } else {
            Button {
              // Opens at the current time; the sheet's time control moves it back.
              draft = DrinkDraft(type: .beer)
            } label: {
              Image(systemName: "plus")
            }
            .accessibilityLabel("Add a drink")
          }
        }
      }
    }
    .safeAreaInset(edge: .bottom) {
      // Nothing at all while there is nothing to undo, as before spending: an
      // empty stack keeps its bottom padding, which took 8pt off the end of
      // the list with Track spending off (Phase 3's review).
      if !isUnreadable, spendingRemoval.recentlyRemoved != nil || deletion.recentlyDeleted != nil {
        VStack(spacing: GlassTokens.Spacing.tight) {
          if let removed = spendingRemoval.recentlyRemoved {
            UndoSpendingBar(removed: removed) {
              spendingRemoval.undo(using: DrinkRepository(context: context))
            }
            .screenMargin()
          }
          if let drink = deletion.recentlyDeleted {
            UndoDeleteBar(drink: drink) {
              Task { await deletion.undo(using: store) }
            }
          }
        }
        .padding(.bottom, GlassTokens.Spacing.tight)
      }
    }
    .animation(.smooth(duration: 0.25), value: deletion.recentlyDeleted)
    .animation(.smooth(duration: 0.25), value: spendingRemoval.recentlyRemoved)
    .sheet(item: $spendingRequest) { request in
      switch request {
      case .new(let date):
        SpendingSheet(newOn: date)
      case .edit(let record):
        SpendingSheet(editing: record, onRemove: { removed in
          spendingRemoval.remove(removed.id, using: DrinkRepository(context: context))
        })
      }
    }
    .sheet(item: $draft) { current in
      DrinkDetailSheet(draft: current, showsTimeControl: true) { _ in
        draft = nil
      } onCancel: {
        draft = nil
      }
    }
    .sheet(item: $adopting) { imported in
      DrinkDetailSheet(adopting: imported) { _ in
        adopting = nil
      } onCancel: {
        adopting = nil
      }
    }
  }

  private var store: DrinkStore {
    DrinkStore(context: context, health: health)
  }

  // MARK: - List

  private func list(_ days: [HistoryDay]) -> some View {
    List {
      ForEach(days) { day in
        Section {
          ForEach(day.drinks?.drinks ?? []) { drink in
            // Imported Health entries are read-only mirrors: no edit (there is
            // no size or strength to correct) and no remove (delete it in the
            // app that logged it, and the mirror follows) — ADR-0014. The one
            // door out is adoption (ADR-0016): a single-count import can take
            // typed-in details and become a full entry, through the same tap
            // and leading-swipe conventions editing uses.
            if drink.isImportedFromHealth {
              if drink.isAdoptable {
                DrinkRow(drink: drink, region: settings.effectiveRegion)
                  .contentShape(.rect)
                  .onTapGesture { adopting = drink }
                  .swipeActions(edge: .leading) {
                    Button {
                      adopting = drink
                    } label: {
                      Label("Add details", systemImage: "square.and.pencil")
                    }
                    .tint(.accentColor)
                  }
              } else {
                DrinkRow(drink: drink, region: settings.effectiveRegion)
              }
            } else {
              DrinkRow(drink: drink, region: settings.effectiveRegion)
                .contentShape(.rect)
                .onTapGesture { draft = DrinkDraft(editing: drink) }
                .swipeActions(edge: .trailing) {
                  Button(role: .destructive) {
                    Task { await deletion.delete(drink, using: store) }
                  } label: {
                    Label("Remove", systemImage: "trash")
                  }
                }
                .swipeActions(edge: .leading) {
                  Button {
                    draft = DrinkDraft(editing: drink)
                  } label: {
                    // Adding a type to an untyped drink is adoption's act, so
                    // it borrows adoption's word (ADR-0023).
                    drink.isTypeUnspecified
                      ? Label("Add details", systemImage: "square.and.pencil")
                      : Label("Edit", systemImage: "pencil")
                  }
                  .tint(.accentColor)
                }
            }
          }
          // The day's spending, after its drinks, newest recorded first.
          ForEach(day.spending) { record in
            SpendingRow(record: record, style: .history)
              .contentShape(.rect)
              .onTapGesture { spendingRequest = .edit(record) }
              .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                  spendingRemoval.remove(record.id, using: DrinkRepository(context: context))
                } label: {
                  Label("Remove", systemImage: "trash")
                }
              }
              .swipeActions(edge: .leading) {
                Button {
                  spendingRequest = .edit(record)
                } label: {
                  Label("Edit", systemImage: "pencil")
                }
                .tint(.accentColor)
              }
          }
        } header: {
          header(for: day)
        }
      }
    }
    .listStyle(.insetGrouped)
    // Rebuilt from the data after a removal that wrote nothing, whose swipe
    // had already animated its row away (`DeletionCoordinator.failedRemovals`).
    .id(deletion.failedRemovals + spendingRemoval.failedRemovals)
    .scrollContentBackground(.hidden)
  }

  private func header(for day: HistoryDay) -> some View {
    HStack {
      Text(day.day.formatted(.dateTime.weekday(.wide).month().day()))
      Spacer()
      // The day's drink figure, only where it has drinks: a day with only
      // spending prints none, never a 0.
      if let group = day.drinks {
        Text(StandardDrink.formatted(group.total(in: settings.effectiveRegion)))
          .monospacedDigit()
      }
    }
    .font(.caption)
    .foregroundStyle(.secondaryInk)
  }

  // MARK: - Empty

  private var emptyState: some View {
    ContentUnavailableView {
      Label("Nothing logged yet", systemImage: "list.bullet")
    } description: {
      Text("Drinks you log will appear here, where you can edit or remove them.")
    }
  }
}
