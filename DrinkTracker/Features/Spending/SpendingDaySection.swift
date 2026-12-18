import DrinkTrackerCore
import SwiftData
import SwiftUI

/// The day sheet's spending: what was recorded on the day, each entry opening
/// to edit or remove, and the way to add one (the design's day sheet,
/// 2026-12-13). Its own query and its own sheet, so the day sheet passes the
/// day and the presenter's `SpendingRemoval`: Undo shows under the list while
/// the sheet is open and on the presenter once it closes, as a drink's does
/// (ADR-0013; Phase 3's review).
///
/// Newest first, after the day's drinks, as History lists both (ADR-0066's
/// "ordered by when they were recorded"). Drawn only while Track spending is
/// on; the caller decides that.
struct SpendingDaySection: View {
  private let date: CalendarDate?
  @Query private var entries: [SpendingEntry]

  @Environment(\.modelContext) private var context
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @State private var request: SpendingSheetRequest?
  private let removal: SpendingRemoval

  init(day: Date, removal: SpendingRemoval, calendar: Calendar = .current) {
    let date = CalendarDate(containing: day, calendar: calendar)
    self.date = date
    self.removal = removal
    let key = date?.isoString ?? ""
    _entries = Query(
      filter: #Predicate<SpendingEntry> { $0.date == key },
      sort: [SortDescriptor(\SpendingEntry.recordedAt, order: .reverse)]
    )
  }

  /// Whether the day's last read failed (`TodayView.isTodayUnreadable` has
  /// why the values come first).
  private var isUnreadable: Bool {
    _ = entries
    return _entries.fetchError != nil
  }

  private var records: [SpendingRecord] {
    entries.compactMap(\.record)
  }

  var body: some View {
    let isUnreadable = isUnreadable
    let records = records

    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      // The heading and the day's sum on one row; stacked at accessibility
      // sizes, where the row hyphenated "SPEND-ING" (rendered 2026-12-13).
      let heading = dynamicTypeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
      heading {
        SectionLabel("Spending")
        if !dynamicTypeSize.isAccessibilitySize {
          Spacer(minLength: GlassTokens.Spacing.tight)
        }
        if !isUnreadable, !records.isEmpty {
          Text("\(SpendingMoney.list(SpendingSummary.totals(of: records))) recorded")
            .font(.footnote)
            .foregroundStyle(.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      if isUnreadable || date == nil {
        // Nothing that writes to a day this sheet could not read.
        Text("This day's spending couldn't be read.")
          .font(.subheadline)
          .foregroundStyle(.secondaryInk)
          .fixedSize(horizontal: false, vertical: true)
      } else {
        VStack(spacing: GlassTokens.Spacing.tight) {
          ForEach(records) { record in
            Button {
              request = .edit(record)
            } label: {
              SpendingRow(record: record)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            // The swipes Today's drink rows and History's spending rows have,
            // in their words (the owner, 2026-12-17: an entry opened from
            // "Spent today" could be removed only through its own sheet). They
            // swipe here because the day sheet's scroll view is their container
            // (`rowSwipesContainer`); the removal's Undo is the bar below.
            .swipeActions(edge: .trailing) {
              Button(role: .destructive) {
                removal.remove(record.id, using: repository)
              } label: {
                Label("Remove", systemImage: "trash")
              }
            }
            .swipeActions(edge: .leading) {
              Button {
                request = .edit(record)
              } label: {
                Label("Edit", systemImage: "pencil")
              }
              .tint(.accentColor)
            }
            // VoiceOver reads the swipes as the row's actions, "Edit" then
            // "Remove", as it reads a drink row's (iOS 27.2 simulator,
            // 2026-12-17). Where rows outside a List cannot swipe (`RowSwipes`)
            // it has nothing to read, so the row offers the same two itself;
            // never both, or VoiceOver would list each twice. Written in the
            // reverse of the order VoiceOver gives them, which on the iOS 26.5
            // simulator is last written first.
            .accessibilityActions {
              if !RowSwipes.workOutsideLists {
                Button("Remove") {
                  removal.remove(record.id, using: repository)
                }
                Button("Edit") {
                  request = .edit(record)
                }
              }
            }
          }
        }
        // Rebuilt from the data after a removal that wrote nothing, whose swipe
        // had already slid its row away (`DeletionCoordinator.failedRemovals`).
        .id(removal.failedRemovals)

        if let date {
          // "More" once the day has an entry, as Today's add (the owner's
          // phone test, 2026-12-14).
          let addTitle: LocalizedStringKey = records.isEmpty ? "Add spending" : "Add more spending"
          Button {
            request = .new(date)
          } label: {
            Text(addTitle)
              .font(.body)
              .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
              .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .foregroundStyle(Color.accentColor)
        }

        // This day's only: the removal belongs to the presenter, and a bar for
        // another day's entry would read here as a failed Undo.
        if let removed = removal.recentlyRemoved, removed.record.date == date {
          UndoSpendingBar(removed: removed) {
            removal.undo(using: repository)
          }
        }
      }
    }
    .animation(.smooth(duration: 0.25), value: removal.recentlyRemoved)
    .sheet(item: $request) { request in
      switch request {
      case .new(let date):
        SpendingSheet(newOn: date)
      case .edit(let record):
        SpendingSheet(editing: record, onRemove: { removed in
          removal.remove(removed.id, using: repository)
        })
      }
    }
  }

  private var repository: DrinkRepository {
    DrinkRepository(context: context)
  }
}
