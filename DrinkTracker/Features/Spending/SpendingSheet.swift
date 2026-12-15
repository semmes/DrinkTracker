import ComponentsKit
import DrinkTrackerCore
import SwiftData
import SwiftUI

/// Adds or edits one spending entry (ADR-0066 to ADR-0068): an amount, where
/// it was spent if the reader says, and the day it belongs to.
///
/// The design's sheet with quick amounts as chips (the owner's pick,
/// 2026-12-13): $5 to $100 in the entry's currency, then Other, which takes an
/// exact amount. Other is a plain text field the app reads itself
/// (`AmountParser`), never `TextField(value:format:)`, which saved 12.50 as
/// 1,250 in three regions (Phase 0, item 4). The large figure at the top is
/// the amount as it will be stored, formatted back from the minor units: the
/// defence against a misplaced digit, and the only feedback the field needs.
///
/// The chips are offered only in a currency where they are the right money
/// (`QuickAmounts`); in any other, the field alone is the amount (ADR-0067's
/// amendment of 2026-12-14). A tap on the amount at the top opens the field
/// too, holding the chosen amount (the owner's phone test, 2026-12-14). Every
/// rule about the amount is `SpendingAmountDraft`'s, in the core package with
/// its tests; this view draws it.
///
/// Nothing else to answer: no note and no time (the owner's answers of
/// 2026-12-13), and no place until one is tapped. The day is a date, not an
/// instant, so a tab paid after midnight can go on the evening it belongs to.
///
/// A new entry starts in the device's currency, at the scale its formatter
/// shows (ADR-0067). The code under the amount opens the currency list, and a
/// pick is this entry's alone, so the next new entry starts in the device's
/// currency again (the owner's answer of 2026-12-14). An edit starts in the
/// entry's own currency and keeps its scale while that currency stays.
struct SpendingSheet: View {
  /// The entry being edited, or nil for a new one.
  let editing: SpendingRecord?
  /// Called once the entry is saved.
  var onSaved: () -> Void = {}
  /// Called to remove the entry being edited; the presenting screen removes
  /// it so its own Undo can offer it back.
  var onRemove: ((SpendingRecord) -> Void)?

  @Environment(\.modelContext) private var context
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  @State private var draft: SpendingAmountDraft
  @State private var currencyChoices: CurrencyChoices?
  @State private var place: SpendingPlace?
  @State private var date: CalendarDate
  @State private var saveFailed = false
  @FocusState private var otherFieldFocused: Bool

  /// A new entry on `date`.
  init(newOn date: CalendarDate, onSaved: @escaping () -> Void = {}) {
    self.editing = nil
    self.onSaved = onSaved
    self.onRemove = nil
    _draft = State(initialValue: SpendingAmountDraft(
      newIn: SpendingDefaults.newEntryCurrencyCode, decimalSeparator: Self.decimalSeparator))
    _place = State(initialValue: nil)
    _date = State(initialValue: date)
  }

  /// An existing entry, to change or remove.
  init(
    editing record: SpendingRecord,
    onSaved: @escaping () -> Void = {},
    onRemove: ((SpendingRecord) -> Void)? = nil
  ) {
    self.editing = record
    self.onSaved = onSaved
    self.onRemove = onRemove
    _draft = State(initialValue: SpendingAmountDraft(
      editing: record.amount, decimalSeparator: Self.decimalSeparator))
    _place = State(initialValue: record.place)
    _date = State(initialValue: record.date)
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: GlassTokens.Spacing.section) {
          amountHeader
          if draft.offersQuickAmounts {
            amountChips
          }
          if draft.showsField {
            otherField
          }
          whereSection
          daySection
        }
        .screenMargin()
        .padding(.vertical, GlassTokens.Spacing.regular)
      }
      .scrollDismissesKeyboard(.interactively)
      .safeAreaInset(edge: .bottom) {
        actions
      }
      .navigationDestination(item: $currencyChoices) { choices in
        // A pick goes through the draft, which decides what the chosen amount
        // becomes in the new currency.
        CurrencyPicker(
          selection: Binding(
            get: { draft.currencyCode },
            set: { draft.changeCurrency(to: $0) }
          ),
          choices: choices
        )
      }
      .navigationTitle(editing == nil ? "Add spending" : "Edit spending")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
      }
    }
    .presentationDetents([.large])
    .presentationDragIndicator(.visible)
    .presentationCornerRadius(GlassTokens.Radius.sheet)
  }

  // MARK: - The amount

  /// The field's decimal separator, the app locale's (ADR-0067).
  private static var decimalSeparator: String {
    Locale.current.decimalSeparator ?? "."
  }

  /// The amount as it will be stored, or nil while there is none to save.
  private var amount: MoneyAmount? { draft.amount }

  private var amountHeader: some View {
    VStack(spacing: 0) {
      // A tap on the amount types it, as Other does (the owner's phone test,
      // 2026-12-14: "That blank link above USD. I should be able to tap that to
      // add/edit my spending."). The field opens holding the chosen amount.
      Button(action: typeAmount) {
        Group {
          if let amount {
            Text(verbatim: SpendingMoney.text(amount))
              .foregroundStyle(.primary)
          } else {
            // No amount is not zero: a dash, never "$0". Secondary ink, not
            // tertiary: the button's label says "No amount chosen", but
            // sighted readers need the dash too.
            Text(verbatim: "—")
              .foregroundStyle(.secondaryInk)
          }
        }
        .font(.system(size: 56, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .contentTransition(.numericText())
        .animation(.snappy(duration: 0.2), value: amount)
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(amountLabel)
      .accessibilityHint("Opens the amount field")

      currencyButton
    }
    .frame(maxWidth: .infinity)
    .padding(.top, GlassTokens.Spacing.tight)
  }

  private func typeAmount() {
    draft.typeFromHeader()
    otherFieldFocused = true
  }

  /// The entry's currency under the amount, the design's "USD ▾", in the
  /// accent: it opens the currency list.
  private var currencyButton: some View {
    Button(action: openCurrencyPicker) {
      HStack(spacing: 5) {
        Text(verbatim: draft.currencyCode)
        Image(systemName: "chevron.down")
          .font(.caption.weight(.semibold))
      }
      .font(.subheadline.weight(.medium))
      .foregroundStyle(Color.accentColor)
      .padding(.horizontal, GlassTokens.Spacing.regular)
      .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Currency")
    .accessibilityValue(Text(verbatim: SpendingDefaults.currencyName(draft.currencyCode)))
    // What the button shows, so Voice Control's "Tap USD" reaches it (the
    // review of 2026-12-14; WCAG 2.5.3).
    .accessibilityInputLabels([
      Text("Currency"),
      Text(verbatim: draft.currencyCode),
      Text(verbatim: SpendingDefaults.currencyName(draft.currencyCode)),
    ])
  }

  /// Opens the currency list, built as it opens with the log's currencies.
  private func openCurrencyPicker() {
    otherFieldFocused = false
    let used = (try? DrinkRepository(context: context).spendingCurrencyCodesOrThrow()) ?? []
    currencyChoices = SpendingDefaults.currencyChoices(selected: draft.currencyCode, used: used)
  }

  private var amountLabel: Text {
    if let amount {
      return Text("Amount, \(SpendingMoney.text(amount))")
    }
    return Text("No amount chosen")
  }

  private var amountChips: some View {
    // Four across, the design's grid; three at the two largest standard
    // sizes, where four cut an amount written with its code to "CHF 1…" (the
    // review of 2026-12-14); two at accessibility sizes, where four cut every
    // amount to "$…" (rendered at the largest size, 2026-12-13).
    let count = dynamicTypeSize.isAccessibilitySize ? 2 : (dynamicTypeSize >= .xxLarge ? 3 : 4)
    let columns = Array(
      repeating: GridItem(.flexible(), spacing: GlassTokens.Spacing.tight),
      count: count
    )
    return LazyVGrid(columns: columns, spacing: GlassTokens.Spacing.tight) {
      ForEach(QuickAmounts.wholeUnits, id: \.self) { whole in
        if let quick = QuickAmounts.amount(whole, in: draft.currencyCode) {
          SpendingChip(
            title: Text(verbatim: SpendingMoney.text(quick)),
            isSelected: draft.choice == .quick(whole)
          ) {
            draft.chooseQuick(whole)
            otherFieldFocused = false
          }
        }
      }
      SpendingChip(title: Text("Other"), isSelected: draft.choice == .typed) {
        draft.chooseTyped()
        otherFieldFocused = true
      }
    }
  }

  /// The exact amount. Digits of any script and the locale's own decimal
  /// separator (or U+066B); nothing else, and no separator for a currency
  /// with no minor unit, whose keypad has no decimal key (ADR-0067).
  private var otherField: some View {
    TextField("Amount", text: $draft.typedText)
      .keyboardType(draft.scale == 0 ? .numberPad : .decimalPad)
      .font(.title3.weight(.medium))
      .monospacedDigit()
      .focused($otherFieldFocused)
      .padding(.horizontal, GlassTokens.Spacing.cardPadding)
      .frame(minHeight: GlassTokens.Layout.minimumTouchTarget + 6)
      .glassSurface(cornerRadius: GlassTokens.Radius.control)
  }

  // MARK: - Where and when

  /// Out or Home, optional and never inferred (ADR-0068): nothing is chosen
  /// until the reader taps, and a second tap clears it.
  private var whereSection: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
      HStack(alignment: .firstTextBaseline) {
        SectionLabel("Where")
        Spacer()
        Text("Optional")
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
      }
      HStack(spacing: GlassTokens.Spacing.tight) {
        ForEach(SpendingPlace.allCases) { option in
          SpendingChip(title: Text(SpendingPlaceName.title(option)), isSelected: place == option) {
            place = place == option ? nil : option
          }
        }
      }
      Text("Tap again to clear.")
        .font(.caption)
        .foregroundStyle(.secondaryInk)
    }
  }

  /// The day, defaulting to the one the sheet was opened from. Never after
  /// today: an entry is money already spent.
  private var daySection: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
      SectionLabel("Day")
      Group {
        if dynamicTypeSize.isAccessibilitySize {
          // The words over the date at accessibility sizes, where the two do
          // not share a row.
          VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
            Text(relativeDay)
              .font(.body)
            DatePicker("Day", selection: dayBinding, in: ...Date(), displayedComponents: .date)
              .labelsHidden()
          }
          .padding(.vertical, GlassTokens.Spacing.tight)
        } else {
          DatePicker(selection: dayBinding, in: ...Date(), displayedComponents: .date) {
            Text(relativeDay)
              .font(.body)
          }
        }
      }
      .padding(.horizontal, GlassTokens.Spacing.cardPadding)
      .frame(maxWidth: .infinity, minHeight: GlassTokens.Layout.minimumTouchTarget + 6, alignment: .leading)
      .glassSurface(cornerRadius: GlassTokens.Radius.control)
    }
  }

  private var dayBinding: Binding<Date> {
    Binding(
      get: { date.dayKey(in: .current) ?? Date() },
      set: { newValue in
        if let picked = CalendarDate(containing: newValue, calendar: .current) {
          date = picked
        }
      }
    )
  }

  /// "Today" or "Yesterday" beside the picker; the picker shows the date.
  private var relativeDay: LocalizedStringKey {
    let calendar = Calendar.current
    guard let key = date.dayKey(in: calendar) else { return "Day" }
    if calendar.isDateInToday(key) { return "Today" }
    if calendar.isDateInYesterday(key) { return "Yesterday" }
    return "Day"
  }

  // MARK: - Save and remove

  private var actions: some View {
    VStack(spacing: GlassTokens.Spacing.tight) {
      if saveFailed {
        // The drink sheet's words for the same event.
        Text("Not saved")
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      // The app's primary button, as the drink sheet's "Log drink". Its
      // title is a String, so it goes through `String(localized:)` to reach
      // the catalog.
      SUButton(model: .primary(saveTitle, isEnabled: amount != nil)) {
        save()
      }

      if let editing, let onRemove {
        Button("Remove this entry", role: .destructive) {
          onRemove(editing)
          dismiss()
        }
        .font(.subheadline)
        .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
      }
    }
    .screenMargin()
    .padding(.top, GlassTokens.Spacing.tight)
    .padding(.bottom, GlassTokens.Spacing.regular)
    .background(.bar)
  }

  private var saveTitle: String {
    editing == nil ? String(localized: "Save") : String(localized: "Save changes")
  }

  private func save() {
    guard let amount else { return }
    let record = SpendingRecord(id: editing?.id ?? UUID(), date: date, amount: amount, place: place)
    do {
      try DrinkRepository(context: context).saveSpendingOrThrow(record)
      saveFailed = false
      onSaved()
      dismiss()
    } catch {
      saveFailed = true
      AccessibilityNotification.Announcement(String(localized: "Not saved")).post()
    }
  }
}

/// A spending sheet to present: a new entry on a date, or an entry to edit.
/// Identifiable so a screen can present it with `.sheet(item:)`.
enum SpendingSheetRequest: Identifiable {
  case new(CalendarDate)
  case edit(SpendingRecord)

  var id: String {
    switch self {
    case .new(let date): "new-\(date.isoString)"
    case .edit(let record): "edit-\(record.id.uuidString)"
    }
  }
}
