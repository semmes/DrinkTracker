import UIKit

/// Time to finish what was begun in front, should the app be left meanwhile. iOS gives
/// about half a minute, and then suspends the app where it is.
@MainActor
final class BackgroundTime {
  private var id = UIBackgroundTaskIdentifier.invalid

  /// - Parameter whenUp: called when the time is up before the work is done, and iOS is
  ///   about to suspend the app.
  init(for name: String, whenUp: @escaping @MainActor () -> Void) {
    id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
      whenUp()
      self?.end()
    }
  }

  /// To be called when it is done. iOS ends an app that holds on for longer than it was
  /// given.
  func end() {
    guard id != .invalid else { return }
    UIApplication.shared.endBackgroundTask(id)
    id = .invalid
  }
}
