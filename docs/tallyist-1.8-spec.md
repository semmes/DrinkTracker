# Tallyist 1.8 — feature spec

Opened 2026-12-13 with spending's Phase 2, the first change after 1.7 was archived. Same
shape as the 1.7 spec: the project constraints and the App Review claims are hard rules,
each feature states what it adds and what it must not become, and a claims table, added at
release, is the record of what was said to Apple and why it stays true.

**1.7 is live** (2026-12-14, build 1.7 (1), archived from 92ba3e4; CLAUDE.md, the bullet
"1.7 is approved and live…"). `MARKETING_VERSION` is 1.8 on main from this PR's first
commit. A fix that must ship as a 1.7.1 is cut from 92ba3e4, not from `main`, and says so.

**Live since 2026-12-25** (01:08 UTC on the 26th, the iTunes lookup API, read on 2026-12-31).

**Submitted for review (2026-12-17).** Build 1.8 (2), archived from the main checkout at
878d32c, `main` at the time, with Xcode 27.2 (CLAUDE.md, the bullet "1.8 is submitted for
review…"). Every binary's sources are the main checkout's, and the app carries spending,
the Trends tiles and outlined bar, and the day sheet's swipes. A 1.8 (1) uploaded 16
minutes earlier from an old worktree, without the swipes, is in App Store Connect but not
submitted. A fix 1.8 needs from here is cut from 878d32c, not from `main`.

**Going back from 1.8 is not clean** (the Phase 2 review): a 1.7 build cannot open a store
that a 1.8 build has migrated, and falls to its in-memory rung until it is updated again.
So test a 1.7 fix on a device or simulator that has never run a 1.8 build, or delete the
app first, and tell a TestFlight tester not to go back to the App Store build over a 1.8
beta.

**The archive rule** (learned from 1.6): 1.8's build comes from a checkout up to date with
`origin/main`, at or after the bump, made with Xcode 27.1 or later (ADR-0065), or from
Xcode Cloud's build of `main` once its workflow uses that Xcode. 1.8 adds a second reason:
the day sheet's swipes (#221, #222) compile only with the Xcode 27 SDK
(`#if compiler(>=6.4)` in `RowSwipes.swift`), and an older Xcode builds without them and
without a warning.

## Project constraints

Unchanged from `docs/tallyist-1.2-spec.md` ("Project constraints" and "Stop conditions"),
and restated platform-neutrally in the product contract (`contract/constraints.md`): no
account, no servers, no goals, streaks, scores, or advice, no user data shared between
users, no consumption guidelines, report never instruct, every new behavioural surface
optional and off or neutral.

## Already on this train

Merged after the commit 1.7 (1) was archived from:

| Change | Record |
|---|---|
| A week or month that ends in a new Japanese era keeps its length | #201; CLAUDE.md, the bullet "A period that ends in a new Japanese era…" |
| The calendar's months and years keep their era under the Japanese calendar | #211; ADR-0064's note of 2026-12-14 |
| The contract at 3.2.0, and the domain suite runs its cases | #212 |
| The support page's spending question sits with the other how-to questions | #213 |
| Settings: statuses read as statuses, and Apple Health can be set up in place | #214 |
| The calendar month drops the line that explained its spending figure | #216; CLAUDE.md, the bullet "The calendar month stops explaining its figure…" |
| The contract at 3.2.1 | #217 |
| Settings: the owner's copy edits, "Country" for "Standard drink size" and "Export log as CSV" | #218; CLAUDE.md, the bullet "The Settings copy edits…" |
| The Lock Screen widget's gallery text, and the Home Screen widget's timeline lines collapse repeats | #219; CLAUDE.md, the bullet "Small fixes, and the Lock Screen's gallery text…" |
| The day sheet's spending rows swipe to Remove and Edit, with Undo, as Today's drink rows do | #221; CLAUDE.md, the bullet "The day sheet's spending rows swipe…"; the spending plan's Phase 3 note of 2026-12-17 |
| The day sheet's own drinks swipe as Today's do, a Health import never | #222; CLAUDE.md, the bullet "The day sheet's drink rows swipe too…"; ADR-0013's amendment of 2026-12-17 |

The first changes no figure a reader can reach before the next era change. The calendar
fix changes what a reader on the Japanese calendar sees (the right months, and the year by
its era's name), and the Settings change adds one button; either fits a generic line in
What's New. #199, #200, #212 and #217 change nothing a reader sees, and #213 is the website's.
#216 changes a spending surface, which no released build has, so What's New for spending
covers it, and so does the day sheet's spending swipe (#221). #219's gallery text is shown only in the Lock Screen's widget gallery, and its timeline
lines only in Diagnostics; neither needs a line.
#218 rewords Settings' footnotes and two of its labels, which a generic line covers too.
The day sheet's drink swipe adds a gesture to a screen 1.7 already has, beside the ways it
already had to remove a drink, so a generic line covers it as well.

## Feature A: spending

The whole of it is `docs/tallyist-spending-plan.md`, with ADR-0066, ADR-0067 and ADR-0068.
The owner decided on 2026-12-13 to build it and to ship it in 1.8, after 1.7.

- **Phase 1**, the domain, is in 1.7's build as code nothing calls.
- **Phase 2**, schema version 3 and the repository, opens this train. A reader still sees
  nothing: no screen, no string and no setting.
- **Phase 3**, the surfaces, behind "Track spending", off by default and per device, with
  the export's second file: merged as 715525a after the CloudKit deploy (2026-12-14).
- **Phase 4**, the release text: the privacy policy's three copies, the support page,
  What's New and the reviewer notes, merged as 8ff4624 (#206). A line in the App Store
  description is the owner's, if they want one (the listing's "For 1.8 specifically").

**The CloudKit step, the owner's** (CLAUDE.md, "A schema change is also a CloudKit step"):
the owner deploys the schema to Production before the first TestFlight build that can save
a spending entry, which is Phase 3's, and before the App Store build. Check Development's
`CD_SpendingEntry` first, as the plan's Phase 2 note says: it has one field from Phase 0's
probe that no build writes. *(Done 2026-12-14, at the owner's word: `CD_spentOn` deleted from
Development, then the record type, its 21 indexes and three security roles deployed to
Production, which holds the eight fields the app writes. Phase 3 merged after it, as
715525a.)*

**What it must not become** (ADR-0066): a budget, a limit or a target; money saved; a cost
per drink; a colour; a figure on a share image; anything on Today's count, the watch, the
widgets, the complications, the Lock Screen, the control, Siri or App Shortcuts; a zero
where nothing was recorded.

## Feature B: Trends charts drinks or spending, and outlines the bar in progress

ADR-0069, the owner's option D of 2026-12-16, merged on 2026-12-17 at the owner's word
after their phone test (#220), so it ships in 1.8.

- **With Track spending on**, two tiles stand where the chart card's header was, standard
  drinks and spending, and the one picked is what the chart draws. Reading a bar fills both
  with its period. Spending's average is a sentence under the chart, the mean of the finished
  bars with something recorded, never a line. The first stat card goes, the drinks tile
  carrying the total; the spending card below keeps the currencies and the Out/Home split.
- **For everyone, spending on or off**, the bar still in progress, today's, this week's or
  this month's, is outlined over a light fill and keyed under the chart; finished bars are
  filled (ADR-0028's sixth amendment).
- **Switching the tiles** changes the bars' colour at once and eases each bar up or down to
  its new height, the outlined one with it; under Reduce Motion it is instant (ADR-0069's
  amendment of 2026-12-17, after the owner's phone test).

**What it must not become:** a comparison between the two tiles, a line across money, a
colour on an amount, or a zero where nothing was recorded (ADR-0066, ADR-0069).

## App Review consistency

The 1.7 spec's claims hold, with spending's added. Drafted 2026-12-13 with Phase 4's text,
for the owner's review; each claim, where it is said, and where it is true:

| Claim | Said in | True because |
|---|---|---|
| Spending is off by default, and off the app is exactly as before | Reviewer notes; the policy ("if you turn on Track spending") | `AppSettings.tracksSpending` defaults to false; with it off, Phase 3's renders are pixel-identical to Phase 2's build (the plan's Phase 3 note). Feature B's outlined bar is for everyone, and the notes list it on its own (item 2) |
| Trends shows standard drinks or spending on one chart, picked by two tiles | Reviewer notes; What's New | ADR-0069: `TrendTile`, `TrendsView.tiles`, shown only while `tracksSpending` is on; with it off the chart card is the one that shipped |
| Spending's average is a sentence, the mean of the finished bars with something recorded | Reviewer notes | `SpendingFold.average`, pinned by `TrendSeriesTests`: the bar in progress and empty bars are not in it, and under two bars there is none; never drawn as a line (ADR-0066's note of 2026-12-16) |
| The bar still in progress is outlined until its period ends, for everyone | Reviewer notes; What's New | `TrendSummary.inProgressStart`, the chart's last bar, pinned by `TrendSeriesTests`; ADR-0028's sixth amendment; rendered with spending off against main's build, every other row identical |
| An entry is an amount, its currency, the day, Out or Home if chosen, and when it was entered | The policy's "What Tallyist stores" | `SpendingEntry`'s seven stored properties (`Shared/DrinkEntry.swift`), pinned by `SchemaMigrationTests` |
| No note, no location, no receipt photo | Reviewer notes | The model has no such field; Out and Home are the reader's word, never inferred (ADR-0068) |
| Never a budget, money saved, or a cost per drink; no colour or comparison on an amount | Reviewer notes | ADR-0066; no figure is computed against a target or another period; the bars take `secondaryInk`, and the calendar's figures sit on a plate of the page's ground in the label's ink |
| An amount is in the device's currency unless another is picked for that entry | Reviewer notes; the support page | A new entry starts in `SpendingDefaults.newEntryCurrencyCode`; a pick in `CurrencyPicker` sets that sheet's state only, and nothing stores it (ADR-0067's amendment of 2026-12-14) |
| Currencies are never converted or added together, so no network | Reviewer notes; the support page | `SpendingSummary.totals` is per currency (ADR-0067), and the calendar's figure shows one currency's sum with "+" for another, never added in; the app has no networking code of its own |
| The calendar's month shows each day's amount under its date | Reviewer notes; the support page; What's New | `IntensityCell`'s figure from `CalendarDaySpending`, while Track spending is on; nothing under a day with none (ADR-0067's note of 2026-12-14) |
| Stored on the device and in the reader's own private iCloud, like the drink log | Reviewer notes; the policy | Spending entries live in the same store, mirrored by the same container |
| The export carries spending as a second CSV file | The policy; the support page; Settings' footnote | `SpendingExport` and `LogExportFile`'s spending kind (`Settings/LogExportFile.swift`) |

**App Privacy stays Data Not Collected.** Spending is user content kept on the device and
in the reader's own private iCloud database. The developer receives nothing: there is no
server, no analytics and no network request of the app's own, so nothing about it is
"collected" in Apple's sense, any more than the drink log is.
