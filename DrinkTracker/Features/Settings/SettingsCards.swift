import ComponentsKit
import SwiftUI

// What the Settings page is built from: headed sections of the card Trends and the
// calendar use, holding rows with a line between each two (ADR-0072, from the owner's
// design canvas).

// MARK: - Sections and cards

/// A heading over its cards.
struct SettingsSection<Cards: View>: View {
  /// A key, not a String: a `String` here would reach `Text` through its verbatim
  /// initializer and never appear in the catalog.
  let title: LocalizedStringKey
  @ViewBuilder var cards: Cards

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      Text(title)
        .font(.footnote.weight(.medium))
        .foregroundStyle(.secondaryInk)
        // Capitals read as a label at the standard sizes; at accessibility
        // sizes they are harder to read and wrap more, so the title keeps its
        // own case there (the critique of 2026-12-14).
        .textCase(dynamicTypeSize.isAccessibilitySize ? nil : .uppercase)
        .fixedSize(horizontal: false, vertical: true)
        // A heading, so VoiceOver can move from section to section.
        .accessibilityAddTraits(.isHeader)

      cards
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// One card of rows, with a line between each two and, where the rows need
/// one, a title above them.
///
/// The surface is `SUCard`'s, so Settings, Trends and the calendar draw one
/// card: white in light, black in dark. Its glass is plain, never interactive:
/// on iOS 27 an interactive surface takes the taps of a segmented control on
/// it (the owner's device report of 2026-09-22).
struct SettingsCard<Rows: View>: View {
  var title: LocalizedStringKey? = nil
  @ViewBuilder var rows: Rows

  var body: some View {
    SUCard(model: .glassRows) {
      VStack(alignment: .leading, spacing: 0) {
        if let title {
          CardTitle(title)
            .padding(.top, GlassTokens.Spacing.regular)
        }
        // The lines are the card's, not the rows', so a row that comes or
        // goes takes its line with it.
        Group(subviews: rows) { rows in
          ForEach(rows) { row in
            if row.id != rows.first?.id { Divider() }
            row
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

extension View {
  /// A row's own space in a `SettingsCard`: 12 points above and below, which
  /// with the card's own 4 makes the 16 of every other card, and at least 52
  /// in all, so a row of one line is as easy to press as its neighbours. A row
  /// that is a button takes it inside its label, so all of it answers a tap.
  func settingsRow() -> some View {
    padding(.vertical, GlassTokens.Spacing.regular)
      .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
  }

  /// Does `action` each time the page comes up, and each time the app comes back
  /// with it up: for what a card says of things that change elsewhere, where
  /// nothing would have it drawn again.
  func onPageShown(perform action: @escaping () -> Void) -> some View {
    modifier(PageShown(action: action))
  }
}

private struct PageShown: ViewModifier {
  let action: () -> Void
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content
      .onAppear(perform: action)
      .onChange(of: scenePhase) { _, phase in
        if phase == .active { action() }
      }
  }
}

// MARK: - Words

/// What a row is, over what it means.
struct SettingsWords: View {
  let title: Text
  var caption: Text? = nil

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      title
        .font(.body)
        .foregroundStyle(.primary)
      caption?
        .font(.caption)
        .foregroundStyle(.secondaryInk)
    }
    .multilineTextAlignment(.leading)
    .fixedSize(horizontal: false, vertical: true)
  }
}

/// A card's explanation of the rows above it.
struct SettingsNote: View {
  let text: LocalizedStringKey

  init(_ text: LocalizedStringKey) { self.text = text }

  var body: some View {
    Text(text)
      .font(.caption)
      .foregroundStyle(.secondaryInk)
      .fixedSize(horizontal: false, vertical: true)
  }
}

// MARK: - Rows

/// A switch: its name over its caption. For a published comparison the caption
/// is the source, because a figure is never shown without saying where it came
/// from, and that holds for the switch that shows it.
///
/// A switch may carry a control that depends on it, in the same row beneath it:
/// the weekly average's "Compare with" (ADR-0039). There, its coming and going
/// reads as the switch's own effect. The accessory is the caller's, including
/// its `if`, so this view never reads the setting it is bound to.
struct SettingsSwitch<Accessory: View>: View {
  let title: LocalizedStringKey
  let caption: LocalizedStringKey
  @Binding var isOn: Bool
  @ViewBuilder var accessory: Accessory

  var body: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      Toggle(isOn: $isOn) {
        SettingsWords(title: Text(title), caption: Text(caption))
      }
      .tint(Color("AccentFill"))

      accessory
    }
    .settingsRow()
  }
}

extension SettingsSwitch where Accessory == EmptyView {
  init(title: LocalizedStringKey, caption: LocalizedStringKey, isOn: Binding<Bool>) {
    self.init(title: title, caption: caption, isOn: isOn) { EmptyView() }
  }
}

/// One choice among a few, as a row with a check.
struct SettingsChoiceRow: View {
  let title: Text
  var caption: Text? = nil
  let isSelected: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack {
        SettingsWords(title: title, caption: caption)
        Spacer()
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
          .font(.title3)
          .foregroundStyle(isSelected ? Color.accentColor : Color.secondaryInk)
          // The selected trait says this.
          .accessibilityHidden(true)
      }
      .settingsRow()
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
  }
}

/// A choice among two or three words: the system's segmented control, and at
/// accessibility sizes, where a segment's label barely grows while the page
/// around it does, rows with a check (the critique of 2026-12-14).
struct SettingsChoices<Value: Hashable>: View {
  struct Choice: Identifiable {
    let value: Value
    let label: LocalizedStringKey
    var id: Value { value }
  }

  /// What is being chosen, for VoiceOver on the segmented control. On screen
  /// the words above it say so.
  let title: LocalizedStringKey
  @Binding var selection: Value
  let choices: [Choice]

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    if dynamicTypeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(choices) { choice in
          if choice.id != choices.first?.id { Divider() }
          SettingsChoiceRow(title: Text(choice.label), isSelected: selection == choice.value) {
            withAnimation(.snappy) { selection = choice.value }
          }
        }
      }
    } else {
      Picker(title, selection: $selection) {
        ForEach(choices) { choice in
          Text(choice.label).tag(choice.value)
        }
      }
      .pickerStyle(.segmented)
    }
  }
}

/// A status to read, and under it, where something can put it right, the
/// button that does. The words carry the status; the icon repeats them.
///
/// It was drawn off the cards from 2026-12-14, because then a card on this page
/// was something to press. A card is now a group of rows, some of them notes,
/// and what can be pressed here is the button, which says so.
struct SettingsStatusRow<Fix: View>: View {
  let text: LocalizedStringKey
  let note: LocalizedStringKey?
  let symbol: String
  let tint: Color
  @ViewBuilder var fix: Fix

  @ScaledMetric(relativeTo: .body) private var iconColumn = settingsIconColumn

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: settingsIconSpacing) {
      Image(systemName: symbol)
        .foregroundStyle(tint)
        .frame(minWidth: iconColumn)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) {
        SettingsWords(title: Text(text), caption: note.map { Text($0) })
          .accessibilityElement(children: .combine)
        fix
      }
    }
    .settingsRow()
  }
}

/// The button under a status, in Undo's type (`UndoDeleteBar`).
struct SettingsFixButton: View {
  let title: LocalizedStringKey
  let action: () -> Void

  init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
    self.title = title
    self.action = action
  }

  var body: some View {
    Button(action: action) {
      Text(title)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Color.accentColor)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    // Its 44 points reach into the row's own space beneath it, so the row does
    // not stand taller for them.
    .padding(.bottom, -10)
  }
}

/// Something that opens: a page of the app, a page of the web, a share sheet.
/// The label only; the caller wraps it in what does the opening.
struct SettingsLinkRow: View {
  let title: LocalizedStringKey
  let symbol: String
  /// What the row's end says of where it goes: a chevron for a page of the
  /// app, an arrow for one outside it, nothing for a sheet.
  var tail: String? = nil

  @ScaledMetric(relativeTo: .body) private var iconColumn = settingsIconColumn

  var body: some View {
    HStack(spacing: settingsIconSpacing) {
      Image(systemName: symbol)
        .frame(minWidth: iconColumn)
        .accessibilityHidden(true)
      SettingsWords(title: Text(title))
      Spacer()
      if let tail {
        Image(systemName: tail)
          .font(.footnote)
          .foregroundStyle(.secondaryInk)
          .accessibilityHidden(true)
      }
    }
    .foregroundStyle(.primary)
    .settingsRow()
    .contentShape(.rect)
  }
}

/// The width a row's icon is centred in, scaled with its text, so that the
/// words of the rows of one card start on one line whatever their icons.
private let settingsIconColumn: CGFloat = 24
private let settingsIconSpacing: CGFloat = 10

extension Animation {
  /// How a card takes a new height, and the page beneath it its new place. Put
  /// on the binding that changes the height, so everything the change moves
  /// moves together, the card's own glass included.
  static var settingsCard: Animation { .smooth(duration: 0.22) }
}

extension CardVM {
  /// The app's card, for rows that bring their own space above and below
  /// (`settingsRow()`): the rows' 12 and these 4 are the 16 of `glass`.
  static var glassRows: CardVM {
    var model = CardVM.glass
    model.contentPaddings = .init(
      horizontal: GlassTokens.Spacing.cardPadding,
      vertical: GlassTokens.Spacing.cardPadding - GlassTokens.Spacing.regular
    )
    return model
  }
}
