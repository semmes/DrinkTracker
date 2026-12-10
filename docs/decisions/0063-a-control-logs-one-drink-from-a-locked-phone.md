# 0063 — A control logs one drink from a locked phone

**Status:** accepted · **Date:** 2026-12-10 · **Relates to:** ADR-0043 (the −'s rule, and
why there is no remove control); ADR-0047 (the widget's diagnostics, and `lastIntentBuild`);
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
value provider: a button has no state, so it never shows the count.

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
nothing, shows nothing, and unlocks nothing. The worst someone else holding the phone can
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
  can be removed. It never removes a drink and never shows a figure. But on a day recorded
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
- **One more intent type.** It is a few lines over `CounterIntent`, and the type is what
  carries the tag and the policy.
- **The plan's sentence that the control "applies where that intent already runs (the
  widgets … and Shortcuts)" no longer holds.** The policy is the control's alone, and
  Shortcuts keeps the default it has always had.

## How to reopen

- **Require unlocking:** `.requiresLocalDeviceAuthentication` on `ControlLogOneDrinkIntent`,
  one line, and the test's expected string with it. The cost is that the control becomes
  the widget's tap with a longer press. It would no longer be the one route that logs
  without unlocking.
- **A count in the control:** a `ControlValueProvider` reading the store, and a
  `ControlCenter` reload after every write. That is a second surface printing the count, on
  the Lock Screen and in Control Center, and its own decision. The title would then need
  `privacySensitive`, which a verb phrase does not.
- **A remove control** stays refused, as above.
- **Running the intent in the app's process** (iOS 27's `allowedExecutionTargets`, Phase 0
  §6) is the owner's open question for the widgets' intents. If it is answered for them, it
  is answered for the control's too.
