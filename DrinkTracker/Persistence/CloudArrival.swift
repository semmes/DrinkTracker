import CoreData
import DrinkTrackerCore
import UIKit

/// Lets iCloud go first, before the app writes what nobody asked it to
/// (`ForegroundWait`, ADR-0071).
///
/// It only listens. When Core Data imports is the system's to decide (ADR-0004), and
/// nothing here asks it to.
@MainActor
final class CloudArrival {
  static let shared = CloudArrival()

  private var wait = ForegroundWait(launchedAt: .now)
  private var observers: [NSObjectProtocol] = []

  /// Idempotent, so the app may call it from `init` without guarding.
  func start() {
    guard observers.isEmpty else { return }
    let center = NotificationCenter.default
    observers = [
      center.addObserver(
        forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
      ) { [weak self] note in
        // One that failed, before there was a connection say, brought nothing.
        guard note.finishedImport?.succeeded == true else { return }
        MainActor.assumeIsolated { self?.wait.hearFromICloud(at: .now) }
      },
      center.addObserver(
        forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.wait.comeToFront(at: .now) }
      }
    ]
  }

  /// True once iCloud has brought what it had, or the wait is over. At once where it is
  /// known that there is no iCloud account to hear from.
  ///
  /// False when what was to follow is left to a later sweep: one that has been asked for
  /// (`isOvertaken`), or the one that comes with the app, which was suspended in the
  /// middle of this. Hours may have gone by, and iCloud has not been heard since.
  func goesFirst(unless isOvertaken: @MainActor () -> Bool) async -> Bool {
    guard !["noAccount", "restricted"].contains(Diagnostics.cloudKitStatusCode) else { return true }
    while !wait.isOver(at: .now) {
      if isOvertaken() { return false }
      let before = ContinuousClock.now
      do { try await Task.sleep(for: .milliseconds(100)) } catch { return false }
      if .now - before > .seconds(5) { return false }
    }
    return true
  }
}
