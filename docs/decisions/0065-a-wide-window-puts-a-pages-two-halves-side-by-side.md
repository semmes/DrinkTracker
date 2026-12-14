# 0065 — A wide window puts a page's two halves side by side

**Status:** accepted, amended 2026-12-10 (a split page keeps its title), noted
2026-12-13 (not in 1.6 as shipped) · **Date:** 2026-12-10 · **Relates to:** ADR-0034 (Today's
counter and its list), ADR-0040 (the tab bar), ADR-0058 (Trends on one window),
ADR-0064 (the calendar's Month | Year switch)

## Context

The owner asked for the app to be made ready for iPhone Duo, the foldable iPhone
iOS 27.1 introduced: a compact outer display, and a large inner one that is
wider than tall when the device is open and is divided by a fold when it is half
open. Apple's own checklist for it ("Preparing your app for iPhone Duo",
"Designing for iPhone Duo", TN3192, and the resizability guidance Xcode ships as
an agent skill) was run against the project and the app on the iPhone Duo
simulator (iOS 27.2, Xcode 27.2) on 2026-12-10.

**What already held.** The app declares a launch screen, every iPad orientation
and no `UIRequiresFullScreen`, and uses none of the APIs the resizability
guidance replaces (`UIScreen.main`, interface orientation, the user interface
idiom, the app delegate's lifecycle, hard-coded insets): SwiftUI's `App` already
runs on scenes. Closed, on the outer display, the system's tab bar (ADR-0040)
moves to a vertical strip on the trailing edge by itself, History's ＋ moves
into it, and all five tabs lay out inside the safe area beside it.

**What did not.** Open, the inner display is 951 × 669pt, and the app is laid
out in it in landscape although its iPhone orientation is portrait only (turned
upright, 669 × 951, it lays out in portrait; closed, the outer display stays
portrait). Every page stretched across it. The calendar's cells are a seventh of
the width, so they grew past 110pt and a five-week month no longer fitted on the
screen; its card and Share sat below. Half open, the fold is a division the
system reports at the middle of the window, 455.5 to 495.5pt (20pt either side
of the crease at 475.5, measured with `GeometryProxy.reservedRegions`), and it
ran through Today's count tile, the calendar's middle column and Trends' chart.

Two directions were put to the owner with renders: keep each page as it is and
only move the counter and the month aside while the Duo is half open, or put
each page's two halves side by side whenever the window is wider than tall. The
owner chose side by side, for Today, the calendar and Trends.

## Decision

**On a window wider than tall, Today, the calendar and Trends split into two
panes; in a window taller than wide each is the page it was.** Today puts the
counter in the leading pane and the day's drinks in the trailing one; the
calendar puts the switch with the month's grid (or the year's twelve months) in
the leading pane, and the card, Share and an ended year's comparison in the
trailing one; Trends puts the range picker and the chart in the leading pane and
every card under the chart in the trailing one. History and Settings stay one
list.

The container is `SideBySidePage`, and its arithmetic is `SideBySideLayout` in
the core package:

- A page splits only when it is wider than tall and each pane can be at least
  320pt, the narrowest iPhone's width. Every iPhone runs this app in portrait, so
  no iPhone ever splits; nor do the Duo closed, the Duo's inner display turned
  upright, or iPad in portrait.
- Where the window holds the Duo's fold, the panes meet at it: the leading pane
  ends where the fold's region begins (455.5pt), the gap is the region (40pt),
  and the trailing pane starts where it ends. The region is used whether or not
  the Duo is folded, as Apple's ReservedRegion documentation advises, so opening
  and folding move nothing. A fold that would leave a pane under 320pt keeps the
  page whole. A wide window without a fold, iPad in landscape, splits in half.
- Only on iOS 27.1 and later, and only in builds made with the Xcode 27.1 SDK or
  later (`#if compiler(>=6.4.1)`: Xcode 27.2 is Swift 6.4.2, and Xcode 27.0,
  whose SDK has no reserved regions, shipped Swift 6.4). Anything else draws the
  page as it was.

**Each pane keeps its page's margins.** The calendar's and Trends' panes are
scroll views padded by `screenMargin` on both sides, as their pages are. Today's
drinks are a list, which takes its 20pt margin only at a window's edge, so beside
the fold its rows began 0.3pt from the pane's edge. That list is padded by
`screenMargin` on its leading edge, so its rows start 20pt in, as they do from
the closed Duo's edge. Its trailing edge meets the tab bar's strip, and its rows
run to the safe area there, as they do on the closed Duo.

**Not Apple's `ArrangementView`**, though it is the container Apple names for
this, and it was built first. With its split limited to the horizontal axis it
behaved as described in steady states. But after the Duo went from closed
straight to half open it kept its panes split evenly through the fold, while the
Settings app's split view moved to it. Recreating the arrangement at that moment
changed nothing, and a geometry reader inside the safe area reported no fold at
all there, while one that ignores the safe area reported it correctly. So
`SideBySidePage` reads the fold with a reader that ignores the safe area, and its
size from a `GeometryReader` in the layout pass rather than `onGeometryChange`,
which reported the page as 867 × 0 in the same state.

**The iPhone orientation stays portrait only.** TN3192 lists "supports all
interface orientations" among the conditions for a resizable scene, and Apple's
Duo guidance lets a game lock to one. On the Duo the inner display is laid out in
both shapes regardless, and the outer display stays portrait, which these
layouts serve; supporting landscape would turn every other iPhone's layout
sideways too, which was not asked for.

## Consequences

- On every iPhone, the Duo closed, and every iPad in portrait, nothing changes:
  on an iPhone 17 Pro simulator (iOS 27.2) Today and the Year page were
  pixel-identical to the build before, the calendar differed in 2 pixels by one
  level, Trends in 63 by at most two (anti-aliasing in the cards' shadows and
  the tab bar's glass edge); the Duo closed, Today was pixel-identical.
- On iPad in landscape, on iOS 27.1 and later, the three pages split in half.
  Nobody has looked at that on an iPad. *(Seen on 2026-12-13, before 1.7's
  archive: the note at the end.)*
- A right-to-left layout was not tried: the app has no right-to-left language.
- When a window changes between tall and wide (opening, closing, turning the
  Duo), the page is rebuilt, so its scroll positions start again at the top.
- On an empty day, Today's trailing pane is blank: the counter's pane already
  holds "Record no alcohol today" and "Add specific", and no line was written
  for the empty pane, since new copy is the owner's.
- History's and Settings' lists still run across the fold when the Duo is half
  open, as Apple says scrolling containers do by default; Settings' three-way
  pickers put their middle segment beside the crease.
- A build made with an Xcode before 27.1 has none of this. CI's runner has
  Xcode 26.6 (2026-12-10), so CI compiles and tests the fallback only, and the
  split was verified locally with Xcode 27.2. Apple also says a build made with
  Xcode 26 or earlier does not extend under the Duo's status bar and camera, so
  the App Store build must come from Xcode 27.1 or later; which Xcode the Xcode
  Cloud workflow uses is set in App Store Connect, not in this repository.
- On the simulator, the abrupt closed-to-half-open jump leaves SwiftUI's
  geometry stale (a 669pt bottom inset, the page measured 867 × 0) until the
  next layout, such as a tab switch, so the page stays whole until then. That
  state was not reproducible by opening fully first, and no hardware has been
  tried.

## How to reopen

If `ArrangementView` tracks the fold through the closed-to-half-open transition
on hardware or a later simulator, replace `SideBySidePage`'s fold reader with it,
accepting its even split when the Duo is flat. If the owner wants the panes for
History or Settings, or a line for Today's empty pane, they are additions to
this container. If Apple requires every orientation for a resizable scene, the
iPhone's orientations follow, and these layouts already handle a wide window.

## Amendment, 2026-12-10: a split page keeps its title

On the open Duo, Trends lost its title once its right pane had scrolled, and
the owner asked for it to be looked into. Measured on a throwaway iPhone Duo
simulator (iOS 27.2) with a scratch build that chose the bar's behaviour at
launch:

- **The navigation bar minimizes.** iOS 27's `toolbarMinimizationBehavior`
  takes the bar away when the scroll view it follows scrolls down and brings
  it back when that scroll view scrolls up again. Apple documents the default,
  `.automatic`, as "By default, navigation bars on iOS will minimize when the
  view has a searchable using the toolbarPrincipal placement". Tallyist has no
  searchable, and History's bar minimized as well.
- **It follows the trailing pane alone.** Scrolling Trends' cards minimized the
  bar; scrolling the calendar's twelve months in the leading pane left it in
  place.
- **The other pane moved with it.** "By default, the safe area adjusts as bars
  minimize" (Apple), so the chart, which had not scrolled, moved 58.0pt up
  when the cards scrolled.

**A split page asks for `.never`.** `SideBySidePage` puts
`.toolbarMinimizationBehavior(.never, for: .navigationBar)` on the two panes
and nowhere else. With it the chart moved 0.0pt, the title shrank to its small
size in the bar, and the unscrolled pages were the build before's: Today and
the calendar pixel-identical, Trends within 2 pixels by one level. The
modifier is iOS 27 API, so it is compiled with the split and applied only where
the page splits. Every tall window, the Duo closed included, and CI's Xcode
26.6 build are unchanged.

**A whole page keeps the system's behaviour**, History's and Settings' among
them on the Duo. Their content is one scroll view, so a minimizing bar moves
only what scrolled. If the owner wants their titles to stay too, the same
modifier on those lists does it. If `.automatic` comes to behave as documented,
this modifier changes nothing and can go.

The name, for the next session: the iOS 27.2 SDK and Apple's documentation call
it `toolbarMinimizationBehavior(_:for:)`, beside
`toolbarMinimizationSafeAreaAdjustment(_:for:)` and
`toolbarMinimizationRestoration(_:for:)`. The SwiftUI skill Xcode exports calls
it `toolbarMinimizeBehavior`, a name the SDK does not have.

## Note, 2026-12-13: not in 1.6 as shipped

1.6 went live on 2026-12-11 without this ADR. Its build, 1.6 (1), was archived
at 23:28 EST on 2026-12-10 with Xcode 27.2, the iOS 27.2 SDK, from the owner's
main checkout, whose HEAD had been af05924 since 16:21 that day; this ADR merged
afterwards (#188, and the amendment above as #189). The shipped app holds
neither `SideBySidePage` nor `SideBySideLayout`. So on the Duo, 1.6 does what
this ADR's Context found before the split was built: being made with Xcode 27,
it uses the whole screen, the closed Duo works, and open, each page stretches
across the inner display, with the fold running through Today's count tile when
half open. The live What's New, the owner's own, says "Added support for iPhone
Duo". Nothing in this ADR changes: the split, the kept title and the Xcode 27.1
rule ship with 1.7, by the owner's decision of 2026-12-13, whose build must be
archived from a checkout up to date with `main` (CLAUDE.md, the bullet "1.6 is live, and
three changes go to 1.7…").

## Note, 2026-12-13 — seen on an iPad in landscape

Before 1.7 was archived, a Release build of `main` with the counter trial removed ran on a
throwaway iPad Air 11-inch (M3) simulator with iOS 27.2, the model App Review used for 1.4
and 1.5, over a seeded six weeks. In portrait, Today was one column as before. Turned to
landscape, Today put the counter beside the day's drinks, the calendar its switch and
month beside the card and Share, and Trends its picker and chart beside the cards. The
month fit whole, and every figure matched the seed. No fold, so the halves are equal. History
and Settings were not opened. Not tried: an iPad on iPadOS 26, which keeps one column;
dark mode; Stage Manager windows; VoiceOver.
