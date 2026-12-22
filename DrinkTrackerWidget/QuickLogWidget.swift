import AppIntents
import DrinkTrackerCore
import SwiftData
import SwiftUI
import WidgetKit

/// Home-screen counter widget.
///
/// Mirrors Today's primary control: the count of drinks, and a ＋ that logs one
/// seeded drink in a single tap. The typed quick-add buttons this widget used to
/// carry are retired; the app's typed path is the "Add drink type" link on Today
/// (ADR-0009's amendment, ADR-0034), and the widget follows
/// the same count-first model — one mental model on both surfaces.
///
/// Both families have a − (ADR-0062): it removes today's newest drink when
/// Health does not own it — the watch's rule, ADR-0043 — and is dimmed
/// otherwise, because a drink the app has already mirrored to Health carries
/// a sample only the app can retire. On the medium it stands before the ＋.
/// On the small family the count and its words go across the top and the −
/// and the ＋ in a row beneath, because beside the count the row cannot hold a
/// second disc on any iPhone (the owner's option B, ADR-0062's amendment).
///
/// Tone matches the rest of the app: today's numbers and nothing else. No goal,
/// no streak, no colour that reads as a verdict.
struct QuickLogWidget: Widget {
  static let kind = "QuickLogWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Self.kind, provider: QuickLogProvider()) { entry in
      QuickLogWidgetView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Tallyist")
    .description("See today's count and log a drink in one tap.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

// MARK: - Timeline

struct QuickLogEntry: TimelineEntry {
  let date: Date
  /// Number of drinks logged today — the widget's headline, matching Today.
  let drinkCount: Int
  /// The same day expressed in the current region's units, for the caption.
  let total: Double
  let region: Region
  /// The store could not be read, so there is no count to show. Drawn as the
  /// drop glyph and the words with no figure, no ＋ and no − — never as a zero,
  /// which would be indistinguishable from a day with nothing logged
  /// (ADR-0004, ADR-0047; the watch complication's Phase 6 treatment).
  var isUnavailable = false
  /// Whether today's newest drink is one the − may remove
  /// (`LoggedDrink.removableNewest`, ADR-0043), read with the count, for the
  /// drawing only: the tap decides again from the store (ADR-0062).
  var canRemove = false

  static let placeholder = QuickLogEntry(
    date: Date(timeIntervalSince1970: 0),
    drinkCount: 2,
    total: 2,
    region: .unitedStates,
    canRemove: true
  )

  static func unavailable(at date: Date, region: Region) -> QuickLogEntry {
    QuickLogEntry(date: date, drinkCount: 0, total: 0, region: region, isUnavailable: true)
  }

  /// What the widget says at `date` of a day already read.
  static func standing(_ figures: DayFigures, at date: Date, region: Region) -> QuickLogEntry {
    let standing = figures.standing(at: date)
    return QuickLogEntry(
      date: date, drinkCount: standing.count, total: standing.total, region: region,
      canRemove: standing.canRemove
    )
  }
}

struct QuickLogProvider: TimelineProvider {
  func placeholder(in context: Context) -> QuickLogEntry {
    .placeholder
  }

  func getSnapshot(in context: Context, completion: @escaping (QuickLogEntry) -> Void) {
    if context.isPreview {
      completion(.placeholder)
      return
    }
    let now = Date()
    let region = AppSettings.storedRegion()
    completion(
      figures(at: now, region: region).map { .standing($0, at: now, region: region) }
        ?? .unavailable(at: now, region: region)
    )
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<QuickLogEntry>) -> Void) {
    let now = Date()
    let region = AppSettings.storedRegion()
    let figures = figures(at: now, region: region)
    // The build that runs after midnight is also when the control's count
    // goes stale, and nothing else asks it to read again (ADR-0063's
    // amendment).
    CounterSurfaces.reloadControlIfStale(now: now)

    // An unreadable store tries again in fifteen minutes rather than holding
    // its glyph until midnight, the complication's policy.
    guard let figures else {
      completion(Timeline(
        entries: [.unavailable(at: now, region: region)], policy: .after(now.addingTimeInterval(15 * 60))
      ))
      return
    }

    // Two entries: the day as it was read, and the next one from its first
    // moment, with nothing in it. Asking for a refresh at midnight is not
    // enough, because the system makes it when it chooses, and until then
    // yesterday's count stood as "drinks today" (ADR-0047's amendment).
    //
    // Between midnights the widget is told to redraw, not polled: the ＋
    // reloads it when it logs, the app reloads it on its own writes, and —
    // since ADR-0047 — the app also reloads it when a CloudKit import lands and
    // when the app leaves the foreground, which are the moments a drink logged
    // on the watch or another device reaches this store.
    let dates = [now, figures.end].compactMap { $0 }
    completion(Timeline(
      entries: dates.map { .standing(figures, at: $0, region: region) },
      policy: .after(figures.end ?? now.addingTimeInterval(3600))
    ))
  }

  /// Today, read from the store, or nil when it could not be read.
  ///
  /// Timeline callbacks run off the main actor, so this builds its own
  /// `ModelContext` rather than touching the container's `mainContext`.
  ///
  /// No `try?` anywhere on the read path, on purpose. Each of the three ways
  /// this could fail used to become `drinkCount: 0` with nothing recorded,
  /// which reads as a day with nothing logged. Each now draws the unavailable
  /// state. A failed open or read also leaves a line in the diagnostic
  /// timeline saying which; a missing App Group cannot, because the timeline
  /// lives in the App Group — that failure is the glyph on the widget with no
  /// widget lines in Settings' timeline at all.
  private func figures(at now: Date, region: Region) -> DayFigures? {
    // Without the App Group, `make()` opens a private store of this
    // extension's own and returns normally — an empty log that is not the
    // user's. Check first, because nothing downstream would throw.
    guard AppGroup.isAvailable else { return nil }

    let opened: (container: ModelContainer, mode: String)
    do {
      opened = try SharedModelContainer.open()
    } catch {
      Diagnostics.appendTimelineCollapsingRepeats("widget: store did not open — \(error)")
      return nil
    }

    do {
      let repository = DrinkRepository(context: ModelContext(opened.container))
      let todays = try repository.drinksOrThrow(on: now)
      // Collapsed, as the Lock Screen's and the control's lines are: one reload
      // builds the timeline about four times in a second, and four identical
      // lines pushed a tap's intent lines out of the twenty-line timeline.
      Diagnostics.appendTimelineCollapsingRepeats("widget: read \(todays.count) · \(opened.mode)")
      return DayFigures(of: todays, on: now, region: region)
    } catch {
      Diagnostics.appendTimelineCollapsingRepeats("widget: read failed — \(error)")
      return nil
    }
  }
}

// MARK: - View

struct QuickLogWidgetView: View {
  let entry: QuickLogEntry

  @Environment(\.widgetFamily) private var family

  private var countLabel: LocalizedStringKey {
    entry.drinkCount == 1 ? "drink today" : "drinks today"
  }

  private var standardDrinksCaption: String {
    StandardDrink.liveEstimate(entry.total, region: entry.region)
  }

  /// A whole key per branch, carrying the count itself, so a catalog can hold
  /// real plural variations. Glued together from `countLabel` this extracted as
  /// "%lld %@" — a key with nothing in it for a translator to act on.
  private var accessibilityCountLabel: LocalizedStringKey {
    entry.drinkCount == 1
      ? "\(entry.drinkCount) drink today"
      : "\(entry.drinkCount) drinks today"
  }

  private var numeralSize: CGFloat { family == .systemSmall ? 44 : 40 }

  private var plusSide: CGFloat {
    QuickLogWidgetRow.plusSide(isSmall: family == .systemSmall)
  }

  private var minusSide: CGFloat {
    QuickLogWidgetRow.minusSide(isSmall: family == .systemSmall)
  }

  /// The ＋'s and the −'s glyph: the same size, so the pair reads as one
  /// control. 20 on the small family's 44pt discs, 24 on the medium's 60.
  private var buttonGlyphSize: CGFloat { family == .systemSmall ? 20 : 24 }

  /// The words under the count in the row layout: the medium's, and either
  /// family's unavailable state. Two lines are allowed, as ADR-0057 built the
  /// small family's row, and none of these needs the second. The small
  /// family's own layout gives its words one line and the whole width.
  private func unitWords(_ words: LocalizedStringKey) -> some View {
    Text(words)
      .font(.caption2)
      .foregroundStyle(.secondary)
      .lineLimit(QuickLogWidgetRow.wordsLineLimit)
      .minimumScaleFactor(QuickLogWidgetRow.minimumScale)
  }

  private var numeralFont: Font {
    .system(size: numeralSize, weight: .semibold, design: .rounded)
  }

  /// The day's count, on one line. Where it is wider than its column it
  /// shrinks, to 0.6 at the least, the floor Today's hero, the watch counter
  /// and the complication use (ADR-0057's amendment). It used to break over
  /// two lines where the widget had the height and be cut short where it did
  /// not: "…" for every count from 20 on an SE, "1…" for 100 on the other
  /// phones, when the small family's count shared a column with the ＋. Since
  /// ADR-0062's amendment it has the small widget's whole width, where every
  /// count to three digits fits at full size on every iPhone, and by the
  /// digits' measured advances every count to four digits too, with as little
  /// as 0.44pt to spare on an SE.
  ///
  /// A count that fits is drawn exactly as it always was. One that does not
  /// keeps its full-size line: it is drawn over a hidden "0" as wide as the
  /// column, on its baseline, so it sits on the line the full-size count sat
  /// on and the words under it do not move. An overlay, because it proposes
  /// the count exactly the column's width; a baseline-aligned `ZStack` or
  /// `HStack` holding the same "0" shrank counts that fit, "16" among them,
  /// and the overlay alone moved a fitting count up a pixel on a 3x phone —
  /// both found only by rendering.
  private var countFigure: some View {
    ViewThatFits(in: .horizontal) {
      countText
      Text(verbatim: "0")
        .font(numeralFont)
        .hidden()
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: Alignment(horizontal: .leading, vertical: .lastTextBaseline)) {
          countText
            .lineLimit(QuickLogWidgetRow.countLineLimit)
            .minimumScaleFactor(QuickLogWidgetRow.countMinimumScale)
        }
    }
  }

  /// Not `.privacySensitive()`, nor the ≈ line: the Home Screen widget shows its
  /// figures wherever the system draws it, on purpose (the owner, 2026-12-22;
  /// ADR-0045's note).
  private var countText: some View {
    Text("\(entry.drinkCount)")
      .font(numeralFont)
      .foregroundStyle(.primary)
      .contentTransition(.numericText(value: Double(entry.drinkCount)))
  }

  var body: some View {
    if QuickLogWidgetRow.buttonsUnderWords(isSmall: family == .systemSmall) && !entry.isUnavailable {
      smallLayout
    } else {
      rowLayout
    }
  }

  /// The small family (ADR-0062's amendment, the owner's option B): the count
  /// and its words across the top, on one line and the whole width, and the −
  /// and the ＋ in a row beneath at the leading and trailing edges. Beside the
  /// count, its row cannot hold a second disc on any iPhone; and stacking the
  /// − under the ＋ (option A) put the − where the ＋ used to be, so a tap from
  /// habit removed a drink. Here the − is nowhere near the old ＋.
  private var smallLayout: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 2) {
        countFigure
        Text(countLabel)
          .font(.caption2)
          .foregroundStyle(.secondary)
          .lineLimit(QuickLogWidgetRow.smallWordsLineLimit)
          .minimumScaleFactor(QuickLogWidgetRow.minimumScale)
      }
      .accessibilityElement(children: .combine)
      .accessibilityLabel(accessibilityCountLabel)
      .frame(maxWidth: .infinity, alignment: .leading)

      Spacer(minLength: QuickLogWidgetRow.smallRowMinimumSpacing)

      HStack(spacing: 0) {
        removeButton
        Spacer(minLength: QuickLogWidgetRow.smallButtonMinimumSpacing)
        logButton
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  /// The medium family's row, and either family's unavailable state, which
  /// has no buttons.
  private var rowLayout: some View {
    HStack(alignment: .center, spacing: QuickLogWidgetRow.gap) {
      VStack(alignment: .leading, spacing: 2) {
        if entry.isUnavailable {
          // No figure at all rather than a zero: a zero here is a claim that
          // nothing was logged, which is the one thing this state does not
          // know. The glyph and the words, as the watch complication draws it.
          Image(decorative: DrinkType.Symbol.standard)
            .font(.system(size: numeralSize * 0.75, weight: .semibold))
            .foregroundStyle(.primary)
            .frame(height: numeralSize, alignment: .center)
          unitWords("drinks today")
        } else {
          countFigure
          unitWords(countLabel)
          if entry.total > 0 && family != .systemSmall {
            // Secondary, the ink Today and the watch give this line. Tertiary
            // measured 1.70:1 on the widget's light ground and 2.44:1 on its
            // dark one (iOS 27), and 1.48:1 to 2.70:1 in the Clear and Tinted
            // styles; secondary is 3.27:1 and 5.37:1 (the owner's call,
            // 2026-09-26; design-system §2).
            Text(verbatim: standardDrinksCaption)
              .font(.caption2)
              .foregroundStyle(.secondary)
              .lineLimit(1)
              .minimumScaleFactor(0.8)
          }
        }
      }
      .accessibilityElement(children: .combine)
      .accessibilityLabel(entry.isUnavailable ? "drinks today" : accessibilityCountLabel)
      // The column takes everything the ＋ leaves, and the ＋ still sits at
      // the trailing edge. A Spacer between them used to do the pushing, and
      // a Spacer keeps a gap on each side of itself — 12pt the words could
      // never use (`QuickLogWidgetRow`, tier-1 tested against every iPhone).
      .frame(maxWidth: .infinity, alignment: .leading)

      // Not offered while the store cannot be read: a ＋ beside no figure
      // logs blind, and a tap whose effect cannot be seen invites the second
      // tap that logs a duplicate (the complication's rule, Phase 6). The −
      // likewise: it would remove a drink nobody can see go.
      if !entry.isUnavailable {
        removeButton
        logButton
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  /// The −, the ＋'s twin: today's newest drink, when Health does not own it
  /// (ADR-0062), decided again from the store at the tap. Dimmed and disabled
  /// when there is nothing it may remove — an empty day, or a newest drink
  /// that carries a Health sample or mirrors another app's — at the opacity
  /// Today's stepper gives its − at zero, so the widget keeps its shape
  /// whatever the count.
  private var removeButton: some View {
    Button(intent: RemoveOneDrinkIntent()) {
      Image(systemName: "minus")
        .font(.system(size: buttonGlyphSize, weight: .semibold))
        .frame(width: minusSide, height: minusSide)
        .background(.quaternary, in: .circle)
        .contentShape(.circle)
    }
    .buttonStyle(.borderless)
    .tint(.accentColor)
    .disabled(!entry.canRemove)
    .opacity(entry.canRemove ? 1 : QuickLogWidgetRow.dimmedMinusOpacity)
    .accessibilityLabel("Remove one drink")
  }

  private var logButton: some View {
    // No `.buttonStyle(.plain)` — in a widget that suppresses interaction
    // handling entirely, which cost real debugging time once.
    Button(intent: LogOneDrinkIntent()) {
      Image(systemName: "plus")
        .font(.system(size: buttonGlyphSize, weight: .semibold))
        .frame(width: plusSide, height: plusSide)
        .background(.quaternary, in: .circle)
        .contentShape(.circle)
    }
    .buttonStyle(.borderless)
    .tint(.accentColor)
    .accessibilityLabel("Log one drink")
  }
}

#Preview(as: .systemMedium) {
  QuickLogWidget()
} timeline: {
  QuickLogEntry.placeholder
  QuickLogEntry.unavailable(at: .now, region: .unitedStates)
}

#Preview(as: .systemSmall) {
  QuickLogWidget()
} timeline: {
  QuickLogEntry.placeholder
  QuickLogEntry.unavailable(at: .now, region: .unitedStates)
}
