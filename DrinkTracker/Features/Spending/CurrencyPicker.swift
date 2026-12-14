import DrinkTrackerCore
import SwiftUI

/// The currency of one spending entry (ADR-0067's amendment of 2026-12-14),
/// pushed from the code under the sheet's amount, the design's "USD ▾".
///
/// The device's currency first, the one every new entry starts in; then the
/// log's other currencies, the most recently recorded first; then every other
/// currency Foundation lists, by name, with search (`CurrencyChoices`). A pick
/// is the entry's alone and nothing remembers it, so a trip abroad leaves
/// nothing behind in the next entry.
struct CurrencyPicker: View {
  @Binding var selection: String
  let choices: CurrencyChoices

  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @State private var query = ""

  var body: some View {
    let matches = choices.matching(query)
    List {
      if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        Section {
          row(choices.device)
        } footer: {
          Text("New entries start in this currency.")
        }
        if !choices.used.isEmpty {
          Section("Used before") {
            ForEach(choices.used, id: \.self) { row($0) }
          }
        }
        Section("All currencies") {
          ForEach(choices.others, id: \.self) { row($0) }
        }
      } else {
        ForEach(matches, id: \.self) { row($0) }
      }
    }
    .overlay {
      if matches.isEmpty {
        ContentUnavailableView.search(text: query)
      }
    }
    .navigationTitle("Currency")
    .navigationBarTitleDisplayMode(.inline)
    .searchable(text: $query)
  }

  /// A currency's name, its code, and a check on the entry's own. Choosing
  /// one returns to the sheet. At accessibility sizes the code goes under the
  /// name, which beside it broke mid-word ("Dol-lar", rendered at the largest
  /// size, 2026-12-14).
  private func row(_ code: String) -> some View {
    let isSelected = code == selection
    return Button {
      selection = code
      dismiss()
    } label: {
      HStack(spacing: GlassTokens.Spacing.regular) {
        if dynamicTypeSize.isAccessibilitySize {
          VStack(alignment: .leading, spacing: 2) {
            name(of: code)
            Text(verbatim: code)
              .foregroundStyle(.secondaryInk)
          }
          Spacer(minLength: GlassTokens.Spacing.tight)
        } else {
          name(of: code)
          Spacer(minLength: GlassTokens.Spacing.tight)
          Text(verbatim: code)
            .foregroundStyle(.secondaryInk)
        }
        Image(systemName: "checkmark")
          .font(.body.weight(.semibold))
          .foregroundStyle(Color.accentColor)
          .opacity(isSelected ? 1 : 0)
          .accessibilityHidden(true)
      }
      .contentShape(.rect)
    }
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  private func name(of code: String) -> some View {
    // The label colour: in a list, a button's `.primary` is its tint.
    Text(verbatim: choices.name(of: code))
      .foregroundStyle(Color.primary)
  }
}
