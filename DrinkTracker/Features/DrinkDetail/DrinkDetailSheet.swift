import ComponentsKit
import DrinkTrackerCore
import SwiftData
import SwiftUI

/// The drink-detail bottom sheet.
///
/// Presented as a native sheet over Today rather than a full-screen push, and
/// loggable the instant it opens — every control below the title is optional
/// refinement, never a gate. That is what keeps the fast path at two taps.
struct DrinkDetailSheet: View {
  @Environment(AppSettings.self) private var settings
  @Environment(HealthKitService.self) private var health
  @Environment(\.modelContext) private var context
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  @State private var draft: DrinkDraft
  @State private var customSize: CustomSize
  @State private var isSaving = false
  /// Whether the last press of the primary action wrote nothing. The sheet
  /// stays open with the reader's draft, because nothing reached the log or
  /// Health (`DrinkStore.save` writes both or neither), so pressing again is
  /// the whole recovery.
  @State private var saveFailed = false
  @FocusState private var isCustomVolumeFocused: Bool

  private let onLogged: (LoggedDrink) -> Void
  private let onCancel: () -> Void
  /// Whether to offer a time picker.
  ///
  /// Off for the quick-add path, which must stay at two taps — the time is simply
  /// "now". On when editing an entry or adding one you forgot, where the whole
  /// point is that it didn't happen just now.
  private let showsTimeControl: Bool
  /// Set when this presentation adopts an imported Health drink (ADR-0016):
  /// the entry whose typed-in facts the sheet is collecting.
  private let adopting: LoggedDrink?
  /// Whether this presentation asks which drink it was.
  ///
  /// Decided once, when the sheet opens, and deliberately *not* re-derived from
  /// the draft while it is open. The condition used to be `draft.needsType`,
  /// which stops being true the instant the question is answered: on Today's
  /// "Add drink type" path the types disappeared as the user's own tap
  /// landed, size and strength took their place, and the sheet read as having
  /// pushed a second page — with no way back to a different type short of
  /// closing it and starting over (owner's report, 2026-09-07).
  ///
  /// The two paths that already behaved correctly were held open by something
  /// that *cannot* change mid-presentation — `showsTimeControl` on an edit,
  /// `adopting` on a Health import — so this is their rule, not a new one:
  /// what the sheet asks for is a property of the presentation, and the
  /// answer must never be able to withdraw the question.
  private let asksType: Bool
  /// Whether the primary action says "Save details" — adoption, and adding
  /// a type to an untyped drink already on the record (ADR-0016's word,
  /// borrowed by ADR-0023).
  ///
  /// Decided once at init for the same reason as `asksType`. It used to be a
  /// live read of `draft.needsType`, so on the untyped row's "Tap to say what
  /// it was" path the button said "Save details" until the first type tap and
  /// "Save changes" after it — the mid-presentation change `asksType` exists
  /// to prevent, one row lower. The owner ruled that "Save details" holds for
  /// the whole presentation (2026-09-07).
  private let savesDetails: Bool

  init(
    draft: DrinkDraft,
    showsTimeControl: Bool = false,
    onLogged: @escaping (LoggedDrink) -> Void,
    onCancel: @escaping () -> Void
  ) {
    _draft = State(initialValue: draft)
    _customSize = State(initialValue: Self.customSize(of: draft))
    // Editing an existing entry always exposes the time, however it was opened.
    let editsExistingEntry = draft.editingEntryID != nil
    self.showsTimeControl = showsTimeControl || editsExistingEntry
    // A form over a drink that already exists always offers the type, and so
    // does a draft that arrives without one — Today's "Add drink type" opens on
    // an untyped standard drink (ADR-0023), which is the whole of that path.
    self.asksType = showsTimeControl || editsExistingEntry || draft.needsType
    // Read here, once: the picker writes `needsType` false on its first tap.
    self.savesDetails = editsExistingEntry && draft.needsType
    self.adopting = nil
    self.onLogged = onLogged
    self.onCancel = onCancel
  }

  /// Adoption: collect a type, size, and strength for an imported drink.
  ///
  /// The draft seeds from beer's defaults — the import's zeros are the absence
  /// of facts, not facts to edit. No time control: the sample's timestamp is
  /// the one thing the import already knows, and adoption adds facts rather
  /// than revising them (change the time in the app that recorded it).
  init(
    adopting imported: LoggedDrink,
    onLogged: @escaping (LoggedDrink) -> Void,
    onCancel: @escaping () -> Void
  ) {
    let draft = DrinkDraft(type: .beer, loggedAt: imported.loggedAt)
    _draft = State(initialValue: draft)
    _customSize = State(initialValue: Self.customSize(of: draft))
    self.showsTimeControl = false
    // The import doesn't know the type; asking for it is the point of adopting.
    self.asksType = true
    self.savesDetails = true
    self.adopting = imported
    self.onLogged = onLogged
    self.onCancel = onCancel
  }

  var body: some View {
    VStack(spacing: 0) {
      header
      ScrollView {
        VStack(alignment: .leading, spacing: GlassTokens.Spacing.section) {
          typeSection
          // Size and strength stay out of the way until there is a type to
          // hang them on. An untyped drink stores the standard-drink
          // definition (0.6oz at 100%), and rendering that as a pill and a
          // slider would invite the user to edit a number they never entered.
          // Picking a type replaces both with that type's defaults.
          if !draft.needsType {
            sizeSection
            abvSection
          }
          if showsTimeControl { timeSection }
        }
        .screenMargin()
        .padding(.top, GlassTokens.Spacing.regular)
      }
      .scrollBounceBehavior(.basedOnSize)

      // The estimate and the action stay pinned together outside the scroll
      // area. Expanding the ABV slider otherwise pushes the live figure under
      // the button — hiding the number exactly while the user is changing it.
      VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
        liveEstimate
        if saveFailed {
          // The watch's words for the same event: what did not happen, with no
          // apology and no instruction — the button beneath is still there,
          // which says what to do.
          Text("Not saved")
            .font(.footnote)
            .foregroundStyle(.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
        SUButton(model: .primary(logButtonTitle, isEnabled: canLog && !isSaving)) {
          logDrink()
        }
      }
      .screenMargin()
      .padding(.top, GlassTokens.Spacing.regular)
      .padding(.bottom, GlassTokens.Spacing.section)
    }
    // Three-quarters, or full. No presentation opens at the medium detent
    // any more; each rule here is a fold, one term to reverse.
    //
    // Three-quarters is the opening height of a new entry — the counter's
    // "Add drink type" — and of adoption, the two presentations without the
    // time control. At the medium detent the type question fit above the
    // fold and nothing else did: picking a type added size and strength
    // beneath it, and the strength slider — the control this sheet exists
    // for — landed under the pinned figure, reachable only by a drag the
    // sheet never announced (owner's review, 2026-09-10: the sheet should
    // rise "so users can see the abv strength slider as they're logging a
    // drink"). Measured on an iPhone 17 Pro at the default size: the medium
    // detent was 459pt of the 874pt screen, and with Beer picked it ended at
    // the second row of size pills with STRENGTH wholly beneath it;
    // three-quarters is 601pt — 0.75 of the sheet's full height, not of the
    // screen — and holds DRINK, two rows of SIZE and STRENGTH with its range
    // labels above the pinned figure. A fraction rather than a height, so a
    // smaller phone keeps the same share of its screen; `.large` stays as the
    // second detent, so the drag the indicator advertises still has
    // somewhere to go.
    //
    // Full when the presentation carries the time control: an edit, or
    // History's and the calendar's retroactive add, opens *because* of the
    // "When" section, and at the medium detent that section sat below the
    // fold — a reader correcting their history had to know to drag before
    // the one control they came for appeared (owner's review, 2026-09-09).
    //
    // Full at accessibility sizes: measured at AX5 on an iPhone 17 Pro, the
    // medium detent is ~459pt and the sheet's pinned chrome — a two-line
    // title above, a two-line figure and the button below — takes ~400pt of
    // it, leaving the form one row of viewport with nothing of the next
    // section showing to say there is more (the "When" report). Adoption's
    // header adds a wrapped "From Apple Health, …" caption and exceeds the
    // detent outright, and a VStack that outgrows its sheet clips at both
    // ends. The large detent holds every path with room to scroll.
    .presentationDetents(
      showsTimeControl || dynamicTypeSize.isAccessibilitySize
        ? [.large]
        : [.fraction(0.75), .large]
    )
    .presentationDragIndicator(.visible)
    .presentationCornerRadius(GlassTokens.Radius.sheet)
    .presentationBackground(.regularMaterial)
  }

  // MARK: - Header

  private var header: some View {
    HStack {
      // The type's glyph beside its name, so the sheet names the drink the
      // way every row does (ADR-0036). It follows the picker below without
      // any extra state: both read `draft.type`.
      Image(draft.type.symbolName)
        .font(.title)
        .foregroundStyle(Color.accentColor)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(draft.type.displayName)
          .font(GlassTokens.Typography.sheetTitle)
          .foregroundStyle(.primary)
        if let adopting {
          // Where this entry came from, and the one fact it already carries.
          Text("From Apple Health, \(adopting.loggedAt.formatted(date: .abbreviated, time: .shortened))")
            .font(.caption)
            .foregroundStyle(.secondaryInk)
        }
      }
      // Wraps, never truncates — see `liveEstimate` for the squeeze this
      // guards against. Rendered with only the figure held rigid, the squeeze
      // simply moved up here and cut the title to "One standard…".
      .fixedSize(horizontal: false, vertical: true)
      Spacer()
      Button(action: onCancel) {
        Image(systemName: "xmark")
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(.secondaryInk)
          .frame(width: 30, height: 30)
          .contentShape(.circle)
      }
      .buttonStyle(.plain)
      .glassSurface(cornerRadius: 15, interactive: true)
      .accessibilityLabel("Close")
    }
    .screenMargin()
    .padding(.top, GlassTokens.Spacing.section)
  }

  // MARK: - Type

  /// Shown whenever the presentation asks which drink it was, and then shown
  /// for as long as the sheet is open — the five types stay in place, so a
  /// reader who picks Wine can still change their mind to Spirit without
  /// leaving. Picking one adds size and strength *below* it rather than
  /// replacing it.
  ///
  /// The gate is `asksType` rather than a live read of the draft; that
  /// property carries the reasoning. It is presently true for every caller,
  /// and the flag is what keeps that a decision rather than an accident: a
  /// future presentation that opens on a type the user already chose by
  /// another route would offer a second way to do something already done.
  @ViewBuilder
  private var typeSection: some View {
    if asksType {
      VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
        SectionLabel("Drink")
        // Glyph over name in every segment (ADR-0036) — a native segmented
        // Picker shows one or the other, so the control is its own view.
        DrinkTypePicker(selection: typeBinding)
      }
    }
  }

  /// Changing type resets size and ABV to that type's defaults, so the estimate
  /// never shows a wine volume at spirit strength.
  private var typeBinding: Binding<DrinkType> {
    Binding(
      get: { draft.type },
      set: { newType in
        withAnimation(.snappy) {
          draft.changeType(to: newType)
          customSize = Self.customSize(of: draft)
        }
      }
    )
  }

  // MARK: - Time

  private var timeSection: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      SectionLabel("When")
      DatePicker(
        "When",
        selection: $draft.loggedAt,
        // Future drinks aren't a thing worth supporting; everything else is open
        // so a forgotten night can still be recorded.
        in: ...Date(),
        displayedComponents: [.date, .hourAndMinute]
      )
      .labelsHidden()
      .datePickerStyle(.compact)
    }
  }

  // MARK: - Size

  private var sizeSection: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      SectionLabel("Size")

      // Wrapping layout so a four-pill type (Beer, Spirit, Cocktail) doesn't squeeze
      // labels below legibility on narrower devices or at large Dynamic Type.
      FlowLayout(spacing: GlassTokens.Spacing.tight) {
        ForEach(draft.type.sizeOptions) { option in
          SizePill(
            label: option.label,
            isSelected: draft.selectedSize == option
          ) {
            draft.selectedSize = option
            if option.isCustom {
              isCustomVolumeFocused = true
            }
          }
        }
      }

      if draft.selectedSize.isCustom {
        customVolumeField
      }
    }
  }

  /// A cocktail's field asks for the whole drink, in so many words. Its pills
  /// are glass sizes, and this is the one place the pour-size trap opens — a
  /// reader who knows their pour was 1.5 oz and types it records 0.4 drinks at
  /// the mixed strength, an under-count that looks plausible (the trap
  /// ADR-0035 named for this model, and ADR-0037 accepts on the owner's
  /// ruling) — so the noun that carries the model sits exactly here. Every
  /// other type keeps the plain "Ounces"; the unit is "oz" for all of them.
  private var customVolumeField: some View {
    HStack(spacing: GlassTokens.Spacing.tight) {
      TextField(draft.type == .cocktail ? "Ounces in the glass" : "Ounces", text: customSizeText)
        .keyboardType(.decimalPad)
        .focused($isCustomVolumeFocused)
        .font(.body)
      Text("oz")
        .font(.body)
        .foregroundStyle(.secondaryInk)
    }
    .padding(.horizontal, GlassTokens.Spacing.cardPadding)
    .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
    .glassSurface(cornerRadius: GlassTokens.Radius.control)
    .transition(.opacity.combined(with: .move(edge: .top)))
    .animation(.smooth(duration: 0.25), value: draft.selectedSize)
  }

  /// What is typed, read as it is typed (`CustomSize`). A field that states no
  /// size leaves the last one in the draft, so the estimate does not fall to
  /// zero between two keystrokes; Log waits for one that does (`canLog`).
  private var customSizeText: Binding<String> {
    Binding(
      get: { customSize.text },
      set: { text in
        customSize.type(text)
        if let ounces = customSize.ounces { draft.customVolumeOunces = ounces }
      }
    )
  }

  private static func customSize(of draft: DrinkDraft) -> CustomSize {
    CustomSize(ounces: draft.customVolumeOunces, shownAs: LoggedDrink.displayOunces(draft.customVolumeOunces))
  }

  // MARK: - ABV

  /// Always visible. It was collapsed behind a disclosure row until the quantity
  /// section's removal freed the space — strength is the control this sheet
  /// exists for, and hiding it behind a tap was friction with no payoff left.
  private var abvSection: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      HStack {
        SectionLabel("Strength")
        Spacer()
        Text("\(LoggedDrink.displayPercent(draft.abvPercent))% ABV")
          .font(.body.weight(.medium))
          .foregroundStyle(.primary)
          .contentTransition(.numericText(value: draft.abvPercent))
          .animation(.snappy, value: draft.abvPercent)
      }

      VStack(spacing: GlassTokens.Spacing.tight) {
        SUSlider(
          currentValue: abvBinding,
          model: .abv(range: draft.type.abvRange)
        )
        .frame(height: 24)

        HStack {
          Text("\(LoggedDrink.displayPercent(draft.type.abvRange.lowerBound))%")
          Spacer()
          Text("\(LoggedDrink.displayPercent(draft.type.abvRange.upperBound))%")
        }
        .font(.caption)
        .foregroundStyle(.secondaryInk)
      }
      .padding(.horizontal, GlassTokens.Spacing.tight)
      .accessibilityElement(children: .combine)
      .accessibilityLabel("Alcohol by volume")
      .accessibilityValue("\(LoggedDrink.displayPercent(draft.abvPercent)) percent")
      // ComponentsKit's slider is shapes and a drag, with nothing in it for
      // VoiceOver, so a swipe up or down is answered here, by the drag's step.
      .accessibilityAdjustableAction { direction in
        switch direction {
        case .increment: draft.stepABV(up: true)
        case .decrement: draft.stepABV(up: false)
        @unknown default: break
        }
      }
    }
  }

  /// ComponentsKit's slider works in `CGFloat`; the domain model uses `Double`.
  private var abvBinding: Binding<CGFloat> {
    Binding(
      get: { CGFloat(draft.abvPercent) },
      set: { draft.abvPercent = Double($0) }
    )
  }

  // MARK: - Live estimate

  /// Updates on any size or ABV change. Approximate by design — the "≈" is doing
  /// real work here, since ABV is almost always an estimate.
  ///
  /// Held to its wrapped height, because this is the number the sheet exists
  /// to produce and it was reaching the screen as "≈ 1 standard dr…" at
  /// accessibility sizes. The roll was suspected and is innocent — the same
  /// text wrapped cleanly at the large detent with `.numericText` in place.
  /// The squeeze is the sheet's own outer `VStack`: at the medium detent it
  /// proposes this pinned footer a share of the height rather than what it
  /// asks for, and a `Text` answers a short proposal by truncating instead of
  /// pushing back, so the ScrollView above kept space it had no content for
  /// while the figure lost its second line. `fixedSize` makes the footer (and
  /// the header, which the squeeze otherwise moves to) refuse the proposal;
  /// the ScrollView is then the only child that yields, which is the layout
  /// the pinning was meant to express.
  private var liveEstimate: some View {
    Text(StandardDrink.liveEstimate(currentCount, region: settings.effectiveRegion))
      .font(GlassTokens.Typography.cardValue)
      .foregroundStyle(.primary)
      .contentTransition(.numericText(value: currentCount))
      .animation(.snappy, value: currentCount)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      // Composed verbatim because the package already translated it. Built by
      // hand this label appended a literal "s" to a localized noun, so a French
      // build would have spoken the translated singular with an English plural
      // welded on.
      .accessibilityLabel(
        Text(verbatim: StandardDrink.accessibleEstimate(currentCount, region: settings.effectiveRegion))
      )
  }

  private var currentCount: Double {
    draft.standardDrinks(region: settings.effectiveRegion)
  }

  // MARK: - Logging

  private var canLog: Bool { draft.hasSize(in: customSize) }

  private var logButtonTitle: String {
    // Adding a type to an untyped drink *that is already on the record* is the
    // same act as adoption, and says so — "Save changes" would imply something
    // was there to change (ADR-0016's vocabulary, borrowed by ADR-0023).
    //
    // `editingEntryID` is what makes it that act, so it is part of the test. A
    // new untyped draft is the other situation entirely: "Add drink type" opens
    // on one, and pressing the button before naming a type writes a row that
    // does not exist yet — the same row ＋ writes. Calling that "Save details"
    // named details nobody had given, and it is a log, so it says "Log drink"
    // (owner's call, 2026-09-07).
    //
    // `savesDetails` is stored, not re-read: the test includes `needsType`,
    // which the picker writes false, so a live read flipped the untyped row's
    // button to "Save changes" under the first tap. Each presentation now
    // keeps the title it opened with, which is the same fault `asksType`
    // exists to prevent.
    if adopting != nil || savesDetails { return "Save details" }
    return draft.editingEntryID == nil ? "Log drink" : "Save changes"
  }

  private func logDrink() {
    isSaving = true
    let store = DrinkStore(context: context, health: health)

    // Adoption bypasses store.save on purpose: the entry's Health sample is
    // another app's, and must be neither retired nor duplicated (ADR-0016).
    if let adopting {
      let adopted = adopting.adopting(
        type: draft.type,
        volumeOunces: draft.volumeOunces,
        abvPercent: draft.abvPercent,
        region: settings.effectiveRegion
      )
      let isAdopted = (try? store.adopt(adopted)) != nil
      isSaving = false
      isAdopted ? onLogged(adopted) : reportNotSaved()
      return
    }

    let drinks = draft.makeLoggedDrinks(region: settings.effectiveRegion)
    Task {
      // Nil only when nothing was saved: a batch that failed partway reports
      // what landed and closes (`DrinkStore.save(_:)`), since pressing again
      // would write the landed drinks a second time.
      let saved = try? await store.save(drinks)
      isSaving = false
      if let saved { onLogged(saved) } else { reportNotSaved() }
    }
  }

  /// The sheet stays open over the reader's draft, says so, and speaks it:
  /// otherwise a VoiceOver press that wrote nothing is indistinguishable from
  /// one still in progress.
  private func reportNotSaved() {
    saveFailed = true
    // `String(localized:)`, not a literal: the announcement has no localized
    // initializer, so a bare literal binds to its `String` form, never reaches
    // the catalog, and would be spoken in English whatever the language.
    AccessibilityNotification.Announcement(String(localized: "Not saved")).post()
  }
}

// MARK: - Pieces

/// Shared by the drink sheet and the calendar's day sheet, so the two read as the
/// same surface rather than two takes on one.
struct SectionLabel: View {
  /// A key rather than a `String`: `Text(String)` is the verbatim initializer,
  /// so typing this as `String` silenced every section heading in the app at
  /// once — including a singular/plural pair in the bulk-fill sheet.
  let text: LocalizedStringKey

  init(_ text: LocalizedStringKey) { self.text = text }

  var body: some View {
    Text(text)
      .font(.footnote.weight(.medium))
      .foregroundStyle(.secondaryInk)
      .textCase(.uppercase)
      // A heading, so VoiceOver can move between the sheet's sections and
      // the type picker's own "Drink" label reads as the section it sits
      // under rather than as an echo of it.
      .accessibilityAddTraits(.isHeader)
  }
}

private struct SizePill: View {
  let label: String
  let isSelected: Bool
  var onTap: () -> Void

  var body: some View {
    Button(action: onTap) {
      Text(label)
        .font(.subheadline)
        .foregroundStyle(isSelected ? Color.white : Color.primary)
        .padding(.horizontal, GlassTokens.Spacing.cardPadding)
        .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .background {
      if isSelected {
        // AccentFill, not accentColor: the asset accent is the TEXT pair
        // (500 light / 400 dark), and white on the dark 400 is only 3.64:1.
        // Fills are 500 in both modes — design review R2.
        Capsule().fill(Color("AccentFill"))
      }
    }
    .glassSurface(cornerRadius: GlassTokens.Radius.pill, interactive: !isSelected)
    .animation(.snappy(duration: 0.2), value: isSelected)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
  }
}

// MARK: - Display helpers

extension LoggedDrink {
  /// Shared number formatting so the sheet, the "last logged" line, and the
  /// trend screens all render the same value identically.
  static func displayOunces(_ value: Double) -> String {
    value == value.rounded()
      ? String(format: "%.0f", value)
      : String(format: "%.1f", value)
  }

  static func displayPercent(_ value: Double) -> String {
    value == value.rounded()
      ? String(format: "%.0f", value)
      : String(format: "%.1f", value)
  }
}
