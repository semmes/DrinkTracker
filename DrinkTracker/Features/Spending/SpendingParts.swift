import DrinkTrackerCore
import Foundation
import SwiftUI

// MARK: - Money as text

/// How the app writes an amount. The core package holds no formatted amount
/// (ADR-0067); this is the one place the app turns one into text, so Today,
/// the sheets, History, Trends and the calendar cannot write the same amount
/// two ways.
enum SpendingMoney {
  /// An amount in its currency, in the reader's locale, with its minor units
  /// only when it has some: "$24", "$12.50", "¥1,250".
  static func text(_ amount: MoneyAmount) -> String {
    text(amount.value, currencyCode: amount.currencyCode)
  }

  /// A sum in one currency, written the same way.
  static func text(_ value: Decimal, currencyCode: String) -> String {
    text(value, currencyCode: currencyCode, fractionDigits: fractionDigits(value, currencyCode: currencyCode))
  }

  /// A sum at a precision the caller chose: the one a block of figures shares
  /// (`fractionDigits(_:currencyCode:)` over all of them), so a card does not
  /// put "$92" over "$14.50".
  static func text(_ value: Decimal, currencyCode: String, fractionDigits: Int) -> String {
    value.formatted(.currency(code: currencyCode).precision(.fractionLength(fractionDigits)))
  }

  /// The fraction digits a set of figures in one currency shares: none if
  /// every one is whole, else the most any of them needs.
  static func fractionDigits(_ values: [Decimal], currencyCode: String) -> Int {
    values.map { fractionDigits($0, currencyCode: currencyCode) }.max() ?? 0
  }

  /// No fraction for a whole amount, so the design's "$24" and "$1,156"; for
  /// any other, the currency's own digits, or more where the amount has more
  /// (a sum of two scales), so nothing recorded is rounded away.
  static func fractionDigits(_ value: Decimal, currencyCode: String) -> Int {
    var needed = 0
    while needed < MoneyAmount.maximumScale, !isWhole(value * power(needed)) {
      needed += 1
    }
    guard needed > 0 else { return 0 }
    return max(needed, CurrencyDigits.digits(for: currencyCode) ?? needed)
  }

  /// The sums of `totals`, one per currency, joined for a single line:
  /// "$24", or "$24, £10" on a day spent in two. Never added together
  /// (ADR-0067).
  static func list(_ totals: [SpendingTotal]) -> String {
    ordered(totals)
      .map { text($0.total, currencyCode: $0.currencyCode) }
      .formatted(.list(type: .and, width: .narrow))
  }

  /// An amount shortened for a space a few characters wide, the calendar
  /// cell's last resort when the exact text fits at no size it may take, and
  /// always marked as shortened. From a thousand up, Foundation's
  /// abbreviation, whose letter says so: "$1.2K", "₩154K", "Rp 250K", "₹2.5L".
  /// Below that the abbreviation would round with no letter ("KWD 16" for
  /// KWD 15.500, found by the review of 2026-12-14), so whole units after
  /// "≈", the app's mark for an approximate figure: "≈ KWD 16". A sum that
  /// is already whole, or would round to nothing, is written exactly, never
  /// "≈ 0". VoiceOver still says the exact amount.
  static func shortened(_ value: Decimal, currencyCode: String) -> String {
    if value >= 1_000 {
      return value.formatted(.currency(code: currencyCode).notation(.compactName))
    }
    var source = value
    var whole = Decimal()
    NSDecimalRound(&whole, &source, 0, .plain)
    guard whole > 0, whole != value else { return text(value, currencyCode: currencyCode) }
    return "≈ " + text(whole, currencyCode: currencyCode, fractionDigits: 0)
  }

  /// The same sums for VoiceOver, joined with a word: "$24 and £10".
  static func spokenList(_ totals: [SpendingTotal]) -> String {
    ordered(totals)
      .map { text($0.total, currencyCode: $0.currencyCode) }
      .formatted(.list(type: .and))
  }

  /// The reader's own currency first, then the rest by code, as the domain
  /// orders them (ADR-0067: "the app may put the reader's own currency first").
  static func ordered(_ totals: [SpendingTotal]) -> [SpendingTotal] {
    guard let own = SpendingDefaults.currencyCode,
      let index = totals.firstIndex(where: { $0.currencyCode == own })
    else { return totals }
    var reordered = totals
    reordered.insert(reordered.remove(at: index), at: 0)
    return reordered
  }

  private static func power(_ exponent: Int) -> Decimal {
    Decimal(sign: .plus, exponent: exponent, significand: 1)
  }

  private static func isWhole(_ value: Decimal) -> Bool {
    var source = value
    var rounded = Decimal()
    NSDecimalRound(&rounded, &source, 0, .plain)
    return rounded == value
  }
}

/// A new entry's currency and scale (ADR-0067): the device's currency, and the
/// number of fraction digits Foundation shows it with. The quick amounts, and
/// which currencies they are offered in, are the core's `QuickAmounts`.
enum SpendingDefaults {
  /// The device's currency code, or nil where the locale has none, in which
  /// case a new entry falls back to US dollars. A region with no currency of
  /// its own reports XXX, ISO 4217's "no currency" (Antarctica's on iOS 27.2
  /// and macOS 26.6, the review of 2026-12-14), which is not one to record
  /// money in.
  static var currencyCode: String? {
    guard let code = Locale.current.currency?.identifier.uppercased(), code != "XXX" else {
      return nil
    }
    return code
  }

  static var newEntryCurrencyCode: String { currencyCode ?? "USD" }

  static func scale(for currencyCode: String) -> Int {
    CurrencyDigits.digits(for: currencyCode) ?? 2
  }

  /// A currency's name in the reader's language, "Euro", or its code where
  /// Foundation has none.
  static func currencyName(_ currencyCode: String) -> String {
    Locale.current.localizedString(forCurrencyCode: currencyCode) ?? currencyCode
  }

  /// The currency list for an entry now in `selected` (ADR-0067's amendment
  /// of 2026-12-14), built once as it opens. `used` is the log's currencies,
  /// the most recently recorded first, or none when they could not be read:
  /// that costs the reader a search, never a figure.
  static func currencyChoices(selected: String, used: [String]) -> CurrencyChoices {
    CurrencyChoices(
      device: newEntryCurrencyCode,
      used: used,
      all: Locale.commonISOCurrencyCodes,
      selected: selected,
      name: { Locale.current.localizedString(forCurrencyCode: $0) ?? "" }
    )
  }
}

// MARK: - The figure under a date

/// What a day of the calendar's month grid shows of its spending, the owner's
/// pick of the design's "The calendar month, both at once" (2026-12-14): one
/// currency's sum under the date, the reader's own first, with a "+" when the
/// day has spending in another currency too, which is never added in
/// (ADR-0067); and every currency's sum for VoiceOver.
///
/// It keeps the sums and writes them only when asked, in the cell: the page
/// builds one of these for every day with spending on each pass, a press and
/// drag on the grid included, and a cell's text is written when its body is.
struct CalendarDaySpending: Equatable {
  /// The day's sums, one per currency, the reader's own first.
  let totals: [SpendingTotal]

  /// Nil for a day with nothing recorded: no figure, never a zero.
  init?(_ totals: [SpendingTotal]) {
    let ordered = SpendingMoney.ordered(totals)
    guard !ordered.isEmpty else { return nil }
    self.totals = ordered
  }

  /// The day has spending in a currency the figure leaves out.
  var hasOtherCurrencies: Bool { totals.count > 1 }

  /// The figure under the date: "$24", or "$24+" on a day spent in two
  /// currencies. Written by `SpendingMoney`, so it is the amount the day sheet
  /// and the card write, with nothing rounded away.
  var figure: String {
    SpendingMoney.text(totals[0].total, currencyCode: totals[0].currencyCode) + mark
  }

  /// The same figure shortened and marked as such, "₩154K+" or "≈ KWD 16",
  /// for a cell the exact one cannot fit even at half size: a won, rupiah or
  /// dong sum on most days, a sum written with a currency's code and cents on
  /// a small phone.
  var shortened: String {
    SpendingMoney.shortened(totals[0].total, currencyCode: totals[0].currencyCode) + mark
  }

  /// Every currency's sum: "$24 and £10".
  var spoken: String { SpendingMoney.spokenList(totals) }

  private var mark: String { hasOtherCurrencies ? "+" : "" }
}

// MARK: - The two glyphs

/// Spending's two glyphs, the design's option B (approved 2026-12-13):
/// `tally.types`, the wine glass beside the mug, a drink with its type (the
/// drop already means an untyped drink); and `tally.spending`, a filled
/// receipt with no currency sign, right in any currency. Generated into the
/// app's own catalog by `scripts/make-drink-symbols.py`, which checks these
/// two names against the files it writes.
enum SpendingGlyph {
  static let types = "tally.types"
  static let spending = "tally.spending"
}

// MARK: - A chip

/// One choice in the spending sheet: a quick amount, Other, Out or Home.
/// The drink sheet's size pill, stretched to share its row: filled in the
/// accent when chosen, on glass otherwise.
struct SpendingChip: View {
  let title: Text
  let isSelected: Bool
  var onTap: () -> Void

  var body: some View {
    Button(action: onTap) {
      title
        .font(.body.weight(.medium))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .foregroundStyle(isSelected ? Color.white : Color.primary)
        .padding(.horizontal, GlassTokens.Spacing.tight)
        .frame(maxWidth: .infinity, minHeight: GlassTokens.Layout.minimumTouchTarget)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .background {
      if isSelected {
        // AccentFill, as the size pill: white on the text accent's dark step
        // is under 4.5:1.
        Capsule().fill(Color("AccentFill"))
      }
    }
    .glassSurface(cornerRadius: GlassTokens.Radius.pill, interactive: !isSelected)
    .animation(.snappy(duration: 0.2), value: isSelected)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
  }
}

// MARK: - A row

/// One spending entry in a list: the receipt, the amount, and its place
/// under it when it has one. It takes the look of the drink rows around it,
/// so a day's two kinds of row read as one list: History's `DrinkRow`, or the
/// day sheet's `TodayDrinkRow` with its chevron. The receipt is in secondary
/// ink where a drink's glyph is in the accent: money never gets a colour.
struct SpendingRow: View {
  enum Style {
    /// History's rows: no chevron, the amount at body size.
    case history
    /// The day sheet's rows: a chevron, the amount at callout size.
    case daySheet
  }

  let record: SpendingRecord
  var style: Style = .daySheet
  /// The entry's day under its amount, for a list that spans days (Trends'
  /// "Not tagged" list). A row with a place shows its place there instead.
  var showsDate = false
  var hint: LocalizedStringKey = "Opens this entry to edit or remove it"

  var body: some View {
    HStack(spacing: GlassTokens.Spacing.regular) {
      Image(decorative: SpendingGlyph.spending)
        .font(.body)
        .foregroundStyle(.secondaryInk)
        .frame(width: style == .history ? 28 : 24)
      VStack(alignment: .leading, spacing: 2) {
        Text(verbatim: SpendingMoney.text(record.amount))
          .font(style == .history ? .body : .callout)
          .monospacedDigit()
          .foregroundStyle(.primary)
        if let place = record.place {
          Text(SpendingPlaceName.title(place))
            .font(.caption)
            .foregroundStyle(.secondaryInk)
        } else if showsDate {
          Text(verbatim: dayText)
            .font(.caption)
            .foregroundStyle(.secondaryInk)
        }
      }
      Spacer(minLength: GlassTokens.Spacing.tight)
      if style == .daySheet {
        Image(systemName: "chevron.right")
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.tertiaryInk)
          .accessibilityHidden(true)
      }
    }
    .padding(.vertical, 4)
    .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityHint(hint)
  }

  /// "Fri, Dec 12": the entry's own date, which never moves with the zone.
  private var dayText: String {
    record.date.dayKey(in: .current)?
      .formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) ?? record.date.isoString
  }

  private var accessibilityLabel: Text {
    let amount = SpendingMoney.text(record.amount)
    if let place = record.place {
      return Text("Spent \(amount), \(SpendingPlaceName.spoken(place))")
    }
    if showsDate {
      return Text("Spent \(amount), \(dayText)")
    }
    return Text("Spent \(amount)")
  }
}

/// The place's words (ADR-0068): the two labels, and what VoiceOver says.
enum SpendingPlaceName {
  static func title(_ place: SpendingPlace) -> LocalizedStringKey {
    switch place {
    case .out: "Out"
    case .home: "Home"
    }
  }

  static func spoken(_ place: SpendingPlace) -> String {
    switch place {
    case .out: String(localized: "out")
    case .home: String(localized: "at home")
    }
  }
}

// MARK: - Removal and Undo

/// Removes a spending entry and keeps it recoverable for a few seconds, as
/// `DeletionCoordinator` does for a drink: Undo saves the same record back
/// with when it was first recorded, so it returns to its place in the day.
///
/// No Health and nothing to retire, so it runs on the main actor straight
/// through the repository.
@Observable
@MainActor
final class SpendingRemoval {
  private(set) var recentlyRemoved: RemovedSpending?

  /// Counts removals that wrote nothing, for a list to take as its identity
  /// (`DeletionCoordinator.failedRemovals` has why).
  private(set) var failedRemovals = 0

  private let window: Duration = .seconds(10)
  @ObservationIgnored private var expiry: Task<Void, Never>?

  func remove(_ id: UUID, using repository: DrinkRepository) {
    do {
      guard let removed = try repository.deleteSpendingOrThrow(id: id) else { return }
      recentlyRemoved = removed
      startExpiry()
    } catch {
      // As a drink's removal that wrote nothing: the timeline says why
      // (`DrinkStore.delete`), and the list is rebuilt with the entry in it.
      Diagnostics.appendTimeline("spending removal not written: \(error)")
      failedRemovals += 1
    }
  }

  func undo(using repository: DrinkRepository) {
    guard let removed = recentlyRemoved else { return }
    clear()
    do {
      // With a place a later version wrote, if it had one, which the record
      // cannot carry (ADR-0068's note).
      try repository.saveSpendingOrThrow(
        removed.record, recordedAt: removed.recordedAt, unknownPlace: removed.unknownPlace)
    } catch {
      // Nothing was written: offer it again rather than drop it, and say why,
      // as a drink's Undo does through `DrinkStore.save`.
      Diagnostics.appendTimeline("spending Undo not written: \(error)")
      recentlyRemoved = removed
      startExpiry()
    }
  }

  func clear() {
    expiry?.cancel()
    expiry = nil
    recentlyRemoved = nil
  }

  private func startExpiry() {
    expiry?.cancel()
    expiry = Task { [window] in
      try? await Task.sleep(for: window)
      guard !Task.isCancelled else { return }
      recentlyRemoved = nil
    }
  }
}

/// The bar a removal leaves for its Undo, the drinks' `UndoDeleteBar` in
/// spending's words: "Removed $24". The caller sets its margin: in a screen's
/// bottom inset it takes the screen margin, inside the day sheet none.
struct UndoSpendingBar: View {
  let removed: RemovedSpending
  var onUndo: () -> Void

  var body: some View {
    HStack(spacing: GlassTokens.Spacing.regular) {
      Text("Removed \(SpendingMoney.text(removed.record.amount))")
        .font(.subheadline)
        .foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
      Spacer()
      Button("Undo", action: onUndo)
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
    }
    .padding(.horizontal, GlassTokens.Spacing.cardPadding)
    .padding(.vertical, GlassTokens.Spacing.tight)
    .frame(minHeight: 48)
    .glassSurface(cornerRadius: GlassTokens.Radius.control)
    .transition(.move(edge: .bottom).combined(with: .opacity))
  }
}
