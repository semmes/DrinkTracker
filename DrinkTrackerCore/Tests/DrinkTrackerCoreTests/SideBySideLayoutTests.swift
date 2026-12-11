import Foundation
import Testing

@testable import DrinkTrackerCore

/// ADR-0065, pinned: a tab's page splits only when wider than tall, meets
/// iPhone Duo's fold so that neither pane sits in it, never makes a pane
/// narrower than an iPhone SE, and otherwise stays whole.
@Suite("Side-by-side page layout")
struct SideBySideLayoutTests {

  /// The page on iPhone Duo's inner display, open or half open: the window is
  /// 951pt wide, the vertical tab bar and status bar take the trailing 84, and
  /// the navigation bar the top (measured on the iPhone Duo simulator, iOS
  /// 27.2, 2026-12-10).
  private static let duoOpenWidth: Double = 867
  private static let duoOpenHeight: Double = 553

  /// The fold there: a 40pt region, 20pt either side of the crease at 475.5,
  /// reported active half open and inactive open, at the same place.
  private static let duoFold: ClosedRange<Double> = 455.5...495.5

  /// The page on the Duo closed: the outer display, 466pt wide, less its own
  /// vertical bar (same simulator, same day).
  private static let duoClosedWidth: Double = 382
  private static let duoClosedHeight: Double = 562

  @Test("The Duo open meets its fold: 455.5, the fold's 40, and 371.5")
  func duoOpenSplitsAtTheFold() throws {
    let columns = try #require(SideBySideLayout.columns(
      width: Self.duoOpenWidth,
      height: Self.duoOpenHeight,
      fold: Self.duoFold
    ))
    let expectedLeading: Double = 455.5
    let expectedGap: Double = 40
    let expectedTrailing: Double = 371.5
    #expect(columns.leading == expectedLeading)
    #expect(columns.gap == expectedGap)
    #expect(columns.trailing == expectedTrailing)
  }

  @Test("No pane reaches into the fold's region")
  func neitherPaneCrossesTheFold() throws {
    let columns = try #require(SideBySideLayout.columns(
      width: Self.duoOpenWidth,
      height: Self.duoOpenHeight,
      fold: Self.duoFold
    ))
    let trailingStart: Double = columns.leading + columns.gap
    #expect(columns.leading <= Self.duoFold.lowerBound)
    #expect(trailingStart >= Self.duoFold.upperBound)
  }

  @Test("The panes and the gap fill the page exactly")
  func columnsFillTheWidth() throws {
    let cases: [(width: Double, height: Double, fold: ClosedRange<Double>?)] = [
      (Self.duoOpenWidth, Self.duoOpenHeight, Self.duoFold),
      (Self.duoOpenWidth, Self.duoOpenHeight, nil),
      (1194, 790, nil),
      (700, 500, nil),
    ]
    for c in cases {
      let columns = try #require(SideBySideLayout.columns(width: c.width, height: c.height, fold: c.fold))
      let total: Double = columns.leading + columns.gap + columns.trailing
      #expect(total == c.width, "width \(c.width)")
    }
  }

  @Test("The Duo closed, and any window taller than wide, keeps the page whole")
  func tallWindowsStayWhole() {
    let tall: [(width: Double, height: Double)] = [
      (Self.duoClosedWidth, Self.duoClosedHeight),
      (402, 700),   // an iPhone in portrait, the only way this app runs on one
      (669, 800),   // about the Duo's inner display turned upright
      (597, 760),   // about half an iPad's width in landscape
    ]
    for size in tall {
      #expect(SideBySideLayout.columns(width: size.width, height: size.height) == nil)
      #expect(SideBySideLayout.columns(width: size.width, height: size.height, fold: Self.duoFold) == nil)
    }
  }

  @Test("A square window keeps the page whole")
  func squareStaysWhole() {
    let side: Double = 800
    #expect(SideBySideLayout.columns(width: side, height: side) == nil)
  }

  @Test("A wide window without a fold splits down the middle")
  func noFoldSplitsInHalf() throws {
    let width: Double = 1194
    let columns = try #require(SideBySideLayout.columns(width: width, height: 790))
    let half: Double = 597
    #expect(columns.leading == half)
    #expect(columns.trailing == half)
    #expect(columns.gap == 0)
  }

  @Test("A wide window too narrow for two 320pt panes stays whole")
  func narrowWideWindowStaysWhole() {
    let justUnder: Double = 2 * SideBySideLayout.minimumPane - 1
    let exactly: Double = 2 * SideBySideLayout.minimumPane
    #expect(SideBySideLayout.columns(width: justUnder, height: 400) == nil)
    #expect(SideBySideLayout.columns(width: exactly, height: 400) != nil)
  }

  @Test("A fold that would leave a pane under 320pt keeps the page whole")
  func foldNearAnEdgeStaysWhole() {
    let nearLeading: ClosedRange<Double> = 200...240
    let nearTrailing: ClosedRange<Double> = 560...600
    #expect(SideBySideLayout.columns(width: Self.duoOpenWidth, height: Self.duoOpenHeight, fold: nearLeading) == nil)
    #expect(SideBySideLayout.columns(width: Self.duoOpenWidth, height: Self.duoOpenHeight, fold: nearTrailing) == nil)
  }

  @Test("A fold beyond the page is no fold: the page splits down the middle")
  func foldOutsideThePageIsIgnored() throws {
    let beyond: ClosedRange<Double> = 900...940
    let before: ClosedRange<Double> = -60 ... -20
    let half: Double = Self.duoOpenWidth / 2
    for fold in [beyond, before] {
      let columns = try #require(SideBySideLayout.columns(
        width: Self.duoOpenWidth, height: Self.duoOpenHeight, fold: fold
      ))
      #expect(columns.leading == half)
      #expect(columns.gap == 0)
    }
  }

  @Test("A size that is not a size keeps the page whole")
  func degenerateSizesStayWhole() {
    #expect(SideBySideLayout.columns(width: 0, height: 0) == nil)
    #expect(SideBySideLayout.columns(width: .infinity, height: 500) == nil)
    #expect(SideBySideLayout.columns(width: .nan, height: 500) == nil)
    #expect(SideBySideLayout.columns(width: 900, height: -1) == nil)
  }
}
