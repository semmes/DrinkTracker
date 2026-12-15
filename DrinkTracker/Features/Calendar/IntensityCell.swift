import DrinkTrackerCore
import SwiftUI

/// One day in a calendar grid.
///
/// Used at two very different sizes — a tappable cell in the month view, a few
/// points across in the year view — so everything scales from `side` rather than
/// being fixed.
struct IntensityCell: View {
  let day: CalendarDay
  /// Shown in the month view; omitted in the year view, where there is no room.
  var showsDayNumber: Bool = true
  var side: CGFloat = 40
  var isToday: Bool = false
  /// Part of an in-progress drag selection on the month grid.
  var isSelected: Bool = false
  /// Passed in rather than read from the environment, matching `DrinkRow`: the
  /// year view renders 365 of these.
  var region: Region = .unitedStates
  /// The day's spending, drawn under the date in the month view while Track
  /// spending is on (the owner's pick of the design's "The calendar month,
  /// both at once", 2026-12-14). Nil for a day with nothing recorded, which
  /// draws no figure, never a zero; always nil in the year view, which draws
  /// no dates.
  var spending: CalendarDaySpending? = nil

  @Environment(\.colorScheme) private var scheme

  private var intensity: DayIntensity { day.intensity }

  private var cornerRadius: CGFloat {
    // Proportional so the year view's small cells don't end up looking like pills.
    max(3, side * 0.28)
  }

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        .fill(IntensityPalette.fill(intensity, scheme: scheme))

      // Second encoding channel, so "recorded but empty" is separable from "not
      // recorded" without relying on colour at all.
      if IntensityPalette.isOutlined(intensity) {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .strokeBorder(Color.primary.opacity(0.35), lineWidth: max(1, side * 0.04))
      }

      if isToday {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .strokeBorder(Color.accentColor, lineWidth: max(1.5, side * 0.06))
      }

      // A wash and a ring rather than a solid accent fill: the day's own intensity
      // colour has to stay legible underneath, because what's selected still shows
      // what's recorded. The wash goes only on blank days — the ones a bulk fill
      // can write to — so the highlight itself previews which days the action will
      // touch; recorded days get the ring alone (Tallyist prototype handoff).
      // Strokes count as glyphs, so the text accent is right here (design review
      // R2 — only solid fills under white labels need AccentFill).
      if isSelected {
        if !intensity.isRecorded {
          RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.accentColor.opacity(0.15))
        }
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .strokeBorder(Color.accentColor, lineWidth: max(1.5, side * 0.06))
      }

      if showsDayNumber {
        if let spending {
          // The date moves up to make room, as the design draws it. A day with
          // nothing recorded keeps its date centred, drawn exactly as before.
          VStack(spacing: side * 0.02) {
            dayNumberText
            spendingFigure(spending)
          }
        } else {
          dayNumberText
        }
      }
    }
    .frame(width: side, height: side)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityAddTraits(.isButton)
  }

  private var dayNumber: Int {
    Calendar.current.component(.day, from: day.date)
  }

  private var dayNumberText: some View {
    Text("\(dayNumber)")
      .font(.system(size: side * 0.38, weight: intensity.isRecorded ? .semibold : .regular))
      .foregroundStyle(IntensityPalette.ink(intensity, scheme: scheme))
      .minimumScaleFactor(0.6)
  }

  /// The sizes the exact figure may take, as a share of its own, before it
  /// is shortened: never below half.
  private static let figureScales: [CGFloat] = [1, 0.9, 0.8, 0.7, 0.6, 0.5]

  /// The figure on a plate of the page's own ground, in the label's ink. Money
  /// takes no colour: the shades are the drinks' (ADR-0007), and the plate
  /// keeps the figure legible on every one of them in both appearances, where
  /// the shade's own white ink measures 4.42:1 on the 3–5 band. Sized off the
  /// cell like the date. A figure wider than the cell's inside, with cents or
  /// four digits on a small phone, takes the first smaller size that fits;
  /// one that fits at none of them is shortened and marked so, never cut
  /// short (`CalendarDaySpending.shortened`), and each candidate is measured
  /// by SwiftUI itself, so the one drawn fits.
  private func spendingFigure(_ spending: CalendarDaySpending) -> some View {
    let size = side * 0.22
    let figure = spending.figure
    return ViewThatFits(in: .horizontal) {
      ForEach(Self.figureScales, id: \.self) { scale in
        figureText(figure, size: size * scale)
      }
      figureText(spending.shortened, size: size)
        .minimumScaleFactor(0.5)
    }
    .padding(.horizontal, size * 0.35)
    .frame(height: size * 1.4)
    .background(Capsule().fill(Color(.systemBackground).opacity(0.94)))
    // Clear of the today and selection strokes, which run the cell's edge.
    .frame(maxWidth: side - 2 * max(4, side * 0.09))
  }

  private func figureText(_ figure: String, size: CGFloat) -> some View {
    Text(verbatim: figure)
      .font(.system(size: size, weight: .semibold, design: .rounded))
      .foregroundStyle(Color.primary)
      .lineLimit(1)
  }

  /// Colour carries nothing here — the label says the date and the amount outright,
  /// which is the only version of this cell a VoiceOver user gets.
  private var accessibilityLabel: Text {
    let date = day.date.formatted(.dateTime.month(.wide).day())
    let amount: String
    if intensity.isRecorded && intensity != .alcoholFree {
      amount = StandardDrink.amountPhrase(day.standardDrinks, region: region)
    } else if intensity == .unlogged && spending != nil {
      // The package's "nothing logged" would be untrue of a day with spending
      // recorded: it is the drinks that went unlogged.
      amount = String(localized: "no drinks logged")
    } else {
      amount = intensity.accessibilityDescription
    }
    // Both halves arrive translated already — the date from a locale format, the
    // amount from the package — so "Today" is the only word left to translate.
    // The other branch written as a key would be "%@, %@": two placeholders and
    // a comma, which asks a translator to localize punctuation.
    if let spending {
      // Every currency's sum said outright, since the figure shows one.
      return isToday
        ? Text("Today, \(date), \(amount), spent \(spending.spoken)")
        : Text("\(date), \(amount), spent \(spending.spoken)")
    }
    return isToday
      ? Text("Today, \(date), \(amount)")
      : Text(verbatim: "\(date), \(amount)")
  }
}

// `DayIntensity.legendOrder` and `legendKey` live in
// `Shared/DayIntensity+Legend.swift` since the watch's Phase 3: the wrist's
// legend names the same four bands.

/// Legend for the intensity ramp.
///
/// Always present. The ramp is readable without it, but a legend is what makes the
/// buckets' boundaries explicit — "1–2" is a fact about the data, not something a
/// reader should have to infer from a shade.
struct IntensityLegend: View {
  /// The year view is dense enough that a wrapped single line reads better than
  /// the two-column layout the month view uses.
  var isCompact: Bool = false

  @Environment(\.colorScheme) private var scheme

  var body: some View {
    FlowLayout(spacing: GlassTokens.Spacing.regular) {
      ForEach(DayIntensity.legendOrder, id: \.self) { intensity in
        HStack(spacing: 6) {
          swatch(intensity)
          Text(intensity.legendKey)
            .font(.caption)
            .foregroundStyle(.secondaryInk)
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  private func swatch(_ intensity: DayIntensity) -> some View {
    let side: CGFloat = isCompact ? 12 : 14
    return ZStack {
      RoundedRectangle(cornerRadius: 4, style: .continuous)
        .fill(IntensityPalette.fill(intensity, scheme: scheme))
      RoundedRectangle(cornerRadius: 4, style: .continuous)
        .strokeBorder(
          // The unlogged swatch has no fill, so without a hairline there would be
          // nothing beside its label at all.
          IntensityPalette.isOutlined(intensity) || intensity == .unlogged
            ? Color.primary.opacity(0.35)
            : .clear,
          lineWidth: 1
        )
    }
    .frame(width: side, height: side)
  }
}
