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
| 11, as the owner asked for it | A drink deleted in the Health app leaves Tallyist the next time it opens. Deleting drinks from more than 14 days there at once, or from more than three with none of Tallyist's left, leaves the log as it is. The policy and the support page say so, and Settings that deleting one there removes it | ADR-0071; copy review, 2026-12-22 |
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

**When 1.9 is live:** "From version 1.9, " comes out of the support page, once under "Can I save a month
or a year to Photos on my iPhone or iPad?", once under "How do I delete my data?" and twice under "What is Apple Health on
Trends?", and the word after each takes its capital.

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

Four change nothing a reader sees:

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

The new page changes no schema and needs no CloudKit step, permission, entitlement or data type of its
own. The privacy policy loses the name of a heading that is gone, and takes a new date.

## Heart rate around a first drink

Two rows more on Trends' card of Health figures (ADR-0073; the plan is
`docs/tallyist-daytime-watch-plan.md`). They were to have a release of their own after 1.9. The owner
tried the card on their phone and put it in this one on 2026-12-31: *"Merge the card, I tried it out and
it looks great. Let's put this in as part of 1.9 and include it with the Settings update."*

| What changes for a reader | Record |
|---|---|
| With a new switch on, Trends shows their average heart rate while still in the two hours before a day's first drink and in the three after it, each beside the same hours on days recorded as no alcohol. The hours are whole clock hours, from the hour mark nearest that drink. It shows at Month with 7 days in each column, at Quarter and Year with 14, and never at Week | ADR-0073 |
| The switch is "Heart rate around your first drink", the last of the "Apple Watch features" in Settings. It is off for everybody, those with the other four on included, and asks for heart rate alone | ADR-0051's note of 2026-12-31 |
| The card, and the offer that asks once, are headed "From Apple Watch or wearable device". It was "From Apple Health" | ADR-0050's amendment of 2026-12-31 |
| Readings typed into Health by hand no longer count in resting heart rate, sleep or heart rate variability. A night with any sleep typed in is left out whole, so somebody who types in every night loses the Sleep row | ADR-0049's amendment of 2026-12-31 |
| Where iOS 27 shares every kind on the card only from a day inside the range on, the line under it says "since" that day in place of the range | ADR-0073, "The card" |
| The card appears as soon as Apple's sheet is answered, whichever range was pressed meanwhile. Leaving Trends first no longer brings the sheet up over another tab | ADR-0051's note of 2026-12-31 |

**What it must not become.** No figure for how far apart two numbers are, and none for before against
after. No chart of an evening, no reading as it happens, no notification, and nothing on the watch.
Nothing read for it is stored, synced, exported, shared or sent.

It changes no schema and needs no CloudKit step or entitlement. It does need a new permission, to read
heart rate, which the privacy policy and the text on Apple's sheet both name.

## Saving a month or a year to Photos

The owner asked for it on 2027-01-01, for this release: *"I see that I can save it to Files but not
seeing an option to save it to Photos."* (ADR-0074)

| What changes for a reader | Record |
|---|---|
| When they share a month, a year or a year in review, the share sheet has Save Image, iOS's own action, which puts the picture in Photos. iOS asks for access the first time, and takes the action away after a no | ADR-0074 |

**What it must not become.** Nothing in the app looks at anybody's photos, and nothing suggests saving or
sharing a picture (ADR-0027).

It changes no schema and needs no CloudKit step or entitlement. It does need a new permission, to add to
Photos, which the privacy policy and the text in iOS's question both explain.

## The year in review's legend

The owner asked for it the same day, on the picture of 2026: *"Could we just add a legend at the bottom.
Something like -- Average drinks per month, 47. Instead of that?"*

| What changes for a reader | Record |
|---|---|
| The year in review has no caption over its chart. A legend under it shows a piece of the dashed line and says "Average standard drinks per month, 47", or units in the UK | ADR-0029, amended 2027-01-01 |

## App Review consistency

The 1.8 spec's claims hold, with 1.9's added. Drafted 2026-12-31 with the release text, for the owner's
review; each claim, where it is said, and where it is true:

| Claim | Said in | True because |
|---|---|---|
| Heart rate around a first drink is off by default, for everybody, and one switch turns it on | Reviewer notes; What's New; the policy; the support page | `AppSettings.showsHeartRateAroundFirstDrink` is false until the switch sets it and takes nothing from the other four, pinned by `AppSettingsTests`. The offer on Trends doesn't name it or turn it on (`HeartRateSourceTests`) |
| That switch asks for heart rate and nothing else | Reviewer notes | `HealthKitService.requestHeartRateAuthorization` names one type, and no other request names it (`HeartRateSourceTests`). Seen on a simulator: Apple's sheet listed Heart Rate alone |
| It is an average, in the two hours before a day's first drink and in the three after, each beside the same clock hours on days recorded as no alcohol | Reviewer notes; What's New; the support page. The policy says "the hours around each day's first drink" | `HealthPairing.firstDrinkFigures` and the plan's ten rules, each pinned by `HeartRateAroundFirstDrinkTests` |
| Only readings taken while still count | Reviewer notes; the support page; the card's note | The figures come from the readings Health marks so (rule 3, pinned; `HealthKitService.hourlyHeartRate`). Apple Watch adds the mark. The support page says that another wearable's app may not |
| It shows at Month, Quarter and Year with 7, 14 and 14 days in each column, and never at Week | Reviewer notes; the support page. What's New and the switch's caption name the three ranges | `FirstDrinkDays.minimumDays(at:)`, pinned |
| No difference is computed, before is never set against after, and no figure is coloured, signed or ranked | Reviewer notes | `FirstDrinkFigures` stores the two rows and nothing else, pinned by a test. `FirstDrinkRows` draws them in the overnight rows' own style, both columns alike (ADR-0050, ADR-0073) |
| Today and last night are never included | Reviewer notes | `HealthPairing.readWindow` ends before the day holding now, and a day counts once the day after it has ended (`nights(completeBy:)`): rule 10, pinned |
| It is read on the device for one render, and never saved, synced, exported, written to Health or sent | Reviewer notes; the policy; the support page; the note under the switches | The figures live in `HealthPairingModel`, which the view owns. The only thing a read leaves behind is a line for Diagnostics: a name, a number of days, a duration, the process, and a date and a time (`Diagnostics.recordHealthPairingRead`) |
| Tallyist reads five kinds of Health data beside alcohol, and no other | The policy, which lists them; Apple's permission text, which names them | Every HealthKit type in the app is in `HealthKitService.swift`: alcohol, the four overnight types, and heart rate. No watch target or widget imports HealthKit |
| No reading typed into Health by hand is in an average on that card | What's New; reviewer notes; the support page | `HealthKitService.notTypedIn` is in the one query the averages share, and `SleepSample.isTypedIn` leaves the night out. Only a watch can write wrist temperature (ADR-0049's amendment, with what was checked) |
| A drink deleted in the Health app leaves Tallyist | What's New; reviewer notes; the policy; the support page; Settings | `DrinkStore.followDeletions` and `HealthDeletions`, pinned by `HealthDeletionsTests`. ADR-0071 has the exceptions, and the policy and the support page give the two that matter to a reader: Tallyist can no longer save to Health, or Health was cleared |
| Settings has a button for each thing it reports wrong with Health, iCloud or storage that a press can help. It opens iOS Settings, except that it shows Apple's sheet when Health was never set up and tries again when the storage didn't open | Reviewer notes, but for the storage; What's New, for the two likeliest | ADR-0072's table, pinned by `SettingsPageTests` |
| Days recorded as no alcohol stay on their dates in another time zone | What's New | ADR-0070, pinned by `MarkerDayTests`. Not so for a record made in the Line Islands, Midway, Niue or Pago Pago and read elsewhere, which What's New leaves out as too rare |
| Save Image puts a picture of a month or a year in Photos | What's New; reviewer notes; the support page | iOS's own action, in the sheet `ShareLink` opens. Seen on simulators of iOS 26.5, iOS 27.2 and iPadOS 27.2: each of the four pictures was saved (ADR-0074) |
| iOS asks the first time a picture is saved, and not before | Reviewer notes; the policy; the support page | The question is the system's. Seen on the same three: one question for four saves |
| Tallyist can add to the photo library and can't see it | iOS's question, in the app's words; reviewer notes; the policy; the support page | `NSPhotoLibraryAddUsageDescription` is the only Photos key and nothing in the app calls Photos, pinned by `PhotosAccessTests`. Apple describes the access as one where "the app may only add to the user's photo library" (`PHAccessLevel.addOnly`) |
| No other new permission, and no new entitlement, background mode, third-party code, account or server | Reviewer notes | Between 1.8's archive commit (878d32c) and this, no entitlements file, privacy manifest, Info.plist, package file or StoreKit file differs. The project file differs in the version number and the two permission texts alone, one reworded for heart rate and one new for Photos |

**App Privacy stays Data Not Collected.** Heart rate is read on the device, drawn, and let go. The
developer receives nothing, so nothing about it is "collected" in Apple's sense, any more than the four
overnight figures are (`docs/tallyist-1.4-spec.md`, "App Privacy", has the reasoning and Apple's
definition).
