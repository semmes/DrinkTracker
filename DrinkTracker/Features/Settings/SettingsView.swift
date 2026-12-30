import ComponentsKit
import DrinkTrackerCore
import SwiftData
import SwiftUI

/// Settings: appearance, the region, sync and Health status, and export.
///
/// A page of its own in the tab bar since ADR-0040 — it was a sheet over Today
/// with a Done button — so it has no dismissal of its own, and the stack it
/// pushes the privacy policy and the tip jar onto belongs to `AppTabs`.
///
/// The region picked during onboarding persists here and can be changed at any
/// time, which is what the onboarding copy ("you can set this later") promises.
struct SettingsView: View {
  @Environment(AppSettings.self) private var settings
  @Environment(HealthKitService.self) private var health
  @Environment(TipJar.self) private var tipJar
  @Environment(\.modelContext) private var modelContext
  /// One spending entry, if any was ever recorded: whether the export carries
  /// its second file (the spending plan's decision 9), whether or not Track
  /// spending is on now.
  @Query(Self.anySpendingEntry) private var anySpending: [SpendingEntry]

  /// Whether the export carries spending's file: when an entry exists, and
  /// when that read failed, so a failure shows when the file is made rather
  /// than the file going missing in silence (Phase 3's review). Value first,
  /// then `fetchError` (`TodayView.isTodayUnreadable` has why).
  private var exportsSpending: Bool {
    let entries = anySpending
    return !entries.isEmpty || _anySpending.fetchError != nil
  }

  private static var anySpendingEntry: FetchDescriptor<SpendingEntry> {
    var descriptor = FetchDescriptor<SpendingEntry>()
    descriptor.fetchLimit = 1
    return descriptor
  }

  @AppStorage(AppearancePreference.storageKey)
  private var appearanceRaw = AppearancePreference.system.rawValue

  /// While the system's Health sheet is up from "Set up Apple Health", so a
  /// second tap cannot ask twice.
  @State private var isRequestingHealth = false

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  /// The widest the column grows: a window wider than a phone, an iPad or the
  /// open iPhone Duo, keeps a readable line and each switch near its label
  /// rather than running edge to edge (the critique of 2026-12-14). Wider
  /// than any iPhone's column, so a phone draws what it drew.
  private static let readableWidth: CGFloat = 600

  var body: some View {
    ScrollView {
      // The standard drink size beside what the counter logs, since it
      // recounts every figure, and the two Apple Health sections together
      // (the owner's choice, after the critique of 2026-12-14).
      VStack(spacing: GlassTokens.Spacing.section) {
        appearanceSection
        counterSeedSection
        regionSection
        sessionPaceSection
        comparisonsSection
        spendingSection
        healthPairingSection
        healthSection
        iCloudSection
        exportSection
        aboutSection
        if Diagnostics.isVisible {
          diagnosticsSection
        }
      }
      .frame(maxWidth: Self.readableWidth)
      .frame(maxWidth: .infinity)
      .screenMargin()
      .padding(.vertical, GlassTokens.Spacing.section)
    }
    .navigationTitle("Settings")
    .tabRootTitle()
  }

  // MARK: - Appearance

  /// A display preference only (1.2 spec, Feature A). The widget deliberately
  /// keeps following the device — see `AppearancePreference`. No footnote since
  /// the owner's copy pass of 2026-09-23, which removed the one saying so; the
  /// behaviour is unchanged.
  private var appearanceSection: some View {
    SettingsSection(
      title: "Appearance",
      footnote: nil
    ) {
      if dynamicTypeSize.isAccessibilitySize {
        // A segment's label barely grows at these sizes while the page around
        // it does, so the choice becomes rows, the region list's shape, as the
        // drink-type picker folds (the critique of 2026-12-14).
        VStack(spacing: GlassTokens.Spacing.tight) {
          ForEach(AppearancePreference.allCases) { preference in
            SettingsChoiceRow(
              title: Text(preference.label),
              isSelected: appearanceRaw == preference.rawValue
            ) {
              withAnimation(.snappy) { appearanceRaw = preference.rawValue }
            }
          }
        }
      } else {
        appearancePicker
      }
    }
  }

  private var appearancePicker: some View {
    Picker("Appearance", selection: $appearanceRaw) {
      ForEach(AppearancePreference.allCases) { preference in
        Text(preference.label).tag(preference.rawValue)
      }
    }
    .pickerStyle(.segmented)
    .padding(GlassTokens.Spacing.tight)
    // Plain glass, never interactive: on iOS 27 an interactive glass surface
    // takes a segmented control's taps for itself — the owner's device report of
    // 2026-09-22, reproduced on the iOS 27 simulator, where plain glass, glass
    // drawn behind the control and no glass all switched on one tap, as all four
    // did on iOS 26.5. The rule this used to cite, that a control on
    // non-interactive glass loses taps, came from synthetic taps, which flip no
    // Toggle on any glass.
    .glassSurface(cornerRadius: GlassTokens.Radius.control)
  }

  // MARK: - What the counter logs

  /// The seed rule, as a setting rather than a decision taken for the user
  /// (ADR-0023). Defaults to the standard drink.
  ///
  /// A segmented picker rather than a toggle: neither answer is the "on"
  /// state, and a switch labelled "log a standard drink" would imply the
  /// other option is the absence of something. The footnote states what each
  /// one records, without recommending either.
  private var counterSeedSection: some View {
    SettingsSection(
      title: "What the counter logs",
      footnote: counterSeedFootnote
    ) {
      if dynamicTypeSize.isAccessibilitySize {
        // Rows at these sizes, as the appearance picker folds.
        VStack(spacing: GlassTokens.Spacing.tight) {
          SettingsChoiceRow(
            title: Text("Standard drink"),
            isSelected: settings.counterSeed == .standardDrink
          ) {
            withAnimation(.snappy) { settings.counterSeed = .standardDrink }
          }
          SettingsChoiceRow(
            title: Text("My usual drink"),
            isSelected: settings.counterSeed == .usualDrink
          ) {
            withAnimation(.snappy) { settings.counterSeed = .usualDrink }
          }
        }
      } else {
        counterSeedPicker
      }
    }
  }

  private var counterSeedPicker: some View {
    @Bindable var settings = settings
    return Picker("What the counter logs", selection: $settings.counterSeed) {
      Text("Standard drink").tag(DrinkDraft.CountSeed.standardDrink)
      Text("My usual drink").tag(DrinkDraft.CountSeed.usualDrink)
    }
    .pickerStyle(.segmented)
    .padding(GlassTokens.Spacing.tight)
    // Plain glass, never interactive: on iOS 27 an interactive glass surface
    // takes a segmented control's taps for itself — the owner's device report of
    // 2026-09-22, reproduced on the iOS 27 simulator, where plain glass, glass
    // drawn behind the control and no glass all switched on one tap, as all four
    // did on iOS 26.5. The rule this used to cite, that a control on
    // non-interactive glass loses taps, came from synthetic taps, which flip no
    // Toggle on any glass.
    .glassSurface(cornerRadius: GlassTokens.Radius.control)
  }

  /// The owner's wording (2026-12-16), under the section's title, "What the
  /// counter logs", so each starts with the verb. The standard-drink line
  /// keeps its third sentence for the day rule (`DrinkDraft.dayTemplate`):
  /// without it the first would be untrue on any day ＋ is repeating a drink
  /// the reader described. The usual drink's ends on "it", at the owner's
  /// word, because the size and strength are the last ones logged for that
  /// type, not for the last drink of any type.
  private var counterSeedFootnote: LocalizedStringKey {
    switch settings.counterSeed {
    case .standardDrink:
      return "Logs one standard drink. You can add details later. Once a drink has details, each tap repeats it for the rest of the day."
    case .usualDrink:
      return "Logs your most frequent drink type at the size and strength you last logged it."
    }
  }

  // MARK: - Session pace

  /// Off by default (1.2 spec: every new behavioral surface ships optional
  /// and off). The footnote is the whole sales pitch — a description, not an
  /// invitation (ADR-0017). "Logged", not "had": the count is what was
  /// logged in the sitting (the owner's choice, 2026-12-16).
  private var sessionPaceSection: some View {
    SettingsSection(
      title: "Session pace",
      footnote: "How many drinks you've logged in the current sitting."
    ) {
      @Bindable var settings = settings
      Toggle("Show session pace", isOn: $settings.showsSessionPace)
        .font(.body)
        .tint(Color("AccentFill"))
        .padding(.horizontal, GlassTokens.Spacing.cardPadding)
        .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
        // Plain glass, like every other switch on this page (the critique of
        // 2026-12-14): on interactive glass this card alone lit up when pressed.
        // The rule it cited, that a switch on plain glass loses taps, came from
        // synthetic taps, which flip no Toggle on any glass; on hardware a
        // switch takes a tap on either.
        .glassSurface(cornerRadius: GlassTokens.Radius.control)
    }
  }

  // MARK: - Comparisons

  /// Which of the published comparisons appear, and which of the survey's
  /// columns the weekly average is placed against (ADR-0038, ADR-0039).
  ///
  /// Three toggles, each naming its source. The weekly average's carries,
  /// inside its own card and only while it is on, the segmented picker for
  /// the column — under the switch it depends on, so the picker appearing and
  /// disappearing reads as that switch's own effect (owner's review,
  /// 2026-09-10; it had been a separate block after all three switches, which
  /// looked as if it governed all three). The picker's segments are the three
  /// columns the source prints and no more: a fourth that read the total under
  /// another name would be a question asked to no effect, so the default,
  /// "All adults", is what a reader who is neither of the other two, or who
  /// would rather not say, already has. Every control sits on interactive
  /// glass, the session-pace lesson.
  private var comparisonsSection: some View {
    SettingsSection(title: "Comparisons", footnote: comparisonsFootnote) {
      @Bindable var settings = settings
      VStack(spacing: GlassTokens.Spacing.tight) {
        ComparisonToggle(
          title: "Weekly average",
          source: "Alcohol Research Group, 2020 National Alcohol Survey",
          isOn: $settings.showsWeeklyAverageComparison
        ) {
          if settings.showsWeeklyAverageComparison {
            VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
              Divider()
              Text("Compare with")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondaryInk)
              Picker("Compare with", selection: $settings.comparisonColumn) {
                Text("All adults").tag(PopulationReference.Column.allAdults)
                Text("Men").tag(PopulationReference.Column.men)
                Text("Women").tag(PopulationReference.Column.women)
              }
              .pickerStyle(.segmented)
            }
            .padding(.horizontal, GlassTokens.Spacing.cardPadding)
            .padding(.bottom, GlassTokens.Spacing.regular)
            .transition(.opacity)
          }
        }
        ComparisonToggle(
          title: "Drinking days",
          source: "NIAAA, NESARC-III, 2012–13",
          isOn: $settings.showsDrinkingDaysComparison
        )
        ComparisonToggle(
          title: "Weekend and weekdays",
          source: "Liang and Chikritzhs, 2015 (NHANES 2005–10)",
          isOn: $settings.showsWeekendComparison
        )
      }
      .animation(.smooth(duration: 0.22), value: settings.showsWeeklyAverageComparison)
    }
  }

  // MARK: - Apple Health on Trends

  /// The Apple Health pairing's switches (ADR-0050): one per metric the
  /// shipped build shows, in the comparisons' own toggle, directly after the
  /// section they resemble, in the order the card's rows take. Off by
  /// default. Turning one on asks the system for the reads — silently, for
  /// anyone who has already answered — and never shows an error or a hint if
  /// nothing follows: HealthKit does not say whether a read was denied, and
  /// the app does not pretend to know. Only the metrics that are built get a
  /// switch; nothing is drawn disabled for the ones that are not. The
  /// footnote is the one place the app mentions wearing the watch to bed
  /// (design README); nothing else may.
  private var healthPairingSection: some View {
    SettingsSection(
      title: "Apple Health on Trends",
      footnote: "Each switch puts one figure from Apple Health beside your log on Trends. Read on this device, never stored, never sent. Sleep and wrist temperature come from nights you wear your watch to bed."
    ) {
      @Bindable var settings = settings
      VStack(spacing: GlassTokens.Spacing.tight) {
        ComparisonToggle(
          title: "Resting heart rate",
          source: "One figure a day, from your watch",
          isOn: $settings.showsRestingHeartRatePairing
        )
        ComparisonToggle(
          title: "Sleep",
          source: "Time asleep on nights you wear your watch",
          isOn: $settings.showsSleepPairing
        )
        ComparisonToggle(
          title: "Heart rate variability",
          source: "Shown at Quarter and Year",
          isOn: $settings.showsHeartRateVariabilityPairing
        )
        ComparisonToggle(
          title: "Wrist temperature",
          source: "One figure a night, from your watch",
          isOn: $settings.showsWristTemperaturePairing
        )
      }
    }
    .onChange(of: settings.showsRestingHeartRatePairing) { _, isOn in
      if isOn { pairingSwitchTurnedOn(.restingHeartRate) }
    }
    .onChange(of: settings.showsSleepPairing) { _, isOn in
      if isOn { pairingSwitchTurnedOn(.sleep) }
    }
    .onChange(of: settings.showsHeartRateVariabilityPairing) { _, isOn in
      if isOn { pairingSwitchTurnedOn(.heartRateVariability) }
    }
    .onChange(of: settings.showsWristTemperaturePairing) { _, isOn in
      if isOn { pairingSwitchTurnedOn(.wristTemperature) }
    }
  }

  /// Turning a switch on is the offer's question answered (ADR-0051): a
  /// reader who has met the system's sheet from here is not shown the card
  /// on Trends later, should they turn every switch off again. The sheet
  /// asks for that switch's own type and nothing else — a reader picks the
  /// axis one switch at a time, and is never asked for a figure they have
  /// not switched on — and only if it has not been answered before.
  private func pairingSwitchTurnedOn(_ metric: PairedMetric) {
    settings.hasAnsweredHealthPairingOffer = true
    Task { await health.requestPairingAuthorization(for: [metric]) }
  }

  // MARK: - Spending

  /// "Track spending" (ADR-0066), off by default and per device: the
  /// design's Settings board (2026-12-13), between Comparisons and Apple
  /// Health on Trends. The switch's caption is its own. The footnote, the
  /// owner's wording (2026-12-16), says the switch is this device's, since
  /// entries sync and the switch does not, and that what was recorded is
  /// kept, syncs and is exported in a file of its own. Export has no
  /// footnote since that pass, so this is where that file is named.
  private var spendingSection: some View {
    SettingsSection(
      title: "Spending",
      footnote: "Turn spending on or off for this device. What you record is kept, syncs with the rest of your log and is exported separately in its own file."
    ) {
      @Bindable var settings = settings
      ComparisonToggle(
        title: "Track spending",
        source: "What you spend on drinks, by day",
        isOn: $settings.tracksSpending
      )
    }
  }

  /// One footnote for the section, in two forms: with the column picker on
  /// screen it says that only the weekly average's source has columns to
  /// pick from; without it, what turning a comparison off does. Neither
  /// recommends a setting.
  ///
  /// Plainer since the owner's copy pass of 2026-09-23. The first sentence says
  /// where the comparing happens rather than "nothing about your log leaves this
  /// device", which on its own reads as untrue of a log that syncs to iCloud.
  /// The owner's pass of 2026-12-16 removed the two sentences on what Compare
  /// with picks, ADR-0039's "a choice of reference, not a question about you"
  /// among them (that ADR's note); the picker's own label, "Compare with",
  /// still frames it as a reference, and the result's sentence names the
  /// column it read.
  private var comparisonsFootnote: LocalizedStringKey {
    settings.showsWeeklyAverageComparison
      ? "Your figures are compared on this device with published US statistics built into the app, never with data from other Tallyist users. The other two sources publish figures for all adults only."
      : "Your figures are compared on this device with published US statistics built into the app, never with data from other Tallyist users. A comparison that's off doesn't appear on Trends or the calendar's Year page."
  }

  // MARK: - Region

  /// Titled "Country" since the owner's pass of 2026-12-16 (it was "Standard
  /// drink size"): every choice is one, and each row's caption names its
  /// country's standard drink.
  private var regionSection: some View {
    SettingsSection(
      title: "Country",
      footnote: regionFootnote
    ) {
      VStack(spacing: GlassTokens.Spacing.tight) {
        ForEach(Region.allCases) { region in
          RegionRow(
            region: region,
            isSelected: settings.region == region
          ) {
            withAnimation(.snappy) { settings.region = region }
          }
        }
      }
    }
  }

  private var regionFootnote: LocalizedStringKey {
    if settings.isUsingFallbackRegion {
      return "You skipped this during setup, so totals use the US definition until you pick one."
    }
    // ADR-0002's lens in three short sentences, the owner's wording of
    // 2026-12-16: every day is recounted, the stored facts are not touched.
    return "Totals are shown by your country's standard drink size. Changing the country also changes how past drinks are measured. What you drank doesn't change though."
  }

  // MARK: - iCloud

  /// Release-visible sync state — the answer to a question the diagnostics used
  /// to keep to themselves. Modeled on the Health row: an icon, a factual status,
  /// and a footnote saying what it means for the user's data. No alarm styling;
  /// the words carry it. The in-memory case is the one exception, because "nothing
  /// is being saved" is the single most important sentence this screen can say.
  private var iCloudSection: some View {
    SettingsSection(title: "iCloud", footnote: iCloudFootnote) {
      SettingsStatusLine(
        text: iCloudStatusText,
        symbol: iCloudStatusSymbol,
        tint: iCloudStatusIsHealthy ? Color.accentColor : Color.secondaryInk
      )
    }
  }

  private var iCloudStatusIsHealthy: Bool {
    !Diagnostics.isStoreInMemory && Diagnostics.cloudKitStatusCode == "available"
  }

  /// Whether this device has actually synced, rather than merely being signed
  /// in to an account that could.
  ///
  /// The distinction is the one the owner's evening of 2026-09-15 turned up:
  /// a phone and a watch drifted apart on cellular for hours while this row
  /// said "Syncing with iCloud", because it printed that from
  /// `CKAccountStatus` alone — which `CloudKitStatusProbe` says in its own
  /// comment is one round trip against the local daemon and no statement
  /// about transfers. `Diagnostics.hasEverSynced` is written from
  /// `NSPersistentCloudKitContainer`'s own import and export events, so the
  /// strong claim is now made only where something has moved.
  private var hasSynced: Bool { Diagnostics.hasEverSynced }

  private var iCloudStatusText: LocalizedStringKey {
    if Diagnostics.isStoreInMemory {
      return "Not saving — storage unavailable"
    }
    switch Diagnostics.cloudKitStatusCode {
    case "available": return hasSynced ? "Syncing with iCloud" : "Signed in to iCloud"
    case "noAccount": return "Not syncing — no iCloud account"
    case "restricted": return "Not syncing — iCloud is restricted"
    case "temporarilyUnavailable": return "Sync temporarily unavailable"
    default: return "Sync status not checked yet"
    }
  }

  private var iCloudStatusSymbol: String {
    if Diagnostics.isStoreInMemory { return "exclamationmark.triangle" }
    switch Diagnostics.cloudKitStatusCode {
    // The tick is the claim in glyph form, so it follows the same rule as the
    // words: a plain cloud until something has actually synced.
    case "available": return hasSynced ? "checkmark.icloud" : "icloud"
    case "noAccount", "restricted": return "icloud.slash"
    default: return "icloud"
    }
  }

  private var iCloudFootnote: LocalizedStringKey {
    if Diagnostics.isStoreInMemory {
      // Leaving and coming back is what tries again and keeps what was logged
      // meanwhile (`StoreSession`). Quitting tries again too, but loses it.
      return "The app couldn't open its storage, so drinks you log aren't saved yet. Leave the app and come back to try again. If you quit it instead, they're lost."
    }
    switch Diagnostics.cloudKitStatusCode {
    case "available":
      return hasSynced
        ? "Your log follows your iCloud account across your devices."
        : "Your log is on this device. Nothing has synced yet, and iCloud will keep trying."
    case "noAccount":
      return "Your log is kept on this device. Sign in to iCloud in the Settings app to sync it."
    case "restricted":
      return "Your log is kept on this device. iCloud is restricted, for example by Screen Time or a device profile."
    case "temporarilyUnavailable":
      return "Your log is kept on this device and will sync when iCloud is available again."
    default:
      return "Your log is kept on this device either way."
    }
  }

  // MARK: - Health

  /// The status, and while Health has never been asked, the way to ask it in
  /// place. Before the first request Tallyist is not in the Health app's
  /// Sharing list at all, so "turn on access in the Health app" could not be
  /// done; "Not set up" was a dead end (the critique of 2026-12-14). Once
  /// answered either way the system will not ask again, and the Health app
  /// is the place to change it, as the footnote says.
  private var healthSection: some View {
    SettingsSection(title: "Apple Health", footnote: healthFootnote) {
      SettingsStatusLine(text: healthStatusText, symbol: healthStatusSymbol, tint: healthStatusColor)
      if health.authorization == .notDetermined {
        Button {
          isRequestingHealth = true
          Task {
            await health.requestAuthorization()
            isRequestingHealth = false
          }
        } label: {
          HStack {
            Label("Set up Apple Health", systemImage: "heart")
              .font(.body)
              .foregroundStyle(.primary)
            Spacer()
          }
          .padding(.horizontal, GlassTokens.Spacing.cardPadding)
          .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isRequestingHealth)
        .glassSurface(cornerRadius: GlassTokens.Radius.control, interactive: true)
      }
    }
  }

  /// Whether the log is memory standing in for a store that could not be opened
  /// (ADR-0004). `DrinkStore` then writes nothing to Health and takes nothing
  /// from it, whatever the reader allowed, so Health's permission alone cannot
  /// say "Saving to Health". Asked of the container, as Today asks it, and not
  /// of `Diagnostics.storeMode`, which any process in the App Group can write.
  private var isStoreInMemory: Bool { DrinkRepository(context: modelContext).isInMemory }

  private var healthStatusText: LocalizedStringKey {
    switch health.authorization {
    case .authorized where isStoreInMemory: "Not saving to Health"
    case .authorized: "Saving to Health"
    case .denied: "Not saving to Health"
    case .notDetermined: "Not set up"
    case .unavailable: "Health unavailable on this device"
    }
  }

  private var healthStatusSymbol: String {
    switch health.authorization {
    case .authorized where isStoreInMemory: "circle.dashed"
    case .authorized: "checkmark.circle.fill"
    case .denied, .notDetermined: "circle.dashed"
    case .unavailable: "xmark.circle"
    }
  }

  private var healthStatusColor: Color {
    health.authorization == .authorized && !isStoreInMemory ? .accentColor : .secondaryInk
  }

  /// On memory the log goes when the app is quit, so there no note says that it is
  /// kept, and the one that says nothing else is left out.
  private var healthFootnote: LocalizedStringKey? {
    switch health.authorization {
    case .authorized where isStoreInMemory:
      "Nothing is saved to Health until the app can store it."
    case .authorized:
      "Your drinks are saved to Health as alcoholic beverages, and deleting one there removes it from your log. Drinks other apps save there appear in your log, and a day they record as zero shows as no alcohol. Change access in the Health app under Sharing."
    case .denied where isStoreInMemory:
      "Turn on access in the Health app under Sharing to save drinks there and see what other apps record."
    case .denied:
      "Your log is kept in the app either way. Turn on access in the Health app under Sharing to save drinks there and see what other apps record."
    case .notDetermined where isStoreInMemory:
      "Set up Apple Health to save drinks there and see what other apps record."
    case .notDetermined:
      "Your log is kept in the app either way. Set up Apple Health to save drinks there and see what other apps record."
    case .unavailable where isStoreInMemory:
      nil
    case .unavailable:
      "Your log is kept in the app."
    }
  }

  // MARK: - Export

  /// The log as a file the user can hand to anyone — the natural answer to
  /// "show this to my doctor" (ADR-0015). A share sheet, so where it goes is
  /// entirely the user's choice; the app never sends anything anywhere.
  private var exportSection: some View {
    SettingsSection(
      title: "Export",
      // No footnote since the owner's pass of 2026-12-16: the button says the
      // file is a CSV, the file's own `unit` and `source` columns say what
      // its totals are and where each row came from, and the Spending
      // footnote says spending comes in a file of its own.
      footnote: nil
    ) {
      // Two files where spending was recorded, in one share (decision 9):
      // a second file rather than rows in the first, whose header other
      // readers already parse (ADR-0015).
      ShareLink(items: exportFiles, preview: { SharePreview($0.fileName) }) {
        HStack {
          Label("Export log as CSV", systemImage: "square.and.arrow.up")
            .font(.body)
            .foregroundStyle(.primary)
          Spacer()
        }
        .padding(.horizontal, GlassTokens.Spacing.cardPadding)
        .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .glassSurface(cornerRadius: GlassTokens.Radius.control, interactive: true)
    }
  }

  private var exportFiles: [LogExportFile] {
    var files = [
      LogExportFile(
        container: modelContext.container,
        region: settings.effectiveRegion,
        fileName: LogExportFile.defaultFileName()
      )
    ]
    if exportsSpending {
      files.append(
        LogExportFile(
          container: modelContext.container,
          region: settings.effectiveRegion,
          fileName: LogExportFile.spendingFileName(),
          kind: .spending
        ))
    }
    return files
  }

  // MARK: - Diagnostics

  /// Debug and TestFlight builds only — see `Diagnostics.isVisible`.
  ///
  /// Exists for one job: telling you why a widget tap did nothing. On a device you
  /// can't read the App Group's container, and the extension's console output is
  /// largely unreadable, so the breadcrumb it leaves is surfaced here instead.
  private var diagnosticsSection: some View {
    SettingsSection(
      title: "Diagnostics (test build)",
      footnote: "Tap the widget's log button, then come back here. \"never ran\" means the tap didn't reach the intent, and anything starting \"failed\" means the write broke. Store mode is what was requested when the store opened. iCloud sync is what actually happened, and the two can disagree: a store can open with CloudKit requested and no iCloud account, then never sync. \"IN MEMORY\" means nothing is being saved."
    ) {
      VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
        diagnosticRow(
          "App Group",
          value: AppGroup.isAvailable ? "shared" : "UNAVAILABLE"
        )
        diagnosticRow("Group ID", value: AppGroup.identifier)
        diagnosticRow(
          "Store mode",
          value: Diagnostics.storeMode ?? "not opened yet"
        )
        diagnosticRow(
          "iCloud sync",
          value: Diagnostics.cloudKitStatus ?? "not checked yet"
        )
        // Three different questions, and the third is the one that was never
        // asked: what was requested, whether an account exists, and whether
        // data has moved. A stall shows here as an old date beside a healthy
        // account — which is exactly the shape of the owner's cellular
        // evening, and was unreadable before.
        diagnosticRow(
          "Last synced",
          value: Diagnostics.lastSyncSucceededAt
            .map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "never on this device"
        )
        diagnosticRow(
          "Last sync failure",
          value: Diagnostics.lastSyncFailure ?? "none since the last success"
        )
        // The Apple Health pairing's reads, timed by the code that ships
        // (ADR-0049): per metric, the days asked for and the wall time —
        // never a value. Phase 0's open question on query cost is answered by
        // reading these off a real phone.
        let healthReads = Diagnostics.lastHealthPairingReads
        if healthReads.isEmpty {
          diagnosticRow("Last Health read", value: "none yet")
        } else {
          ForEach(healthReads, id: \.metric) { read in
            diagnosticRow("Last Health read (\(read.metric))", value: read.line)
          }
        }
        // The tip jar's renewal reminder (ADR-0012's amendment of 2026-09-26):
        // whether the recurring tip renews or ends, when the reminder is due,
        // and whether this device will show it. TestFlight renews on an
        // accelerated schedule, so there this renewal's reminder is already due
        // and the rest are counted a period apart from that near expiration:
        // the line shows what the system holds, not what a production
        // subscriber gets.
        diagnosticRow("Recurring tip", value: tipJar.diagnosticLine)
        diagnosticRow(
          "Intent last built by",
          value: Diagnostics.lastIntentBuild ?? "never built"
        )
        diagnosticRow(
          "Last widget tap",
          value: Diagnostics.lastWidgetLog ?? "never ran"
        )
        // Oldest first, so it reads as what happened in order (ADR-0047). At
        // the time of a ＋ tap: `intent: entered … · Widget` means it ran;
        // `app active` with no `intent:` line means it missed the ＋ and
        // opened the app. Read the time, not whether a widget build is nearby
        // — the app asks the widget to redraw for reasons of its own.
        diagnosticRow(
          "Widget timeline",
          value: Diagnostics.timeline.isEmpty
            ? "nothing recorded yet"
            : Diagnostics.timeline.joined(separator: "\n")
        )
      }
      .padding(GlassTokens.Spacing.cardPadding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .glassSurface(cornerRadius: GlassTokens.Radius.control)
    }
  }

  /// Plain `String` on purpose: the breadcrumb *values* are diagnostics, not
  /// product copy. The section's own title and footnote do go through the
  /// shared `SettingsSection`, so those two land in the catalog — a couple of
  /// keys a translator can skip, which beat a second verbatim code path.
  private func diagnosticRow(_ label: String, value: String) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(label)
        .font(.caption2)
        .foregroundStyle(.secondaryInk)
      Text(value)
        .font(.caption.monospaced())
        .foregroundStyle(.primary)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  // MARK: - About

  private var aboutSection: some View {
    SettingsSection(title: "About", footnote: nil) {
      VStack(spacing: GlassTokens.Spacing.tight) {
        VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
          Text("Tallyist keeps a record of what you drink so you can see your own pattern. It doesn't set goals, keep streaks, or offer advice.")
            .font(GlassTokens.Typography.supporting)
            .foregroundStyle(.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GlassTokens.Spacing.cardPadding)
        .glassSurface(cornerRadius: GlassTokens.Radius.control)

        // Guideline 5.1.1: the policy has to be reachable inside the app, not
        // only from the App Store listing. It's also simply owed to the user.
        aboutLink("Privacy Policy", symbol: "hand.raised") { PrivacyPolicyView() }

        // The tip jar. Lives quietly at the bottom of Settings — support is
        // offered, never pushed (ADR-0012).
        aboutLink("Buy me a drink", symbol: "gift") { SupportView() }

        // Apple's standard EULA. Required to be reachable in-app once the app
        // sells auto-renewing subscriptions (guideline 3.1.2(c) and Apple's
        // subscriptions page); it also appears beside the subscription
        // controls themselves.
        Link(destination: SupportView.termsOfUseURL) {
          HStack {
            Label("Terms of Use", systemImage: "doc.text")
              .font(.body)
              .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "arrow.up.right")
              .font(.footnote.weight(.semibold))
              .foregroundStyle(.secondaryInk)
          }
          .padding(.horizontal, GlassTokens.Spacing.cardPadding)
          .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .glassSurface(cornerRadius: GlassTokens.Radius.control, interactive: true)
      }
    }
  }

  private func aboutLink<Destination: View>(
    _ title: LocalizedStringKey,
    symbol: String,
    @ViewBuilder destination: @escaping () -> Destination
  ) -> some View {
    NavigationLink {
      destination()
    } label: {
      HStack {
        Label(title, systemImage: symbol)
          .font(.body)
          .foregroundStyle(.primary)
        Spacer()
        Image(systemName: "chevron.right")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(.secondaryInk)
      }
      .padding(.horizontal, GlassTokens.Spacing.cardPadding)
      .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .glassSurface(cornerRadius: GlassTokens.Radius.control, interactive: true)
  }
}

// MARK: - Pieces

/// One published comparison's switch: its name over its source, and the
/// toggle. The source is the caption because the section's rule is that a
/// figure is never shown without saying where it came from, and that holds
/// for the switch that shows it.
///
/// A switch may carry a dependent control beneath it, inside the same glass —
/// the weekly average's "Compare with" picker (ADR-0039). One card rather than
/// a block of its own, because the control exists only while that switch is
/// on: placed under it, its appearing and disappearing reads as the switch's
/// own effect. The accessory is the caller's, including its `if`, so this view
/// never reads the setting it is bound to.
private struct ComparisonToggle<Accessory: View>: View {
  let title: LocalizedStringKey
  let source: LocalizedStringKey
  @Binding var isOn: Bool
  let accessory: Accessory

  init(
    title: LocalizedStringKey,
    source: LocalizedStringKey,
    isOn: Binding<Bool>,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.title = title
    self.source = source
    self._isOn = isOn
    self.accessory = accessory()
  }

  var body: some View {
    VStack(spacing: 0) {
      Toggle(isOn: $isOn) {
        VStack(alignment: .leading, spacing: 2) {
          Text(title)
            .font(.body)
            .foregroundStyle(.primary)
          Text(source)
            .font(.caption)
            .foregroundStyle(.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .tint(Color("AccentFill"))
      .padding(.horizontal, GlassTokens.Spacing.cardPadding)
      .padding(.vertical, GlassTokens.Spacing.tight)
      .frame(minHeight: GlassTokens.Layout.minimumTouchTarget)

      accessory
    }
    // Plain glass, never interactive: the "Compare with" picker this card can
    // carry loses its taps to an interactive surface on iOS 27 (the owner's device
    // report of 2026-09-22; the range picker in TrendsView has the measurement).
    // The rule this used to cite — a control on non-interactive glass loses taps —
    // came from synthetic taps, which flip no Toggle on any glass; the switch
    // takes a drag on both simulators and a tap on hardware either way.
    .glassSurface(cornerRadius: GlassTokens.Radius.control)
  }
}

extension ComparisonToggle where Accessory == EmptyView {
  /// A switch with nothing beneath it — the shape two of the three take.
  init(title: LocalizedStringKey, source: LocalizedStringKey, isOn: Binding<Bool>) {
    self.init(title: title, source: source, isOn: isOn) { EmptyView() }
  }
}

private struct SettingsSection<Content: View>: View {
  // Keys, not Strings: a `String` here would reach `Text` through its verbatim
  // initializer and never appear in the catalog.
  let title: LocalizedStringKey
  let footnote: LocalizedStringKey?
  @ViewBuilder var content: Content

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
      Text(title)
        .font(.footnote.weight(.medium))
        .foregroundStyle(.secondaryInk)
        // Capitals read as a label at the standard sizes; at accessibility
        // sizes they are harder to read and wrap more, so the title keeps its
        // own case there. A heading either way, so VoiceOver can move from
        // section to section (the critique of 2026-12-14).
        .textCase(dynamicTypeSize.isAccessibilitySize ? nil : .uppercase)
        .accessibilityAddTraits(.isHeader)

      content

      if let footnote {
        Text(footnote)
          .font(.caption)
          .foregroundStyle(.secondaryInk)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// A status to read, never to tap: iCloud's and Apple Health's. No card. On
/// this page a glass card is something to press (a switch, a choice, Export),
/// and a status drawn on one read as a button that did nothing (the critique
/// of 2026-12-14). The icon and the words carry it, on the page's own ground,
/// in line with the section's title and footnote.
private struct SettingsStatusLine: View {
  let text: LocalizedStringKey
  let symbol: String
  let tint: Color

  var body: some View {
    Label {
      Text(text)
        .font(.body)
        .foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
    } icon: {
      Image(systemName: symbol)
        .foregroundStyle(tint)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// One choice among a few, as a row with a check: the region list, and the
/// two segmented pickers at accessibility sizes, where a segment's label
/// barely grows (the critique of 2026-12-14). A row with a caption keeps the
/// region list's 60pt.
private struct SettingsChoiceRow: View {
  let title: Text
  var subtitle: Text? = nil
  let isSelected: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          title
            .font(.body)
            .foregroundStyle(.primary)
          if let subtitle {
            subtitle
              .font(.caption)
              .foregroundStyle(.secondaryInk)
          }
        }
        Spacer()
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
          .font(.title3)
          .foregroundStyle(isSelected ? Color.accentColor : Color.secondaryInk)
      }
      .padding(.horizontal, GlassTokens.Spacing.cardPadding)
      .frame(minHeight: subtitle == nil ? GlassTokens.Layout.minimumTouchTarget : 60)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .glassSurface(cornerRadius: GlassTokens.Radius.control, interactive: true)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
  }
}

private struct RegionRow: View {
  let region: Region
  let isSelected: Bool
  var onTap: () -> Void

  var body: some View {
    SettingsChoiceRow(
      title: Text(region.displayName),
      subtitle: Text(subtitle),
      isSelected: isSelected,
      action: onTap
    )
  }

  /// Naming the actual size keeps the choice concrete, and shows the swap is real:
  /// a 16 oz 5% beer is 1.3 US standard drinks but 2.3 UK units. The figure
  /// carries its unit, the region's own (the critique of 2026-12-14: it ended
  /// on a bare "1.3"), and "16 oz" its space, as every size in the app does.
  private var subtitle: LocalizedStringKey {
    let grams = region.gramsPureAlcoholPerStandardDrink
    let examplePint = StandardDrink.count(volumeOunces: 16, abvPercent: 5, region: region)
    return "One \(region.unitName) = \(String(format: "%.0f", grams))g · a 16 oz 5% beer is \(StandardDrink.amountPhrase(examplePint, region: region))"
  }
}
