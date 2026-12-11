import DrinkTrackerCore
import SwiftUI

/// A tab's page as two panes side by side when its window is wider than tall,
/// and as the one page it has always been otherwise (ADR-0065).
///
/// iPhone Duo's inner display is wider than tall when the device is open, and
/// half open its fold runs down the middle of it. A page laid out for a
/// phone's width stretched across that display — the calendar's cells grew
/// past 110pt and the month no longer fitted — and whatever sat in the middle
/// sat in the fold, Today's count among it. So a wide page puts its primary
/// view in one pane and its secondary in the other, meeting at the fold
/// (`SideBySideLayout`, which also keeps a window without one, iPad in
/// landscape, to two halves). In a window taller than wide — every iPhone,
/// which runs this app in portrait only; the Duo closed; iPad in portrait —
/// the page is `primary(false)`, exactly as it was, with the secondary's
/// content inside it, and the secondary is never built.
///
/// Not Apple's `ArrangementView`, though it is the container Apple's
/// "Preparing your app for iPhone Duo" names for this, and was built first.
/// On the iPhone Duo simulator (iOS 27.2, 2026-12-10) it kept its panes split
/// evenly through the fold after the Duo went from closed straight to half
/// open — the scene reaches the inner display with the fold inactive and the
/// fold turns active about a second later — while the Settings app's split
/// view moved to the fold. Recreating it then changed nothing: a geometry
/// reader inside the safe area reported no fold at all in that state, and one
/// that ignores the safe area reported it correctly. The fold here is read by
/// such a reader (`FoldReader`). Opening fully and folding again, and a launch
/// already half open, worked either way.
///
/// The fold is the region the system reports whether or not the device is
/// folded, as Apple's ReservedRegion documentation advises, so opening and
/// folding the Duo move nothing on the page.
///
/// A split page keeps its navigation bar. On iPhone Duo's inner display the
/// bar minimizes when a scroll view scrolls down and comes back when it
/// scrolls up, though the page has no searchable, which is what Apple
/// documents `.automatic` minimizing for. The bar follows the trailing pane's
/// scroll view alone (scrolling the calendar's twelve months left it in
/// place), so scrolling Trends' cards took the title away and moved the chart,
/// which had not scrolled, 58pt up with the safe area (iPhone Duo simulator,
/// iOS 27.2, 2026-12-10). A split page asks for `.never`, and the title then
/// shrinks in place, as it does on iPhone. A whole page keeps the system's
/// behaviour, History's and Settings' among them.
///
/// Compiled only with the Xcode 27.1 SDK or later, the first with reserved
/// regions, and used only on iOS 27.1 or later. CI's runner has Xcode 26.6 and
/// the iOS 26.5 SDK (2026-12-10), and any such build draws `primary(false)`
/// everywhere, which is the page as it was before this type existed. The check
/// is the compiler's version because Swift has none for the SDK: Xcode 27.2 is
/// Swift 6.4.2 (this Mac, 2026-12-10), and Xcode 27.0, whose SDK has no
/// reserved regions, shipped Swift 6.4. It errs towards leaving the split out
/// rather than failing a build.
struct SideBySidePage<Primary: View, Secondary: View>: View {
  private let primary: (_ isSideBySide: Bool) -> Primary
  private let secondary: () -> Secondary

  /// The fold's span across the page, in the page's coordinates, or nil.
  @State private var fold: ClosedRange<Double>?

  init(
    @ViewBuilder primary: @escaping (_ isSideBySide: Bool) -> Primary,
    @ViewBuilder secondary: @escaping () -> Secondary
  ) {
    self.primary = primary
    self.secondary = secondary
  }

  var body: some View {
    #if compiler(>=6.4.1)
    if #available(iOS 27.1, *) {
      // The size from the layout pass itself, not from a callback after it:
      // after the Duo went from closed to half open, `onGeometryChange`
      // reported this page as 867 × 0 while it drew at 867 × 553 (iPhone Duo
      // simulator, 2026-12-10), and a page that measured itself that way
      // stayed whole.
      GeometryReader { proxy in
        arranged(in: proxy.size)
      }
      .background {
        FoldReader(fold: $fold)
          .ignoresSafeArea()
      }
      .coordinateSpace(.named(SideBySidePageSpace.name))
    } else {
      primary(false)
    }
    #else
    primary(false)
    #endif
  }

  #if compiler(>=6.4.1)
  @available(iOS 27.1, *)
  @ViewBuilder
  private func arranged(in size: CGSize) -> some View {
    if let columns = SideBySideLayout.columns(
      width: Double(size.width),
      height: Double(size.height),
      fold: fold
    ) {
      HStack(spacing: 0) {
        primary(true)
          .frame(width: CGFloat(columns.leading))
        // The fold and the margins the system gives it: nothing is drawn here.
        Color.clear
          .frame(width: CGFloat(columns.gap))
        secondary()
          .frame(width: CGFloat(columns.trailing))
      }
      // Minimizing the bar moves both panes when only one has scrolled (see
      // the type's comment).
      .toolbarMinimizationBehavior(.never, for: .navigationBar)
    } else {
      primary(false)
    }
  }
  #endif
}

/// The page's coordinate space, in which `FoldReader` reports the fold: zero
/// at the page's leading edge, wherever the reader itself begins.
private enum SideBySidePageSpace {
  static let name = "SideBySidePage"
}

#if compiler(>=6.4.1)
/// Reports iPhone Duo's fold, active or not, across the page it sits behind.
///
/// It ignores the safe area because a reader inside it saw no fold after the
/// Duo went from closed to half open, while one ignoring it did (see
/// `SideBySidePage`). The region comes back in the reader's own coordinates,
/// mirrored to the layout direction, and the reader's origin in the page's
/// space turns it into the page's. Only a fold running top to bottom splits a
/// wide page; a fold across it belongs to a window taller than wide, where the
/// page is whole anyway.
@available(iOS 27.1, *)
private struct FoldReader: View {
  @Binding var fold: ClosedRange<Double>?

  var body: some View {
    GeometryReader { proxy in
      let origin = Double(proxy.frame(in: .named(SideBySidePageSpace.name)).minX)
      let span = proxy.reservedRegions(kind: .division, options: .includeInactive)
        .first { $0.frame.height > $0.frame.width }
        .map { (origin + Double($0.frame.minX))...(origin + Double($0.frame.maxX)) }
      Color.clear
        .onChange(of: span, initial: true) { _, newSpan in
          fold = newSpan
        }
    }
  }
}
#endif
