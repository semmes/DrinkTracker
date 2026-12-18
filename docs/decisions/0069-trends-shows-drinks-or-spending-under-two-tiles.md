# 0069 — Trends shows standard drinks or spending on one chart, under two tiles

**Status:** accepted 2026-12-17, merged at the owner's word after their phone test (#220), so
it ships in 1.8 · **Date:** 2026-12-16 ·
**Relates to:** ADR-0028 (the chart and its selection; amended the same day for the bar
in progress, and on 2026-12-17 for how its outline is drawn); ADR-0058 (one window); ADR-0059 (the grain menu); ADR-0066 to ADR-0068
(spending); the design canvas "Tallyist Trends chart iterations" on claude.ai

## Context

Spending shipped on Trends as a card of its own below the drink figures, with a bar
chart by month (the spending design's pick of 2026-12-13). The owner kept that while
they thought about other charts, and on 2026-12-16 a design canvas drew five ways to put
spending on the Trends chart itself: A, a switch in the card; B, a menu in its title; C,
pages to swipe; D, two summary tiles over one chart; E, two stacked cards. The canvas
recommended A. The owner picked D, and with it the month in progress marked as such. A
corrected D was drawn the same day at the owner's word: "Standard drinks" and "Last 12
months", no last-year line (ADR-0026), "Dec, through today", a dash and "Nothing
recorded" for an empty month, no column behind a tapped month (it read as a bar), the
app's dashed average line, and a selected bar in progress drawn solid. The owner decided
the spending tile shows the reader's own currency's sum with "+" when there is another,
as the calendar does.

Four questions stood between the boards and a build, and the owner answered them on
2026-12-16:

1. **Does spending get an average?** Yes.
2. **The outline.** On the calendar an outline means "recorded as no alcohol", and the
   boards outlined the month in progress. *"Only outline drinks logged that month since
   it's still in progress it can go up or down and we use the fill as the 'final total'
   for that month. I say 'final total' since they could always go back and add more but
   that month is over."* Asked where: every range, with spending on or off.
3. **Do the tiles replace the first stat card below, which shows the same total?** Yes.
4. **Where do other currencies and the Out/Home split go?** *"Let's try them below"*,
   in the spending card under the chart.

A was still arguable: a switch keeps the header the app shipped and adds one control.
D's tiles do two jobs at once, the switch and the figures, and they stay filled in
whichever series is drawn, so both totals are on screen at once.

## Decision

**While Track spending is on, two tiles stand where the chart card's header was, and the
one picked is what the chart draws.** With spending off, the card is the one that shipped,
but for the bar in progress.

- **The tiles.** "Standard drinks" ("Units" in the UK) and "Spending", each with its
  figure and the span the figure covers: the range's total and "Last 12 months", or
  "Since Aug 12" while the window is cut at the first record (ADR-0058); spending's sum in
  one currency, the reader's own first, with "+" when another currency has spending in
  the window too, never added in (ADR-0067, the calendar's rule), over "Since Mar 3" from
  spending's first entry. The picked tile has a 2pt accent ring, the other a hairline; a
  weight as well as a colour (invariant 10), and the selected trait for VoiceOver. On the
  card's own ground, so their captions keep the 3.44:1 and 6.36:1 secondary ink has on
  every card. Stacked at the accessibility sizes.
- **Reading a bar fills both tiles with that bar's period**: "August", "Dec, through
  today", "Mon, Dec 14", "Today", "Nov 30 – Dec 6". A day recorded as no alcohol prints
  its 0 and says "Recorded as no alcohol"; a day, or a bar, with nothing recorded prints a
  dash and "Not logged"; spending with nothing that period prints a dash and "Nothing
  recorded", never $0 (ADR-0028's owner ruling of 2026-09-05; ADR-0066). The tiles keep
  their height, so the card does not move while a bar is read, ADR-0028's rule for the
  header they replace.
- **No rail and no hairline behind the bar read while the tiles show**, as the corrected
  board has it: a column behind a month with nothing in it read as a bar. The other bars
  dim, as before. With spending off, both stay.
- **Spending's bars** are the tile's currency at the chart's grain, in the neutral ink the
  spending card used (ADR-0066), on the drinks' axis dates; a bar with nothing recorded is
  not drawn, and "No bar: nothing recorded that month." says so.
- **The chart's key moves under the chart**: for spending, the empty bar's line; the bar
  in progress; the average; and the scrub's tip, which went with the header. The grain
  menu (ADR-0059) sits at the trailing end of the key's first line, beside the average it
  changes.
- **The bar in progress is outlined, at every range, spending on or off** (ADR-0028's
  amendment of 2026-12-16): the bar holding today, today's on a daily chart, this week's
  or this month's otherwise, a light fill under a dashed outline, with a key line, "Today
  is still in progress.", "This week…" or "December…", drawn only while the bar has
  something in it. Read, it is drawn solid. A fill is a final total.
- **Spending's average is a sentence, never a line**: "Average $290.13 a month, from 8
  months with spending." The mean of the finished bars, the ones before the bar in
  progress, that have something recorded, in the tile's currency (`SpendingFold.average`),
  at the chart's grain: a day, a week or a month. A bar with nothing recorded is not a
  zero, so it is not in the mean; the bar in progress is not final, so it is not either.
  Under two such bars there is no sentence: the mean of one bar is that bar. A dashed line
  across money could read as a limit, which ADR-0066 refuses, so the drinks keep their
  line and spending gets words.
- **The first stat card goes while the tiles show**: the drinks tile carries the range's
  total. The per-day card and everything under it stay.
- **The spending card below keeps the currencies and the split**: the tile's currency
  keeps its sum, entries and Out, Home and Not tagged lines there, its bars having moved up;
  every other currency keeps its whole block, chart included.
- **The tile picked is view state**, never stored, and goes back to standard drinks when
  the reader leaves Trends, as the grain does (ADR-0059).

## Consequences

- **Two layouts of one card.** With spending off the header that shipped; with it on the
  tiles. A reader who turns spending on sees the header's line of figures ("394 standard
  drinks · 192 days with drinks") replaced by the tile, and loses the days-with-drinks
  count from the top of the card; the cards below still count days.
- **The y axis's labels change width with the series** ("40" against "$400"), so the plot,
  and the bars in it, move a few points when the tile changes.
- **A bar with nothing in either series names no period**: both tiles say why there is no
  figure, and the bar has no label of its own at Month's thirty days. VoiceOver says the
  period every time.
- **The outline changes the shipped chart for everyone**, every range, a reader with
  spending off included: one bar per chart and one line of key. Pixel for pixel, the rest
  of the card is main's (rendered, spending off, at Week, Quarter and Year).
- **Spending's average excludes empty bars and the bar in progress**, unlike the drinks'
  line at Week, Month and Quarter, which divides by the window's days. Two averages built
  two ways sit under two tiles; each says what it is.
- **The spending card below repeats the tile's sum** as the header of its split.

## Verification

Tier 1: nine tests in `TrendSeriesTests`, the bar in progress at every range and grain and
spending's average, the design's own year among them ($152.25 a month over eight months,
December left out). Tier 3, on throwaway simulators on iOS 27.2 over a seeded year, through
a scratch copy that opens Trends on a range, a tile and a pressed bar: an iPhone 17 Pro at
every range in both series, pressed bars, dark mode, accessibility-extra-large, a UK region
and Increase Contrast; by taps, each tile switching the chart in one tap, the grain menu
under the chart, and a visit's reset; an iPad Air in landscape and the open iPhone Duo, each
splitting with the tiles in the chart's pane; and with spending off, main's build against
this one at Week, Quarter and Year, every row above the bar in progress identical. Not
verified: hardware, VoiceOver, and a press and drag, which synthetic touches do not drive.

## Amendment, 2026-12-17 — switching the tiles moves the bars

**Why.** The owner's test of D on their phone: *"the in progress design treatment seems
to re-draw every time you change the segment control from what looks like a circle. Is it
possible to adjust the animation so it's more of an ease in/out up and down?"* Filmed on
the simulator, the range picker changes the chart at once, as it always has; the tiles
were what animated. Two modifiers on the chart, the spending x domain and the spending
audio graph, were wrapped in an `if` on the series, so a switch made a new chart, and
SwiftUI cross-faded the two for a quarter of a second, their axes and bars overlapping.
The outline, an annotation on the bar, shrank into a dashed circle, the next amendment's
subject (ADR-0028's seventh).

**What changed.**

- **One chart through a switch.** Every period of the range has a bar in both series,
  a period with no spending in the tile's currency a bar of no height, which draws
  nothing, so the axis spans the range with no domain of its own. The audio graph is
  attached whatever the series, so VoiceOver now has one for the drinks' bars too: the
  chart's own spoken title ("Standard drinks per month"), "Standard drinks" or "Units"
  for the values and each bar's figure, all strings the catalog already holds.
- **Each bar eases up or down to its new height** in 0.35 seconds, the bar in progress
  and its outline with it, the axis and the key changing with them. The bar in progress
  is one mark in a slot of its own, whatever it shows.
- **The colour goes first.** Swift Charts does not animate a mark's colour: inside the
  move it kept the old one and changed it at the end, gray bars turning blue once they
  had stopped. So the tile's ring and the bars' colour change at once, and the heights
  follow about a frame later. Sequenced by an animation's completion, the heights waited
  half a second or more.
- **Under Reduce Motion** the chart switches at once, as it does for the range picker.

**Verified.** On the throwaway iPhone 17 Pro (iOS 27.2), filmed and read frame by frame,
at normal speed and slowed to two seconds: Year, Quarter and Week in both directions, the
colour changing in the first frame and the heights easing after it, the outline on its
bar in every frame; under Reduce Motion one frame. At rest, this build against the PR's
head in nineteen states (both series at every range, a weekly and a daily grain, the bar
in progress read, another bar read): no pixel off by more than 8 levels outside the bar in
progress's own box. The app catalog synced from this build is byte-identical; 161
integration tests pass. **The owner, on their phone the same day:** *"The tile switch feels
right on my phone now."* Not verified: a press on the bar in progress on hardware, and
VoiceOver's audio graph for the drinks.

## How to reopen

- **A, the switch**, if the tiles read as two buttons too many, or the owner wants the
  header back with spending on.
- **The rail**, if a bar read without it is hard to find at Year by day.
- **The outline only at Year, or only with spending on**, if today's outlined bar at Week
  reads as missing rather than in progress.
- **An average over every finished bar**, empty ones as zeros, if a reader asks why a
  month with nothing lowers nothing: refused here as "unknown is not zero" (ADR-0066).
- **The tile picked kept across visits**, if a reader who tracks spending wants Trends to
  open on it.
- **The spending card's own sum**, dropped, if the duplicate reads as noise.
- **The colour moving with the heights**, if Swift Charts comes to animate a mark's
  colour; or the switch made at once, if the move reads as slow (one line in `pick`).
