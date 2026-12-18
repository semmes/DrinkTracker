# 0028 — A Trends bar reports its own facts, never its distance from the line

**Status:** accepted · **Date:** 2026-09-03 · **Relates to:** ADR-0006 (a
summary, not a score), ADR-0001, ADR-0002, ADR-0007 / ADR-0010 (no second
colour), ADR-0014 / ADR-0023 / ADR-0025 (the row shapes the breakdown
names), ADR-0015 and ADR-0027 (not a share surface), ADR-0026 (the fold and
the heading), PRD invariants 3, 8, 9, 10, spec constraints 3–4 · **Amended by:**
its own three amendments below, ADR-0058 (the line at Quarter is the range's
weekly figure, and every line divides by the days since the first record while
the log is younger than the range — see the fourth amendment), ADR-0059 (at
Quarter and Year the reader chooses the bars, and the line follows them — see the
fifth amendment), and ADR-0069 (the bar in progress is outlined, and its outline
moves with its bar — see the sixth and seventh amendments at the end)

## Context

The owner asked (2026-09-02) for a tap-and-drag over the Trends bars "to
see additional data within that chart. That way if a user sees a spike or a
dip they can have context into that charting." The want is legitimate and
unserved: a bar was a height and nothing else, and a zero bar could not say
whether it was a day recorded as no alcohol or a day with nothing logged —
the very distinction ADR-0006 and the calendar's five-case `DayIntensity`
exist to keep, and one `TrendsView` could not draw because it never read
`AlcoholFreeDay`. The trailing bucket on Quarter and Year is always short
and nothing on screen said why.

The word "context" is the whole design problem. The obvious way to give a
bar context is to explain it *relative to something*, and the only
something on the chart is the dashed "Your average" line. The competing
option, stated so someone could still argue for it: an in-chart annotation
with a relative line — "1.5 above your average" — the shape most chart
libraries and competitors ship. It is factually true, the line is already
drawn, and a reader's eye computes the distance anyway; putting it into
words looks like restating what is visible.

It loses on four counts. It is a delta against another figure, which
ADR-0006 rules out by name. "Above" and "below" are direction words the
tone rules forbid outright, and a signed number is a direction whatever
word is used. The PRD's refusal table upholds "no goals, no targets" by the
rule mark being "labelled 'Your average', never a limit" — printing distance
from it is what makes it function as one, and the average moves with every
log, so the printed delta is a moving target that re-creates the
under-logging incentive that decided ADR-0006. And the average is the
*range's* mean: the same Tuesday would carry "1.5 above" on Week and "0.4
below" on Month. A sentence about a day that changes with the picker is not
a fact about the day, and the app has no business making it.

The second real choice was whether an honest zero bar needed the markers.
It does — a gap is not a day without alcohol — so Trends now reads
`AlcoholFreeDay`, which is also what exposed that the existing "Days with
nothing logged" card counts every zero-total day, markers included.

## Decision

**Tap or drag selects one bar** (`chartXSelection`); the selected bar keeps
its accent and the rest dim to 35%; the "Your average" rule mark is drawn
exactly as before, never dimmed and never annotated against the selection.
**A block under the chart, in the same card, reports the bar's own facts:**
the period as a date (a day's full date, a week's interval, a month's name
through `SummaryHeading` so "…, through today" is assembled in one place),
the day count for a week or month bar (the calendar card's own count line),
the total in the current unit for a day, what was logged by kind with entry
count and contribution — Beer, Wine, Spirit, Other, No type, From Apple
Health (and Cocktail between Spirit and Other since ADR-0035, by the same
`allCases` order) — with the rows summing to the bar, which zero a zero day is
("Recorded as no alcohol", with "From Apple Health" when the marker is
Health's, or "Not logged"), and for a week or month the calendar card's four
ADR-0006 figures with unlogged days named, in the same component
(`RecentSummaryFigures`) the calendar uses. Nothing is phrased against the
average line, ranked, or scaled to the range; `PeriodDetail` in
`DrinkTrackerCore` has no field for any of those, and a test pins that a
day's detail is identical whichever range contains it.

**The selection is view state only**, identified by the raw selected Date
and derived each render, so a drink logged while a bar is selected updates
it in place; cleared by a 44pt ✕, by the range picker (a day on Week would
silently become a week on Quarter), by tapping the selected bar again where
the system allows it, and by VoiceOver escape. Nothing about it is
persisted, synced, or logged. **The chart becomes one adjustable VoiceOver
element**: its value speaks the selected bar; swipe up and down step through
the bars by the same selection sighted users see; from nothing selected,
down lands on the newest bar and up on the oldest. **The Trends card is
relabelled "Days with no drinks logged"**, which is what it counts. No
setting: this is a read affordance over data already on screen, like
tapping a calendar day, not a behavioural surface.

**The block is on-screen only and is not a share surface.** ADR-0027's rule
governs images and is untouched; a Trends week is not a calendar surface,
and its four figures are not shareable. Both records cite `summary(of:)` as
the single classifier, which is what makes a Trends week's figures and a
shared month's figures the same arithmetic.

## Consequences

- The chart card grows when a bar is selected and the summary cards move
  down; the hint line ("Tip: tap or drag across the bars to see what each
  one holds") is one more sentence on the screen, kept on the calendar's
  precedent for a gesture with no visible affordance.
- Trends runs a second `@Query` (`AlcoholFreeDay` — already on the screen
  through `PopulationReferenceCard`, now in `TrendsView` too), and a render with a bar selected makes one `periodDetail` pass over the
  log on top of the one pass the view makes for its bars — both derived once
  per render in a snapshot, never once per bar, and never cached; acceptable
  to ~10k entries (a tier-1 test agrees every bar with its detail at that
  scale), measured at tier 3.
- "Today" is view state refreshed on the day-change notification and on
  foregrounding, as the calendar's is (ADR-0026): the range's end, the
  selected bar, and the "Today" caption move together at midnight.
- Selection changes animate explicitly (the dimming, the block's transition)
  rather than through an animation keyed to the selection on the card, which
  would have put the chart's data change inside the animation on a range
  switch and morphed the bars from one range into the next; the range picker
  clears the selection in the same update it changes the range.
- The chart's per-mark VoiceOver stops are replaced by stepping — a user who
  learned the thirty stops loses them and gains a sentence per step.
- The selection gesture is Apple's: whether the scrub coexists with the
  ScrollView and whether tap-again clears are tier-3 facts. If the scrub
  captures vertical pans, the documented fallback is a `.chartGesture` with a
  spatial tap plus the calendar's quarter-second hold before a drag; the ✕ is
  the contract either way.
- An import row a 1.0/1.1 device materialised with `countedDrinks` stripped
  (ADR-0022's cross-version shape) reads as "Other" in the breakdown — the
  log as it stands. A day with a 0% drink counts under "Days with no drinks
  logged" as it did under the old label; the relabel fixes the contradiction
  with the block, not that edge.
- The per-entry list and a jump to the day sheet are not built.
- Six app-catalog keys in and one out — five new strings and the relabelled
  card — none in the core package (the typed names are
  `DrinkType.displayName`, "From Apple Health" is an existing key, and "No
  type" is the one new name: ADR-0023's vocabulary, used because
  `.unspecified.displayName` is the summary line "One standard drink"); "so far" appears nowhere — the on-device clip wording is ADR-0026's
  "through today", and a bucket's day count says the rest.
- No schema, no CloudKit step, no App Group key, no widget change, no new
  permission or privacy category, no networking; the CSV and the share cards
  are untouched.

What it buys: a zero bar finally names its zero; the trailing bar says it is
four days rather than reading as a fall; a bucket bar carries ADR-0006's
partitioned figures instead of a bare height; and the "Your average" line
stays a line rather than becoming a sentence.

## Amendment (2026-09-05): the readout moves above the plot, and a touch selection lasts the touch

The owner's design pass (`docs/design/Bar chart hover states design/`) found
that the placement fails the gesture it belongs to: the reading hand covers a
block that sits under the chart, and the card grows as the block appears, so
the figures move *toward* the hand at the moment they are wanted.

**Decision.** The readout moves into the chart card's own header, above the
plot, as two states sharing one box and crossfading between them: the range's
own figures when nothing is being scrubbed, the touched bar's while a finger is
down. The box has a floor rather than a fixed height, so the card's height does
not change with the selection at the sizes the design was drawn at, and grows
rather than clips above them — design-system §3 makes a fixed `height` a rule
violation, and it is the fault that disqualified `SUSegmentedControl` in
ADR-0026. Two of this record's Consequences are superseded: the card no longer
grows on a scrub and the summary cards no longer move, and the hint line now
lives inside the box and costs no extra height.

The floor is **84 points, not the design's 76**, and the difference was
measured rather than guessed. On a 402pt screen at the default text size the
idle state's own content is 76.2pt — the design's number, taken from the idle
state — but the scrub state's is 81.4pt, because its title is subheadline where
the idle title is footnote. At 76 the floor bound neither state and the card
moved 5pt on every selection: the exact fault this readout exists to remove. At
84 it binds both and the two states render at identical height, verified by
comparing the divider, the chart baseline and every card below it across the
two renders.

**The "sticky-until-dismissed" selection was an error of record.** On iOS 26
`chartXSelection` writes nil itself the moment the finger lifts, and an
instantaneous tap does not select at all — selection needs the short dwell that
begins a scrub. Measured, not inferred, in a compiled probe. So release-to-clear
is the shipped behaviour documented, not a behaviour changed, and the two
compositions that would make it explicit (`.simultaneousGesture` with a
zero-distance drag, and the WWDC23 `.chartGesture` idiom) were each measured to
capture the ScrollView's vertical pan and are not used. The gesture line is
untouched. Two clauses above are consequently dead: "tapping the selected bar
again" is neither reliable nor unreliable, it is moot, and the hint's "tap or
drag" was factually wrong on iOS 26 and is now "drag".

**The ✕ narrows to the stepped selection.** With no touch path to a selection
that persists, the ✕'s job belongs to the one that does: the selection the
accessibility stepper puts there, reachable by VoiceOver, Switch Control and
AssistiveTouch alike. A single `selectionIsHeld` flag, set only by `step()` and
cleared by every framework write, gates it. `.accessibilityAction(.escape)` and
the named "Clear selection" action are unchanged.

**The drink-type share rows leave the scrub and keep their home.** Four figures
read at a glance; four figures plus a type list does not, and the list is what
forced the block to grow. `PeriodDetailView` is unchanged and still renders
below the chart — title, "Today", day count, figure-or-phrase,
`RecentSummaryFigures` with its named unlogged count, the composition rows, the
✕ — for a stepped selection. **The honest cost, stated rather than hidden: a
touch user can no longer reach the composition rows**, because iOS 26 offers no
touch path to a persistent selection. The shipped 1.2 What's New describes a tap
that shows them; 1.3's reviewer notes correct it. The composition that would
restore a latching tap is in "How to reopen" and was measured to preserve
vertical scrolling.

**Inside the plot**, the change is: the `RuleMark` keeps its stroke and loses
its `.annotation` — the label moved to the header, where it now also carries the
line's own value as an independent fact beside the range's own. That is not a
relaxation of this record's refusal: no delta, no sign, no direction word, the
same three keys, and the two figures are the *range's*, never a bar's. All
`AxisGridLine`s are dropped in both axes; the zero baseline is itself a y-axis
grid line, so it is emitted explicitly at zero — dropping the axis wholesale
leaves the plot with no floor at all. Two marks that encode nothing about the
data are added: a translucent rail behind the selected bar, full plot height,
and a 1pt hairline from the plot's top edge to the bar's top. Both are accent at
low alpha, which design-system §2 already admits as a *selected state* — no new
colour role, invariant 10 intact. The rail is positioned at the midpoint of its
bucket's two edges: `position(forX:)` returns the instant, and a bar is centred
on its bin, so the bucket start alone lands half a bucket to the left of the bar
it names. Its width is the bucket's own pitch, not the design's literal 26
points: that number was drawn against 13 weekly bars, where it is slightly
*wider* than the 24.7pt pitch — the rail fills the slot, which is what makes it
read as a column behind the bar. Fixed at 26 it was narrower than a Week bar and
read as a stripe inside one, which the first simulator render showed.

**What was refused, and why it is worth recording.** The design's third scrub
figure was a longest run without a drink. `docs/tallyist-1.2-spec.md` stops on
"A streak counter or a longest-gap record" and ADR-0027 names a longest gap as a
stop condition: a run is a number that can be protected, which is the
under-logging incentive ADR-0006 exists to refuse. The slot takes ADR-0006's own
second figure, days with none. The design also asked for the live figure in the
intensity ramp's top step; that step is the *6+ drinks* fill, where colour is
the datum, so tinting whatever a bar happens to hold would print a 0.4-drink
week in heaviest-day ink and make lightness carry interaction state instead of
magnitude. The figure is `.primary`. Contrast was not the objection and was
measured anyway: #0d366b 11.76:1 on white and 10.54:1 on a light card ground,
#9ec5f4 9.51:1 on the dark ground. And the design's zero-bar outline is not
built: the outline is ADR-0007's dedicated channel for *recorded as no alcohol*,
a zero bucket can be seven unlogged days, Trends has no legend to name it, and
at 3pt with a 1.5pt inset it renders solid — reading as "a very small amount",
the one thing it was meant not to say.

**Named consequences.** The average line is unlabelled for the duration of a
touch, since the legend is idle-only; the state is transient, ends on release,
and nothing on screen at any moment is phrased against the line. The range total
appears twice on the screen — the header and the first StatCard — from the same
fold; a figure repeated is not a figure contradicted. The header's day count
needs ADR-0006's classifier, not `daysWithoutDrinks`'s complement, which differs
by exactly the 0%-ABV days and would have made the header contradict the bar
under it by one: `TrendSummary.rangeSummary` is the new fold and a tier-1 test
pins its total equal to the bars' sum. The compact row prints three of the four
figures and cannot print the named unlogged count; it is spoken instead, and the
stepped selection's block still prints it. The three captions are the calendar
card's own, unabbreviated, so one figure never carries two vocabularies on one
screen — measured at ~330pt against a 330pt content width, which wrapped, so the
row offers the design's 14pt gaps, then 8pt, and only then stacks: a wrapped row
is the card growing on a selection. `.sensoryFeedback` now also ticks on the
release write. Row 2 of the scrub is a numeral *or* a phrase by design, so the
block's optical weight changes between bars — deliberate, and not to be "fixed"
by printing 0 for a marker day.

*Added 2026-09-07, from the 1.3 release review.* The idle title row folds at
accessibility sizes. As shipped, the average legend beside the range name was
`fixedSize()` in both axes, so it took its full width first and the title got
what was left — a column some 60pt wide at accessibility sizes, where "Last 7
days" reached the screen as three lines of one word each. Now the title carries
the layout priority, the legend may wrap (`fixedSize(horizontal: false,
vertical: true)`), and from the first accessibility size the row is a stack —
title over legend — the same `isAccessibilitySize` fold `PeriodReadout`'s facts
row, `WeekdayCard` and `PlusModePill` make. The 80pt floor is untouched and
still binds both states at the sizes the design was drawn at; at accessibility
sizes the box grows past it, as a floor allows and a fixed height would not —
the case this amendment's floor rather than a fixed height was chosen for.
Below the accessibility threshold the row stays a row and the legend yields:
rendered at xxxLarge with the Year range on the 402pt screen, "Last 12 months"
holds its line and "Your monthly average · 6.4" wraps once, after "average",
with the value on a second line — wrap, never clip, as design-system §3 asks.
A 375pt screen reaches the same wrap by arithmetic. In the same pass the rail
and hairline's slide between bars went behind Reduce Motion, as the readout's
6pt offset already was: with it on they jump to the touched bar and only fade.

**No schema change, no CloudKit step, no setting, no App Group key, no widget
change, no networking.** One app-catalog key in, one out. Pinned at tier 1
(`rangeSummaryClassifier`, `rangeSummaryTotalAgreesWithBars`,
`rangeSummaryRegionLens`). Verified at tier 3 on the simulator over a seeded
quarter: the idle and scrub states at identical card height, the rail and
hairline tracking the selected bar, the zero baseline present with the grid
gone, both zero-day readouts ("Not logged" and "Recorded as no alcohol"), and
dark mode. The gesture's coexistence with the ScrollView on hardware, the box at
AX5, Reduce Motion, and the release tick remain tier 3/4 and are stated as such
in the commit.

## Second amendment (2026-09-05): the owner's review of the shipped readout

Four findings from the owner, and what each settled.

**The ✕ is gone.** *"It should be tap and hold to view, when you release it
deselects. You should not have another X or tap to close the information."* The
first half is what the app already does and what the first amendment recorded;
the second retires the control this record originally called the contract. With
release-to-clear there is nothing on the touch path to close, and the stepped
selection is cleared by `.accessibilityAction(.escape)` and by the chart's named
"Clear selection" action — both reachable by anything that can reach the stepper,
so nothing is stranded. `PeriodDetailView` keeps its title, day count,
composition rows and named unlogged count, and loses its button.

**A day recorded as no alcohol prints a zero; a day with nothing recorded does
not.** *"It would be blank or not logged, which the user would have to log as no
drinks or drinks. 0 is the same as alcohol free where the user made the decision
not to have alcohol and it should be recognized vs. the user not interacting
with the app and it's unknown to us or not logged."* That is ADR-0006's
distinction stated from the reader's side, and it resolves the first amendment's
open question in the direction that keeps the distinction: a marker is a
decision the user recorded, and 0 is the true count of it, so it takes the 28pt
figure with "Recorded as no alcohol" (and "From Apple Health" where the marker
is Health's) naming *which* zero it is beneath. An unlogged day has no count to
print — a bare 0 there would claim a fact the log does not hold — so it keeps
the legend's own word, "Not logged", and no numeral.

**The live figure takes the tint after all**, reversing the first amendment's
`.primary`. *"The tint is the interaction pattern when your tapping and holding
on a specific bar, not a reference to how many drinks are logged."* That answers
the objection on its own terms: the first amendment refused the colour because
the ramp's deepest step means *6+ drinks* and would make lightness carry
interaction state instead of magnitude. Under the owner's reading the tint is
not on the magnitude channel at all — nothing teaches a reader to decode the
colour of a numeral, the two readout states never coexist, and the figure prints
its value in digits an inch high. Mechanically it is
`IntensityPalette.liveFigure(scheme:)`, an accessor returning the existing
constants — **not** a new asset-catalog colour. A copy in the asset catalog
would be a second, uncontrolled home for a *validated* value: change the ramp
and the copy stays behind, with no compiler and no test between them, which is
invariant 10's own failure mode. Routed through the accessor there is one
definition, PRD invariant 10's "only place in the app that defines literal
colours" stays literally true, and design-system.md's "the brand layer lives in
the asset catalog (`AccentColor`) and `IntensityPalette` only" needs no edit.
Measured, not eyeballed: light `#0d366b` is 11.95:1 on the card's white and
10.71:1 on the grouped background; dark `#9ec5f4` is 9.52:1 on `#1C1C1E` and
11.75:1 on black.

**The formatting did not match the prototypes, and the release animation
glitched.** Three real faults, all measured on a running build:

- *The period title was one step too large.* Both prototypes draw it at 13px
  semibold — `.rdate` in the design-system card and the live row in
  `Trends Bar Selection.dc.html` — while the handoff prose said "subheadline
  semibold". The prototypes are the design; it is now footnote semibold.
- *The card still grew on a selection.* The first amendment set the floor to 84
  after measuring the scrub state at 81.4pt against the idle state's 76.2pt.
  With the title corrected both states shrank, and re-measuring by locating the
  card's bottom edge in a frame of each state gave idle 76.0pt and scrub
  79.7pt — the 3.7pt being the facts row, where a rounded-semibold numeral
  concatenated into a caption2 line takes the taller of the two fonts' metrics.
  The floor is **80**, the measured height of the taller state, and the two now
  render at an identical 595.67pt card bottom, frame for frame.
- *The text flickered on release.* Two causes, both structural. The live half
  was *removed* from the hierarchy the instant the selection cleared, so a
  removal transition animated a view whose content had already gone; it is now
  always laid out, over a retained `fadingSelection`, with only opacity and a
  6pt offset moving. And the facts row used `ViewThatFits`, which re-measures
  every frame of a crossfade; the horizontal-or-stacked choice now comes from
  `dynamicTypeSize` instead. Verified by filming the transition and reading the
  card's bottom edge in every frame: it holds at 595.67pt throughout.

The three compact fact captions ("with drinks", "on those days", "with none")
are the prototype's own and a bounded exception to ADR-0026's one-vocabulary
rule, recorded in `RecentSummaryCaptions`: the register differs because the
geometry does, and no surface shows both sets at once.

**Not verified here, and stated plainly:** synthetic touches do not drive
`chartXSelection` on the simulator — the same reason `SUSegmentedControl`
ignores them — so the press-and-hold gesture itself, and the haptic on release,
remain tier 3 on hardware. What was verified is everything the gesture leads to:
both readout states, both zero-day states, the identical card height, the
crossfade, and dark mode, by driving the selection programmatically and filming
the result.

## Third amendment (2026-09-26): the axis labels take an ink resolved for the current appearance

A screenshot audit of the 1.4 candidates measured the chart's y-axis labels at
**1.36:1** on the black dark ground at Month and at Quarter, where the x-axis
labels in the same frames measured 6.36:1. It was reported as the class of defect
the 2026-09-22 ink change fixed for text (design-system §2): iOS 27 dimming a
hierarchical style on glass, escaping `InkTests` because a bare
`AxisValueLabel()` names no style.

**It is a different defect, and the flat ink does not fix it.** The labels' ink
was #242428, which is light mode's secondary label (#3C3C43 at 60%) over black,
not a dimmed dark one. On a scratch iPhone 18 Pro Max simulator (iOS 27) over a
seeded log, `main` at 146d92d draws both axes correctly at launch (6.36:1 in
dark, 3.44:1 in light), and the renders before this one were all taken from a
launch. Switched live between the two appearances, the **y axis draws the
appearance before the current one**: #F3F3F9 on white (1.11:1) after a switch to
light, and #242428 on black (1.36:1) after a switch to dark, for as many switches
as were tried. The x axis beside it, the card title and every other text
re-resolved each time. The same cycle on an iOS 26.5 simulator with the same
build does not lag (6.37:1 and 3.44:1 throughout), so this is iOS 27's. A live
Dynamic Type change does reach the y labels at the new size, so the colour alone
is stale. `AxisValueLabel().foregroundStyle(.secondaryInk)` was built and gave
frames identical to `main`'s: the flat token is still a dynamic colour, and the
axis resolves it against the same stale appearance.

**The change.** Both axes' labels take `Color.chartAxisInk(colorScheme,
contrast: colorSchemeContrast)` (`GlassTokens.swift`): the system's
`secondaryLabel` resolved for the view's own appearance and Increase Contrast.
It is a colour with no trait lookup left for the chart to get wrong. It is still no
literal, since it is the system's semantic colour resolved by name, so invariant
10 and design-system §2's "no custom greys" hold as written. The x axis did not
lag, but takes the same ink, so the two axes cannot drift apart on some later
release. `TrendsView` reads `colorSchemeContrast` so that a change of either
setting re-runs the body that resolves it. **Measured after the change**, every
frame against the card's own ground, the y labels equal to the x labels and the
card title each time:

| State | Light | Dark |
|---|---|---|
| At launch, Month and Quarter | #8A8A8E, 3.44:1 | #8D8D93, 6.36:1 |
| After each of three live switches, Month and Quarter | #8A8A8E, 3.44:1 | #8D8D93, 6.36:1 |
| Appearance switched while Trends was a hidden tab, then Trends reopened | #8A8A8E, 3.44:1 | #8D8D93, 6.36:1 |
| Increase Contrast turned on live | #636369, 5.97:1 | #A5A5AB, 8.57:1 |
| iOS 26.5, launch and three live switches, Quarter | #8A8A8E, 3.44:1 | #8E8E94, 6.37:1 |

3.44:1 in light is the secondary label's own value on white, the same as every
card title since 2026-09-22. It is under 4.5:1, as it was before, and the change
does not touch it.

**Who met it.** On iOS 27, anyone whose appearance changes while Trends is
loaded: Automatic appearance at sunset or sunrise, the Control Centre switch, and
very likely the app's own Appearance setting, though that route was not rendered.
The labels stay wrong until the next change. 1.3 is live with the same axis code,
so 1.3 on iOS 27 most likely shows it too. That is inferred from the source, not
seen on the store build. The owner decided on 2026-09-26 that the change ships in
1.4, so it merged before 1.4 was archived.

**The guard.** `InkTests` requires every `AxisValueLabel` in the app target to be
followed by `.foregroundStyle(axisInk)`. Its scanner matches a label's nested
parentheses and a trailing closure, and a self-check proves it catches a bare
label, a `.secondaryInk` one and a hierarchical one. Run against `main`'s
`TrendsView` and `GlassTokens`, it names all five labels and the missing token.

**Not verified:** hardware; Week and Year after a live switch (one code path with
Month and Quarter, and Week was seen at launch); the app's own Appearance setting;
VoiceOver, which reads no axis label (the chart is one adjustable element).

## How to reopen

If users ask what a bar is *relative to*, the honest answer is more
independent facts — a bounded per-entry list for day bars, or a jump to the
calendar's day sheet — never a delta; both are open without touching this
record (the day-sheet jump drags `DayLogSheet`'s store/health/undo
dependencies across tabs, which is why it waited). Reopen the delta question
only with an answer to ADR-0006's under-logging test — the feature has to be
safe for someone having a bad month — and to the picker-dependence problem
above; "the line is already visible" is not an answer, it is the reason the
line suffices. If tier 3 shows the tap-again clear is unreliable or the hint
is noise, drop the hint and keep the ✕. If the app ever sets `\.calendar`
in the environment, pass that calendar to `periodDetail` or the dimmed bar
and the described week can disagree by a day. If Swift Charts gains a
first-class per-mark accessibility action, the single adjustable element
can give way to per-mark elements. If the "Days with no drinks logged" card
should instead split into the calendar's three counts now that Trends has
the markers, that is a layout change to argue on its own, not a reopening
of this one.

If a latching tap is wanted back — so a touch user can reach the composition
rows again — the composition below was measured to preserve the ScrollView's
vertical pan (scrollY 548 on a vertical drag) *and* to scrub after the hold,
clearing on release. Note that a `chartGesture` replaces the default gesture
wholesale, including its own nil-on-release:

    .chartXSelection(value: selectionBinding)
    .chartGesture { proxy in
      SpatialTapGesture()
        .onEnded { proxy.selectXValue(at: $0.location.x) }
        .exclusively(before:
          LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
              if case .second(true, let drag?) = value { proxy.selectXValue(at: drag.location.x) }
            }
            .onEnded { _ in clearSelection() }
        )
    }

If the owner wants the design's live-figure tint after all, the route is a named
colour set in the asset catalog (light `#0d366b`, dark `#9ec5f4`) — the
`AccentFill` precedent from ADR-0029 — plus a design-system §2 roles row with
the three measured contrast figures. Not a widening of `IntensityPalette`'s
doc comment: that comment forbids styling uses specifically, and this is one.

If a later iOS re-resolves a dynamic colour on the chart's y axis after a live
appearance change (switch appearance with Trends open, and read the labels'
pixels against the x axis), `Color.chartAxisInk` can give way to `.secondaryInk`,
with `InkTests`' axis-label style changed to match. Until then, never style an
axis label with a dynamic colour, flat or hierarchical.

---

## Fourth amendment (2026-10-01): the line at Quarter is the range's weekly figure

**Status:** accepted, by ADR-0058. A bar still reports its own facts and never its
distance from the line; the legend still carries the line's own value beside the
range's; nothing here touches the readout, the selection or the axis.

**At Quarter the dashed line is the window's total over its weeks**
(`TrendWindowFold.averageLine`, which reads `weeklyFigure`), not the mean of the
twelve completed weeks. So the legend ("Your weekly average · 12.6") and the
weekly-average comparison print one number, seven times the per-day average before
rounding, where on
the owner's screenshot the legend said 13.2 and an aligned comparison would have said
12.6: two weekly averages on one screen, a delta in all but name. The cost is that the
line dips a little in a week that has not reached its weekend yet — 12.5 to 13.2 for a
steady weekend drinker — which `bucketAverage` was built to prevent; the README's "never
sags just because a new week started" is now true of Year only, whose line stays the
mean of its complete months.

**While the log is younger than the range, every line divides by the days since the
first record**, as the per-day card and the days with no drinks logged do: per day at
Week and Month, the weekly figure at Quarter, and at Year the mean of the complete
months inside that window, a month the first record falls in partway left out like the
one in progress. The bars keep the range and a bar's readout keeps its own days; a week
before the first record still draws with nothing in it.

---

## Fifth amendment (2026-10-01): the reader chooses the bars at Quarter and Year

**Status:** accepted, by ADR-0059. A bar still reports its own facts and never its
distance from the line, and the legend still carries the line's own value beside the
range's.

ADR-0059 lets a reader cut Quarter into days or weeks and Year into days, weeks or
months. The line has matched its bars' scale since Quarter and Year arrived in 2026-08,
and this record kept that rule; it is what made the bars follow the choice, since a
line moved on its own would stand on another scale than its bars. So the line is per
day over daily bars, the window's weekly figure over weekly bars and the
complete-months mean over monthly bars, at any range that offers them.

Two things about a bar change with it. **A bar is any bucket that holds a day of the
range**, not only one that starts inside it: under weekly bars at Year the first bar is
the week holding the range's 1st, drawn from that week's start, so a touch on its days
before the range resolves to it, as a touch on the trailing bar's days after today
always has. And **a week's title names its first day inside the range**
(`PeriodDetail.firstDay`), so on 1 October 2026 in a Sunday-first calendar that bar
reads "Nov 1, 2025" with "1 day" rather than naming days it does not count. The bar's
key is still the week's start, so the view still matches the detail to the bar it drew
by equality.

Three things about the chart change too. **Year's x axis names its months outright**,
every other month from the range's first, because under weekly bars the domain starts
a few days before the 1st and a two-month stride labelled Dec, Feb… where the monthly
chart says Nov, Jan…; under monthly bars the dates are the ones the stride gave.
**Bar corners shrink as bars multiply**: 6 as drawn, 2 for Quarter's daily and Year's
weekly bars, 1 for Year's daily bars. And **the choice itself sits in the card**: a
circular filter button at the trailing end of the title row, beside the legend it
changes, over the readout rather than in it, so the readout keeps its floor and its one
VoiceOver element; it fades with the idle half while a bar is read.

Two things about a scrub change for a fine grain's sake. **The selection's tick fires
where the range's own bars change**, a week at Quarter and a month at Year, rather than
at every one of 365 daily bars; and **the rail is clamped to the plot**, since its 12pt
floor is wider than a daily bar at Year and the first and last bars' rails would
otherwise run under the axis labels and into the card's padding.

**The legend names the line by its scale at every range**: the label this record
gave the rule mark at Week and Month, "Your average", reads "Your daily average" since
ADR-0059, at the owner's word of 2026-10-01, to match Quarter's and Year's; only the
words changed.

Nothing else here moves: the readout's two states and its floor, the rail and
hairline, release-to-clear, the stepped block, and the rule that a bar is never
reported against the line. A grain change clears the selection, as a range change
always has.

## Sixth amendment (2026-12-16): the bar still in progress is outlined

**Why.** On the design canvas for spending on Trends (ADR-0069), the owner picked the
month in progress marked as such. An outline already means "recorded as no alcohol" on the
calendar, so the owner was asked, and answered: *"Only outline drinks logged that month
since it's still in progress it can go up or down and we use the fill as the 'final total'
for that month."* Asked where, the owner chose every range, with Track spending on or off.

**What changed.** The bar holding today, today's on a daily chart and this week's or this
month's otherwise (`TrendSummary.inProgressStart`, the chart's last bar), is drawn as a
light fill, the bar's ink at 18%, under a 1.5pt dashed outline in the bar's ink, at the
bars' own corner radius; every other bar keeps its fill. Read, it is drawn solid like any
bar read. A line under the chart keys it, its swatch drawn as the bar is: "Today is still
in progress.", "This week is still in progress." or "December is still in progress.",
shown only while that bar has something in it, since a bar of nothing is not drawn. With
spending off, the line sits under the chart and the header above is untouched; with it on,
it joins the chart's key (ADR-0069). Spending's bar in progress is outlined the same way in
its neutral ink.

**The two outlines.** The calendar's is a solid ring around a day recorded as no alcohol;
this is a dashed outline around a bar whose total can still change. They are on different
screens and say different things, and the key line names this one where it is drawn.

**Not changed.** The drinks' dashed average line, its value and the rules for what it
averages (ADR-0058, ADR-0059): at Year it is still the mean of complete months, so on a
month's last day that month joins the line while its bar is still outlined. With spending
on, the rail and the hairline behind a bar read are gone (ADR-0069); with it off, both stay.

**Verified.** On a throwaway iPhone 17 Pro on iOS 27.2 over a seeded year, spending off,
main's build against this one at Week, Quarter and Year: the rows above the bar in progress
are pixel-identical (no pixel more than 8 levels off), the bar is outlined, and the key line
moves the cards below it down by one line.

## Seventh amendment (2026-12-17): the outline moves with its bar

**Why.** On the owner's phone the outline shrank into a dashed circle whenever the tiles
switched the chart (ADR-0069's amendment of this date). It was an annotation over the bar,
and Swift Charts lays an annotation out at its own ideal size while the chart animates: a
10pt square, whose rounded corners make it a circle. Pressing the bar in progress did the
same, since the bar read was another mark.

**What changed.** The outline is marks on the bar's own values (`InProgressOutlineMarks`),
which Swift Charts moves with the bar frame by frame. For the bar's sides, then its top
and bottom: the bar in white, the bar with those two edges moved in by the line's width in
black over it, the pair's brightness taken as the mask where the bar's ink shows, dashed
by a mask of stripes. The measures are the swatch's: a 1.5pt line, 3pt dashes, 2pt gaps,
the bars' corner radius. The dashes are fixed to the plot rather than to the bar's corner,
so along an edge they fall a little differently from the stroked outline they replace.

- **The bar read** is three layers trading places by opacity, which Swift Charts animates:
  the light fill, a solid fill and the outline. A press fades the outline out as the solid
  fades in, at the selection's own pace, and a release the reverse.
- **The outline dims with its bar** while another bar is read. The annotation kept its
  full strength over a bar dimmed to 35%; every other bar dims whole.

**What Swift Charts did, for whoever tries another way.** A bar given only `y:` ignores an
offset of its ends; the span form, `yStart:` and `yEnd:`, takes it. A blend mode inside a
compositing layer drew plain black where it should have cut out. A chart opacity on a
composited pair applies to each mark inside it, which tinted the bar's inside, so the
outline's opacity is set on the composited view with its own animation. Bars at one x
stack unless they are spans or unstacked. A Metal shader drawing the outline from the fill
was built first and dropped: since Xcode 26 the Metal toolchain is a separate download,
which this Mac does not have, and CI's runners and Xcode Cloud may not either.

**Verified.** On the throwaway iPhone 17 Pro (iOS 27.2): at rest, against the PR's head in
nineteen states, both series at every range, a weekly and a daily grain, the bar in
progress read and another bar read, every changed pixel inside the bar in progress's box,
where the dashes fall differently, and in the dimmed states the outline now at 35%; zoomed,
the same line, dashes and corners down to daily bars a few points wide; dark mode in both
series. Filmed: the tiles' switch at three ranges with the outline on its bar in every
frame, and a press and a release made by a scratch hook through the chart's own binding,
since synthetic touches do not drive the selection. On the owner's phone the same day, the
tiles' switch with the outline moving with its bar *"feels right"*. Not verified: a press on
hardware.
