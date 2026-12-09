# 0062 — The phone's widgets remove what Health does not own

**Status:** accepted · **Date:** 2026-12-08 · **Supersedes:** the "deliberately no −"
comments in `QuickLogWidget` and `LogOneDrinkIntent` · **Relates to:** ADR-0043 (the
rule, on the watch); ADR-0047 (the widget's diagnostics); ADR-0057 (the small widget's
row); ADR-0061 (the Lock Screen widget, and the consequence this closes);
`docs/tallyist-lock-screen-plan.md` (decision 3, Phase 2)

## Context

The owner answered the Lock Screen plan's decision 3 on 2026-12-07: a − on the Lock
Screen's rectangle, under ADR-0043's rule, and the same − on the Home Screen widget. The
cost was stated and accepted. With Health on, a drink logged in the app gets its sample at
save, so its − is dimmed at once. A drink logged from a widget keeps no sample until the
app next comes to the foreground, so a mis-tap there has its − until then.

The Home Screen widget's comment said there was "deliberately no −", because removing an
entry must retire its Health sample and only the app process does that. That is the
objection ADR-0043 answered for the watch, which has no HealthKit either. The widget
extension has none and gets none (invariant 6). So the rule is ADR-0043's, taken as read:
the − removes today's newest drink when it carries no Health sample and is not a mirror of
another app's record. It is dimmed otherwise and never skips to an older drink.

Three things were left to decide beyond the rule: where it runs, how two surfaces in one
extension are told apart in Diagnostics, and what the small Home Screen widget does.

## Decision

**One implementation, read at the tap.**
`DrinkRepository.removeRemovableNewest(on:) throws -> RemovalOutcome` reads the day with
`drinksOrThrow`, decides with `LoggedDrink.removableNewest`, and removes with
`deleteOrThrow`. The answer is `.removed(drink)`, `.nothingToday`, or
`.keptByHealth(drink)`. The watch's counter, the Lock Screen's − and the Home Screen's −
all call it. None of them decides from the drinks it was drawn with (ADR-0043: never from
a captured snapshot). A widget drawn before the app wrote a drink's sample still refuses
that drink at the tap, and its timeline is reloaded so the − is redrawn dimmed. A day
that cannot be read, or a removal that cannot be saved, throws having changed nothing.
`.nothingToday` also covers a newest drink that vanished between the read and the
removal: nothing older is taken in its place.

**The surface is the intent's type, never a parameter.** The Lock Screen's ＋ and the Home
Screen widget's ＋ run in the same extension, so a breadcrumb's process label could not
tell them apart (ADR-0061, Consequences). A parameter naming the surface would have done
it, but it would have put a parameter on the intent that is parameterless so that a widget
tap has nothing to resolve. It would also have shown a field in Shortcuts, where
`LogOneDrinkIntent` is an App Shortcut. So each surface places its own parameterless,
non-discoverable type, which passes its tag to one shared body (`CounterIntent`):

| Surface | ＋ | − | Breadcrumbs |
|---|---|---|---|
| Home Screen widget | `LogOneDrinkIntent` | `RemoveOneDrinkIntent` (medium) | `(one-drink)`, `(remove-one)` |
| Lock Screen rectangle | `LockScreenLogOneDrinkIntent` | `LockScreenRemoveOneDrinkIntent` | `(lock one-drink)`, `(lock remove-one)` |

A − writes `entered`, then `removed`, `kept … · health`, `nothing to remove` or
`failed …: <error>`. `LogOneDrinkIntent` keeps its tag and its breadcrumbs. The phone's
App Shortcut and the watch's card share that type, and their process labels (`app`,
`watchkitapp.Widget`) tell those apart. The three new types are iOS only, behind
`#if os(iOS)`. **None of them writes `lastIntentBuild`.** That key is the Home Screen
＋'s bisect evidence (ADR-0047's table), and since Phase 1 the Lock Screen's ＋ had been
overwriting it. The Lock Screen's builds leave their own trace, the `lock: read N` lines
a timeline build writes.

**The Lock Screen rectangle draws the row on a day with a drink:** − · tile · ＋ over one
line of the day's words, at the owner's 30pt numeral and 28pt glyphs, with
`LockScreenCard`'s gap rule (4pt, 2pt in the iPad mini's 136pt box). An empty day, a day
recorded as no alcohol and every figureless state keep the face's card, which has nothing
to remove (`LockScreenCard.drawsRow`, ADR-0061). The − is dimmed when the timeline read a
newest drink it may not remove: the glyph in tertiary ink and the whole disc at half
opacity, and disabled. Phase 0's scratch − measured 1.51:1 dimmed on a dark wallpaper, and
this build measures 1.52 there and 1.64 on a light one: plainly inactive, which is what it
is for. On the watch the card path is unchanged and draws no −.

**The Home Screen widget's medium family draws the − before the ＋:** a 60pt disc, the
＋'s twin, one 12pt gap apart. It is dimmed and disabled at Today's stepper's 0.4 whenever
there is nothing it may remove: an empty day, a day recorded as no alcohol (the widget
reads drinks only, so that is 0), or a newest drink Health owns. The medium keeps its
shape whatever the count, as Today's stepper and the watch's counter do. The Lock Screen
folds instead, by the owner's Phase 0 ruling and ADR-0061's redaction rule; the Home
Screen widget has no redacted form.

**The small family has no − yet, and that is the owner's question.** Its content is a
square, 113.95pt on an iPhone SE to 137.88 on a 17 Pro Max (ADR-0057). Beside the count,
its row cannot hold a second disc on any iPhone. At the ＋'s own 52pt and 12pt gap the
count's column would be −14.05 to 9.88pt. Even at the smallest legal target, 44pt, with
4pt gaps, the SE's column is 17.95pt, under "drinks" at its 0.8 floor (25.6). Three
options were rendered on an SE and a 17 Pro Max from a scratch build, at 2 and 16 drinks:

- **A.** The − under the ＋ on the trailing edge, both 52pt, 8pt apart. The count and its
  words keep exactly the column they have today, and the stack is 112pt in the SE's 113.95.
- **B.** The count and its words across the top, − and ＋ at 44pt along the bottom. The
  words fit one line; the ＋ shrinks from 52 to 44.
- **C.** No − on the small family, as shipped. The medium and the Lock Screen have one,
  and the two Home Screen sizes disagree, which decision 3 wanted to avoid.

The recommendation is A: no touch target shrinks and nothing moves in the column. C
needs no change. A and B each need their own layout in `QuickLogWidgetView` and their
own arithmetic in `QuickLogWidgetRow`. Turning `drawsMinus(isSmall:)` on for the small
family as the code stands would put the medium's 60pt − beside the count, which is
neither option.

## Verified

On throwaway simulators: an iPhone 17 Pro, an SE (3rd generation) and an iPad mini
(A20 Pro), all on iOS 27.2, and a Series 11 46mm on watchOS 26.5. Stores were seeded with
`sqlite3`, and each store and timeline was read after every tap.

- **Lock Screen, 17 Pro, placed by taps.** The rectangle draws the face's card at 0 and
  on a marked day, and the row at 1, 2, 16 and 100.
  - ＋ took the store from 0 to 1, writing `entered (lock one-drink)`, `saved (lock
    one-drink)` and one `lock: read 1`; the row appeared with a live −.
  - − took it from 1 to 0, writing `entered (lock remove-one)` and `removed (lock
    remove-one)`; the card folded back.
  - A − drawn live over a drink given a Health sample underneath it wrote `kept (lock
    remove-one) · health`. The store kept both drinks and the reload redrew the − dimmed.
  - A tap on the dimmed − opened the app (`app active`) and ran no intent.
- **Lock Screen, SE, placed by copying the 17 Pro's layout file** (2026-12-09). The
  widget sat where it sits on the 17 Pro, below the clock on the left.
  - At 2 the row measured three 44pt shapes with 4pt gaps, 140pt in all, inside the SE's
    141pt box, with "drinks today" whole beneath it.
  - − took the store from 2 to 1, writing `entered (lock remove-one)`, `removed (lock
    remove-one)` and `lock: read 1`; the words turned singular.
  - Over a newest drink with a Health sample the − was dimmed, and a tap on it opened
    the app (`app active`) with the store unchanged.
- **Home Screen, 17 Pro, medium widget.** The same sequence wrote `(one-drink)`,
  `(remove-one)` and `kept (remove-one) · health`, with the store agreeing at each step.
  The dimmed tap opened the app.
  - The − is dimmed at 0, at 2 with a sampled newest drink, and on a marked day; it is
    live at 1 and 16. Rendered in light and dark, and on the SE and the iPad mini.
  - `lastIntentBuild` read `one-drink · …Widget` throughout, so the Lock Screen's taps
    left it alone.
- **Contrast** at the owner's sizes, Phase 0's method, dark / light wallpaper:
  - the live − 14.45 / 7.73:1 on its disc (Phase 0 measured 14.18 / 7.60);
  - the dimmed − 1.52 / 1.64;
  - the numeral 11.82 / 5.51, the ＋ 13.13 / 3.88, the words 6.22 / 4.18 on the wall.
- **The watch is pixel-identical.** `main` against the branch, ten states each: the 46mm
  Modular face and the emulated 46mm and 40mm Smart Stack boxes show 0 pixels changed in
  all thirty (controls 7,924, 7,924 and 7,315). The installed complication binary was the
  branch's. The watch counter's − is dimmed when the newest drink carries a sample.
- **The watch's −, through the shared function** (2026-12-09). The simulator tool had
  no access to the throwaway watch, so a scratch copy of the branch (never committed)
  called the −'s `removeNewest()` three seconds after launch, and frames were grabbed
  around it.
  - Over a newest drink with a Health sample, "Remove that drink on the phone" replaced
    the hint for about two seconds and the store kept both drinks.
  - Over an ordinary newest drink, the count went from 2 to 1 ("drink today"), with no
    message and the − still live; the store held one drink.
  - What this does not cover is the disc's own tap, a one-line closure that calls the
    same function.
- **Not verified:**
  - The locked tap, the redacted row, and what the "Lock Screen Widgets" access switch
    does to it. The simulator cannot hold a passcode, so these are the owner's device
    check.
  - A dimmed − tapped on a *locked* phone, which by the platform's rule should ask for
    unlocking before the app opens.
  - The row on the iPad mini's Lock Screen in this phase. Its layout file is in place,
    but showing a Lock Screen takes a swipe, and the simulator tool was not granted that
    device (it boots to the Home Screen, so a restart does not reach it either). Phase 1
    rendered the same row there from a scratch build, with its 2pt gaps.
  - The reload after a Health sample is recorded: the simulators had no Health
    authorization, so the path does not run there.
  - VoiceOver over the row, Always-On, and hardware.

## Consequences

- Decision 3's cost, as stated there and accepted. With Health on, a widget's − is live
  for a drink logged from a widget until the app next comes forward, and dimmed for one
  logged in the app. "Dimmed" needs a redraw once Health answers. `DrinkStore.save` used
  to reload the widgets only before HealthKit answered, and `backfillHealthKit` never
  reloaded, so a phone locked within one Health round trip kept a live − over a drink
  Health owned until the next write. Both now reload once a sample is recorded on the
  row (found in review). A tap on such a − was always safe, since it re-reads and
  refuses.
- The watch's − gains the tier-2 tests it never had, by sharing the function: the
  outcomes, order independence, never skipping, a failed read and a failed save.
- Diagnostics can tell the two phone surfaces apart. The bisect key `lastIntentBuild` is
  again written only by `LogOneDrinkIntent`: the Home Screen ＋ and the phone's App
  Shortcut, whose value names the app's bundle.
- **One read and one delete.** A removal reads the day, then deletes the row by id
  without checking its sample again. A sample the app stamps in the instant between them
  is not seen, and the row goes while Health keeps its sample. The window is two
  synchronous calls in the extension's process. Its wider form is a second device's
  widget: a − on an iPad or a second iPhone can remove a drink whose sample was written
  on another device before the stamp synced. That is the watch's case, which ADR-0004
  records, carried over to the phone's widgets.
- **No intent declares an `authenticationPolicy`.** The platform keeps widget buttons
  inactive on a locked phone whatever the policy says, and the SDK interface does not
  show the default. Phase 3, which builds a control that runs while locked, settles the
  policy for these intents too.
- Three more intent types for two actions. Each is a few lines over `CounterIntent`, and
  the type is what carries the tag.
- The medium widget's column narrows from 214.95pt to 142.95pt on the SE. The ≈ line
  still fits whole at the default text size (118.5pt at its widest). At the largest text
  sizes it shrinks to about 0.83, above its 0.8 floor, where it used to fit whole.
- **A tap on a dimmed − opens the app.** It is `.disabled`, as the plan says, and a
  disabled widget button passes the tap to the widget's own action. So the tap runs no
  intent and writes no `kept` line; the timeline shows `app active`. The plan expected
  that line from this tap. It now comes only from a − drawn live over a drink Health came
  to own before the next reload, which was rendered. The app is where a drink Health owns
  can be removed, since Today's − retires the sample, so the fall-through is kept.
- The small and medium Home Screen widgets disagree about − until the owner answers.
- New copy: "Remove one drink" (the −'s spoken label) and "Remove One Drink" (the
  intents' title, never shown, since they are not discoverable). Copy review, 2026-12-08.

## How to reopen

- **The tombstone** (ADR-0043's reopen path), if the asymmetry proves annoying: a
  retirement row the app consumes to delete the sample. It is a schema version, a CloudKit
  deployment and a migration fixture, for a case that may not exist.
- **A remove control** stays refused (decision 4): a removal from a locked phone with no
  count in sight is one the reader cannot see.
- **The small family's −**, once the owner picks an option.
- **The medium's shape at zero**, if a dimmed − on an empty day reads as clutter: fold it
  away as the Lock Screen does, which changes the row's shape between 0 and 1.
- **The dimmed tap**, if opening the app surprises readers: drop `.disabled` and keep
  the dimmed look. The tap then runs the intent, which refuses (`kept … · health`, or
  `nothing to remove` on the medium's empty or marked day) and opens nothing, so nothing
  visible answers it.
- **A parameter for the tag**, only if the intents ever need one for their own sake. Even
  then, the surface tag would stay a type.
