import Combine
import CoreData
import DrinkTrackerCore
import SwiftData
import SwiftUI

@main
struct DrinkTrackerApp: App {
  /// The store this launch runs on, and the settings read beside it.
  @State private var session: AppSession
  @State private var health = HealthKitService()
  @State private var tipJar: TipJar
  @Environment(\.scenePhase) private var scenePhase

  /// Standard defaults on purpose — the widget is excluded (see
  /// `AppearancePreference`). Applied once at the root; sheets and covers
  /// presented inside this hierarchy inherit it.
  @AppStorage(AppearancePreference.storageKey)
  private var appearanceRaw = AppearancePreference.system.rawValue

  init() {
    AppTheme.install()
    // A CSV staged for a share sheet last session has no reason to still exist.
    LogExportFile.removeStaleExports()

    WatchContextPublisher.shared.activate()

    // What mirroring actually does, as opposed to what it was asked for or
    // whether an account exists. Settings reads it rather than promising a
    // sync it has not seen (the owner's cellular evening, 2026-09-15).
    CloudKitSyncMonitor.start()

    // A drink that reaches this store from the watch redraws the home-screen
    // widget when its import lands and when the app is left (ADR-0047). Started
    // here, not on a view, because the import this exists for is the one that
    // arrives while no view is on screen.
    WidgetReloads.start()

    // The Health sweep holds back what nobody asked for until iCloud has been in.
    CloudArrival.shared.start()

    // The tip jar's renewal reminder is re-derived here, at launch and on every
    // foreground, rather than only while its screen is open, so the next
    // reminder after a renewal does not wait for someone to open that screen
    // (ADR-0012's amendment of 2026-09-26). The listener also finishes a
    // transaction that arrives with no screen open. Local StoreKit work: the
    // products themselves are fetched only on the tip jar screen.
    let tipJar = TipJar()
    _tipJar = State(initialValue: tipJar)
    Task { await tipJar.observeTransactions() }

    #if DEBUG
    // A missing App Group doesn't fail the build — the app and widget just end up
    // with separate stores and the widget quietly shows a stale zero. Say so.
    if !AppGroup.isAvailable {
      print("""
        ⚠️ App Group "\(AppGroup.identifier)" is not available.
        The widget will read a different store than the app.
        Check the App Groups capability on both targets and BUNDLE_ID_PREFIX \
        in Config/Signing.xcconfig.
        """)
    }
    #endif

    // Lives in the App Group so the widget reads and writes the same store.
    // CloudKit-backed so the log follows the user's existing iCloud account —
    // there is no sign-in.
    //
    // The iCloud-unavailable fallback is inside `SharedModelContainer.open()`,
    // so the widget takes the same path this does. A session on memory means
    // the store could not be opened *at all*, with or without mirroring, which
    // no configuration fixes. It launches anyway, rather than crash-looping a
    // user who then has no way to reach their log; it says so on Today and in
    // Settings, writes nothing to Health, and asks for the store again on each
    // activation, below, and from Settings' "Try again".
    // See docs/decisions/0004-a-failed-store-degrades-to-memory.md.
    _session = State(initialValue: AppSession())
  }

  var body: some Scene {
    WindowGroup {
      StoreRoot(session: session)
        .environment(health)
        .environment(tipJar)
        .preferredColorScheme(
          AppearancePreference(rawValue: appearanceRaw)?.colorScheme
        )
    }
    .onChange(of: scenePhase) { previous, phase in
      switch phase {
      case .active:
        // Before anything else here reads the log. Does nothing unless this
        // launch is on memory.
        session.reopenStoreIfNeeded()
        // Settings can change while the watch is out of reach; an application
        // context is latest-value-wins, so re-sending the current pair on every
        // foreground costs nothing and covers a watch paired since last time.
        WatchContextPublisher.shared.publishCurrent()
        WidgetReloads.appBecameActive()
        // A renewal, a cancellation made in Settings, or a change to
        // notification permission all happen outside the app.
        Task { await tipJar.refreshSupportStatus() }
      case .inactive where previous == .active, .background where previous == .active:
        // Once per leave, at its first step. Going home is `.active` →
        // `.inactive` → `.background`, and the request made at `.inactive` is
        // made while the app is still in the foreground, which WidgetKit does
        // not charge to the widget's daily reload budget; one made at
        // `.background` is charged, and nothing can have changed between the
        // two. `.inactive` also covers leaving by the app switcher, which can
        // end the process without reaching `.background`; the second case
        // covers a jump straight from `.active` to `.background`.
        WidgetReloads.appLeftForeground()
      default:
        break
      }
    }
  }
}

/// What a launch of the app runs on: its store, and the settings read beside it.
///
/// An object of its own, in the environment, because two things ask for a store
/// that could not be opened: the app, each time it comes to the front, and the
/// "Try again" button in Settings (ADR-0072).
@MainActor
@Observable
final class AppSession {
  /// The shared store, or memory while that cannot be opened.
  let store: StoreSession
  private(set) var settings: AppSettings

  init() {
    settings = Self.readSettings()
    store = StoreSession()
  }

  /// The settings as they are stored now.
  ///
  /// With the settings bridge to a paired watch (watch Phase 2, ADR-0041): the
  /// region and counter seed cross to the wrist whenever either changes, and
  /// the publisher re-sends the current pair on activation and each time the
  /// app comes to the front. Only these two values cross, and never a row.
  private static func readSettings() -> AppSettings {
    let settings = AppSettings()
    settings.watchBridge = { region, counterSeed in
      WatchContextPublisher.shared.publish(
        WatchContext(region: region, counterSeed: counterSeed, sentAt: .now)
      )
    }
    return settings
  }

  /// Asks again for a store this launch could not open, and says in the
  /// timeline what came of it. The widgets drew the store without whatever was
  /// logged on memory, so they redraw once it has been carried in.
  ///
  /// - Returns: whether the app runs on the store, as an ordinary launch does
  ///   without asking.
  @discardableResult
  func reopenStoreIfNeeded() -> Bool {
    switch store.retryIfInMemory() {
    case .notNeeded:
      break
    case .reopened:
      // They are read once, and before the first unlock after a restart they are
      // as far out of reach as the store. Read as never set, they would show
      // onboarding to a reader whose log is back.
      settings = Self.readSettings()
      WidgetReloads.reload(because: "store opened after a launch on memory")
    case .failed(let error):
      Diagnostics.appendTimeline("still on memory: \(error)")
    }
    return !store.isInMemory
  }
}

/// The app's screens, on the store this launch runs on.
///
/// A view of its own so that it observes the session. When a store that could
/// not be opened at launch opens later, `.id` rebuilds every screen on it: each
/// one's queries, sheets and Undo belong to the container it was built with. On
/// a launch whose store opened, which is every ordinary one, the identity never
/// changes.
private struct StoreRoot: View {
  let session: AppSession
  @Environment(HealthKitService.self) private var health

  private var store: StoreSession { session.store }

  /// CloudKit posts these on a queue of its own.
  private let mirroringEvents = NotificationCenter.default
    .publisher(for: NSPersistentCloudKitContainer.eventChangedNotification)
    .receive(on: DispatchQueue.main)

  var body: some View {
    RootView()
      .id(ObjectIdentifier(store.container))
      .modelContainer(store.container)
      .environment(session)
      .environment(session.settings)
      // A drink that this device and another both imported from Health shows up
      // twice once iCloud has brought the other's row. That can happen with no
      // screen up, hence once for each store; and on a new device it happens in
      // the middle of the first session, hence after each import.
      .task(id: ObjectIdentifier(store.container)) { removeDuplicateImports() }
      .onReceive(mirroringEvents) { note in
        if note.finishedImport?.succeeded == true { removeDuplicateImports() }
      }
  }

  private func removeDuplicateImports() {
    DrinkStore(context: store.container.mainContext, health: health).removeDuplicateImports()
  }
}

/// Routes straight from onboarding to the tab bar, which opens on Today. There
/// is no account step in between.
struct RootView: View {
  @Environment(AppSettings.self) private var settings

  var body: some View {
    if settings.hasCompletedOnboarding {
      AppTabs()
    } else {
      OnboardingFlow()
    }
  }
}
