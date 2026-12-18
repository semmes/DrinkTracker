import SwiftUI

/// Rows that swipe in a scroll view that is not a `List`.
///
/// A row's `swipeActions` takes effect only inside a `List` before iOS 27, and
/// from iOS 27 in any scroll view marked as the container of its rows'
/// swipes (`swipeActionsContainer()`, new in the iOS 27 SDK).
/// The day sheet is a scroll view, so its spending rows took no swipe while
/// every other spending row, History's, and Today's drink rows did: on the
/// owner's phone a spending entry opened from "Spent today" could be removed
/// only through its own sheet (2026-12-17).
///
/// Compiled with the Xcode 27 SDK or later and used on iOS 27 or later, by the
/// compiler check `SideBySidePage` explains: Xcode 27.0, whose SDK is the first
/// with the container, shipped Swift 6.4, and CI's runner still has Xcode 26.6
/// (2026-12-17). A build without it, or iOS 26, leaves rows outside a List
/// unswipeable, which is the day sheet as it was: a tap opens the entry, and
/// its sheet has Remove. `RowSwipes.workOutsideLists` says which, so a row can
/// offer the same actions to VoiceOver where it cannot offer a swipe.
enum RowSwipes {
  /// Whether a row's `swipeActions` work outside a `List` in this build, on
  /// this device.
  static var workOutsideLists: Bool {
    #if compiler(>=6.4)
    if #available(iOS 27, *) { return true }
    #endif
    return false
  }
}

extension View {
  /// Marks a scroll view whose rows carry `swipeActions` though it is not a
  /// `List`, so that they swipe. Changes nothing where rows outside a List
  /// cannot swipe (`RowSwipes`), and nothing for a row with no swipe.
  func rowSwipesContainer() -> some View {
    modifier(RowSwipesContainer())
  }
}

private struct RowSwipesContainer: ViewModifier {
  func body(content: Content) -> some View {
    #if compiler(>=6.4)
    if #available(iOS 27, *) {
      content.swipeActionsContainer()
    } else {
      content
    }
    #else
    content
    #endif
  }
}
