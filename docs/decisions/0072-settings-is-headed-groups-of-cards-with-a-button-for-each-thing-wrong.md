# 0072 — Settings is headed groups of cards, with a button for each thing wrong with Health or iCloud

**Status:** accepted 2026-12-29, on the design canvas; built 2026-12-31 · **Date:** 2026-12-29 ·
**Relates to:** ADR-0004 ("Try again", its note of 2026-12-31), ADR-0012 (the tip jar first,
its note of this date), ADR-0015 (the export's name), ADR-0023, ADR-0039 and ADR-0050 (settings
this moves), ADR-0040 (Settings is a page), the design canvas "Tallyist Settings redesign" on
claude.ai

## Context

Settings had grown one section at a time. In 1.8 it was eleven headings over nineteen tiles,
one tile for each switch, choice, link and status. Trends and the calendar put a whole group on
one card, and that is where their contrast comes from: the ground is the same white on all three.

The owner asked on 2026-12-29 for its structure to change: *"use more white cards and sections for
contrast like I do in trends and calendar."* The page was drawn on a canvas in three forms, as it
was, in cards with nothing moved, and regrouped. They chose the last and edited it by hand.

Its two statuses, Apple Health and iCloud, mostly described. Of the ways either can be wrong, one
had a button ("Set up Apple Health"). For the others a sentence said where to go. The owner:
*"For saving to health, if it can't add a button for grant health access, and for syncing to
icloud, add a button to log into iCloud if it's not synced or another issue is happening."*

What iOS lets those buttons do, tried with a small app on throwaway iOS 26.5 and 27.2 simulators:

- **It shows its Health sheet once.** After a refusal, asking again showed nothing (seen on 26.5).
- **An app can open one page of the Settings app, its own.** Apple says that is where the public
  address lands; on the simulators it only brought the Settings app forward. The addresses that go
  further in are private, and an app may use public ones only (guideline 2.5.1).
- **That page has no Health switch**, before a refusal or after. The switches are under Privacy &
  Security, then Health, then the app, the route Apple's own guidelines name.

## Decision

**Six headed groups of cards, in the owner's order.** Test builds add Diagnostics at the end.

| Heading | Its cards |
|---|---|
| Enjoying Tallyist | Buy me a drink |
| Logging | What the counter logs, with its two choices and a note · Show session pace, Track spending · Country |
| Comparisons | The three switches, "Compare with" under the first while it is on, and a note |
| Apple Health and your log | The two statuses · Apple Watch features, four switches and a note · Export log as CSV |
| Appearance | System, Light, Dark |
| About | What the app is, Privacy Policy, Terms of Use |

- **The card is the one Trends and the calendar draw** (`SUCard`), white in light and black in
  dark. The owner, on dark: *"use black like the other cards"*, over the grey of the system's own
  lists. Rows share a card with a line between each two, and none has a tile of its own.
- **Its glass is plain.** On iOS 27 an interactive surface takes a segmented control's taps.
- **At accessibility text sizes** headings keep their own case, and all three choices become rows
  with a check. "Compare with" had stayed a segmented control there, whose labels barely grow.
- **A new setting is a row in one of these groups**, not a heading of its own.

**Each thing that is wrong has one button, under the words that say so**, and nothing else has one.

| The row says | Its button | What a press does |
|---|---|---|
| Not set up | Set up Apple Health | Shows iOS's sheet, in place |
| Not saving to Health, refused | Grant Health access | Opens the Settings app |
| Not syncing — no iCloud account | Sign in to iCloud | Opens the Settings app |
| Not syncing — iCloud is restricted | Open the Settings app | The same |
| Sync temporarily unavailable | Open the Settings app | The same |
| Signed in to iCloud, with nothing synced yet | Open the Settings app | The same |
| Sync status not checked yet | Open the Settings app | The same |
| Not saving — storage unavailable | Try again | Asks for the store, as coming back to the app does |

Saving, syncing, and Health not being on the device have none. Nor has "Not saving to Health" when
only the log's own storage stands in its way: the row beneath has the button for that.

- **A button is named for what is missing.** Only a missing account gets "Sign in to iCloud",
  since signing in is not what the other states lack.
- **Where a button stops short, the note goes the rest of the way**: "Turn on access in the
  Settings app, under Privacy & Security and then Health". While Health is saving, the note still
  names the Health app's Sharing page, where the owner found Tallyist listed on their phone.
- **Both answers are asked for again** when the page comes up and whenever the app comes back to
  it, because they change where these buttons send the reader. The iCloud row also follows the
  account check and each sync as they end.

## Consequences

- **Two headings the published documents named are gone.** The privacy policy (both copies, dated
  December 31, 2026) and the support page say "in Settings" where they named a section.
- **The four watch figures are under "Apple Watch features"**, named for where they come from. The
  note beneath says that they are shown on Trends.
- **The sentence under Track spending went**, on the owner's canvas. The support page still says
  that turning it off keeps what was recorded. That the switch is this device's alone is now said
  nowhere.
- **"Open the Settings app" may find nothing to change.** The app's page there has the two switches
  that can hold a sync back, Cellular Data and Background App Refresh. A sync that is only slow is
  helped by neither.
- **A "Try again" that works leaves the page.** Every screen is rebuilt on the store, so the app is
  on Today, with what was logged meanwhile.
- **On memory, the iCloud note and its button offer the same thing twice**: the note says to leave
  the app and come back, which is what the button does.
- **A mistake went with the old page.** The export's files are named when their row is drawn, and
  nothing drew it again on a later day, so a page left up could share a file under an earlier
  date. The row is now drawn again when the page comes up, when the app comes back to it, and when
  the day changes.
- No schema change, no CloudKit step, no new entitlement, and every setting keeps its stored value.

## Verification

- **Tier 2.** No test reaches the views, so `SettingsPageTests` and `StoreSessionTests` read their
  sources: each state with its button and no other, what is asked for again and when, plain glass,
  and choices that become rows. Twenty-nine faults planted one at a time in a scratch copy each
  failed them.
- **Tier 3**, on throwaway iPhone 17 Pro simulators on iOS 26.5 and 27.2: every line within a point
  of the approved board in light, but for a Health note that 1.9 had made a line longer; the same
  in dark, switched while the page was up, and at the largest text, where each row with a check is
  a point taller on 27.2. Secondary words measured 3.44 to 3.48:1 in light and 6.36 to 6.37:1 in
  dark. Every control was pressed. Health was set up, refused, granted in the Settings app and
  read again on the way back. A scratch copy that steps through the six iCloud states changed the
  row at each with the page up, and one whose export date began three days behind shared a file
  named for today. With the store file damaged, "Try again" failed and said so, and with it
  repaired landed on Today with the drink logged meanwhile saved.
- On an iPad Air in portrait the page is one centred column, 600 points wide.
- **Tier 4,** the owner, on a build of the branch on their phone, 2026-12-31: *"Works, merge it."*
  The report names no single item, so where "Grant Health access" lands there is not recorded.
- **Not seen:** VoiceOver, an iPad in landscape, the open iPhone Duo, the export's name after a real
  midnight, and "Try again" after a real failure to open.

## How to reopen

- **The tip jar's place** is a test, and ADR-0012's note says how it can be read.
- If iOS gives apps a public way to open their own Health permissions, "Grant Health access" goes
  there and its note loses its directions.
- If readers report pressing "Open the Settings app" and finding nothing, take the button off that
  state rather than explain more under it.
- If someone expects Track spending on one device to turn it on for another, the sentence that said
  otherwise comes back.
