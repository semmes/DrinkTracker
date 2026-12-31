# Tallyist 1.9 — feature spec

Opened 2026-12-21 with the first fixes from a review of the whole repository. Same shape as
the 1.8 spec: the project constraints and the App Review claims are hard rules, each feature
states what it adds and what it must not become, and a claims table, added at release, is the
record of what was said to Apple and why it stays true.

**1.8 is live** (2026-12-25, build 1.8 (2), archived from 878d32c). `MARKETING_VERSION` is 1.9
on main from this train's first commit. A fix that must ship as a 1.8.1 is cut from 878d32c,
not from `main`, and says so.

**The archive rule** is 1.8's: a checkout up to date with `origin/main`, Xcode 27.1 or later
(ADR-0065; the day sheet's swipes need the Xcode 27 SDK), and the archive's source paths read
before it is uploaded.

## Project constraints

Unchanged from `docs/tallyist-1.2-spec.md` ("Project constraints" and "Stop conditions"),
and restated platform-neutrally in the product contract (`contract/constraints.md`).

## The review's fixes

A review of the whole repository at 75e14b9 listed 23 findings, made in a session with no
Xcode. Each was confirmed in the code before it was changed. The numbers are the review's.

| Item | What changes for a reader | Record |
|---|---|---|
| 1 | While the store cannot be opened, logging writes nothing to Apple Health | ADR-0004's 2026-12-21 amendment |
| 2 | While it cannot be opened, nothing other apps recorded in Health is taken in and lost | The same |
| 3 | The app asks for its store again when it comes to the front, keeps what was logged meanwhile, and Today says when nothing is being saved. The watch asks again too | The same |
| 4 | In a zone whose clocks change at midnight, the day of the change no longer takes in the first hour of the next, so its − cannot remove the next day's drink | `DayBounds` in the core package, with its tests |
| 9 | The exported CSV and both export files' names carry Gregorian dates on a device set to the Buddhist or Japanese calendar | ADR-0015's 2026-12-21 amendment |
| 14 | A no-alcohol record on a day that also has drinks is left out of the export, and the watch no longer draws it under a count | The same; `WatchCounterSourceTests` |
| 6 | A drink that two devices both took in from Health counts once. Whichever device notices first removes the copy, and both keep the same one | ADR-0014's 2026-12-22 amendment |
| 10 | Two devices that both save a drink to Health leave one sample there, once both run 1.9. Edits that follow each other closely no longer lose the drink from Health | ADR-0004's second 2026-12-22 amendment |
| 11 | With Tallyist not allowed to read Health, editing, removing or undoing a drink that came from another app no longer adds a second one to Health | ADR-0016's 2026-12-22 amendment |
| 11, as the owner asked for it | A drink deleted in the Health app leaves Tallyist the next time it opens. Deleting drinks from more than 14 days there at once, or from more than three with none of Tallyist's left, leaves the log as it is. The policy, the support page and Settings say so | ADR-0071; copy review, 2026-12-22 |
| 19 | Taking in years of another app's drinks no longer freezes Today | ADR-0014's 2026-12-22 amendment |
| 12 | A day recorded as no alcohol stays recorded, on its own date, after a flight or a move to another time zone. Before, every one of them was blank until its reader flew home | ADR-0070 |
| 7 | At midnight the widgets and the watch's complication start the new day at once, instead of showing yesterday's count until the system redraws them | ADR-0047's 2026-12-22 amendment |
| 8 | Recording no alcohol by voice shows on the Lock Screen straight away | ADR-0019's and ADR-0047's 2026-12-22 amendments |
| 5 | A custom size can be typed in Arabic, Persian or Hindi digits. With the field empty, at 0 or holding anything that is not a size, the drink cannot be logged at the size before it | `CustomSize` in the core package, with its tests; design system, the sheet |
| 16 | At the largest text on a small iPhone, each step of the introduction scrolls and keeps its button on screen. None had one there | Design system, §7 and onboarding |
| 17 | VoiceOver can change a drink's strength, half a percent at a time | Design system, the sheet |
| 18 | VoiceOver can open the watch's type picker, by an action on the counter named "Add drink type" | Design system, §9; copy review, 2026-12-22 |
| 13 | A drag across the calendar that is interrupted, by a call or a swipe home, leaves no bar behind with buttons that do nothing | `DaySelection` in the core package, with its tests; design system, the selection action bar |
| 20 | Dragging across the calendar keeps up with the finger on a long log | `CalendarSourceTests` |

Items 6 and 10 are for two devices on one iCloud account, and have not been tried on two. Nor has
11's round trip.

**When 1.9 is live:** the support page's "From version 1.9, " comes out, and the word after it takes
its capital.

Found on the way, and fixed with them:

- On iOS 26, a change that could not be saved could not be made again straight away, and a
  drink recorded in another app could be passed over for good (ADR-0004's first 2026-12-22
  amendment).
- A drink logged while the store could not be opened could reach iCloud, and then count twice once
  the store was back; and settings read before the phone was first unlocked stayed at their
  defaults until the app was started again (ADR-0004's 2026-12-21 amendment).
- Of two entries for one drink from Health, one of which the reader had described on another
  device, both could go (ADR-0014's 2026-12-22 amendment).
- A removal or an edit that Health would not take was never tried again, and Health could be left
  without a drink that another device was editing at the same moment (ADR-0071).
- A drink logged on the watch and then edited on the iPhone could go back to what it was, on both,
  when an iPad was opened before iCloud had told it of the edit. It can still where iCloud takes more
  than fifteen seconds, or there is no connection (ADR-0071).
- With item 1 done, Settings still showed a tick and "Saving to Health" while the store could not be
  opened and nothing went there. It says "Not saving to Health" now, and no Health note says there
  that the log is kept in the app. Its iCloud note tells the reader to leave the app and come back,
  which keeps what was logged, where it said to restart it, which loses it (ADR-0004's 2026-12-29
  note; copy review, 2026-12-29).
- The watch complication kept a sitting's dots past midnight until the system redrew it
  (ADR-0047's 2026-12-22 amendment).
- The icons on the introduction's privacy step ran into its words at large text sizes.

Five change nothing a reader sees:

- **The arithmetic for heart rate around a first drink, and the read behind it** (ADR-0073). Nothing
  calls either, and a test keeps it so, so 1.9 reads no new Health data and says nothing about it.
  The card comes after 1.9, in a release of its own.

- **The contract at 3.6.0**, from 3.2.1. The core suite runs its new cases: spending's average
  (3.5.0), the stamp a drink logged onto a past day takes, and both export files (3.3.0). The
  average's rounding moved from Trends' view to the core (`SpendingAverage.shown(digits:)`), so
  the cases run through the code that prints it.

- **15 and 22, `scripts/sync-main.sh`.** `contract/` follows a new pin, and one that had not
  followed no longer stops every later run. One that could not be fetched is tried again on
  every pass. A commit's subject reaches the notification as an argument, where a crafted one
  could run code. `scripts/test-sync-main.sh` runs the script in scratch repositories, and CI
  runs that.
- **23, `ci.yml`.** No checkout leaves its token in git's config for the packages the jobs
  build, and the workflow's own token may only read. A CI step counts the checkouts.

**21 changes nothing.** The Home Screen widget may show its count on a locked phone, in Today
View or StandBy. The owner meant it to (ADR-0045's 2026-12-22 note).

## Settings in cards, with a button for each thing wrong

The owner's design, chosen and edited on a canvas on 2026-12-29 and built on 2026-12-31 (ADR-0072).

| What changes for a reader | Record |
|---|---|
| Settings is six headed groups of the cards Trends and the calendar use. It was eleven headings over nineteen tiles | ADR-0072; design system, the Settings page row |
| "Buy me a drink" is first on the page, as a test of whether more people tip | ADR-0012's note of 2026-12-29 |
| With Health refused, or iCloud not syncing, a button under the words goes to the Settings app. With the app's storage out of reach, one tries it again | ADR-0072; ADR-0004's note of 2026-12-31 |
| The iCloud line changes as the account and each sync do, with the page up | ADR-0004's note of 2026-12-31 |
| The export's files are named for the day they are shared on, however long the page has been up | ADR-0015's note of 2026-12-31 |
| At the largest text sizes "Compare with" is rows with a check, as the page's other two choices were | ADR-0072 |

**What it must not become.** The tip row is a row: no badge, count or reminder on it, and nothing
elsewhere in the app that points at it (ADR-0012). A button is drawn only under something that is
wrong and that a press can help.

No schema change, no CloudKit step, and no new permission, entitlement or data type. The privacy
policy loses the name of a heading that is gone, and takes a new date.
