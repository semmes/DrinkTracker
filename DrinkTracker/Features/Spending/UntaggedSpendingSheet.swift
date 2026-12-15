import DrinkTrackerCore
import SwiftData
import SwiftUI

/// The entries Trends counts under "Not tagged", to give each a place (the
/// owner's phone test, 2026-12-14: "In trends when something is not tagged.
/// Can I tap not tagged to add a tag to it."). The range's entries in one
/// currency with no place, the newest first; each opens the spending sheet,
/// where Out or Home is one tap, and leaves the list once it has a place.
///
/// Its own query over the range's dates, so the list follows every save, and
/// the filter is `SpendingSummary.untagged`, so it lists exactly what the line
/// added up. A place stays the reader's word, chosen here or nowhere
/// (ADR-0068).
struct UntaggedSpendingSheet: View {
  let request: UntaggedSpendingRequest

  @Query private var entries: [SpendingEntry]
  @Environment(\.dismiss) private var dismiss
  @State private var editing: SpendingRecord?

  init(request: UntaggedSpendingRequest) {
    self.request = request
    let lower = request.first.isoString
    let upper = request.last.isoString
    let inRange = #Predicate<SpendingEntry> { $0.date >= lower && $0.date <= upper }
    let newestFirst: [SortDescriptor<SpendingEntry>] = [
      SortDescriptor(\.date, order: .reverse),
      SortDescriptor(\.recordedAt, order: .reverse),
    ]
    _entries = Query(filter: inRange, sort: newestFirst)
  }

  var body: some View {
    // Value first, then the error (`TodayView.isTodayUnreadable` has why).
    let rows = entries
    let isUnreadable = _entries.fetchError != nil
    let records = SpendingSummary.untagged(
      rows.compactMap(\.record),
      currencyCode: request.currencyCode,
      from: request.first,
      through: request.last
    )

    NavigationStack {
      List {
        if isUnreadable {
          Text("Spending couldn't be read.")
            .foregroundStyle(.secondaryInk)
        } else if records.isEmpty {
          // Of this list, which is one currency's: with a second currency
          // untagged too, "every entry" would not be true (the review of
          // 2026-12-14).
          Text("All of these now have a place.")
            .foregroundStyle(.secondaryInk)
        } else {
          Section {
            ForEach(records) { record in
              Button {
                editing = record
              } label: {
                SpendingRow(record: record, showsDate: true, hint: "Opens this entry to edit it")
                  .contentShape(.rect)
              }
              // Plain, so the row keeps its own inks: in a list, a button's
              // `.primary` is its tint.
              .buttonStyle(.plain)
            }
          } footer: {
            Text("Tap an entry to choose Out or Home.")
          }
        }
      }
      .navigationTitle("Not tagged")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
      .sheet(item: $editing) { record in
        SpendingSheet(editing: record)
      }
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
  }
}

/// What a tap on Trends' "Not tagged" line opens: one currency's untagged
/// entries over the range's dates.
struct UntaggedSpendingRequest: Identifiable, Hashable {
  let currencyCode: String
  let first: CalendarDate
  let last: CalendarDate

  var id: String { "\(currencyCode)-\(first.isoString)-\(last.isoString)" }
}
