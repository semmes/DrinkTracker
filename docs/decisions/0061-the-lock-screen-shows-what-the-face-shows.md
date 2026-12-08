# 0061 — The Lock Screen shows what the face shows

**Status:** accepted · **Date:** 2026-12-07 · **Supersedes / superseded by:** —

## Context

The owner's seven answers to `docs/tallyist-lock-screen-plan.md` (2026-12-07, all as
recommended) made a Lock Screen widget the first feature of 1.6: all three of the Lock
Screen's shapes, the circle holding the count's tile, the face's design transferred, no
session dots, and later a − on the rectangle (Phase 2) and a "Log a drink" control
(Phase 3). Phase 0 (`docs/lock-screen-phase-0-findings.md`) measured the platform on a
scratch build, and the owner ruled on its renders: a 30pt numeral and 28pt − and ＋ (the
face's are 24 and 22), the tile kept and the discs still 44pt, the translucent ground,
"Recorded as no alcohol" for the inline marker, and the circle family kept.

What was still a decision rather than a consequence:

- **Whether the Lock Screen is a new design or the face's.** A phone has more room than a
  watch face, and a fresh drawing could use it. The plan argued, and the owner agreed in
  decision 7, that two designs of one counter are one more thing to keep in step; the
  accessory families are the same `WidgetKit` families on both platforms.
- **Where the face's sizes come from.** The owner's 30 and 28 were given for the Lock
  Screen. Changing the shared view's constants would change every watch face that shows
  the complication, and a move is not allowed to change one pixel on the watch.
- **The circle.** The owner ruled on the rectangle. ADR-0046 made the card and the circle
  draw one tile so they cannot drift apart again; whether the circle takes the larger
  numeral too is a reading of that rule.
- **The ground.** Phase 0 found that in vibrant rendering every fill under the white
  numeral lowers its contrast, because a fill's opacity brightens the blurred wallpaper
  behind it. On a pale wallpaper nothing passes 4.5:1, the system's own date included.
- **What happens on boxes the row does not quite fit.** Every size in the plan was a
  frame; the view gets the frame less a 6 to 8pt layout inset. The rectangle's boxes run
  from 136 × 55 (iPad mini) to 158 × 60.

## Decision

**The Lock Screen draws the watch complication's counter**, today's count and nothing
else: the same timeline and the same view, moved into `Shared/` (`CounterProvider.swift`,
`CounterComplicationView.swift`) and compiled into the iOS widget extension and the watch
complication only, with the corner family and the sitting fenced to watchOS. A second
`Widget`, `LockScreenCounter` (kind `"LockScreenCounter"`; circular, rectangular, inline),
joins `QuickLogWidget` in the iOS bundle. In Phase 1 the rectangle is the face's card,
tile · words · ＋, on every day; the − is Phase 2's.

**The host passes the sizes** (`CounterComplicationMetrics`). The watch passes none and
keeps the face's 24pt numeral and 22pt ＋, now named in `ComplicationCard`. The Lock
Screen passes the owner's 30 and 28 (`LockScreenCard`), the inline marker "Recorded as no
alcohol", and one rule the face does not take (below).

**The circle takes the 30pt numeral too**, by ADR-0046's rule that the card and the circle
draw one tile. It costs nothing in fit: on every Lock Screen the circle's tile is 45.5 to
52.5pt, never smaller than the card's 44, so a numeral that fits the card fits the circle
(tier-1 tested against every box).

**The ground is the translucent fill** — `isTinted`'s existing rule, unchanged, since
vibrant rendering is not full colour. The band is not drawn on the Lock Screen.

## The measurements

**Contrast,** by Phase 0's method (ink is the brightest 3% of the glyph's box, ground the
median of two patches inside the element, wall a patch outside; WCAG luminance on sRGB),
on an iPhone 17 Pro simulator on iOS 27.2, over the default wallpaper's Color style in
black and in white:

| | Dark wallpaper | Light wallpaper |
|---|---|---|
| Rectangle numeral on its tile (30pt) | **12.29:1** (12.04 at 100) | **6.83:1** over the wallpaper's darker region (6.32 at 100) |
| ＋ on its disc (28pt) | **13.03:1** | **3.51:1** |
| Circle numeral on its tile (30pt) | **8.93:1** (8.22 at 100) | **1.62:1** over the pale region (1.45 at 100) |
| The card's words on the wallpaper | **6.16:1** | **4.18:1** (3.64 for the marker sentence) |
| The inline line on the wallpaper | **17.77:1** | **3.78:1** |
| *The system's own date beside it* | *15.21:1* | *2.25:1* |

Phase 0 measured the face's sizes on the same kinds of ground: 11.43 and 8.26 for the
numerals on dark, 4.92 and 1.52 on light, the ＋ 12.95 and 3.49, the words 5.86 and 4.61,
and the system's date 1.40:1 on the pale patch. The larger figures change little; the
wallpaper decides. On a dark wallpaper everything clears 4.5:1 with room. On a pale one
the circle's numeral does not and neither does the system's own text; that is the reader's
wallpaper and the platform's limit, recorded here as measured rather than repaired.
Phase 0's measured alternative, a 1.5pt outline with no fill, read 17.06 and 7.40 where
the translucent tile read 11.43 and 4.92, and 1.76 against 1.52 on the pale patch.

**The boxes,** observed by a logging build on the SE (rectangle 141 × 56, circle 56) and
on the 17 Pro in Phase 0 (148 × 58, 58), both exactly frame less twice the inset in the
system's table; the rest are read from that table and pinned at tier 1.

**The row's height,** rendered for real on the SE and the iPad mini from a scratch build
that drew Phase 2's − · tile · ＋ over its words (2026-12-07): the system draws past the
content box into the layout inset rather than clipping. The discs started at the box's
top edge and the words line ran 2pt past the bottom, its descenders whole, on both; the
iPad mini's gaps measured exactly 2pt, the gap rule's value there. So the row keeps its
11pt line and its 44pt targets everywhere (`LockScreenCard.rowOverflow`, never more than
the box's inset).

## One rule the face does not take

On a day recorded as no alcohol the rectangle's sentence wraps to four lines in the column
between the tile and the ＋, which is 40pt on the iPad mini. SwiftUI's
`minimumScaleFactor` did not keep "Recorded" whole there: given a four-line limit it stops
at the largest scale at which a character-wrapped version fits, and the iPad mini drew
"Recorde / d as no / alcohol / today" at about 0.82 of full size. The SE's 45pt column
happened to land on a whole word at 0.88. On the Lock Screen the sentence's size is now
set from its column (`LockScreenCard.markerSize`): 11pt where the column holds "Recorded"
(about 49.2pt of advance at 11pt on iOS, rounded up to 50), and the size at which it does
below that — 9.9pt on the SE, 10.3 on the 12 and 13 mini, 8.8 on the iPad mini, which is
the face's own scale floor. Rendered whole on both after the fix.

The watch keeps its own behaviour, because it must stay pixel-identical: its narrowest
card, the 40mm Smart Stack, is the same class of column (42pt against SF Compact's
"Recorded"), and the card-wrap work saw it draw whole at 0.90. It is listed below.

## Privacy

The phone's lock is the hide, and nothing here works around it. Apple: "On a locked
device, buttons and toggles are inactive and the system doesn't perform actions unless a
person authenticates and unlocks their device." The ＋ on the Lock Screen is one tap for
the phone's owner after Face ID and nothing for anyone else; every count is
`.privacySensitive()`, and redacted each family shows the drop and the plural words with
the figure gone. The system pre-renders a redacted variant of every family (Phase 0). The
simulator cannot hold a passcode, so the locked tap and the "Lock Screen Widgets" access
switch are the owner's device check.

One rule follows for Phase 2 and is pinned now (`LockScreenCard.drawsRow`): a redacted
card draws one shape whatever the count. A row that appeared only on a day with a drink
would say what the redaction hides, as the marker's check would (ADR-0046).

## The iPad

The app ships to iPad, and iPadOS 17 and later shows Lock Screen widgets, so the three
families appear there unasked. The iPads' rectangle boxes are 148.8 × 59.4 to 152 × 63,
and the iPad mini's 136 × 55, the narrowest of all; the iPad mini was rendered for real,
the others are read from the system's table. No iPad hardware has been seen.

## Consequences

- One counter on two surfaces, which cannot drift apart: a change to the tile, the words,
  the redaction or the unavailable state reaches both, and the watch's pixel-identity
  check is what holds a shared change to the face's look (the 46mm face, and three
  emulated content boxes — the 46mm and 40mm Smart Stacks and the 44mm face — `main`
  against this change, ten states each).
- The shared view carries host metrics and `#if os(watchOS)` fences, a little more to read
  than a file of one platform's.
- A pale wallpaper leaves the circle's numeral under 2:1, as it leaves the system's own
  date. The rectangle's numeral is over its darker region in the measurement above; on
  another wallpaper the two could trade places.
- The Lock Screen's widget builds write `lock: read N` to Settings' widget timeline, one
  line per reload: a reload builds every placed family in each rendering mode the system
  keeps, four to eight reads in a second, so identical lines in the same minute are
  collapsed (`Breadcrumb.repeatsNewest`) rather than pushing the intents' lines out of a
  timeline of twenty.
- Lock Screen widgets do not follow Dynamic Type (Phase 0), so the fixed sizes lose
  nothing to a reader's text size, and gain nothing either.

## How to reopen

- **The whole circle as the ＋**, with the count gone from it (decision 2's alternative,
  ADR-0046's reopen) — if readers place the circle and want to log from it.
- **Session dots** on the rectangle (decision 5) — `SessionDots` is in `Shared/`; the
  reopen is the session read on iOS and one flag. A Live Activity stays refused
  (ADR-0017).
- **The ground**: the outline, if the owner wants the numeral's contrast back on light
  wallpapers at the cost of the face's tile; the numbers are above.
- **The inline marker**, if the inline line is ever shown away from the date.
- **The marker's size rule on the watch**, if the 40mm Smart Stack is seen to break
  "Recorded" on hardware; the rule is one flag in the face's metrics, and it would change
  that card's pixels.
- **The sizes**, if a translation's words outgrow the columns: `LockScreenCard`'s widths
  are English, and its tests say so.
