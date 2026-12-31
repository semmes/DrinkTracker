import DrinkTrackerCore
import SwiftUI

/// Heart rate around a day's first drink, the last two rows of the card of
/// Apple Health figures (ADR-0073): the two hours before it and the three
/// after, each beside the same hours on days recorded as no alcohol.
///
/// They are for people who take the watch off at night, whom the four rows
/// above leave out. The card's rules hold here too: two averages, the days
/// behind each, and nothing about the difference. These two add one more:
/// **before is never set against after**, on screen or aloud, because heart
/// rate falls through an evening with no drink in it.
enum FirstDrinkRow: CaseIterable {
  case before
  case after

  func figures(in figures: FirstDrinkFigures) -> PairedFigures {
    switch self {
    case .before: figures.before
    case .after: figures.after
    }
  }
}

/// The two rows as rows of the card's own `Grid`, so their figures stand under
/// the card's two heads.
struct FirstDrinkTableRows: View {
  let figures: FirstDrinkFigures
  let figureColumn: CGFloat

  var body: some View {
    ForEach(FirstDrinkRow.allCases, id: \.self) { row in
      let figures = row.figures(in: figures)
      Divider().opacity(row == .before ? 1 : 0.7)

      GridRow(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(row.name)
            .font(.subheadline)
            .foregroundStyle(.primary)
          // Days, not nights: these are the hours of an evening, and the
          // reader may be awake for all of them.
          Text("\(figures.drinks.countText) and \(figures.noDrinks.countText) days")
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .gridColumnAlignment(.leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(HealthPairingCopy.rowSentence(row, figures))

        FirstDrinkCell(figure: figures.drinks, width: figureColumn)
        FirstDrinkCell(figure: figures.noDrinks, width: figureColumn)
      }
      .padding(.vertical, GlassTokens.Spacing.tight)
    }
  }
}

private struct FirstDrinkCell: View {
  let figure: PairedFigures.Figure
  let width: CGFloat

  var body: some View {
    PairedFigureCell(
      figure: Text(verbatim: HealthPairingCopy.beatsPerMinute(figure.average)), unit: Text("bpm"),
      average: figure.average, width: width)
      .accessibilityHidden(true)
  }
}

/// The same two rows at the sizes where the card's table folds: each row's
/// name over the sentences VoiceOver reads.
struct FirstDrinkSentences: View {
  let figures: FirstDrinkFigures

  var body: some View {
    ForEach(FirstDrinkRow.allCases, id: \.self) { row in
      let figures = row.figures(in: figures)
      if row != .before {
        Divider().opacity(0.7)
      }
      PairedSentences(
        name: row.name,
        drinks: HealthPairingCopy.drinksSentence(figures.drinks),
        noDrinks: HealthPairingCopy.noDrinksSentence(figures.noDrinks),
        spoken: HealthPairingCopy.rowSentence(row, figures))
    }
  }
}

// MARK: - Copy

extension FirstDrinkRow {
  var name: LocalizedStringKey {
    switch self {
    case .before: "Two hours before"
    case .after: "Three hours after"
    }
  }
}

extension HealthPairingCopy {
  static func drinksSentence(_ figure: PairedFigures.Figure) -> LocalizedStringKey {
    "On days you logged drinks, \(beatsPerMinute(figure.average)) beats per minute, over \(figure.nights) days."
  }

  /// "In the same hours", because those days have no first drink to be near.
  static func noDrinksSentence(_ figure: PairedFigures.Figure) -> LocalizedStringKey {
    "In the same hours on days recorded as no alcohol, \(beatsPerMinute(figure.average)) beats per minute, over \(figure.nights) days."
  }

  /// The row as VoiceOver reads it. It says what the row is by itself, since
  /// it is reached without the label above it.
  static func rowSentence(_ row: FirstDrinkRow, _ figures: PairedFigures) -> LocalizedStringKey {
    switch row {
    case .before:
      "Heart rate in the two hours before your first drink. On days you logged drinks, \(beatsPerMinute(figures.drinks.average)) beats per minute, over \(figures.drinks.nights) days. In the same hours on days recorded as no alcohol, \(beatsPerMinute(figures.noDrinks.average)) beats per minute, over \(figures.noDrinks.nights) days."
    case .after:
      "Heart rate in the three hours after your first drink. On days you logged drinks, \(beatsPerMinute(figures.drinks.average)) beats per minute, over \(figures.drinks.nights) days. In the same hours on days recorded as no alcohol, \(beatsPerMinute(figures.noDrinks.average)) beats per minute, over \(figures.noDrinks.nights) days."
    }
  }
}
