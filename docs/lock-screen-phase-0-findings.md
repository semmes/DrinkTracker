# Tallyist on the Lock Screen — Phase 0 findings

Companion to `docs/tallyist-lock-screen-plan.md`. Research and a scratch build only: no
product code was written to produce any of this, and nothing under `DrinkTracker/`,
`Shared/`, `DrinkTrackerCore/` or the project file changed.

Everything here was checked on **2026-12-07**, on a Mac with **Xcode 27.2** (the iOS
27.2 SDK; CLAUDE.md still says 27.0) and the iOS 26.5 and 27.2 simulator runtimes. Each
answer says what is true, how it is known, and what it forces. Where a thing could not be
verified it says **unverified**, in those words, because Phase 1 is built on this page and
a confident guess here costs more than an open question.

Three kinds of evidence appear below, and they are not worth the same:

- **Observed.** A scratch build of the app, signed, installed on a throwaway iPhone 17 Pro
  simulator on iOS 27.2 (`LS0 probe 17 Pro`, created for this phase and deleted after),
  with the watch complication's provider and view copied into the iOS widget extension
  under a throwaway `Widget` with the three Lock Screen families, a logger that wrote
  each render's `GeometryReader` size and environment to a file in the App Group, the
  proposed − row, five ground variants, and four throwaway controls. The scratch tree was
  an `rsync` copy under `$TMPDIR`; it never touched the worktree. The widgets and controls
  were placed on the Lock Screen by taps, the store seeded with `sqlite3`, and the screen
  read back with `simctl io screenshot` and measured by script.
- **The system's own table.** `data/Library/chronod/chrono.sql`, table `HostConfigs`,
  host `…::Complications` (the Lock Screen), read on a freshly booted throwaway simulator
  of every iPhone the iOS 27.2 runtime offers and six iPads, and on four iPhones on iOS
  26.5. This is what the system asks each family for, before anything is installed. Not
  API and not a contract, but it is what the observed render matched to the point.
- **Apple, published.** Quoted in the plan; this phase added two SDK facts, marked where
  they appear.

The owner reviewed the renders at the end of the session and ruled on them; the verdict is
the last section.

---

## The eight answers, in one table

| # | Question | Answer | Status |
|---|---|---|---|
| 1 | The content boxes | The view gets the family's frame less a **layout inset of 6, 7 or 8pt** on every side (circle and rectangle; the inline has none). Rectangle boxes run from **136×55** (iPad mini) and **141×56** (iPhone SE) to **158×60** (Pro Max and Plus); circles from 55 to 63.75. iOS 26.5 and 27.2 agree | **Observed** on the 17 Pro (148×58 and 58×58, exactly frame − 14); every other device **read** from the system's table |
| 2 | Vibrant contrast | Any ground under the white numeral **lowers** its contrast, because in vibrant mode a fill's opacity brightens the blurred wallpaper under it. Translucent (`.quaternary`): numeral **11.43:1** on a dark wallpaper, **4.92:1** over a darker patch of a light one, **1.52:1** over its pale patch. The system's own date reads **1.40:1** on that pale patch | **Observed**, two wallpapers, five grounds |
| 3 | ＋ locked, then after authenticating | **The locked half could not be run:** this simulator cannot hold a passcode ("MCPasscodeManager passcode set check is not supported on this device."). On the unlocked Lock Screen the ＋ logged one row and the − removed it, both in the widget extension | Unlocked half **observed**; locked half **unverified**, tier 4 |
| 4 | The "Lock Screen Widgets" access switch | **Not run**, for the same reason: no passcode, and the Passcode pane opens blank. The system does pre-render a privacy-redacted variant of every family | **Unverified**, tier 4 |
| 5 | The inline family | "Mon 7 · [drop] 2 drinks today": the line shares its row with the system's date and gets **216.33pt** on the 17 Pro, so the marker sentence truncates to "Recorded as no alcohol…". Only text and an image are drawn; other views are ignored | **Observed**; redacted form not observed |
| 6 | The control | Listed in the control gallery under Tallyist with its symbol and name; a Lock Screen slot draws the **symbol alone**. A **short tap does nothing; a press-and-hold logs one drink.** The intent runs **in the widget extension** | Unlocked **observed**; locked **unverified**, tier 4 |
| 7 | The iPad Lock Screen | Rectangle boxes **136×55** (iPad mini) to **152×63**; the 140pt row **does not fit the iPad mini** | **Read** from the table; the iPad mini box **emulated** on the phone, not rendered on an iPad simulator |
| 8 | Bold Text and larger text | **Lock Screen widgets do not follow Dynamic Type.** At the largest accessibility size the widget's `dynamicTypeSize` still reads `.large` and the row and inline text are pixel-identical | Larger text **observed**; Bold Text **not tried** |

Beyond the eight, four things the plan does not know are collected under "What the plan
does not know", near the end.

---

## 1. The content boxes

### How it was measured

Two ways, and they agree on the one phone where both ran.

The scratch view wrapped each family in a `GeometryReader` and logged the size, the safe
area, the content margins and the environment on every render. On the iPhone 17 Pro
(402pt wide) on iOS 27.2 it logged, for every render the system asked for:

- **circular 58×58**, **rectangular 148×58**, safe area zero, `widgetContentMargins`
  zero, `showsWidgetContainerBackground` false;
- the inline family's timeline was asked for at **342×36** and at **216.33×36** (the
  second is the widget beside the date), and the gallery snapshot at 294×26.

The system's table for the same phone gives the frames — circular 72×72, rectangular
162×72, inline 342×36 — with `layoutInsets` of 7pt on every side of the circle and the
rectangle and zero on the inline, and `contentMargins` of zero. **Box = frame − 2 ×
layout inset**, to the point, on both families. That rule was then applied to the table
read from every other device.

### The boxes

Read from the table on iOS 27.2 (`?immutable=1`, a fresh simulator per device, created,
booted, read and deleted four at a time). Rectangle and circle are boxes, inline is the
frame:

| Devices | Rectangle frame · inset | **Rectangle box** | **Circle box** | Inline |
|---|---|---|---|---|
| iPhone SE (2nd, 3rd generation) | 153×68 · 6 | **141×56** | 56 | 323 |
| iPhone 12 mini, 13 mini, 11 Pro | 157×72 · 7 | **143×58** | 58 | 327 |
| iPhone 12, 12 Pro, 13, 13 Pro, 14, 16e, 17e | 160×72 · 7 | **146×58** | 58 | 336 |
| iPhone 14 Pro, 15, 15 Pro, 16 | 161.67×72 · 7 | **147.67×58** | 58 | 341 |
| iPhone 16 Pro, 17, 17 Pro, 18 Pro | 162×72 · 7 | **148×58** (observed) | 58 (observed) | 342 |
| iPhone Air | 169×73.5 · 8 | **153×57.5** | 57.5 | 360 |
| iPhone 11 | 170×76 · 8 | **154×60** | 60 | 358 |
| iPhone 12 Pro Max, 13 Pro Max, 14 Plus | 172×76 · 8 | **156×60** | 60 | 364 |
| iPhone 11 Pro Max | 172.5×79.75 · 8 | **156.5×63.75** | 63.75 | 358 |
| iPhone 14 Pro Max, 15 Plus, 15 Pro Max, 16 Plus, 16 Pro Max, 17 Pro Max, 18 Pro Max | 174×76 · 8 | **158×60** | 60 | 370 |
| iPad mini (A20 Pro) | 150×69 · 7 | **136×55** | 55 | 372 |
| iPad (A16), iPad Air 11-inch (M4) | 166×77 · 7 | **152×63** | 63 | 372 |
| iPad Air 13-inch (M4) | 164.8×75.4 · 8 | **148.8×59.4** | 59.4 | 374 |
| iPad Pro 11-inch (M5) | 168×77 · 8 | **152×61** | 61 | 372 |
| iPad Pro 13-inch (M5) | 166.4×76.2 · 8 | **150.4×60.2** | 60.2 | 372 |

The iOS 26.5 runtime, read for the iPhone 17 Pro, 17 Pro Max, SE (3rd generation) and 16e,
gives the same frames and insets as 27.2 for each. The owner's iPhone 15 Pro is the
**147.67×58** row (the HIG's table prints 160×72 for its screen; the table on disk says
161.67).

### What it forces

The plan's proposed row — − · tile · ＋ at 4pt gaps, three 44s — is **140pt wide**, and
with its words line under it about **58pt tall** (44 + 1 + an 11pt line of about 13.1pt).
Against the boxes:

- **Width** fits every iPhone (the SE has 1pt to spare) and **does not fit the iPad
  mini** (136). At 2pt gaps the row is 136 exactly. Phase 1's `LockScreenCard` needs a
  gap rule, not a constant: `min(4, (width − 132) / 2)`, pinned at tier 1 against the
  widths above.
- **Height** is 0.1pt over on the 17 Pro's 58, 2pt over on the SE's 56 and 3pt over on
  the iPad mini's 55. Emulated on the 17 Pro (the row drawn inside a 141×56 and a 136×55
  box centred in the real one), nothing clipped and the words line sat in the layout
  inset — but the emulated box was not a clip, so **whether the system clips at the box
  on those devices is unverified**. Phase 1 renders the SE and the iPad mini for real
  (both runtimes offer them) before choosing between letting the words line use the
  inset and a smaller line.
- The plan's sentence that the row "fits every frame in the HIG's table with room to
  spare" is **wrong**: it measured against frames, and the view gets boxes.

---

## 2. Vibrant contrast

### How it was measured

The wallpaper's own editor offers a "Color" style for the default iOS 27 wallpaper that
keeps the placed widgets; the white swatch gave the **light** wallpaper and the black
swatch the **dark** one. Both are the system's swirl, tinted, so each has darker and
paler regions; on the light one the rectangle sat over a darker region and the circle over
a pale one, which made one screenshot measure both.

For each element, from the 3x screenshot: **ink** is the mean of the brightest 3% of
pixels in the glyph's box; **ground** is the median of two patches inside the element
beside the glyph; **wall** is the median of a patch just outside it. Ratios are WCAG
relative luminance on sRGB. Every render was the 2-drink state unless named.

### The five grounds

The plan named three — the face's translucent `.quaternary` (what `isTinted` already
draws), `AccessoryWidgetBackground`, and an opaque grey (here `Color(white: 0.35)`). Two
more were added once the first three were read: **none** and a **1.5pt outline** at 60%
white.

**Numeral on its ground** (rectangle tile · circle tile):

| Ground | Dark wallpaper | Light wallpaper, darker region · pale region |
|---|---|---|
| Translucent `.quaternary` (the face's rule) | **11.43 · 8.26** | **4.92 · 1.52** |
| `AccessoryWidgetBackground` | 12.59 · 8.81 | 4.76 · 1.45 |
| Opaque grey | 4.48 · 3.53 | 2.47 · 1.16 |
| Outline only | 17.06 · 13.48 | 7.40 · 1.76 |
| None | — | 7.40 · 1.76 |

(With no fill, the "ground" is the wallpaper inside the tile, so none and outline measure
the same.)

**The ＋ glyph on its disc**, same order: translucent 12.95 dark, 3.49 light; awb 7.40,
2.58; grey 4.16, 1.87; outline 16.70, 4.41. **The − glyph** on translucent: 14.18 dark,
7.60 light. **The words line** ("drinks today", `.secondary` at 11pt) on the wallpaper:
**5.86:1** dark, **4.61:1** light (the darker region). **The tile against the wallpaper**
(how visible the shape is) on translucent: 1.52 and 1.92 dark, 1.94 and 1.71 light.

**For reference, the system's own text on the light wallpaper's pale region:** the date
"Mon 7" **1.40:1**, the clock **1.91:1**.

### The other states (dark wallpaper, translucent)

- **Empty day** (the face's card): numeral 12.03, ＋ 12.82, words 5.94.
- **The dimmed −** (today's newest drink carries a Health sample): glyph on disc
  **1.51:1** — plainly inactive, which is what it is for; WCAG exempts inactive controls.
- **16 and 100** both fit the 44pt tile; 100 shrinks.

### What it forces

- **Opacity brightens.** The HIG's sentence — "the opacity of pixels within an image
  determines the strength of the blurred background material effect" — is the whole
  result: every fill under the white numeral lightens what is behind it, and the opaque
  grey, the strongest, is the worst everywhere (1.16:1 on the pale patch, 3.53:1 even on
  black). No ground improves the numeral; the question is which costs least and still
  draws the face's tile.
- **On a dark wallpaper the shipped treatment passes** with room: 8.26:1 at its worst.
- **On a pale wallpaper nothing passes**, the system's own date and clock included. The
  translucent tile costs 0.24 against no ground on the pale patch (1.52 against 1.76).
  This is the reader's wallpaper, and the platform's limit, not a defect the widget can
  repair; it goes in Phase 1's ADR as measured, beside the system's own 1.40.
- **The owner chose the translucent fill** (the verdict, below), so `isTinted`'s existing
  rule stands unchanged on the Lock Screen and the ADR records the outline as the measured
  alternative and its reopen.
- The system asked for **three rendering modes** — `vibrant`, `fullColor` and `accented`
  — each also in a privacy-redacted and a luminance-reduced (Always-On) form. `isTinted`
  (`!= .fullColor`) already covers `accented`. Where the `fullColor` and `accented`
  renders are shown is not known from here.

---

## 3. ＋ on a locked phone, and after authenticating

### The locked half could not be run

The plan's route was to set a passcode in Settings, lock with the tool's LOCK button and
tap the ＋. On the iOS 27.2 simulator **Settings → Passcode opens a blank page**, twice,
and the Settings process logs, at the moment the pane opens:

> MCPasscodeManager passcode set check is not supported on this device.

A simulator without a passcode is never locked, so — as the plan itself warns — the lock
rule cannot be faked here. The iOS 26.5 runtime was not tried. **The locked tap, and the
Face ID route the plan names (`notifyutil … pearl.match`), are unverified**, and move to
the owner's device: lock the phone, tap ＋ (the store must not change), glance to unlock
without leaving the Lock Screen, tap again (one row).

### The unlocked half

With the Lock Screen pulled down over an unlocked phone (the cover sheet), seeded with 2
drinks:

- the ＋ logged one row — the store went from 2 to 3, the widget redrew to 3, and the
  timeline read `intent: entered (one-drink) · Widget · 18:46:31` then `saved`;
- the scratch − removed it — 3 to 2, `entered (ls0-remove) · Widget` then `removed`.

Both ran **in the widget extension**, as Apple's page says a widget's intent does by
default. The first ＋ tap, made while the cover sheet was still settling, did nothing
and wrote nothing; the second, a few seconds later, ran.

---

## 4. The "Lock Screen Widgets" access switch

**Not run**, for the same reason: with no passcode the Passcode pane is blank, so the
switch under Allow Access When Locked could not even be seen. What was observed is that
the system **pre-renders a privacy-redacted variant** of every family on every timeline
(`redactionReasons` containing `.privacy`), in vibrant, full colour and Always-On forms —
so the redacted drawing exists for the system to show. When it shows it, and what the
switch changes, is the owner's device check: with the switch off and then on, lock the
phone and photograph the Lock Screen each way.

---

## 5. The inline family

- **Drawn:** "Mon 7 · [drop] 2 drinks today", "0 drinks today", "100 drinks today". The
  drop is the catalog's `tally.standard`, drawn as a template image in the line's ink.
- **The line is shared with the system's date.** On the 17 Pro the system asked for the
  timeline at 342×36 and at 216.33×36; placed above the clock it rendered beside "Mon 7".
  **The marker sentence truncates:** "Mon 7 · [check] Recorded as no alcohol…". The owner
  chose **"Recorded as no alcohol"** for the inline marker (the reviewed sentence less
  "today", which the date beside it already says); it is new copy and goes through the
  1.4.3 review in Phase 1.
- **Only text and an image are drawn.** A `GeometryReader` placed in the inline view's
  background never ran — no render line was ever logged for the inline family, only its
  timeline and snapshot sizes — so the inline view's size cannot be measured from inside
  it, and nothing but a `Label`'s text and image should be put there.
- **Redacted form: not observed** (no lock).

---

## 6. The control

Four throwaway controls were built in the scratch extension, each a `ControlWidgetButton`
around its own scratch intent that logged through the same repository call as
`LogOneDrinkIntent`: `.alwaysAllowed` with the drop, `.alwaysAllowed` with SF Symbols
`plus`, `.requiresLocalDeviceAuthentication` with the drop, and one declaring no policy.

- **Gallery.** The Lock Screen's control gallery listed all four under "Tallyist", each as
  its symbol in a circle over its name ("Log a drink", "Log a drink (unlock)"…).
- **On the Lock Screen** a slot draws **the symbol alone**, in a circle — the HIG's
  sentence, confirmed. Two were placed, replacing the flashlight.
- **A short tap does nothing** — the store stayed at 2 and nothing was logged. **A
  press-and-hold of about a second logged one drink** (2 to 3, `entered (ls0-allowed) ·
  Widget · 18:47:14`). The plan's "from use" claim that the bottom controls take a
  press-and-hold is confirmed on the simulator, and it is the accident guard decision 4
  counted on.
- **The control's intent runs in the widget extension** — the process label is `Widget`,
  as for the widget's own buttons. The plan's open question is answered for the
  simulator.
- **`.requiresLocalDeviceAuthentication` also logged** on a press-and-hold (3 to 4,
  18:47:28). On a phone with no passcode there is nothing to authenticate, so the two
  policies cannot be told apart here. **Locked behaviour of both is unverified**, tier 4.
- **Not done:** Control Center placement (the gallery is the same one), and the Action
  button (the 17 Pro simulator's Settings shows an "Action Button" row; not tried).
- **Two SDK facts** (the iOS 27.2 SDK's `AppIntents.swiftinterface`):
  `IntentAuthenticationPolicy` has three cases, `alwaysAllowed`, `requiresAuthentication`
  and `requiresLocalDeviceAuthentication`; and iOS 27 adds
  `AppIntent.allowedExecutionTargets` (`@available(anyAppleOS 27.0, *)`), which bears on
  the owner's open question of running the widget's intent in the app's process. It is
  outside this plan; it is noted so that question's next session starts from it.
- **The owner chose the app's drop** (`tally.standard`) as the control's symbol.

---

## 7. The iPad Lock Screen

Read from the table for six iPads (the rows above): rectangle boxes **136×55** on the iPad
mini (A20 Pro) and **148.8×59.4 to 152×63** on the others; circles 55 to 63; the inline
frame 372 to 374. The iPads have no StandBy host. **The 140pt row fits every iPad but the
iPad mini**, where 2pt gaps make it fit exactly (136). The iPad mini's box was emulated on
the phone; **no iPad simulator was rendered**, and none of it has been seen on hardware.

---

## 8. Bold Text and larger text

With the simulator's text size set to **accessibility-extra-large** by `simctl ui
content_size` and the widget reloaded, the logger read, inside the widget's own render:

- SwiftUI's `dynamicTypeSize`: **`.large`**, unchanged;
- UIKit in the same process: `preferredFont(forTextStyle: .caption2)` **29pt**, `.body`
  **40pt**, `UIFontMetrics.default.scaledValue(for: 11)` **24** (11, 17 and 11 at the
  default size).

The rendered row and the inline text were **pixel-identical** to the default size (the
inline text's box spans the same 172 to 835 pixels at both). So **Lock Screen widgets
do not follow Dynamic Type** on iOS 27.2: the environment is pinned at `.large` whatever
the reader has chosen, and the system's own inline text does not grow either. The face's
fixed sizes lose nothing here. **Bold Text was not tried**: `simctl` has no switch for it,
and every render logged `legibilityWeight` regular.

---

## What the plan does not know

1. **Boxes, not frames.** Every size in the plan is a frame; the view gets the frame less
   a 6 to 8pt inset. The row does not fit the iPad mini's width, and with its words line
   it is 2 to 3pt taller than the SE's and the iPad mini's boxes (§1).
2. **A 375pt simulator exists.** The plan said there is none on this Mac; the iOS 26.5 and
   27.2 runtimes offer the iPhone SE (2nd and 3rd generation) and the 12 and 13 mini.
   Phase 1 can render the narrowest phones for real.
3. **The simulator cannot be locked.** The plan's item 3 route does not exist on iOS 27.2
   (§3). The lock rule, the access switch and the control's locked behaviour are tier 4.
4. **The inline line is shared.** It sits beside the system's date and gets about 216pt,
   not the 225 to 257 of the HIG's table, and it ignores everything but text and an image
   (§5).

Smaller corrections: Xcode on this Mac is **27.2** (CLAUDE.md says 27.0); the owner's 15
Pro's rectangle frame is 161.67 wide, not the HIG's 160; the system renders accessory
families in `accented` as well as `vibrant` and `fullColor` (§2).

---

## The owner's review (2026-12-07)

The owner saw two boards of renders from the scratch build (committed beside this page in
`docs/lock-screen-phase-0-evidence/`: `review-board.png`, the states on both wallpapers,
the inline line and the controls; `larger-sizes.png`, the size options) and ruled:

1. **The rectangle's layout stands** — − · tile · ＋ over "drinks today" with a drink
   logged, the face's card (tile · words · ＋, no −) on an empty or no-alcohol day — **with
   a larger number and larger − and ＋: 30pt numeral and 28pt glyphs** (option A; the
   face's are 24 and 22), the tile kept, the discs still 44pt touch targets.
2. **The ground is the translucent fill**, the face's tinted rule unchanged.
3. **The inline marker reads "Recorded as no alcohol"**, subject to the copy review.
4. **The control shows the app's drop**, `tally.standard`.
5. **The circle family stays** (decision 1 unchanged). The review render placed a circle
   beside the rectangle, which read as one widget repeating its count; a reader places one
   or the other, and Phase 1's renders show each family alone.

What follows for Phase 1: the 30 and 28 are **Lock Screen** sizes. The watch complication
must stay pixel-identical (the plan's Phase 1 check), so the shared view takes the sizes
from its host rather than changing the face's; and by ADR-0046's rule that the card and
the circle draw one tile, the Lock Screen's circle takes the 30pt numeral too. The owner's
ruling was given on the rectangle; Phase 1 states that reading in its ADR.

---

## Not verified, in one list

- The lock rule: a ＋, a − or a control on a locked phone (tier 4; the simulator cannot
  hold a passcode).
- The "Lock Screen Widgets" switch and what a locked Lock Screen shows (tier 4).
- Face ID's glance-to-unlock on the Lock Screen, and the `notifyutil` route (moot here).
- Whether the system clips content that overflows the box on the SE and the iPad mini;
  their rows were emulated, not rendered on those devices.
- The iPad Lock Screen on an iPad simulator or hardware.
- Bold Text; VoiceOver over any family; Always-On (the simulator has none, though the
  system rendered the luminance-reduced variants).
- Control Center placement and the Action button.
- Where the `fullColor` and `accented` renders appear.
- The 30/28pt sizes on the 100-drink state and on a narrow box: option A was rendered at
  2 drinks only; option B (34/32) at 16 and 100.
