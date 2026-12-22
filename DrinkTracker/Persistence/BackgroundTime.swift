import UIKit

/// Time to finish what was begun in front, should the app be left meanwhile. iOS gives
/// about half a minute, and then suspends the app where it is.
@MainActor
final class BackgroundTime {
  private var id = UIBackgroundTaskIdentifier.invalid

  init(for name: String) {
    id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in self?.end() }
  }

  /// To be called when it is done. iOS ends an app that holds on for longer than it was
  /// given.
  func end() {
    guard id != .invalid else { return }
    UIApplication.shared.endBackgroundTask(id)
    id = .invalid
  }
}
