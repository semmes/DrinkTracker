import AppIntents
import DrinkTrackerCore
import SwiftUI
import WidgetKit

/// The sizes and the sentences the host chooses: the watch face draws the
/// counter as the design drew it, and the iPhone's Lock Screen at the owner's
/// larger sizes and in its own shorter words (ADR-0061). Passed in rather than
/// decided here, so the shared view cannot change the face — the face's values
/// are `.face`, the default.
struct CounterComplicationMetrics {
  /// The tile's numeral, and through it the glyphs that stand in for it
  /// (three quarters of it).
  let figureSize: CGFloat
  /// The ＋'s glyph on the rectangular card.
  let plusGlyphSize: CGFloat
  /// The inline family's line on a day recorded as no alcohol.
  let inlineMarker: LocalizedStringKey
  /// The rectangular card's sentence on a day recorded as no alcohol, and what
  /// the card, the circle and the watch's corner speak then. The inline line
  /// speaks its own words, `inlineMarker`.
  let cardMarker: LocalizedStringKey
  /// Whether the card sets the no-alcohol sentence's size from its column
  /// (`LockScreenCard.markerSize`), so its longest word is never broken. The
  /// Lock Screen does; the face keeps the size and scale floor it was drawn
  /// with.
  var fitsMarkerToColumn = false

  /// The watch face's: a 24pt numeral and a 22pt ＋ (ADR-0046), and the
  /// reviewed sentence whole.
  static var face: CounterComplicationMetrics {
    CounterComplicationMetrics(
      figureSize: ComplicationCard.figureSize,
      plusGlyphSize: ComplicationCard.plusGlyphSize,
      inlineMarker: "Recorded as no alcohol today",
      cardMarker: "Recorded as no alcohol today"
    )
  }
}

/// The counter on an accessory family (watch Phase 6; ADR-0045, ADR-0046;
/// on the Lock Screen, ADR-0061): today's count in the day's band on every
/// family — one tile on the rectangular card and in the circular slot, a disc
/// in the watch's corner — with the sitting's dots on the watch's card while a
/// session runs and the watch's own "Show session pace" is on, and a ＋ on the
/// card that logs one drink without opening the app — `LogOneDrinkIntent` on
/// the watch, `LockScreenLogOneDrinkIntent` on the Lock Screen, where the card
/// also carries a − on a day with a drink (ADR-0062).
///
/// Every count is `.privacySensitive()`, and redacted — the watch off the
/// wrist, a locked phone — each family shows the drop glyph and the plural
/// words with the figure gone, never a blank (ADR-0045). The user's
/// per-glance hide does not reach the face (the owner's decision on the
/// design's fourth question); the system's redaction is what protects it.
///
/// Compiled into the watch complication and the iOS widget extension only.
/// The corner family and the sitting's dots exist on watchOS alone, behind
/// `#if os(watchOS)`.
struct CounterComplicationView: View {
  let entry: CounterEntry
  var metrics: CounterComplicationMetrics = .face

  @Environment(\.widgetFamily) private var family
  @Environment(\.redactionReasons) private var redaction
  @Environment(\.widgetRenderingMode) private var renderingMode

  private let scheme: ColorScheme = .dark

  /// A tinted face keeps each view's alpha and nothing else of its colour:
  /// every fill is drawn in one flat ink and whatever is accentable in the
  /// face's tint. A band's solid fill then became a bright block with the
  /// count at 1.3:1 on it, and the ＋ a blank disc — white glyph and blue
  /// fill are one ink there (both measured on a tinted Modular, 2026-09-18;
  /// the full-circle disc before it did the same). So on a tinted face the
  /// grounds go translucent and the figures stay solid: the count survives a
  /// tint, and the band, being colour, does not. The Lock Screen's vibrant
  /// mode is not full colour either, so the same rule draws it (ADR-0061).
  private var isTinted: Bool { renderingMode != .fullColor }

  /// Redacted by the system, or nothing to show: the figure goes, the band's
  /// fill with it (once the digits are gone the colour is the figure), and
  /// the words are the plural — a singular noun under a glyph is a count of
  /// one.
  private var isFigureless: Bool { redaction.contains(.privacy) || entry.isUnavailable }
  private var isMarked: Bool { entry.band == .alcoholFree }

  /// Whether the marker is *shown*. Redaction wins over it: a day recorded as
  /// no alcohol is a fact about the day, and if the drinking days go behind
  /// the drop glyph while the dry ones keep their check, the glyph itself
  /// states what the reader did (ADR-0045 — private beats glanceable).
  private var showsMarker: Bool { isMarked && !isFigureless }

  var body: some View {
    switch family {
    case .accessoryRectangular: rectangular
    case .accessoryInline: inline
    #if os(watchOS)
    case .accessoryCorner: corner
    #endif
    default: circular
    }
  }

  // MARK: Families

  /// The circular: the card's own tile in a clear slot, and nothing else —
  /// so on the face it reads as the calendar's rounded mark, not as a disc
  /// (the owner's design, 2026-09-18; ADR-0046's amendment of that date). It
  /// had filled the whole circle with the band and set the count at 34; the
  /// tile is as large as the round mask allows and the figure is the card's.
  /// The slot's size is the watch's and the face's, so it is read, never
  /// assumed. No unit noun, by the owner's device pass (2026-09-15): the face
  /// draws its own label, and VoiceOver speaks the whole sentence.
  private var circular: some View {
    GeometryReader { slot in
      tile(side: ComplicationTile.side(forSlotDiameter: min(slot.size.width, slot.size.height)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spokenLabel)
    .containerBackground(for: .widget) { Color.clear }
  }

  #if os(watchOS)
  /// The corner: the disc with the count, the day's words along the curve —
  /// the words only, never the count, which would print past redaction.
  private var corner: some View {
    ZStack {
      disc(radius: nil)
      figure(size: 22)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spokenLabel)
    .widgetLabel(curvedLabel)
    .containerBackground(for: .widget) { Color.clear }
  }
  #endif

  /// Text only, no block — the one family where redaction means the figure
  /// simply goes and the words stay.
  private var inline: some View {
    Label {
      if showsMarker {
        Text(metrics.inlineMarker)
      } else if isFigureless {
        Text("drinks today")
      } else {
        Text(countLabel)
          .privacySensitive()
      }
    } icon: {
      // Decorative: a catalog image otherwise speaks its asset name, and the
      // words beside it are the label (ADR-0036).
      Image(decorative: showsMarker ? DrinkType.Symbol.alcoholFree : DrinkType.Symbol.standard)
    }
    .containerBackground(for: .widget) { Color.clear }
  }

  /// The card: the tile, the unit word, the sitting's dots while one runs and
  /// the watch's switch shows it, and the ＋ (`plusButton`, the host's own
  /// intent) — parameterless, so it structurally cannot repeat the home-screen dispatch
  /// bug a promptable parameter once caused (the watch plan, Phase 6).
  ///
  /// The real family is about 177 × 80pt on a 46mm watch, not the 264 × 118
  /// the design drew it at, so the tile and the ＋ are 44 and the ≈ line is
  /// not shown — the same trade the home-screen widget's small family makes
  /// — and the dots take a row of their own beneath.
  ///
  /// And it is not one size: 181pt of content on a 46mm face, 138 in a 40mm
  /// Smart Stack, where this row truncated its words ("drinks t…", "Recorded
  /// as no al…"). The tile and the ＋ keep their 44 — the ＋ is a touch
  /// target — so on a card too narrow for one line at full size the words
  /// give instead: they wrap, they take the whole column between the two, and
  /// the gaps close to the watch counter's 4 (`ComplicationCard`, tier-1
  /// tested against every case size's width). A wide card — the 46mm in both
  /// of its contexts — is drawn exactly as it always was. The width is the
  /// system's, so it is read, never assumed. Every box the Lock Screen gives
  /// is narrow, 136 to 158pt (`LockScreenCard`).
  ///
  /// On the Lock Screen, a day with a drink draws the row instead (ADR-0062):
  /// − · tile · ＋ over one line of the day's words, the − removing today's
  /// newest drink when Health does not own it and dimmed when it does. An empty
  /// day, a day recorded as no alcohol and every figureless state keep the
  /// face's card, with nothing to remove (`LockScreenCard.drawsRow`). The
  /// watch's card has no −; its path below is the face's, unchanged.
  private var rectangular: some View {
    GeometryReader { card in
      #if os(iOS)
      if LockScreenCard.drawsRow(
        drinkCount: entry.drinkCount, isMarked: isMarked, isFigureless: isFigureless,
        contentWidth: card.size.width
      ) {
        removalRow(contentWidth: card.size.width)
      } else {
        faceCard(card)
      }
      #else
      faceCard(card)
      #endif
    }
    .containerBackground(.fill.tertiary, for: .widget)
  }

  /// The face's card: tile · words · ＋ — on the watch always, on the Lock
  /// Screen whenever there is nothing to remove.
  private func faceCard(_ card: GeometryProxy) -> some View {
    let isNarrow = ComplicationCard.isNarrow(contentWidth: card.size.width)

    return VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: isNarrow ? ComplicationCard.narrowGap : ComplicationCard.gap) {
        tile(side: ComplicationTile.cardSide)
          // The words beside it carry the count to VoiceOver; the tile would
          // otherwise speak it a second time, which the circular and corner
          // families avoid by being one element.
          .accessibilityHidden(true)

        Text(showsMarker ? metrics.cardMarker : unitWordToday)
          .font(.system(size: wordsSize(forCardWidth: card.size.width)))
          .foregroundStyle(.secondary)
          .lineLimit(ComplicationCard.lineLimit(isMarker: showsMarker, isNarrow: isNarrow))
          .minimumScaleFactor(ComplicationCard.minimumScale)
          // Narrow, the words fill the column themselves, so the Spacer —
          // and the second gap it keeps — can go.
          .frame(maxWidth: isNarrow ? .infinity : nil, alignment: .leading)
          .accessibilityLabel(spokenLabel)

        if !isNarrow {
          Spacer(minLength: 0)
        }

        // No ＋ while the store cannot be opened: the intent would fail
        // against it.
        if !entry.isUnavailable {
          plusButton
        }
      }

      #if os(watchOS)
      if let session = entry.session {
        let row = SessionPace.dotRow(forCount: session.count)
        SessionDots(
          count: isFigureless ? SessionPace.dotMaximum : row.dots,
          band: entry.sessionBand,
          ringed: entry.sessionBand == nil || isFigureless,
          size: 6, gap: 4
        )
        .accessibilityHidden(true)
      }
      #endif
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  #if os(iOS)
  /// The Lock Screen's row: − · tile · ＋, three 44s, over one line of the
  /// day's words centred under them — the layout the owner kept on Phase 0's
  /// renders, at the 30pt numeral and 28pt glyphs. The gaps are 4pt where the
  /// box holds 140 and 2 in the iPad mini's 136; the row runs a little past
  /// the shorter boxes' height into the layout inset, which the system draws
  /// rather than clips (`LockScreenCard`, rendered on the SE and the iPad mini).
  private func removalRow(contentWidth width: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: LockScreenCard.rowWordsSpacing) {
      HStack(spacing: LockScreenCard.rowGap(forContentWidth: width)) {
        minusButton
        tile(side: ComplicationTile.cardSide)
          // The words carry the count to VoiceOver, as on the face's card.
          .accessibilityHidden(true)
        plusButton
      }
      Text(unitWordToday)
        .font(.system(size: LockScreenCard.wordsSize))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(ComplicationCard.minimumScale)
        .frame(width: LockScreenCard.rowWidth(forContentWidth: width), alignment: .center)
        .accessibilityLabel(spokenLabel)
        // The count first, then the two buttons, rather than "Remove one
        // drink" before the reader has heard what there is to remove.
        .accessibilitySortPriority(1)
    }
    .accessibilityElement(children: .contain)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  /// The −: today's newest drink, when Health does not own it, through the
  /// Lock Screen's own intent (ADR-0062) — decided again from the store at the
  /// tap. Dimmed and disabled when the timeline read a drink it may not remove:
  /// the glyph in tertiary ink at half opacity, 1.51:1 on its disc on a dark
  /// wallpaper (Phase 0's measurement of exactly this treatment) — plainly
  /// inactive, which is what it is for. No toast: a widget has none, so the
  /// count is the receipt and the dimmed disc the refusal (ADR-0043's cost).
  private var minusButton: some View {
    Button(intent: LockScreenRemoveOneDrinkIntent()) {
      Image(systemName: "minus")
        // The ＋'s glyph size: the two discs are one pair.
        .font(.system(size: metrics.plusGlyphSize, weight: .semibold))
        .foregroundStyle(entry.canRemove ? AnyShapeStyle(Color.white) : AnyShapeStyle(.tertiary))
        .frame(width: ComplicationCard.plusSide, height: ComplicationCard.plusSide)
        .background(plusGround, in: .circle)
        .opacity(entry.canRemove ? 1 : 0.5)
        .contentShape(.circle)
    }
    .buttonStyle(.borderless)
    .disabled(!entry.canRemove)
    .accessibilityLabel("Remove one drink")
  }
  #endif

  /// The ＋. On the Lock Screen it is the Lock Screen's own intent, so its
  /// breadcrumbs say which surface ran (ADR-0062); on the watch's card, the
  /// counter's mirror as always. No `.buttonStyle(.plain)` — in a widget that
  /// suppresses interaction handling entirely (the home-screen widget's
  /// lesson).
  @ViewBuilder
  private var plusButton: some View {
    #if os(iOS)
    Button(intent: LockScreenLogOneDrinkIntent()) { plusGlyph }
      .buttonStyle(.borderless)
      .accessibilityLabel("Log one drink")
    #else
    Button(intent: LogOneDrinkIntent()) { plusGlyph }
      .buttonStyle(.borderless)
      .accessibilityLabel("Log one drink")
    #endif
  }

  private var plusGlyph: some View {
    Image(systemName: "plus")
      .font(.system(size: metrics.plusGlyphSize, weight: .semibold))
      .foregroundStyle(.white)
      .frame(width: ComplicationCard.plusSide, height: ComplicationCard.plusSide)
      .background(plusGround, in: .circle)
      .contentShape(.circle)
  }

  // MARK: Parts

  /// The count's tile, the one view the rectangular card and the circular
  /// slot both draw, so the two cannot drift apart again: the ground at the
  /// card's own corner proportion, and the figure at the card's own size
  /// whatever the side — a smaller tile is a smaller ground, not a smaller
  /// number (`ComplicationTile`, tier-1 tested).
  private func tile(side: CGFloat) -> some View {
    ZStack {
      disc(radius: ComplicationTile.cornerRadius(forSide: side))
      figure(size: metrics.figureSize)
    }
    .frame(width: side, height: side)
  }

  /// The band's fill, or a translucent ground on a day with no band to show
  /// — unlogged, recorded as no alcohol (off the ramp), figureless, when the
  /// colour would be the figure, or on a tinted face, where it cannot be
  /// drawn (`isTinted`). A radius draws the tile; none, the corner family's
  /// disc on the system's own ground.
  @ViewBuilder
  private func disc(radius: CGFloat?) -> some View {
    let band = entry.band
    if !isFigureless, !isTinted, band != .unlogged, band != .alcoholFree {
      if let radius {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
          .fill(IntensityPalette.fill(band, scheme: scheme))
      } else {
        Circle().fill(IntensityPalette.fill(band, scheme: scheme))
      }
    } else if let radius {
      RoundedRectangle(cornerRadius: radius, style: .continuous)
        .fill(.quaternary)
    } else {
      AccessoryWidgetBackground()
    }
  }

  /// The count in the band's ink — or, figureless, the drop glyph; on a day
  /// recorded as no alcohol, that glyph.
  @ViewBuilder
  private func figure(size: CGFloat) -> some View {
    if showsMarker {
      Image(decorative: DrinkType.Symbol.alcoholFree)
        .font(.system(size: size * 0.75, weight: .semibold))
        .foregroundStyle(.primary)
        .widgetAccentable()
    } else if isFigureless {
      Image(decorative: DrinkType.Symbol.standard)
        .font(.system(size: size * 0.75, weight: .semibold))
        .foregroundStyle(.primary)
        .widgetAccentable()
    } else {
      Text(entry.drinkCount, format: .number)
        .font(.system(size: size, weight: .semibold, design: .rounded))
        .monospacedDigit()
        // Three digits shrink to fit the tile and never wrap inside it.
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(ink)
        .privacySensitive()
        .widgetAccentable()
    }
  }

  private var ink: Color {
    let band = entry.band
    return band == .unlogged || band == .alcoholFree || isFigureless || isTinted
      ? .primary
      : IntensityPalette.ink(band, scheme: scheme)
  }

  /// The ＋'s disc: the accent fill, or on a tinted face the tile's own
  /// translucent ground, so the glyph is not drawn in the ink of its disc.
  private var plusGround: AnyShapeStyle {
    isTinted ? AnyShapeStyle(.quaternary) : AnyShapeStyle(Color("AccentFill"))
  }

  /// 11pt, the face's; on the Lock Screen, the no-alcohol sentence at the
  /// size its column holds the sentence's longest word at, which for "No
  /// alcohol today" is the full 11pt in every box (`LockScreenCard`).
  private func wordsSize(forCardWidth width: CGFloat) -> CGFloat {
    guard showsMarker, metrics.fitsMarkerToColumn else { return 11 }
    return LockScreenCard.markerSize(forColumn: ComplicationCard.wordsColumn(forContentWidth: width))
  }

  private var unitWordToday: LocalizedStringKey {
    !isFigureless && entry.drinkCount == 1 ? "drink today" : "drinks today"
  }

  #if os(watchOS)
  /// The corner's curved words: the day's, never its count.
  private var curvedLabel: LocalizedStringKey {
    showsMarker ? "Recorded as no alcohol today" : unitWordToday
  }
  #endif

  /// A whole key per branch, carrying the count, so a catalog can hold real
  /// plural variations — the home-screen widget's own two keys.
  private var countLabel: LocalizedStringKey {
    entry.drinkCount == 1
      ? "\(entry.drinkCount) drink today"
      : "\(entry.drinkCount) drinks today"
  }

  /// What VoiceOver hears: the count, the marker, or — redacted, with the
  /// watch off the wrist or the phone locked — the words alone. The system
  /// redacts the numeral's pixels but not a label written by hand, and a
  /// locked face that speaks the count is the same disclosure the glyph
  /// exists to close. ADR-0045's "hiding does not change what VoiceOver
  /// speaks" is about the user's own tap on the counter, not about the
  /// system's lock.
  private var spokenLabel: LocalizedStringKey {
    if showsMarker { return metrics.cardMarker }
    if isFigureless { return "drinks today" }
    return countLabel
  }
}
