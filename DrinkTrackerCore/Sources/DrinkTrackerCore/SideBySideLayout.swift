import Foundation

/// Where a tab's page splits into two panes side by side (ADR-0065).
///
/// A page splits only when it is wider than tall: iPhone Duo open or half
/// open, iPad in landscape. Every iPhone runs this app in portrait, and the Duo
/// closed and iPad in portrait are taller than wide, so there the page is the
/// one page it always was.
///
/// Where the window holds iPhone Duo's fold, the panes meet at it: the leading
/// pane ends where the fold's region begins and the trailing pane starts where
/// it ends, so nothing on either side sits in the crease. The region the system
/// reports already carries its own margins (40pt wide, 20pt either side of the
/// crease, measured on the iPhone Duo simulator, 2026-12-10), so the gap is the
/// region and nothing more. The fold is used whether or not the device is
/// folded, as Apple's ReservedRegion documentation advises, so folding and
/// unfolding move nothing. A window without a fold splits down the middle.
///
/// A pane is never narrower than an iPhone SE's screen. A window too narrow
/// for two such panes, or a fold that would leave one side narrower, keeps the
/// page whole rather than squeeze a pane or put one in the crease.
///
/// Arithmetic only, here so it is pinned at tier 1. Points, in the page's own
/// coordinates: zero at its leading edge, which is how SwiftUI reports a
/// reserved region by default, mirrored to the layout direction.
public enum SideBySideLayout {
  /// The narrowest a pane may be: the narrowest iPhone's screen, 320pt.
  public static let minimumPane: Double = 320

  /// The two panes and the gap between them, in layout order.
  public struct Columns: Equatable, Sendable {
    public let leading: Double
    public let gap: Double
    public let trailing: Double

    public init(leading: Double, gap: Double, trailing: Double) {
      self.leading = leading
      self.gap = gap
      self.trailing = trailing
    }
  }

  /// The panes for a page this size holding this fold, or nil where the page
  /// stays whole.
  ///
  /// - Parameter fold: the fold's span across the page, leading edge to
  ///   trailing edge, in the page's coordinates. Nil, or a span that misses
  ///   the page, is a window without a fold.
  public static func columns(
    width: Double,
    height: Double,
    fold: ClosedRange<Double>? = nil
  ) -> Columns? {
    guard width.isFinite, height.isFinite, width > 0, height > 0, width > height else {
      return nil
    }

    if let fold, fold.lowerBound.isFinite, fold.upperBound.isFinite,
       fold.upperBound > 0, fold.lowerBound < width {
      let leading = fold.lowerBound
      let trailing = width - fold.upperBound
      guard leading >= minimumPane, trailing >= minimumPane else { return nil }
      return Columns(leading: leading, gap: fold.upperBound - fold.lowerBound, trailing: trailing)
    }

    guard width >= 2 * minimumPane else { return nil }
    return Columns(leading: width / 2, gap: 0, trailing: width / 2)
  }
}
