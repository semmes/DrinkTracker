import DrinkTrackerCore
import SwiftData
import SwiftUI

/// Where the log is kept, what the watch's figures in Apple Health add beside
/// it, and the log as a file to take away.
struct SettingsHealthSection: View {
  var body: some View {
    SettingsSection(title: "Apple Health and your log") {
      SettingsStatusCard()
      SettingsWatchFeaturesCard()
      SettingsExportCard()
    }
  }
}

// MARK: - Health and iCloud

/// Whether the log reaches Apple Health, and whether it reaches iCloud. Each is
/// a status, a note saying what that means for the reader's data and, wherever
/// something is not as it should be and a press can help, the button for it
/// (the owner's choice, 2026-12-29). No alarm styling; the words carry it.
private struct SettingsStatusCard: View {
  @Environment(HealthKitService.self) private var health
  @Environment(\.modelContext) private var modelContext

  /// Whether the log is memory standing in for a store that could not be opened
  /// (ADR-0004). `DrinkStore` then writes nothing to Health and takes nothing
  /// from it, whatever the reader allowed, so Health's permission alone cannot
  /// say "Saving to Health". Asked of the container, as Today asks it, and not
  /// of `Diagnostics.storeMode`, which any process in the App Group can write.
  private var isStoreInMemory: Bool { DrinkRepository(context: modelContext).isInMemory }

  var body: some View {
    SettingsCard {
      HealthStatusRow(isStoreInMemory: isStoreInMemory)
      CloudStatusRow(isStoreInMemory: isStoreInMemory)
    }
    // Both answers change outside the app, where the buttons here send a reader
    // to change them. Today's sweep asks as well, but it takes its turn and can
    // wait for iCloud first, and somebody back from the Settings app is looking
    // at this card.
    .onPageShown(perform: askAgain)
  }

  private func askAgain() {
    health.refreshAuthorization()
    // On its own, not the view's: cancelled half way, the check would record
    // that it could not tell.
    Task { await CloudKitStatusProbe.refresh() }
  }
}

/// Health's answer, and the way to change it.
///
/// Before the first request the system's sheet is asked for in place: until
/// then Tallyist is on none of the lists where access is turned on. The system
/// shows that sheet once, so a reader who refused is sent to the Settings app
/// instead, and the note says where in it to go.
private struct HealthStatusRow: View {
  let isStoreInMemory: Bool

  @Environment(HealthKitService.self) private var health
  @Environment(\.openURL) private var openURL

  /// While the system's Health sheet is up from "Set up Apple Health", so a
  /// second tap cannot ask twice.
  @State private var isAsking = false

  var body: some View {
    SettingsStatusRow(
      text: healthStatusText, note: healthNote, symbol: healthStatusSymbol, tint: healthStatusColor
    ) {
      switch health.authorization {
      case .notDetermined:
        SettingsFixButton("Set up Apple Health", action: ask)
          .disabled(isAsking)
      case .denied:
        SettingsFixButton("Grant Health access", action: openURL.settingsApp)
      case .authorized, .unavailable:
        // On memory too: what stands in the way there is the log's storage, and
        // the row below has the button for that.
        EmptyView()
      }
    }
  }

  private func ask() {
    isAsking = true
    Task {
      await health.requestAuthorization()
      isAsking = false
    }
  }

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
  private var healthNote: LocalizedStringKey? {
    switch health.authorization {
    case .authorized where isStoreInMemory:
      "Nothing is saved to Health until the app can store it."
    case .authorized:
      "Your drinks are saved to Health as alcoholic beverages, and deleting one there removes it from your log. Drinks other apps save there appear in your log, and a day they record as zero shows as no alcohol. Change access in the Health app under Sharing."
    case .denied where isStoreInMemory:
      "Turn on access in the Settings app, under Privacy & Security and then Health, to save drinks there and see what other apps record."
    case .denied:
      "Your log is kept in the app either way. Turn on access in the Settings app, under Privacy & Security and then Health, to save drinks there and see what other apps record."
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
}

/// Release-visible sync state: the answer to a question the diagnostics used to
/// keep to themselves. On memory it says that nothing is being saved, the
/// single most important sentence this page can say.
private struct CloudStatusRow: View {
  let isStoreInMemory: Bool

  @Environment(AppSession.self) private var session
  @Environment(\.openURL) private var openURL

  // Both are written from elsewhere while the page is up: the account check
  // that opening it starts, and an import or an export ending. Watched, so the
  // row changes when they do.
  @AppStorage(Diagnostics.cloudKitStatusCodeKey, store: AppGroup.defaults)
  private var account: String?
  @AppStorage(Diagnostics.syncSucceededKey, store: AppGroup.defaults)
  private var lastSynced: Double?

  /// How often "Try again" has not helped since the page was built.
  @State private var failedTries = 0

  var body: some View {
    SettingsStatusRow(
      text: cloudStatusText, note: cloudNote, symbol: cloudStatusSymbol, tint: cloudStatusColor
    ) {
      if isStoreInMemory {
        SettingsFixButton("Try again", action: tryAgain)
      } else {
        switch account {
        case "available" where hasSynced:
          EmptyView()
        case "noAccount":
          SettingsFixButton("Sign in to iCloud", action: openURL.settingsApp)
        default:
          SettingsFixButton("Open the Settings app", action: openURL.settingsApp)
        }
      }
    }
    .sensoryFeedback(.error, trigger: failedTries)
  }

  /// What coming back to the app does (`AppSession.reopenStoreIfNeeded`). Where
  /// it helps, every screen is rebuilt on the store and the app is on Today,
  /// with what was logged meanwhile. Where it does not, nothing on the page
  /// would have moved, so the press is answered by a haptic, by one word in the
  /// note and, to VoiceOver, by the status again.
  private func tryAgain() {
    guard !session.reopenStoreIfNeeded() else { return }
    failedTries += 1
    AccessibilityNotification.Announcement(String(localized: "Not saving — storage unavailable")).post()
  }

  /// Whether this device has actually synced, rather than merely being signed
  /// in to an account that could.
  ///
  /// The distinction is the one the owner's evening of 2026-09-15 turned up: a
  /// phone and a watch drifted apart on cellular for hours while this row said
  /// "Syncing with iCloud", because it printed that from `CKAccountStatus`
  /// alone, which `CloudKitStatusProbe` says in its own comment is one round
  /// trip against the local daemon and no statement about transfers. The time
  /// here is written from `NSPersistentCloudKitContainer`'s own import and
  /// export events, so the strong claim is made only where something has moved.
  private var hasSynced: Bool { lastSynced != nil }

  private var cloudStatusText: LocalizedStringKey {
    if isStoreInMemory { return "Not saving — storage unavailable" }
    switch account {
    case "available": return hasSynced ? "Syncing with iCloud" : "Signed in to iCloud"
    case "noAccount": return "Not syncing — no iCloud account"
    case "restricted": return "Not syncing — iCloud is restricted"
    case "temporarilyUnavailable": return "Sync temporarily unavailable"
    default: return "Sync status not checked yet"
    }
  }

  private var cloudStatusSymbol: String {
    if isStoreInMemory { return "exclamationmark.triangle" }
    switch account {
    // The tick is the claim in glyph form, so it follows the same rule as the
    // words: a plain cloud until something has actually synced.
    case "available": return hasSynced ? "checkmark.icloud" : "icloud"
    case "noAccount", "restricted": return "icloud.slash"
    default: return "icloud"
    }
  }

  private var cloudStatusColor: Color {
    account == "available" && !isStoreInMemory ? .accentColor : .secondaryInk
  }

  private var cloudNote: LocalizedStringKey {
    if isStoreInMemory {
      // Leaving and coming back tries again and keeps what was logged meanwhile,
      // as the button does. Quitting tries again too, but loses it.
      return failedTries == 0
        ? "The app couldn't open its storage, so drinks you log aren't saved yet. Leave the app and come back to try again. If you quit it instead, they're lost."
        : "The app still couldn't open its storage, so drinks you log aren't saved yet. Leave the app and come back to try again. If you quit it instead, they're lost."
    }
    switch account {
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
}

extension OpenURLAction {
  /// Opens the Settings app, on this app's own page. That is as far as an app
  /// may send anybody, so whatever is elsewhere in it, Health's permissions and
  /// the iCloud account among them, the words beside the button name.
  fileprivate func settingsApp() {
    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
    callAsFunction(url)
  }
}

// MARK: - Apple Watch features

/// The Apple Health pairing's switches (ADR-0050): one per metric the shipped
/// build shows, in the order the card on Trends takes, then heart rate around
/// a first drink (ADR-0073), last there too. Off by default. Only the
/// metrics that are built get a switch; nothing is drawn disabled for the ones
/// that are not. The note is the one place the app mentions wearing the watch
/// to bed (design README); nothing else may.
private struct SettingsWatchFeaturesCard: View {
  @Environment(AppSettings.self) private var settings

  var body: some View {
    @Bindable var settings = settings
    SettingsCard(title: "Apple Watch features") {
      WatchFigureSwitch(
        metric: .restingHeartRate,
        title: "Resting heart rate",
        caption: "One figure a day, from your watch",
        isOn: $settings.showsRestingHeartRatePairing
      )
      WatchFigureSwitch(
        metric: .sleep,
        title: "Sleep",
        caption: "Time asleep on nights you wear your watch",
        isOn: $settings.showsSleepPairing
      )
      WatchFigureSwitch(
        metric: .heartRateVariability,
        title: "Heart rate variability",
        caption: "Shown at Quarter and Year",
        isOn: $settings.showsHeartRateVariabilityPairing
      )
      WatchFigureSwitch(
        metric: .wristTemperature,
        title: "Wrist temperature",
        caption: "One figure a night, from your watch",
        isOn: $settings.showsWristTemperaturePairing
      )
      FirstDrinkSwitch(isOn: $settings.showsHeartRateAroundFirstDrink)
      SettingsNote("Each switch puts figures from Apple Health beside your log on Trends. Read on this device, never stored, never sent. Sleep and wrist temperature come from nights you wear your watch to bed.")
        .settingsRow()
    }
  }
}

/// One metric's switch. Turning it on asks the system for the reads, silently
/// for anyone who has already answered, and never shows an error or a hint if
/// nothing follows: HealthKit does not say whether a read was denied, and the
/// app does not pretend to know.
private struct WatchFigureSwitch: View {
  let metric: PairedMetric
  let title: LocalizedStringKey
  let caption: LocalizedStringKey
  @Binding var isOn: Bool

  @Environment(AppSettings.self) private var settings
  @Environment(HealthKitService.self) private var health

  var body: some View {
    SettingsSwitch(title: title, caption: caption, isOn: $isOn)
      .onChange(of: isOn) { _, isOn in
        if isOn { turnedOn() }
      }
  }

  /// Turning a switch on is the offer's question answered (ADR-0051): a
  /// reader who has met the system's sheet from here is not shown the card
  /// on Trends later, should they turn every switch off again. The sheet
  /// asks for that switch's own type and nothing else — a reader picks the
  /// axis one switch at a time, and is never asked for a figure they have
  /// not switched on — and only if it has not been answered before.
  private func turnedOn() {
    settings.hasAnsweredHealthPairingOffer = true
    Task { await health.requestPairingAuthorization(for: [metric]) }
  }
}

/// Heart rate around a day's first drink, on Trends (ADR-0073). Its own view
/// because it is no `PairedMetric`: it asks for heart rate through the day,
/// which none of the four above does. Otherwise as `WatchFigureSwitch`.
private struct FirstDrinkSwitch: View {
  @Binding var isOn: Bool

  @Environment(AppSettings.self) private var settings
  @Environment(HealthKitService.self) private var health

  var body: some View {
    SettingsSwitch(
      title: "Heart rate around your first drink",
      caption: "Shown at Month, Quarter and Year",
      isOn: $isOn
    )
    .onChange(of: isOn) { _, isOn in
      guard isOn else { return }
      settings.hasAnsweredHealthPairingOffer = true
      Task { await health.requestHeartRateAuthorization() }
    }
  }
}

// MARK: - Export

/// The log as a file the user can hand to anyone — the natural answer to
/// "show this to my doctor" (ADR-0015). A share sheet, so where it goes is
/// entirely the user's choice; the app never sends anything anywhere.
///
/// No note since the owner's pass of 2026-12-16: the row says the file is a
/// CSV, and the file's own `unit` and `source` columns say what its totals are
/// and where each row came from.
private struct SettingsExportCard: View {
  @Environment(AppSettings.self) private var settings
  @Environment(\.modelContext) private var modelContext
  /// One spending entry, if any was ever recorded: whether the export carries
  /// its second file (the spending plan's decision 9), whether or not Track
  /// spending is on now.
  @Query(Self.anySpendingEntry) private var anySpending: [SpendingEntry]

  private static var anySpendingEntry: FetchDescriptor<SpendingEntry> {
    var descriptor = FetchDescriptor<SpendingEntry>()
    descriptor.fetchLimit = 1
    return descriptor
  }

  /// The day the files are named for. Kept here because the names are made when
  /// this card is drawn, and nothing else draws it again on a later day.
  @State private var today = Calendar.current.startOfDay(for: Date())

  var body: some View {
    SettingsCard {
      // Two files where spending was recorded, in one share (decision 9): a
      // second file rather than rows in the first, whose header other readers
      // already parse (ADR-0015).
      ShareLink(items: files, preview: { SharePreview($0.fileName) }) {
        SettingsLinkRow(title: "Export log as CSV", symbol: "square.and.arrow.up")
      }
      .buttonStyle(.plain)
    }
    .onPageShown(perform: nameForToday)
    .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
      nameForToday()
    }
  }

  private func nameForToday() {
    today = Calendar.current.startOfDay(for: Date())
  }

  /// Whether the export carries spending's file: when an entry exists, and
  /// when that read failed, so a failure shows when the file is made rather
  /// than the file going missing in silence (Phase 3's review). Value first,
  /// then `fetchError` (`TodayView.isTodayUnreadable` has why).
  private var exportsSpending: Bool {
    let entries = anySpending
    return !entries.isEmpty || _anySpending.fetchError != nil
  }

  private var files: [LogExportFile] {
    var files = [
      LogExportFile(
        container: modelContext.container,
        region: settings.effectiveRegion,
        fileName: LogExportFile.defaultFileName(on: today)
      )
    ]
    if exportsSpending {
      files.append(
        LogExportFile(
          container: modelContext.container,
          region: settings.effectiveRegion,
          fileName: LogExportFile.spendingFileName(on: today),
          kind: .spending
        ))
    }
    return files
  }
}
