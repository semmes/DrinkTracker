# 0064 — The calendar shows a month or a year, and Share follows the page

**Status:** accepted · **Date:** 2026-12-10 · **Amends:** ADR-0026 (its window
picker retires: the card covers the period on screen), ADR-0027 (the share
entrance moves from the toolbar to a labelled control under the card),
ADR-0029 (the year-in-review menu moves with it), ADR-0040 (the Year button
leaves the toolbar; the five tab roots' titles move into the navigation bar, in
that ADR's amendment of today) · **Relates to:** ADR-0006 (the card's four
figures), ADR-0030 (the year's comparison), ADR-0058 (Trends on one window),
ADR-0059 (a choice that resets each visit)

## Context

The owner asked to explore moving the calendar's Share and Year buttons out of
the top right of the navigation bar for more visibility, after a competitor's
page that puts the year below the month and a large share button under it.
Three concepts were drawn on a design canvas on 2026-12-10
(`https://claude.ai/artifact/D9o51MHWwzxCAREHqfyN4Z`, the generator and renders
in the untracked `Claude outputs/calendar-concepts/`):

- **A**, the smallest change: both buttons, labelled, in a row under the
  calendar, on the first screen, everything else unchanged (with a variant
  putting the year as a pill beside the month's name).
- **B**, a Month | Year switch at the top of the page, the way the range picker
  heads Trends, with the card and Share below covering whatever the switch
  shows.
- **C**, one long page: the month, then the year at a glance, each ending in a
  share row whose thumbnail previews the image.

The owner chose B ("Let's build B. The concept looks really nice"). What made
it a decision rather than a placement is what B takes away. The window picker
ADR-0026 put above the card ("Last 30 days", the default, or "Month shown")
cannot sit under a switch that already chooses the period: two segmented
controls stacked a card apart would each govern part of the page. And the year
stops being a pushed screen.

The strongest case against B is A's: B's Share sits under the card, one scroll
down on a five-row month, where A put it on the first screen. The owner had
both drawn, with the fold marked, and chose B.

## Decision

**One switch heads the calendar**, Month | Year, a native segmented control on
plain glass in the range picker's shape. Everything under it covers what it
chose:

- **Month** keeps the grid, its legend and tip, and drag-to-fill. The card
  always covers the month shown (ADR-0026's "Month shown" window, now the only
  one), and under it a labelled **Share** control names the month it sends
  ("Share December 2026").
- **Year** puts the year page on the calendar: the twelve months of the shown
  month's year in three columns, each month a button that opens it in Month;
  the compact legend and the blank-days note; the year's card; "Share 2026",
  which for a year that has ended with a record opens ADR-0029's two-item menu;
  and, for that year, the comparison card (ADR-0030).
- **No toolbar.** The share icon and the Year button go; `YearView` is gone
  (`CalendarYearContent` replaces it, inside the calendar's scroll).
- **The window picker and its setting retire.** `AppSettings.calendarSummaryWindow`
  and the core's `CalendarSummaryWindow` go; a value already stored is left in
  place and read by nothing, and the key is not to be reused. The trailing 30
  days are Trends' Month range. `TrendSummary.recentSummary` stays, tested and
  unused by the calendar.
- **The switch is never stored** and returns to Month whenever the tab is left
  (ADR-0059's "reset each visit"): Month is where days are edited.
- **One anchor month** serves both pages (`CalendarNavigation` in the core
  package): paging a year keeps the month, so switching back lands on that
  month of the year read, and no move passes the month holding today (a year
  forward from last November in March lands on March). A switch or a tapped
  month starts the new page at its top.
- **Share wears the system's `.glass` button style**, a capsule at the large
  control size, not the app's `glassSurface(interactive: true)`: around a
  `ShareLink` that surface took the tap and the share sheet never opened on the
  iOS 27.2 simulator.

## Consequences

**What it buys.** The year is one tap from any visit, on the page rather than
behind a button, and the share control says what it sends. The image Share
sends always matches the page above it, which ADR-0027's "each surface shares
what it shows" asked of two separate surfaces and is now one page's property.
The card can no longer read a different window from the grid over it, the
mismatch ADR-0026 was opened to fix and left possible under its default. The
calendar and Trends now work the same way: a switch at the top, everything
under it following. Year draws its months at 12.5 to 15.5pt on a phone, where
the year page drew 11, and each month is a target over 100pt a side.

**What it costs.**

- **Share is below the first screen** on a five-row month on an iPhone 17 Pro,
  under the card; with the title in the navigation bar (ADR-0040's amendment)
  the card's first figures are on the first screen and Share one scroll below.
  On Year, all twelve months fit the first screen and Share is under the
  year's card.
- **The rolling 30 days leave the calendar.** Trends' Month range covers the
  same days, with Trends' own figures, not ADR-0006's four (no "on days you
  drank" average there). A reader who chose "Last 30 days" sees the month on
  their next visit, with nothing to say so.
- **The year has no back gesture or screen of its own** any more; the switch
  is the way back.
- **A switch and a month's arrows are two controls at the top** where the
  month had one.
- **ShareLink is the second control interactive glass broke on iOS 27,** after
  the segmented control. `.glass` was rendered working on the simulator; a
  `Menu` wears it too and opened on the first tap.
- On an iPad's width the year's cells stop at 20pt, so three columns stand
  apart in a wide page (`YearGridLayout.maximumCellSide`); not rendered.
- The calendar's App Store screenshot candidates are stale, and so are any of
  tallyist.co's pictures that show the old toolbar.

**Copy** (1.4.3 review, 2026-12-10): one new key, "Share %@" ("Share December
2026", "Share 2026"); "Month", "Year" and "Period" (the switch's VoiceOver
label) were already in the catalog; five keys left with the controls ("Days the
summary covers", "Month shown", "Last %lld days", "Share this month as an
image", "Share this year as an image"). The Share control's visible words are
its accessible name. App catalog 405 → 401.

**No schema change, no CloudKit step, no setting added, no privacy-policy
change**: the images and what they carry are ADR-0027's and ADR-0029's,
unchanged.

**Verified** (Xcode 27.2): the domain suite, 447 tests under both SwiftPM build
systems (thirteen new in `CalendarNavigationTests`, one retired); the iOS
build in CI's form and the watch build; 133 integration tests (two retired with
the setting); the watch verifier (0 failing, 0 pending); the glyph generator
clean; and on a throwaway iPhone 17 Pro simulator (iOS 27.2) over a seeded
two-year log, by taps: Month and Year, the switch both ways, the reset to Month
after leaving the tab, a tapped month (March 2025) opening at the top, the year
arrows (2026 to 2025, the forward arrow enabled for a past year and not for
this one), the month's card matching the seed (5, 4, 14, 2.8, one day unlogged)
and the years' (2026 through today: 344 days, 148, 137, 426, 2.9; 2025: 365
days, 145, 155, 447, 3.1), the share sheet for the month (its image opened in
Preview as `tallyist-2026-12`) and for the current year, the ended year's menu
with both items and "2025 in review" opening its sheet, the comparison card for
2025, dark mode switched live, and the largest accessibility size (the switch
keeps the system's capped size, Share wraps to two lines in its capsule).
**Not verified:** VoiceOver, a 375pt phone (the cell size is pinned at tier 1:
12.5pt on an SE), an iPad, and hardware.

## How to reopen

- **Share should be on the first screen:** concept A's row under the grid
  (or its year-pill variant) is drawn on the canvas; under this layout the
  nearest move is a share button in the switch's row.
- **The rolling 30 days are missed on the calendar:** a small menu in the
  card's title, concept C's device (the Trends grain menu's, ADR-0059), brings
  them back without a second segmented control.
- **The switch should remember Year:** one `@AppStorage`, at the cost the
  Decision names.
- **ShareLink on interactive glass works again** in a later iOS: the app's own
  surface could come back, though nothing is wrong with the system's.
