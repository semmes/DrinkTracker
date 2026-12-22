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

  private var wait = ForegroundWait(launchedAt: Date())
  private var observers: [NSObjectProtocol] = []

  /// Idempotent, so the app may call it from `init` without guarding.
  func start() {
    guard observers.isEmpty else { return }
    let center = NotificationCenter.default
    observers = [
      center.addObserver(
        forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
      ) { [weak self] note in
        guard note.finishedImport != nil else { return }
        MainActor.assumeIsolated { self?.wait.hearFromICloud(at: Date()) }
      },
      center.addObserver(
        forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.wait.comeToFront(at: Date()) }
      },
      center.addObserver(
        forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.wait.leave() }
      }
    ]
  }

  /// Returns once iCloud has brought what it had, or the wait is over. At once where
  /// there is no iCloud account.
  func goesFirst() async {
    guard Diagnostics.cloudKitStatusCode == "available" else { return }
    while !wait.isOver(at: Date()), !Task.isCancelled {
      try? await Task.sleep(for: .milliseconds(100))
    }
  }
}
