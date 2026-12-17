# 0061 — The Lock Screen shows what the face shows

**Status:** accepted, amended 2026-12-10 (the card says "No alcohol today") · **Date:** 2026-12-07 · **Supersedes / superseded by:** —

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
vibrant rendering is not full colour, so in the vibrant render the Lock Screen uses the
band is not drawn. The system also asks for a full-colour render of every family, which
would draw the band in the face's dark-scheme colours; where that render is shown is not
known (Phase 0 §2).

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
and the system's date 1.40:1 on the pale patch. The two sets are not a controlled
comparison, since the widgets sat over different patches of a swirling wallpaper, but on
both the patch under an element moves its ratio more than the size does. On the dark
wallpaper everything clears 4.5:1 with room. On the light one only the rectangle's numeral
does, over the wallpaper's darker region; the ＋ (3.51), the words (4.18), the inline line
(3.78) and the circle's numeral (1.62) do not, and neither does the system's own date
beside them (2.25 here, 1.40 on Phase 0's pale patch). That is the reader's wallpaper and
the platform's limit, recorded as measured rather than repaired.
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
`minimumScaleFactor` did not keep "Recorded" whole there: the iPad mini drew "Recorde /
d as no / alcohol / today" at about 0.82 of full size, where the SE's 45pt column drew a
whole word at 0.88. Read from those two renders, a scale factor with a line limit does not
promise whole words, and why SwiftUI chose those scales was not traced. On the Lock Screen the sentence's size is now
set from its column (`LockScreenCard.markerSize`): 11pt where the column holds "Recorded"
(about 49.2pt of advance at 11pt on iOS, rounded up to 50), and the size at which it does
below that — 9.9pt on the SE, 10.3 on the 12 mini, 13 mini and 11 Pro, 8.8 on the iPad
mini, which is
the face's own scale floor. Rendered whole on both after the fix.

The watch keeps its own behaviour, because it must stay pixel-identical: its narrowest
card, the 40mm Smart Stack, is the same class of column (42pt against SF Compact's
"Recorded"), and the card-wrap work saw it draw whole at 0.90. It is listed below.

## Privacy

The phone's lock is the hide, and nothing here works around it. Apple: "On a locked
device, buttons and toggles are inactive and the system doesn't perform actions unless a
person authenticates and unlocks their device." The ＋ on the Lock Screen is one tap for
the phone's owner after Face ID and nothing for anyone else; every count is
`.privacySensitive()`, and redacted the figure goes: the circle shows the drop alone, the
rectangle and the inline line the drop and the plural words. The system pre-renders a redacted variant of every family (Phase 0). The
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
- A pale wallpaper leaves the circle's numeral under 2:1 (1.62 in the measurement above),
  with the system's own date beside it at 2.25, and 1.40 on Phase 0's palest patch. The
  rectangle's numeral was over the wallpaper's darker region; on another wallpaper the two
  could trade places.
- The Lock Screen's widget builds write `lock: read N` to Settings' widget timeline. One
  reload wrote four to eight identical lines in a second (which builds wrote them was not
  traced), so a line that repeats one of the last eight, same event and minute, is not
  written again (`Breadcrumb.repeatsRecent`); after the change a reload left one line.
- **The Lock Screen's ＋ is the Home Screen widget's intent, built in the same extension.**
  With a Lock Screen card placed, `lastIntentBuild`, `lastWidgetLog` and the `intent:`
  lines that ADR-0047 reads to tell whether a tap reached the intent can come from either
  surface, and none of them says which. They are read by time now, beside the `widget:`
  and `lock:` read lines and the moment of the tap. Telling the surfaces apart is Phase 2's
  to do, since it adds an intent of its own; the review that found this is on PR #176.
- The gallery's description, "See today's count and log a drink in one tap.", is the
  face's, and as on the face only the rectangle logs; the circle and the inline line show
  the count. *(Changed on 2026-12-16: the amendment of that date.)*
- Lock Screen widgets do not follow Dynamic Type (Phase 0), so the fixed sizes lose
  nothing to a reader's text size, and gain nothing either.

## Amendment, 2026-12-10 — the card says "No alcohol today"

**Why.** The owner's device pass of the control's count, on their iPhone 15 Pro, found the
badge working and asked for one change: *"The only change is the text on the widget should
just say 'No alcohol today' instead of 'Recorded as no alcohol today' just due to the small
space let's tighten it up."* The rectangle's column is 40 to 62pt wide. The old sentence
needs four lines in every box by its word widths, and was rendered so on the 17 Pro and the
SE below and on the iPad mini in Phase 1. It was drawn at 9.9pt on the SE, 10.3 on the 12
and 13 mini and the 11 Pro and 8.8 on the iPad mini, because "Recorded" needs 50pt at 11
(`LockScreenCard.markerSize`).

**What changed.**

- `CounterComplicationMetrics` gains `cardMarker`, the rectangle's sentence on a day
  recorded as no alcohol and what the card, the circle and the watch's corner speak then
  (the inline line speaks its own words). The face's `.face` keeps
  "Recorded as no alcohol today", so the watch draws and speaks what it did. The Lock
  Screen's `.lockScreen` passes **"No alcohol today"**, the owner's words.
- `LockScreenCard.longestMarkerWordAdvance` is the new sentence's longest word, "alcohol":
  37.71 at 11pt with CoreText (macOS), rounded up to 38. It is under the narrowest column,
  the iPad mini's 40, so the sentence is drawn at the full 11pt in every box. The size rule
  stays as a guard against a longer word.
- On the Lock Screen the rectangle and the circle now speak "No alcohol today" on a marked
  day; the circle draws its check, as before. The inline line is unchanged: it draws and
  speaks "Recorded as no alcohol" beside the system's date (Phase 0's choice), so the Lock
  Screen's two marked-day texts now differ. *(Matched the same evening at the owner's word:
  the next amendment.)*
- The sentence is shown only on a day the reader recorded as no alcohol. A day with nothing
  logged shows its 0 and "drinks today", so the two zeros stay distinct (ADR-0033's (b)).
- Widget catalog 40 → 41 ("No alcohol today", new); synced from a fresh full build into a
  scratch copy and diffed, one key in and none out. The complication's catalog does not
  change. Copy review, 2026-12-10.

**Verified.** 442 domain tests under both SwiftPM build systems; `LockScreenCardTests` pins
the size, 11pt in all fifteen boxes, and a new test that the sentence takes two or three lines
there and that three fit every box's height. 136 integration tests; the CI-form iOS build
and the watch build. Rendered on throwaway iOS 27.2 simulators (deleted after), `main`'s build
against this one, today recorded as no alcohol:

- **iPhone 17 Pro** (52pt column): "Recorded / as no / alcohol / today" at 11pt became
  "No / alcohol / today" at 11pt.
- **iPhone SE** (45pt): four lines at 9.9pt became the same three lines at 11pt.
- **iPhone 17 Pro Max** (62pt): "No alcohol / today", two lines; `main` not rendered there.

The widget was placed by taps on the 17 Pro and its `complicationLayout.plist` copied into
the other two posters with each device shut down. **Not rendered:** the iPad mini, the
tightest column, which tier 1 covers; VoiceOver.

**Confirmed on the owner's phone the same day**, after the change merged (PR #183,
af05924), in their words: *"Confirmed on device, thank you!"* The report gives no detail
beyond that, so the iPad mini and VoiceOver stay as stated.

## Amendment, 2026-12-10 — the inline line matches the card

**Why.** The amendment above left the Lock Screen with two marked-day texts, the card's "No
alcohol today" and the inline line's "Recorded as no alcohol", and named matching them as
the owner's call. The owner made it the same evening: *"Let's match them."*

**What changed.**

- `.lockScreen` passes **"No alcohol today"** as `inlineMarker` too, so on a day the reader
  recorded as no alcohol the inline line draws and speaks the card's words beside the
  no-alcohol glyph. One argument; the view is unchanged.
- The face's `.face` is unchanged, so the watch's inline line, corner and card still say
  "Recorded as no alcohol today".
- Phase 0 dropped "today" from the inline line because the line sits beside the system's
  date, which already says the day, and the whole sentence truncated there. The new words
  repeat the day, and are shorter than the ones they replace: 127.7pt against 177.6 at 17pt
  regular, 132.8 against 184.3 semibold (CoreText, SF Pro, macOS). So they fit wherever
  "Recorded as no alcohol" was rendered whole: the iPhone 17 Pro, the SE and the iPad mini
  in Phase 1.
- A day with nothing logged still shows "N drinks today" with its count, so the line never
  says "no alcohol" about a day the reader did not record (ADR-0033's (b)).
- Widget catalog 41 → 40 ("Recorded as no alcohol" out, none in, none changed); synced from
  a fresh full generic build's x86_64 strings data into a scratch copy and diffed. The app
  catalog, synced the same way, came out byte-identical; its own "Recorded as no alcohol"
  (the day sheet and Trends) is a different catalog's key. Copy review, 2026-12-10.

**Verified.** The CI-form generic iOS build, with no warning in the changed file, and a
signed Release build for the simulator. Rendered on a throwaway iPhone 18 Pro Max on iOS
27.2 (deleted after), today recorded as no alcohol in a seeded store, the inline widget
placed by taps: the real Lock Screen reads "Thu 10 · No alcohol today", whole, beside the
date. **Not rendered:** the SE and the iPad mini, whose inline slots held the longer text
whole; VoiceOver.

**Not in 1.6 as shipped (noted 2026-12-13).** 1.6 (1) was archived from af05924, before this
amendment merged (#187), so 1.6's inline line still reads "Recorded as no alcohol" (the
shipped widget extension holds that string) while its card reads "No alcohol today". The
match ships with 1.7, by the owner's decision of 2026-12-13 (CLAUDE.md, the bullet "1.6 is live,
and three changes go to 1.7…").

## Amendment, 2026-12-16 — the gallery says what every shape shows

**Why.** A status check found the gallery's description promising what two of the three
shapes cannot do: "log a drink in one tap" is the rectangle's alone. The owner chose the
wording from three: *"See how many drinks you've logged today."*

**What changed.** `LockScreenCounter`'s `.description` only. The Home Screen widget keeps
"See today's count and log a drink in one tap.", which is true of both its families, and
the watch complication, which reads the same key, is unchanged. The widget catalog gains
the one key (40 → 41). No pixel on any Lock Screen changes; the text shows in the gallery.

**Not changed, and the owner's:** the watch face's gallery has the same mismatch, its
circle, corner and inline families showing the count with no ＋.

## How to reopen

- **The whole circle as the ＋**, with the count gone from it (decision 2's alternative,
  ADR-0046's reopen) — if readers place the circle and want to log from it.
- **Session dots** on the rectangle (decision 5) — `SessionDots` is in `Shared/`; the
  reopen is the session read on iOS, `SessionDots.swift` compiled into the iOS extension
  (a membership and a `SHARED_EXTRAS` entry), and lifting its fence. A Live Activity stays
  refused (ADR-0017).
- **The ground**: the outline, if the owner wants the numeral's contrast back on light
  wallpapers at the cost of the face's tile; the numbers are above.
- **The inline marker**, if the inline line is ever shown away from the date.
- **The marker's size rule on the watch**, if the 40mm Smart Stack is seen to break
  "Recorded" on hardware: the flag is one line in the face's metrics, but the width it
  divides by is the Lock Screen sentence's "alcohol" in SF Pro (amendment, 2026-12-10), so
  the watch, whose sentence keeps "Recorded", needs its own (about 45 of ink in SF Compact)
  beside it, and it would change that card's pixels.
- **One wording for every marked-day text**: "No alcohol today" on the watch too, whose
  inline line, corner and card keep "Recorded as no alcohol today" (the Lock Screen's two
  texts match since the second amendment of 2026-12-10), or the old wordings back on the
  Lock Screen: "Recorded as no alcohol today" on the card and "Recorded as no alcohol" on
  the inline line, where the whole sentence truncates (two arguments in `.lockScreen`, and
  the size rule's word back to "Recorded", 50).
- **The sizes**, if a translation's words outgrow the columns: `LockScreenCard`'s widths
  are English, and its tests say so.
