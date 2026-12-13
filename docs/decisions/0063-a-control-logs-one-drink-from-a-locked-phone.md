# 0063 — A control logs one drink from a locked phone

**Status:** accepted, amended 2026-12-10 (the control carries today's count), noted
2026-12-13 (the locked-phone check passed) · **Date:**
2026-12-10 · **Relates to:** ADR-0043 (the −'s rule, and why there is no remove control);
ADR-0045 (a count is hidden where others can see it); ADR-0047 (the widget's diagnostics, and `lastIntentBuild`);
ADR-0061 (the Lock Screen widget); ADR-0062 (the surface is the intent's type, and the
`authenticationPolicy` it left to this phase); `docs/tallyist-lock-screen-plan.md`
(decision 4, Phase 3); `docs/lock-screen-phase-0-findings.md` §6

## Context

The owner answered the Lock Screen plan's decision 4 on 2026-12-07: build "Log a drink" as
a control for the Lock Screen, Control Center and the Action button, its intent allowed to
run on a locked phone, as its own phase and its own decision, and build no remove control.

Two platform rules make this a separate thing from the Lock Screen widget. Apple's page on
widget interactivity: "On a locked device, buttons and toggles are inactive and the system
doesn't perform actions unless a person authenticates and unlocks their device." So the
widget's ＋ can never log from a locked phone. A control's intent runs instead under its own
`authenticationPolicy`: `.alwaysAllowed` is "A policy that allows the app intent to run at
any time, including when the device is locked", and `.requiresLocalDeviceAuthentication`
"requires the person to unlock the device running the intent". Apple's guidance for
controls is to "Require authentication for actions that affect security", with a door lock
and a car as its examples (HIG "Controls").

The plan, written before Phase 2, said the control would place `LogOneDrinkIntent` and
declare the policy on it. Phase 2 then settled that each surface places its own
parameterless intent type and the type carries the breadcrumb tag (ADR-0062), and left one
consequence open: no intent declared an `authenticationPolicy`, and "Phase 3 … settles the
policy for these intents too". Reusing `LogOneDrinkIntent` is still arguable. It is the
counter's mirror, the plan named it, and its write is exactly the control's. The case
against it is below.

**What the default is.** The plan could not see it: the SDK interface hides the getter's
body. Apple's documentation states it: "The default value of this property is
alwaysAllowed, which allows the intent to run without authentication, including when the
device is locked" (`AppIntent.authenticationPolicy`, read 2026-12-10). The compiled metadata
agrees. In this build's widget extension (`Metadata.appintents/extract.actionsdata`) every
intent records `authenticationPolicy` 0, the seven that declare nothing and the control's
explicit `.alwaysAllowed` alike, and a scratch copy that declared `.requiresAuthentication`
on the control's intent recorded 1.

## Decision

**A `ControlWidget`, third in the iOS widget bundle.** `LogDrinkControl`, kind
`"LogDrinkControl"`, a `StaticControlConfiguration` around a `ControlWidgetButton`. Its
label is the app's drop (`tally.standard`, the owner's choice in Phase 0) and "Log a drink".
The Action button's hint is "Log a drink", and the configured description is "Logs one
drink, the same way the app's counter does." (copy review, 2026-12-10). The galleries
showed the name alone, so where the system shows the description is unverified. It has no
value provider: a button has no state, so it never shows the count. *(Reversed the same
day, at the owner's word after their first device pass: the control now draws today's
count, the amendment below.)*

**Its own intent, `ControlLogOneDrinkIntent`.** Parameterless, not discoverable,
`openAppWhenRun` false, iOS only. It runs the same write as every other ＋, the counter's
seed rule through `DrinkRepository.logOneDrink(seed:region:)` (ADR-0042, ADR-0023), by way
of `CounterIntent.logOne`, which then reloads every timeline. Its breadcrumbs read
`(control one-drink)`. Three reasons it is not `LogOneDrinkIntent`:

- **`lastIntentBuild`.** A control builds its action whenever the system loads it, and
  `LogOneDrinkIntent`'s initializer writes `lastIntentBuild`, the Home Screen ＋'s bisect
  evidence (ADR-0047). ADR-0062 kept that key to one writer for exactly this reason, and a
  control placed on the Lock Screen would overwrite it.
- **The tag is a type** (ADR-0062). The control runs in the widget extension, as both
  widgets' buttons do (Phase 0, confirmed again below), so the process label cannot tell
  them apart.
- **The policy stays the control's.** If the owner later wants the control to require
  unlocking, that is one line on this type, and the App Shortcut is not changed with it.

**It declares `.alwaysAllowed`.** That is the owner's decision 4, and Apple's default. It is
declared rather than inherited, so the decision is written where it is made and a test
pins it (below). The declaration changes nothing at run time; being a control rather than
a widget's button is what lets it run on a locked phone. It is not "an action that
affects security" in the HIG's sense. It adds one row to the reader's own log. It reveals
nothing, shows nothing, and unlocks nothing *(since the amendment below it shows today's
count, which the system redacts on the Lock Screen of a locked phone; Control Center opened
from a locked phone is unverified)*. The worst someone else holding the phone can
do with it is log drinks the reader did not have, one per press. The reader sees them in
the count the next time they look and removes them with the Lock Screen widget's − after
unlocking, or in the app. One side effect does not come back with that removal: a drink
logged on a day recorded as no alcohol clears that record, as every ＋ does
(`saveOrThrow`, ADR-0011), and removing the drink leaves the day unrecorded. The reader
records it again by hand. A marker that came from Apple Health may not return by
itself.

**The other intents keep the default.** This settles ADR-0062's open consequence. The
widgets' intents (`LogOneDrinkIntent`, `RemoveOneDrinkIntent` and the two Lock Screen ones)
declare nothing. For a widget's button the platform's lock rule governs whatever the intent
says. For `LogOneDrinkIntent` as an App Shortcut, and for `LogDrinkIntent`,
`LogDrinksIntent` and `RecordNoAlcoholIntent`, the documented default has applied since
they shipped (ADR-0019), and this ADR changes nothing for them. What Siri does with them on a locked phone also
depends on Siri's own settings, and is not verified here.

**No remove control.** That is decision 4, unchanged. A removal from a locked phone with no
count in sight is a removal the reader cannot see, which ADR-0043 refuses by another door.
The − sits beside the count, on the rectangle, or nowhere.

**The store is expected to be there to write to on a locked phone.** This project sets
no file protection, so the store and the App Group's defaults have the system's default
class, which Apple describes this way: after the first unlock, "the file remains
accessible until the device shuts down or reboots" ("Encrypting Your App's Files", read
2026-12-10). So a locked phone that has been unlocked since it started is expected to open
the store and write the row. That is documented, not seen: the locked press is the first
Tier 4 item below, and a phone restarted and not yet unlocked is the last.

**The press-and-hold is the accident guard on the Lock Screen.** A short tap on the
control's slot does nothing and a press-and-hold of about a second runs it. Phase 0
observed this on the simulator and this phase observed it again (below). The Action button
is a press-and-hold too. Control Center is different: there a single tap runs the control,
once Control Center has been opened with a deliberate swipe.

## Verified

Tier 3, on a throwaway iPhone 17 Pro simulator on iOS 27.2 (`LS3 17 Pro`, deleted after),
with a signed build of this branch and a store seeded with two drinks by the app's own ＋:

- **The galleries.** Searching "Tallyist" in the Lock Screen's control gallery, in Control
  Center's, and in Settings → Action Button → Controls → Choose a Control each lists one
  entry: the drop in a circle over "Log a drink".
- **Control Center.** A single tap took the store from 2 to 3. The timeline read
  `intent: entered (control one-drink) · Widget · 09:49:34`, then `saved`.
- **The Lock Screen.** Placed in both bottom slots, each slot draws the drop alone. A short
  tap on one left the store at 3 and wrote nothing. A press-and-hold of 1.2 seconds took it
  to 4, wrote `entered (control one-drink) · Widget · 09:56:19` and `saved`, and in the same
  second `lock: read 4`: the Lock Screen rectangle beside it redrew from 3 to 4. Each row
  was an untyped standard drink, the default seed on a day with no described drink.
- **`lastIntentBuild` was untouched.** It read the Home Screen widget's build from 09:41:50
  before the control was placed and after both presses.
- **The Action button** accepted the control: its Controls page reads "Log a drink". The
  simulator has no Action button to press.
- **The policy, compiled:** the metadata in "What the default is", above.
- **Tier 2:** `WidgetIntentTests` reads the source, because no test tier reaches an intent.
  It pins that every intent passed as an `intent:` or `action:` argument on a widget, a
  complication or a control (any initializer, `X(` or `X.init(`) takes no `@Parameter` or
  `@IntentParameter`, reading each struct with string literals and comments left out. It
  pins that the control's intent declares `.alwaysAllowed` and is not discoverable, and
  that only `LogOneDrinkIntent` calls `recordIntentBuild`, in the surfaces' folders and
  the app's. A scratch copy that broke all three rules (a parameter on
  `LockScreenLogOneDrinkIntent`, `.requiresAuthentication` on the control's intent, and an
  `init` writing the build) failed all three tests with four issues. A second, after the
  review widened the test, placed `RemoveOneDrinkIntent` as
  `Button(role: .destructive, intent: RemoveOneDrinkIntent.init())` with an
  `@IntentParameter` and put a `}` in a comment inside the control's intent: the first test
  failed and the other two passed.

**One simulator trap, for the next session.** With Apple's flashlight in the Lock Screen's
leading slot, the simulator drew no bottom controls at all, neither the flashlight nor this
control, through a reboot and a SpringBoard restart. SpringBoard logged "transition
completion not called adding <CSQuickActionsViewController …>" each time. Its log still
called the control's session `VisibleSettled`, with `canAppearInSecureEnvironment=true`.
Replacing the flashlight with a second copy of the control drew both at once. An iOS 26.5
simulator's Lock Screen also drew no controls with the flashlight in place. Phase 0 had
replaced the flashlight too, which is likely why it saw them. The cause is not known; the
simulator has no torch.

**Tier 4, the owner's:**

- **Locked.** Lock the phone with a passcode, press and hold the control on the Lock
  Screen: one row, and the count on the Lock Screen widget rising if one is placed. The
  simulator cannot hold a passcode (Phase 0 §3).
- **Control Center from a locked phone**, if Settings → Face ID & Passcode → Allow Access
  When Locked → Control Center is on: one tap, one row.
- **The Action button** on the owner's iPhone 15 Pro: the hint it shows on a press, and the
  press-and-hold logging one row, locked and unlocked.
- **Before the first unlock after a restart.** The same default class is "Complete until
  first user authentication. (Default) The file is inaccessible until the first time the
  user unlocks the device" (Apple, "Encrypting Your App's Files"). So until
  then the open is expected to throw and nothing is written, and the breadcrumb cannot be
  written either. It is inferred, not seen, and what the control shows when its intent
  throws is unknown.

## Consequences

- **Anyone holding the locked phone can log a drink with it**, from a placed Lock Screen
  slot by a press-and-hold, or from Control Center by a swipe and a tap if Control Center
  is allowed when locked. That is what decision 4 asked for, and each entry is visible and
  can be removed. It never removes a drink and never shows a figure *(it shows today's
count since the amendment below)*. But on a day recorded
  as no alcohol, the first press also clears that record, and removing the drink does not
  restore it (Decision, above).
- **Health.** Like a widget's drink, the control's carries no sample until the app next
  comes to the foreground and backfills it (invariant 6). Until then the Lock Screen
  widget's − can remove it, the cost ADR-0062 already accepted.
- **CloudKit.** The drink reaches the watch only through the app's own mirroring (ADR-0047's
  residual, ADR-0055).
- **Diagnostics.** A press that ran leaves `intent: entered (control one-drink) · Widget`
  at its time. A control's loads leave no trace of their own, so a press that did nothing
  leaves nothing at all. The timeline cannot tell that from a press that never happened.
  *(Since the amendment below, each read of the count leaves `control: read N`, so a load
  shows; a press that did nothing still leaves no `intent:` line.)*
- **One more intent type.** It is a few lines over `CounterIntent`, and the type is what
  carries the tag and the policy.
- **The plan's sentence that the control "applies where that intent already runs (the
  widgets … and Shortcuts)" no longer holds.** The policy is the control's alone, and
  Shortcuts keeps the default it has always had.

## Amendment, 2026-12-10 — the control carries today's count

**Why.** The owner's first device pass, the same afternoon, on their iPhone 15 Pro (an
Xcode build of `main` after this ADR's PR merged): *"It's showing as a droplet and the
haptic is working when tapping and holding but it's logging drinks without a visual
indicator changing."* Three drinks were logged at 12:51 that way. A press that changes
nothing on the screen gives the reader no way to tell one press from two, and the natural
answer to no answer is to press again. The owner proposed the fix, *"keep the drop the same
but add a number to the top right so it's a small visual indicator of it logging a drink
and seeing the number change"*, and chose *"Build numbered drop"* once a scratch build had
shown what the platform allows.

**What the platform allows**, measured on that scratch build (a throwaway iPhone 17 Pro on
iOS 27.2, deleted after):

- A `Text` laid over the drop in the control's label: the Lock Screen dropped it and drew
  the drop alone.
- An image drawn at run time (`Image(uiImage:)`): refused. The slot drew a question mark.
- A symbol chosen by the control's value (SF's `1.circle.fill` and `2.circle.fill` as
  stand-ins): drawn, and redrawn in the same second after a press-and-hold.
- The value is kept until something asks. Locking and waking did not re-read it, and a row
  written to the store behind its back left it at 2 while the store held 3. It reads again
  after its own action, or when `ControlCenter.shared.reloadAllControls()` asks. The iOS
  27.2 SDK has no time-based refresh for a control: `ControlValueProvider` is a preview
  value and `currentValue()`, and `ControlCenter` offers reloads and `currentControls()`.

So each count is a symbol of its own, and every write that changes the count has to ask the
control to read again.

**What changed.**

- **A value provider.** `LogDrinkControl.TodaysCount` reads today's drinks the way both
  widgets do: the App Group checked first, then `SharedModelContainer.open()` and
  `DrinkRepository.drinksOrThrow(on:)`. A read writes `control: read N · <store mode>` to
  Settings' widget timeline (a repeat in the same minute is not written again) and its time
  to `lastControlCountRead`. A failed read writes `control: read failed — …` and gives nil.
- **The symbol** is `ControlCount.symbolName(for:)` in the core package. The plain drop,
  `tally.standard`, stands for nil and for 0, so an unreadable store, an empty day and a
  day recorded as no alcohol (which holds no drinks) all draw the control as Phase 3
  shipped it. Then `tally.control.1` to `tally.control.9`, and `tally.control.9plus` above
  nine. The gallery shows the plain drop (`previewValue` is nil). The control never draws
  a figure it did not read (ADR-0047).
- **Ten symbols**, a third set from `scripts/make-drink-symbols.py`: the drink glyphs'
  drop, unchanged, with a badge clear of its top right. The badge is a circle of radius 5
  at (22, 5.5) in the glyphs' 24-unit frame, a capsule for "9+", with the figures cut out
  of it, at least 1.2 units from the drop; the script refuses less. The figures are Inter
  Display Bold's outlines (SIL OFL 1.1), lifted into `docs/design/control-count/` by
  `scripts/export-count-glyphs.swift`, not SF Pro, whose licence does not cover artwork
  (ADR-0060).
- **In the widget extension's own catalog**, `DrinkTrackerWidget/Assets.xcassets`. The ten
  symbols are about 264 KB of compiled art, and in the shared catalog the app, the watch
  app and the complication would each carry them unused. The generator checks both
  catalogs against `ControlCount`, and CI's `drink-symbols` job diffs both.
- **Why nine.** Each count is a symbol of its own, about 26 KB compiled, so the set has to
  end somewhere. Up to nine the figure fits the round badge; every count from ten would
  need the wider capsule "9+" already uses, which draws the drop at 72% rather than 77%
  (Costs, below), and a symbol apiece. Above nine the exact figure is the widget's and the
  app's.
- **Concealed on a locked phone's Lock Screen.** The control's template is
  `.privacySensitive()`. Apple: "The system redacts controls marked with this modifier
  when those controls are displayed on the Lock Screen and the device is locked." That is
  ADR-0045's rule, and the Lock Screen widget's (ADR-0061): the count is the reader's to
  see, not the table's. Apple's sentence names the Lock Screen only. Whether Control
  Center, which a locked phone opens by default, hides the count too is neither stated nor
  seen, and what the redacted control draws cannot be seen on a simulator, which cannot
  hold a passcode.
- **Every write that changes today's count asks the control to read again.**
  `CounterSurfaces.reload()` (`Shared/LogDrinkIntent.swift`) reloads the widgets'
  timelines and, on the phone, the controls. Every such write already reloaded the widgets,
  and the same call now covers both. In the app process that is `WidgetReloads` (the app's
  own writes, a CloudKit import, the Health sweep, leaving the foreground) and the Siri
  intents `LogDrinkIntent` and `LogDrinksIntent`; in the extensions it is `CounterIntent`
  (every widget's and the control's own ＋ and −). A region change reloads the widgets
  alone, because the control carries no unit. A tier-2 test pins that nothing else in the
  app, `Shared/` or the widget extension calls `reloadAllTimelines()` directly, and that
  `reload()` itself calls both. A reload is a request, not a read: the system can merge
  requests that come close together, and two saves a second apart gave one read (Verified,
  below).
- **Midnight.** Nothing asks a control at midnight, and it keeps yesterday's count until
  something does. Both widgets' timelines end at the next midnight, so when a widget is
  placed, each of its builds now asks `ControlCount.needsReload`: was the count read on an
  earlier day, and has no build asked today, or has the last ask gone unanswered for an
  hour? If so, it reloads the controls and writes `reload control — a new day`. The hour,
  `ControlCount.staleRetryInterval`, is there because the system can defer or drop a
  request, and a control that has been removed never answers one; `lastControlStaleReload`
  holds the time of the last ask.

**Verified,** tier 3, on a throwaway iPhone 17 Pro on iOS 27.2 (`LS3d count render`,
deleted after), with a signed build of this change. The control was in the Lock Screen's
leading slot, the flashlight replaced first, and from the middle of the pass the Lock
Screen rectangle sat above it.

- The control galleries, the Lock Screen's and Control Center's, show the plain drop.
- Placed on an empty day, the control draws the plain drop (`control: read 0`).
- A press-and-hold logged one row and the badge read 1 in the same second: `intent:
  entered` and `saved (control one-drink)`, then `control: read 1`, at 13:18:34.
- Two drinks logged in the app: `reload widget — app saved a drink` twice, `app left the
  foreground`, then `control: read 3` (13:19:47), and the Lock Screen showed 3.
- The rectangle's ＋: `lock: read 4`, then `control: read 4`, in the same second
  (13:23:30). Its −: back to 3 the same way (13:23:41).
- Presses on to ten drew 8, 9 and "9+", each in the same second. Control Center drew "9+"
  too.
- **The new day.** With `lastControlCountRead` set to yesterday, a region change, the one
  reload that reaches only the widgets, gave `reload control — a new day · Widget`,
  `lock: read 3` and `control: read 3`, all at 13:24:41. Run again after the decision
  moved into `ControlCount.needsReload`, with the ask also dated yesterday: the same three
  lines at 13:32:46, 68 seconds after the region change, because WidgetKit deferred a
  reload that came 22 seconds after the one before. A reinstall reloads the control too,
  so the test's marker has to be set after it.
- After the symbols moved to the widget's catalog, "9+", then 9 after the rectangle's −,
  drew from it. The app's, the watch app's and the complication's compiled catalogs hold
  none of them.
- **Not rendered:** the Home Screen widget's call to the same function (no Home Screen
  widget was placed), and the hour's retry, which the review asked for after the render;
  it is pinned at tier 1, and its call site is the one rendered above.

**Tiers 1 and 2:** `ControlCountTests`, six tests: the plain drop for nil, 0 and a negative
count; one symbol per count up to the cap; "9+" above it, up to `Int.max`; every name in
`allSymbols`; staleness across a New York midnight; and the ask, again an hour after an
unanswered one and not before. The generator compares the names with `ControlCount` and
the catalogs. `WidgetIntentTests` gains the reload rule above. A scratch copy with the
control's reload taken out of `reload()` and the Home Screen widget's midnight call
removed failed that test on exactly those two expectations.

**Costs.**

- **The drop draws smaller beside the badge.** The system fits the whole symbol into the
  control's circle, and the badged symbol is wider. Measured from 3x frames, the plain drop
  is 60 × 83 px, and with "1" the drop and badge together are 77 × 71 px, which puts the
  drop at about 77% of its plain size (3.57 against 4.61 px per unit of the glyphs' frame).
  With "9+" it is about 72%. The owner asked to keep the drop the same, and the scratch
  build they chose from drew SF's numbered circle in place of the drop, so they have not
  seen this. The reopen is below.
- **Above nine, a press changes nothing visible again:** 10, 11 and 12 all draw "9+". The
  haptic stays, and the widget beside it prints the figure.
- **With no widget placed, the count can be yesterday's** after midnight, until the app
  next leaves the foreground, something writes, or the control is pressed. The press logs
  first and reads after, so it shows 1. Nothing in the platform runs at midnight for a
  control alone. A background refresh task would close the gap, at the cost of a new
  background mode; not built. With a widget placed, the midnight ask is still a request:
  if the system defers or drops it, the next is asked at the next timeline build an hour
  or more later.
- **A second surface prints today's count,** on the Lock Screen and in Control Center.
  It is today's count and nothing else, reset at midnight with the caveats above and
  concealed on a locked phone's Lock Screen: the 1.6 spec's constraint 3.
- **VoiceOver still reads "Log a drink" alone.** The count is not spoken. Speaking it
  would need a new string through the copy review, on an API whose accessibility was not
  checked.
- **Diagnostics.** Writes now leave control reads beside the widgets' (two saves a second
  apart left one), so Settings' twenty-line timeline holds fewer events.
- **About 264 KB** in the widget extension's compiled catalog: ten symbols in 27 variants
  each.

**Tier 4, the owner's, added to the list above:**

- The badge after a press on the owner's phone, unlocked; and on a phone locked with a
  passcode, what the control draws before and after Face ID unlocks it. If the redacted
  control hides the badge just when a press is made without looking, dropping
  `.privacySensitive()` is one line, and the owner's call against ADR-0045's rule.
- **Control Center opened from a locked phone:** whether the count shows there. If it
  does, anyone holding the phone can read today's count with a swipe; keeping it or
  dropping the count is the owner's call.
- The first look at the Lock Screen after midnight: the badge gone with a widget placed,
  and how long it stays without one.
- Whether the smaller drop still reads as the same control.

**The owner's device pass, the same day,** on their iPhone 15 Pro: *"Device pass done,
badge works on lock screen. The only change is the text on the widget"*, which is the Lock
Screen card's sentence, now "No alcohol today" (ADR-0061's amendment). So the badge was seen
working on hardware, and the owner asked for no change to the control itself. The report
names only the Lock Screen, so the locked phone's redaction, Control Center from a locked
phone, the first look after midnight and VoiceOver stay open as listed above.

**For Phase 4:** the privacy policy's widget bullet, which Phase 4 rewrites to name the
control, and the reviewer notes should say the control shows today's count.

## How to reopen

- **Require unlocking:** `.requiresLocalDeviceAuthentication` on `ControlLogOneDrinkIntent`,
  one line, and the test's expected string with it. The cost is that the control becomes
  the widget's tap with a longer press. It would no longer be the one route that logs
  without unlocking.
- **A count in the control:** *built the same day, the amendment above.* Its own reopen
  paths:
  - **The drop at full size beside the badge:** a badge inside the drop's own bounds, cut
    into its shoulder, keeps the symbol's width and so the drop's size, at the cost of
    smaller figures and a bite out of the drop. A change to the script's badge constants
    and a render.
  - **No count:** the static configuration without a provider and the label back to
    `tally.standard`. The reloads can stay; they cost a control read per write.
  - **A higher cap:** `ControlCount.maximumShown`; the generator follows it, and `0.svg`
    is already exported.
  - **The count on a locked phone:** drop `.privacySensitive()`, one line, against
    ADR-0045's rule.
- **A remove control** stays refused, as above.
- **Running the intent in the app's process** (iOS 27's `allowedExecutionTargets`, Phase 0
  §6) is the owner's open question for the widgets' intents. If it is answered for them, it
  is answered for the control's too.

## Note, 2026-12-13 — the locked-phone check passed

1.6 went live on 2026-12-11 with this control as built here (CLAUDE.md, the bullet "1.6 is
live, without three of its merged changes…"; nothing in this ADR is among the three). Asked
on 2026-12-13 whether the locked-phone checks the listing set before submitting had run, the
owner chose the answer "Ran them, all fine", which the question described as: the control
logged while locked, and no count showed on a locked phone (Lock Screen, Control Center,
Action button). So the press-and-hold on a passcode-locked Lock Screen logs one drink, and a
locked phone shows no count on any of the three, Control Center included, which Apple's
sentence about the Lock Screen did not cover. The privacy policy and the support page needed
no sentence about a count on a locked phone. Not reported: which build the checks ran on
(the control's code is the same in the shipped build and on `main`), the first look after
midnight, and VoiceOver.
