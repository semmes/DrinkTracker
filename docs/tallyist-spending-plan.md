# Recording what drinking costs: decision plan

Companion to `docs/PRD.md` (the refusals and the ten invariants), `docs/tallyist-1.2-spec.md`
(the constraints), `docs/tallyist-trends-alignment-plan.md` and ADR-0058 (the window every
figure on Trends now follows), and `docs/tallyist-lock-screen-plan.md` and
`docs/tallyist-health-pairing-plan.md`, whose method this plan copies: decisions first, a
research phase before any code, one phase per session. Read "Where this came from",
"Decisions this plan needs" and "Rules that survive" in every session, then take one phase.

Written 2026-12-07 against `main` at 8b8c2e7 (PR #172, 1.5 live), in a local session with
no build run and no simulator touched. Everything here was read from this repository.
Apple's documentation was not read for this plan; every platform claim it depends on is a
Phase 0 item, and "What I could not verify" lists them.

**Status:** accepted on 2026-12-13, when the owner decided to build it (decision 0, the
dated block under "Decisions this plan needs"), and Phase 1 is built: the domain, ADR-0066
to ADR-0068 and the contract's draft (the done-note under Phase 1). Phase 2, the schema
and the repository, is built and opened 1.8 (the done-note under Phase 2). Phase 3, the
surfaces, merged as 715525a after the CloudKit deploy of 2026-12-14, with Phase 4's export,
and Phase 4's release text merged as 8ff4624 (#206). **1.8 was submitted for review on
2026-12-17** as build 1.8 (2), from 878d32c (`docs/tallyist-1.8-spec.md`), and went live on
2026-12-25; the TestFlight
pass on Production was not reported, and the App Store description's line is the owner's
if they want one (the done-notes under Phases 3 and 4). This plan existed to decide *whether* to build the feature as much as how. The owner answered all twelve decisions below on
2026-12-10, nine as recommended (the dated block at the end of that section, which also
corrects what has gone stale since this plan was written). By decision 0 the next step is
the owner's: Phase 0's first item, the requester's answers and any other evidence of
demand. Those answers decide whether the rest of Phase 0 runs, and Phase 0's findings
whether Phase 1 ever starts. **The requester answered on 2026-12-13**
(`docs/spending-phase-0-findings.md`, item 1): not a budget, so the plan stays open; the
totals month to month and year to year, with a chart of the months; and an approximate
amount, in steps of $5 or so, put in when they log drinks. The owner asked the same day to
pick spending up for 1.7, so Phase 0's items 2 to 6 are next. Item 6, the design, was drawn
the same day and the owner made their picks, approving concept B, glyphs with captions,
for Today's two adds (the findings, item 6). Item 5, the migration, ran that evening: every
shipped store opens under a V3 with a spending model, and a widget that opens the upgraded
store first leaves it as the app would. Item 4's simulator part ran the same evening: the
amount field must be plain text that the app parses itself, because SwiftUI's own currency
field saved 12.50 as 1,250 in three regions, in Egypt from the system keypad's own keys.
Item 2 ran that night on the owner's iPhone and watch, after simulators could not sign in
to iCloud: today's watch app kept syncing both ways when spending records arrived, and the
amount reaches iCloud as an exact 64-bit integer. Every Phase 0 item then had an answer,
and the owner took decision 0 the same day: build it.

---

## Where this came from

One user asked the owner for a way to track how much money they spend on alcohol. The
owner wants to explore it without giving up the thing the app is built around, in their
words: *"I also don't want to remove the simplicity of logging a drink."* They put four
questions to themselves, answered from the record below:

1. Set against a weekly or monthly budget, or no budget, just actual spend?
2. Logged with drinks, afterwards in the calendar, or both?
3. Included in the calendar, and in the month and year share images?
4. With a location, such as bar or home, to compare spend at bars with spend at home?

One request is not demand. Phase 0's first item is to find out what the requester would
do with the number, and whether anyone else has asked.

---

## What this is, in one paragraph

If it is built as the owner decided on 2026-12-10: an optional record of what the reader
spent on alcohol, entered as amounts on a day, separate from the drinks themselves, each
with an optional tag for where it was spent. It is shown as a total on Trends and as
entries in the calendar's day sheet and in History, behind a Settings switch that starts
off. It never touches the counter, ＋, −, the drink sheet, the widgets, the watch, the
complications, the Lock Screen or Apple Health, so logging a drink stays exactly as it is
today; with the switch on, Today gains one "Add spending" link under "Add specific".
There is no budget, no GPS, no "money saved", no currency conversion and no spending
figure on a share image. The single largest piece of work is a schema change, and the
single largest open question is now demand: what the requester would do with the number,
and whether anyone else has asked (decision 0).

---

## Why it might fit, and why it might not

**For it.** The north star is "an accurate answer to *how much am I actually drinking*"
(PRD §1), and money is a second, factual measure of the same habit. An amount the reader
typed is countable and reportable in the house voice (invariant 8). It stays on the
device and in the reader's own iCloud, so "Data Not Collected" stays true. A Settings
switch that starts off keeps it out of the way of everyone who never asked
(`docs/tallyist-1.2-spec.md`, "Default rule: every new behavioral surface ships optional
and off, or neutral").

**Against it, or where it goes wrong.**

- **Friction is the app's enemy.** "Friction produces under-logging, and under-logging
  makes the answer a lie" (PRD §1). A money field anywhere on the path to logging a drink
  is a tax on the most common action in the app (invariant 2's failure mode).
- **A budget is a target.** "No goals, no targets" is the PRD's second refusal, the App
  Store description says "No goals, no streaks, no lectures, no judgement", and every
  release's reviewer notes restate the 1.0 App Review claim of no goals.
- **Money invites framings the app refuses.** "Money saved" is the headline figure of
  most sobriety apps, and it is a celebration of a counterfactual (see "Rules that
  survive"). "Over budget" is a warning. "That's four dinners" is a judgment.
- **It widens what Tallyist is.** Spending is adjacent to the north star, not part of it.
  Every adjacent feature is a little more to explain on the product page, in onboarding
  and in support, and a little more for Android to match.
- **It is a schema change.** A new model or attribute means a schema version 3, new
  migration fixtures, a CloudKit Production deploy before the next TestFlight build, and
  a question about what builds already in users' hands do with records they do not
  understand (ADR-0022's lesson). That is most of the cost, whatever the UI.

---

## The owner's four questions, answered from the record

1. **Budget: no, actual spend only,** unless the owner means to reopen a refusal. A
   budget is the "target" the PRD refuses by name, and it brings over-and-under framing,
   which is the "warning" the same table refuses. Reopening it would take an ADR, a
   rewritten App Store description, new reviewer notes and an answer to guideline 1.4.3.
   Decision 2.
2. **Where it is entered: never on the fast path.** Invariant 1 (one tap in the app, one
   from the widget) and invariant 2 (edit-after, not gate-before) decide most of this:
   no money question on ＋, −, the widget, the watch, the complications, or the widget's
   `LogDrinkIntent`, which must never gain a promptable parameter (CLAUDE.md, ADR-0019).
   Whether it is entered *with* a drink at all depends on decision 1. Decision 3.
3. **Calendar, yes on screen; share images, no.** ADR-0027's rule is that a share image
   carries only a figure the in-app calendar surface for that period already shows, from
   the same function, so showing spending in the calendar would make it *eligible* for
   the share cards. This plan recommends keeping it off them anyway: a dollar figure in a
   Messages bubble is a new kind of exposure, and nobody asked for it. Decisions 4 and 8.
4. **Location: not in a first version.** GPS means a new permission, a purpose string, a
   privacy-policy change and a synced history of where someone drinks, which is about the
   most sensitive thing the app could hold. A manual "Bar / Home / Other" tag needs no
   permission but is a second feature with its own design. Decision 5. *(The owner chose
   a manual tag for the first version on 2026-12-10, optional and never GPS: the answers
   under "Decisions this plan needs".)*

---

## Decisions this plan needs

Each is the owner's, each has a recommendation, and Phase 1 does not start until all of
them are answered, as a dated block under this heading.

0. **Whether to build it.** *Recommended: run Phase 0, then decide.* Phase 0 writes no
   product code. Its outputs are the requester's answers, whatever other evidence exists
   (support email, App Store reviews, Android feedback), and the platform facts that set
   the cost. If the requester's answer is "I want to stay under a budget", the honest
   outcome may be to decline, because that is the one version this app will not build.

1. **What one entered amount stands for.** This is the question the four above do not
   ask, and it decides almost everything else. Spending does not line up with drinks: a
   round bought for four, a tab with the tip on it, a case of beer bought on Sunday and
   drunk all week, a bottle bought on a day recorded as no alcohol, a drink someone else
   paid for. Two models:

   - **(a) Spending entries.** *Recommended.* A separate record: an amount, a currency, a
     date and time, an optional note. It stands for money that left the reader's pocket,
     which is how people actually know what they spent (the receipt or the tab). A round,
     a tab and a case are each one entry. A purchase on a no-alcohol day contradicts
     nothing. **It leaves the drink log untouched**: `DrinkEntry`, ＋, the seed rule
     (ADR-0023), the plus-mode pill, the widget, the watch, Health, bulk fill and the
     drink sheet do not change, so the simplicity the owner wants to keep is protected by
     the structure rather than by care. **The cost:** there is no "cost per drink", and a
     total cannot be split by drink type. A location tag (decision 5), if one ever comes,
     sits naturally on an entry.
   - **(b) A price on each drink.** Matches how the requester phrased it ("log it with
     drinks") and allows cost per drink and spend by type. **But every case above makes
     it wrong or awkward:** a round's price on one drink overstates that drink; a case
     bought for the week has no one drink to sit on; a free drink is $0 or unknown. And it
     reaches the fast path's neighbours: does ＋ copy the price when it repeats a
     described drink through the day template (right at a bar, wrong at home)? Does a
     Health import, which can never carry a price, count as unknown? Does bulk fill copy a
     price across a week? Older builds would also see priced rows they do not understand
     (Phase 0, item 2).

   If the owner picks (b), the architecture section's alternative applies and the plan's
   phases keep their shape.

2. **No budget.** *Recommended.* See question 1 above. The reopen path is an ADR that
   answers why a target is not a target, which no earlier ADR has managed (ADR-0006,
   "a summary, not a score").

3. **Where it is entered.** *Recommended, for model (a):* from the calendar's day sheet
   (`DayLogSheet`), which already covers today, and from History. **Not on Today**,
   because Today is the screen the owner is protecting; if the owner wants an "Add
   spending" link there, it appears only while the switch is on, under "Add specific",
   and the design phase draws it. **Never** on ＋, −, the widget, the watch, the
   complications, the Lock Screen (if `docs/tallyist-lock-screen-plan.md` is built), Siri
   or App Shortcuts, or bulk fill. *For model (b):* an optional field in
   `DrinkDetailSheet`, shown only while the switch is on, below the existing controls so
   it never pushes STRENGTH under the fold (the 2026-09-10 detent note in CLAUDE.md), and
   the same field on edit.

4. **Where it shows.** *Recommended:* Trends, one card for the range shown, titled with
   the range's own words and following ADR-0058's window, so a reader who starts
   recording mid-quarter reads "since Nov 3" rather than a quarter total that is really
   five weeks; the day sheet, as a section listing that day's entries; History, as rows.
   **Not** on Today's hero, the watch, the widgets, the complications, the Lock Screen,
   the share cards or the year in review. Whether the calendar's summary card gains a
   line is the design's to settle: it carries ADR-0006's four figures today, a fifth
   changes its shape, and showing it there makes it eligible for the share cards under
   ADR-0027 (decision 8 then keeps it off them).

5. **Location.** *Recommended: not in a first version.* If it comes later: a manual tag on
   a spending entry, two or three fixed choices, never GPS, never a venue name. Its own
   ADR, because "where" is a new kind of fact for this app.

6. **Currency.** *Recommended:* each entry stores its currency code; the entry sheet
   defaults to the device's currency; totals are shown per currency and **never
   converted**. Conversion needs exchange rates, and "the app contains no networking code
   of its own" (`docs/privacy-policy.md`, "No third-party services"). Unlike region,
   currency cannot be a display lens (invariant 3): a region re-expresses the same
   physical fact in another unit, but $9 has no offline re-expression in pounds. A reader
   who travels sees two totals, which is honest. How the amount is stored (integer minor
   units with the code, or a decimal) is Phase 0, item 3; never a `Double`. *(Item 3's
   local part, 2026-12-13: minor units, because SwiftData stores a `Decimal` as a double.)*

7. **The switch.** *Recommended:* Settings → "Track spending", off by default, a
   device-local flag read through `AppSettings`' `storedFlag`, as the three Comparisons
   switches are. Off hides every spending surface and every entry point; entries already
   recorded are kept, sync, and are included in the export (decision 9). Turning it on
   asks for nothing.

8. **Share images.** *Recommended: no spending figure on any share card or the year in
   review.* Nobody asked; a figure about money is more sensitive than a count; and the
   share cards were designed around ADR-0006's four figures. The reopen path is a
   per-share opt-in, decided in its own ADR.

9. **Export.** *Recommended:* spending entries are exported, as a second CSV file in the
   same share, not as rows in the drinks file. `LogExport.header` is machine-readable and
   never localized, and a new column or row kind changes what every existing reader of
   the file parses (ADR-0015). Phase 4 checks that a `ShareLink` of two files works on
   the devices the app supports.

10. **Android and the contract.** *Recommended:* the contract (`semmes/tallyist-product`,
    the `contract/` submodule) gets a draft PR in Phase 1 — the entity, the aggregation,
    the copy deck, vectors — merged at the owner's word, and Android chooses its own
    timing. Android is live and has no internet permission, so decision 6 holds there
    too.

11. **Which train.** *Recommended:* not the same train as any other schema change, so one
    TestFlight pass and one CloudKit deploy prove one thing. 1.5 is live and 1.6 opens by
    bumping `MARKETING_VERSION` in its first change (CLAUDE.md); whether spending or the
    Lock Screen widget (which needs no schema change) goes first is the owner's call.

### The owner's answers (2026-12-10)

Asked in a local session in four batches, each option with its cost stated. Nine as
recommended. Decision 0 starts narrower than the plan recommended, and decisions 3 and 5
go against it:

0. **Ask the requester first.** Phase 0's item 1, the requester's answers and any other
   evidence of demand, comes before everything else, because it costs only the owner's
   time. Items 2 to 6 need a session, the owner's devices and a design, so they run only
   if those answers justify them. If the answer is a budget, the plan closes.
1. **Spending entries**, model (a): a record of its own, separate from the drinks.
2. **No budget.**
3. **The day sheet and History, and a link on Today, against the recommendation.** An
   "Add spending" link under "Add specific", drawn only while the switch is on and
   designed in Phase 0, which opens the spending sheet for today. With the switch off,
   Today is unchanged. Never on ＋ or −, the widgets, the watch, the complications, the
   Lock Screen, the "Log a drink" control, Siri or App Shortcuts, or bulk fill.
4. **Trends, the day sheet and History.** One Trends card for the range picked, following
   its window, with the totals per currency, the entry count and the split by tag; the
   day's entries in the day sheet; rows in History. The design decides whether the
   calendar's Month and Year cards gain a line. Never on Today's count, the watch, the
   widgets, the complications or the Lock Screen.
5. **A manual location tag in the first version, against the recommendation.** Asked
   further, the owner made it **optional with no default**: a total never guesses where
   money was spent, and Trends shows untagged money as its own line. No default means none
   inferred either, from the time, the amount or anything else. Phase 0's design draws the
   labels (Bar / Home / Other, or Out / Home) once the requester has answered, and they go
   through the 1.4.3 review. Never GPS, a venue name or a map. It gets its own ADR,
   because "where" is a new kind of fact for this app, and the privacy policy's spending
   line names it.
6. **Currency per entry, never converted.**
7. **"Track spending", off by default, per device.** Off hides every spending surface and
   entry point, the Today link included.
8. **Never on a share image** or the year in review.
9. **A second CSV file** in the export, with the tag among its columns.
10. **The contract's draft PR in Phase 1**, merged at the owner's word. Android picks its
    own timing.
11. **1.7 or later.** Since this plan was written, 1.6 became the Lock Screen widget's
    train, with the calendar's Month | Year switch (ADR-0064), and its release text landed
    on 2026-12-10 (PR #185). Neither 1.6 feature changes the schema, so the plan's rule
    would have allowed spending on 1.6, but 1.6 would then wait for spending's four build
    phases.

The architecture, the phases, the testing table and the rough size below were brought into
line with these answers the same day.

**Also stale since 2026-12-07, corrected here:** the next free ADR number is 0065, not
0061, because 0061 to 0064 went to the Lock Screen widget, its −, its control and the
calendar's Month | Year switch (and 0065 went to iPhone Duo's layout the same night, so
0066 is next); take whichever numbers are free when Phase 1 writes its
three ADRs. The Lock Screen widget and the "Log a drink" control are built (ADR-0061 to
ADR-0063), so decision 3's "if it is built" no longer applies, and the control joins the
surfaces spending never touches. The calendar's summary card is now two, the Month page's
and the Year page's, and its "Last 30 days | Month shown" picker is gone (ADR-0064). The
contract is at 3.0.0.

### Decision 0 (2026-12-13)

**Build it.** Asked after Phase 0's last item, the owner said: *"Let's go ahead and build
spending."* Their look for the same request in support email, App Store reviews and Android
feedback, the second half of item 1, had not been reported, and it does not gate the
build. The train is not part of this answer: by decision 11 it is 1.7 or later, and Phase 2
is where it matters, since its schema change on `main` reaches every build archived after
it.

**The train, the same day: 1.8, after 1.7.** *(1.7 was archived and submitted the same
night, from 92ba3e4, so Phase 2 may merge.)* Phase 2 merges to `main` only once 1.7 has
been archived from it, so 1.7 needs no CloudKit step of its own. A fix 1.7 needs after
that is cut from the commit it was archived from. Phase 1's code is in 1.7 already, and
nothing calls it.

### The currency questions (2026-12-14)

Phase 3's two open questions went to the owner with their options in #205's description,
and were answered the same day, both as recommended: *"Yes, as recommended."*

- **Another currency for a purchase abroad: a list per entry.** The code under the sheet's
  amount opens a list: the device's currency first, then the currencies already in the
  log, the most recently recorded first, then every other one by name, with search. A pick
  is that entry's alone and nothing remembers it, so the next new entry starts in the
  device's currency again. Not taken: the device's currency only, and a list that
  remembers the last pick.
- **Quick amounts only where they fit.** The chips, $5 to $100, show only in a currency
  where those amounts are the right money, 22 of them; in any other the amount field alone
  is the amount, so there is never a ¥5 chip. Not taken: chips scaled by a built-in table
  of prices, and chips from the reader's own recent amounts.

ADR-0067's amendment of 2026-12-14 records both, with the list and the rule behind it.

---

## Rules that survive

The five constraints, the copy rule and the default rule in `docs/tallyist-1.2-spec.md`
("Project constraints") hold unchanged; paste them into every session. The ones that bite here:

- **No goals, targets, scores or advice** (PRD §1, ADR-0006). No budget, no limit, no
  "over", no figure that rewards spending less.
- **No celebration and no counterfactual: no "money saved".** A saved figure is spending
  measured against a baseline the reader never spent: an assumed habit, a price, a
  period. ADR-0053 refused a baseline for wrist temperature because the choice of
  baseline signs the result; a savings figure is that problem made into a headline, and a
  reward for a number besides. It is the request most likely to follow this feature, so
  it is refused here, in advance, by name.
- **Unknown is not zero** (ADR-0033's lesson, and ADR-0047's widget that "never draws a
  figure it did not read"). A day with no spending entry is a day with nothing recorded, not $0, so every
  total says "recorded" and a range with no entries prints no figure, not "$0". Under
  model (b), a drink with no price is unknown and a total names its coverage ("across 9 of
  14 drinks").
- **Spending never clears a no-alcohol marker.** `DrinkRepository.saveOrThrow` deletes a
  day's markers when a *drink* is saved; a spending entry is not a drink and must not.
- **Spending never colours anything.** The intensity ramp is the standard-drink total's
  (invariant 10, ADR-0007, ADR-0034). No cell, band, tile or bar takes a colour from
  money, and no amount turns red.
- **Invariant 5: every process opens the store with identical configuration.** A new
  model goes in `Shared/`'s schema and is therefore in the app, the widget, the watch app
  and the complication. The watch keeps its own copy of spending entries it never shows;
  the privacy policy's "the watch keeps its own copy of your log" has to cover them.
- **Invariant 6: Health is a mirror.** Apple Health's `numberOfAlcoholicBeverages` is a
  count; nothing about spending is written to or read from Health.
- **Invariant 9: the domain stays free of UI and persistence.** Totals, windows and the
  per-currency fold live in `DrinkTrackerCore` with tier-1 tests.
- **ADR-0058: every figure on Trends follows the range picker and its clip.**
- **ADR-0004's write discipline:** reads that can say they failed, a write that reads
  before it changes anything, `commit()` rolling back a failed save, and an unavailable
  state where a read failed.
- **Copy:** factual, no exclamation marks, no comparisons ("that's four dinners"), no
  judgment, and every new string through the 1.4.3 review in
  `docs/copy-review-1.4.3.md`. The owner's style: concise, natural, no em dashes.

---

## Architecture

Proposed for model (a). Phase 0 can overturn any of it.

### The domain

`DrinkTrackerCore` gains a value type for a spending entry (id, `spentAt`, amount,
currency code, optional note, optional tag) and a fold over a Trends window: for each
currency present, the sum, the number of entries and the sum for each tag, untagged money
as its own line, over the window's day keys (`TrendWindow`, ADR-0058), plus the first
entry's day for the "since" clip. Formatting is the app's (a currency `FormatStyle`), so
the package holds no locale-dependent string beyond what it already does. Tier 1: sums
exact to the minor unit, entries filed by local day across a midnight-DST change (the
Santiago vector the package already uses), the clip, mixed currencies never summed
together, each currency's tag lines summing to its total with untagged money never filed
under a tag, an empty window yielding no figure rather than zero.

### The store

A `SpendingEntry` `@Model` in `Shared/`, shaped for CloudKit like `DrinkEntry` (every
property defaulted or optional, nothing `.unique`, the currency stored as its raw code,
the tag an optional raw value with no default),
added through `Shared/SchemaVersions.swift`'s recipe: freeze V2, add the model on the
live side, `DrinkTrackerSchemaV3`, a lightweight stage, the pinned attribute lists, and
new upgrade-path fixtures written by the last V2 commit. `DrinkRepository` gains throwing
reads for a day and a window, a save and a delete through `commit()`. Nothing in the
existing write paths changes. The CloudKit step: Development learns the new record type
from a debug build (check Development → Schema → Record Types and add it by hand if it is
missing), and the owner deploys to Production before the first TestFlight build that
carries it.

### The app

- `AppSettings`: the "Track spending" flag, off by default.
- A spending sheet: the amount (a currency keypad and the device's currency; another,
  picked for that entry, since the owner's answer of 2026-12-14), when
  (defaulting to the day it was opened from), an optional note, and an optional tag with
  nothing chosen until the reader picks one. One "Save" and nothing else to answer.
- `TodayView`: an "Add spending" link under "Add specific", drawn only while the switch is
  on, which opens the spending sheet for today.
- `DayLogSheet`: a "Spending" section listing the day's entries, with edit, remove and
  Undo on History's and Today's existing pattern (`DeletionCoordinator`).
- `HistoryView`: spending rows among the drinks, or a section of their own; the design
  decides.
- `TrendsView`: one card, "Spending recorded", the window's totals per currency, the
  entry count and the split by tag, untagged money as its own line, with the clip's
  "since" line; the unreadable state when its read fails.
- Settings: the switch, and the spending file in Export.

### If decision 1 is (b)

*Not chosen: the owner picked (a) on 2026-12-10. Kept for the record and as the reopen
path.*

An optional amount and currency code on `DrinkEntry` (a V3 attribute, never a default of
zero), carried by `LoggedDrink` and `DrinkDraft`; a field in `DrinkDetailSheet` behind the
switch; a rule for the day template (recommended: ＋ never copies a price, so a repeated
drink is unpriced until the reader says otherwise); coverage on every total; Health
imports and bulk-filled days unpriced; and Phase 0, item 2's answer about older builds
editing a priced row. The export gains columns, which is the header change decision 9
avoids.

---

## Phases

One session each. Paste "Where this came from", "Decisions this plan needs" with the
owner's answers, "Rules that survive" and the 1.2 constraints every time. Every phase ends
with CI green, the phase's own checks stated with numbers, a done-note at the head of its
section here, and a bullet in CLAUDE.md's Current state.

### Phase 0: evidence, the platform, and the design

*Item 1 done 2026-12-13 (`docs/spending-phase-0-findings.md`): not a budget, so the plan
stays open. The answers bear out decisions 1, 2 and 3, add a chart of the months and quick
amounts to item 6's design, and say nothing new for the tag. Items 3 and 4 ran the same day
in their local parts: a SwiftData `Decimal` is stored as a double, so the amount is an
`Int64` of minor units with the currency code and its own scale; and lenient parsing reads
the other decimal separator as grouping, a factor of 100, so the amount field is strict.
Item 6 was drawn the same day on a Design canvas, and the owner picked quick amounts as
chips, spending rows among History's drinks with ＋ as a menu, Trends' bars by month, the
calendar cards' line, and "Add drink type" for "Add specific"; and of two concepts of icon
buttons for Today's two adds, they approved B, a glyph over its caption with no ground.
Where the phases below say an "Add spending" link under "Add specific", item 6's B is the
design. Item 5 ran that evening on scratch builds: every shipped store, both V1 shapes
and V2, opens under a V3 that adds a spending model, keeps its rows, history and identity,
and takes an exact `Int64` amount; and when the widget, which does not mirror, opens the
upgraded store first, it leaves the store exactly as the app's own upgrade would, with
Core Data's note to mirroring that the app's next open turns into a zone import. Item 4's
simulator part ran too, in five regions: the decimal keypad follows the system's format,
which in Egypt is not the English-only app's, and SwiftUI's own currency field misread
12.50 as 1,250 with no error, there from the keypad itself. So the amount is a text field
with the app's own strict parser, which accepts the Arabic decimal separator besides the
locale's, and a currency with no minor unit gets a keypad with no decimal key. Item 2,
with the rest of item 3, ran that night on the owner's iPhone and watch (simulators could
not sign in to iCloud): a phone build with spending exported two entries dated 2001, the
watch's app without a spending model received them in the same sync as a test drink and
kept syncing in both directions, and the amount arrived in iCloud as a 64-bit integer,
exact. Phase 0 is complete but for the owner's look for the same request elsewhere, and
decision 0 followed the same day: build it.*

**No product code**: no file in `DrinkTracker/`, `Shared/` or `DrinkTrackerCore/`, no
`project.pbxproj` edit. A local session with the toolchain for items 2 to 5. Scratch builds
come from a copy of the tree (`rsync` under `$TMPDIR`), never the worktree, on throwaway
simulators, never the working pair.

**Order, by decision 0:** item 1 first. Items 2 to 6 run only once the owner has read
item 1's answers and judged that they justify the rest; if the answer is a budget, the
plan closes there.

1. **The requester and the evidence (the owner's).** Send the requester the questions
   below and record the answers without their name. Look for the same request in support
   email, App Store reviews and Android feedback. Questions:
   - What would you do with the number: see a monthly total, compare bars with home, or
     stay under a limit?
   - At a bar, do you know what each drink cost, or only the tab?
   - At home, do you think of the bottle you bought or the glass you poured?
   - Would adding it later, rather than when you log a drink, work for you?
   - Do you ever spend in more than one currency?
   - How do you keep track of what you spend today, if at all? (Evidence for decision 0:
     whether a spreadsheet or another app already does this for them.)
2. **What a build already in users' hands does with the new data.** On two devices on one
   iCloud account (CloudKit Development), 1.5 on one and a scratch V3 build on the other:
   does 1.5 keep syncing when `CD_SpendingEntry` records arrive, and does it ignore them?
   For model (b): when 1.5 edits a drink the V3 build priced, does the price survive the
   round trip? This needs an iCloud account the simulators have never had in this
   project, or the owner's devices with Xcode builds; state which, and say plainly if it
   could not be run.
3. **How money is stored.** A scratch V3 store with an `Int64` minor-unit amount and with a
   `Decimal` amount: what record field type each becomes in CloudKit Development, whether
   both round-trip exactly, and how a currency with no minor unit (JPY) or three (KWD)
   fits each. The answer goes in the currency ADR.
4. **Entering and showing amounts.** A currency field and `FormatStyle` in `en_US`,
   `en_GB`, `de_DE` (comma decimals), `ja_JP` (no minor unit) and an Arabic-digit locale:
   what the keypad offers, what parses, what VoiceOver reads.
5. **The migration.** V2 to V3 on the existing fixtures, and `SchemaVersions.swift`'s
   third recipe item: what happens when the widget or the complication, which open the
   store without mirroring, open an upgraded store first.
6. **The design.** The spending sheet with its optional tag, the tag's labels (decision
   5), the Today link, the day sheet's section, the History rows and the Trends card with
   its split by tag, on the owner's route (a bundle in `docs/design/spending/` with its
   open questions answered at the end), or drawn in this phase if the owner prefers.

Write the answers to `docs/spending-phase-0-findings.md` in the register of
`docs/health-pairing-phase-0-findings.md`: what is true, how it was checked, what it
forces. Then the owner decides decision 0.

### Phase 1: the domain, the ADRs and the contract

*Done 2026-12-13.* `DrinkTrackerCore/Sources/DrinkTrackerCore/Spending.swift` holds:

- `CalendarDate`: an entry's date, named in ISO terms and filed by the day key of its local
  noon;
- `MoneyAmount`: int64 minor units, their scale and the ISO code;
- `CurrencyDigits`, `SpendingPlace` and `SpendingRecord`;
- `SpendingSummary.totals` and `.fold`, and `SpendingFold.bars`;
- `AmountParser`, the strict parse.

Its tier-1 tests are `SpendingTests`: 31, and the domain suite passes all 495 under both
SwiftPM build systems. The records are ADR-0066 (the model and what it never is), ADR-0067
(the amount and its currency) and ADR-0068 (Out, Home or nothing).

**Reviewed before the PR**, independently. The review found no wrong result for realistic
input. It did find test gaps: no test used a zone past UTC+9 or UTC−10, and no test put an
entry outside the window into a bar. It also found claims the code did not bear out. Both
are fixed:
- dates start in 1583, since Foundation's calendar is Julian before that;
- the scale is the formatter's, not ISO 4217's;
- the fold keeps its calendar.

Of 26 mutations of the code, all but one now fail the suite. The one left, building the
key from midnight, gives the same keys on this OS. ADR-0066's "The review before the PR"
has the details.

Two questions this plan left open are settled there. An entry's day is a calendar date, not
an instant, so it never moves when the zone changes. And sums are `Decimal`, not `Int64`, so
two scales add by value and nothing overflows.

The contract's draft is semmes/tallyist-product#13 (3.1.0 proposed), with 96 vectors worked
by hand; its reference implementation and this package each agree on every one. Its copy
deck follows Phase 3's review.

**For Phase 2:** the store keeps the date as its ISO string, `recordedAt` for order, and
`amountMinorUnits`, `minorUnitScale`, `currencyCode` and an optional `place`.

**Still open for Phase 3, from the design:** how the sheet picks a currency other than the
device's; the Spent line's size (13pt, or the boards' first 15); and whether "Add drink
type" gains a VoiceOver hint. *(The first was answered on 2026-12-14: "The currency
questions" above.)*

The value type and the fold in `DrinkTrackerCore` with their tier-1 tests; no store, no UI.
Three ADRs at the next free numbers (0066 on, since ADR-0065 went to iPhone Duo on
2026-12-10): "Tallyist records what was spent, never what it should cost": the model, no
budget, no "money saved", no share figure, the unknown rule; the currency and its storage;
and the location tag: optional, no default, the reader's own pick from fixed labels, never
GPS or a venue name. The contract's draft PR.

### Phase 2: the schema and the repository

V3 by the recipe, the repository's reads and writes, tier-2 tests (the upgrade path from
both V1 fixtures and the new V2 ones; a failed read and a failed save, with
`DamageableStore`; a spending save leaving a day's no-alcohol marker in place). The CloudKit
Development check, and the owner's Production deploy noted as the release step it is. Only
a local session may touch `project.pbxproj`, and this phase may need to: `Shared/` is not
a synchronized folder (Phase 0, item 5, corrected 2026-12-13), so a new
`Shared/SpendingEntry.swift` needs a membership in each target that compiles the models and
a line in `scripts/verify-watch-setup.py`, unless the model goes into
`Shared/DrinkEntry.swift`. Update the recipe's step 3 in `Shared/SchemaVersions.swift` with
item 5's result in the same change.

**Done (2026-12-13), opening 1.8** (`MARKETING_VERSION` 1.8 in its own commit, after 1.7 (1)
was archived from 92ba3e4; `docs/tallyist-1.8-spec.md`):

- **Schema version 3, by the recipe.** V2's classes are frozen in `DrinkTrackerSchemaV2`'s
  body as V1's are; `DrinkTrackerSchemaV3` lists the live `DrinkEntry`, `AlcoholFreeDay` and
  the new `SpendingEntry`; a second lightweight stage; `CurrentSchema` is V3. The recipe's
  step 3 now records item 5.
- **The model went into `Shared/DrinkEntry.swift`**, so no project-file edit: that file is
  already in all five targets that open the store, and any of them may run the migration
  first, so none can be left out.
- **Its stored names are the probe's where CloudKit already has them.** Item 2's probe
  build created `CD_SpendingEntry` in Development, and a field keeps its type once created.
  So the model keeps the probe's six names and types: `entryID` (string, as SwiftData
  stores a UUID), `recordedAt` (date), `amountMinorUnits` and `minorUnitScale` (64-bit
  integers), `currencyCode` and `tagRawValue` (strings, the place's raw value). The date is
  new: `date`, the ISO string ADR-0066 stores, because the probe's `spentOn` is a date field.
- **Reading a row:** an entry whose stored facts make no record (a date that does not
  exist, or an amount that is not positive, has no scale from 0 to 4 or no three-letter
  code) is left out of every read, never guessed at. A place this build does not know, from
  a later version, reads as none, with the amount still counted, and an edit or an Undo
  keeps it (ADR-0068's note).
- **The repository** (`Shared/DrinkRepository.swift`): `spendingOrThrow()` for every entry,
  for a date, and for a window of dates (a predicate on the `YYYY-MM-DD` strings);
  `saveSpendingOrThrow`, which inserts or edits in place, keeping the id and `recordedAt`;
  and `deleteSpendingOrThrow`, which returns the record and its `recordedAt` for Undo. Every
  write goes through `commit()`, and none touches a drink or a no-alcohol marker.
- **Tier 2.** Two V2 fixtures, written by c75b1a9 (the last V2 commit) through V2's two rungs,
  `.automatic` and `.none`, from an export of that commit. All four fixtures reach 3.0.0
  with their rows, the store's UUID kept and the new table empty, then take
  ¥9,007,199,254,740,993 exactly. Pins cover V3's shape, the frozen V2 and
  `SpendingEntry`'s one optional, and model checksums: each frozen version's must equal
  the one its fixtures were stamped with, and V3's is pinned outright, so a changed type
  fails too. 19 repository tests run in memory and on `DamageableStore`. 158 integration
  tests pass on an iPhone 17 Pro simulator, iOS 27.2, with nothing new slower than 25 ms
  to type-check; both schemes build in CI's form; the watch verifier reports 0 failing.
- **Reviewed before merging** by an independent agent given the code, not these notes.
  It rebuilt the V2 model and two V2 stores from its own export of c75b1a9 (identical
  checksums, metadata and tables), checked the six CloudKit names and types against the
  probe's read-back, and ran 23 mutations, 22 caught. It found three things, all acted on:
  an edit or an Undo erased a place a later version wrote (now kept); a lookup that
  swallowed a failed read went uncaught (two tests now catch it); and the downgrade,
  below, which it ran.
- **The CloudKit step, the owner's.** No session can open the CloudKit Console, so what
  Development holds is known from item 2's read-back. It has `CD_SpendingEntry` with the
  probe's seven fields: the six above, plus `CD_spentOn` (a date), which no build writes.
  `CD_date` (a string) is created by the first debug build that saves an entry, which is
  Phase 3's, or by hand. Before deploying to Production, delete `CD_spentOn` in Development
  if the console offers it, since it was never deployed; otherwise it deploys as a field
  nothing uses. Deploy before the first TestFlight build that can save an entry (Phase 3's)
  and before the App Store build. A TestFlight build from this merge, before Phase 3, is
  safe without the deploy, by reading the code: it migrates the store and creates no
  spending entry, so it exports nothing Production lacks.
- **A downgrade, run in a test bundle by the review:** c75b1a9's code opening a store this
  build migrated throws `SwiftDataError.unknownDataStoreSchema` through both of V2's
  rungs and leaves the file intact; reopened by this build, everything reads back. So a
  1.6 or 1.7 build on such a store falls to its in-memory rung, by reading the code, and
  recovers once updated again. Two consequences: a 1.7 fix cut from 92ba3e4 cannot be
  tested on a device or simulator that has run a build from this merge without deleting
  the app first, and a TestFlight tester who goes back to the App Store build over a 1.8
  beta gets an empty, unsaved log until they update.
- **Not verified:** the migration on a device; the zone import after it with an iCloud
  account; the watch complication running the migration first; the downgrade in the
  app itself.

### Phase 3: the surfaces

The switch, the spending sheet with its tag, the Today link, the day sheet's section,
History, the Trends card, the unavailable states; the catalog synced and the copy
reviewed. Rendered on a throwaway simulator over a seeded store: the switch off (every
surface gone, Today's link included, the app pixel-identical to `main` where nothing else
changed), on with no entries, one currency, two currencies, tagged and untagged entries, a
clipped window, a failed read; light, dark, `accessibility-extra-large`; and the counter,
the widgets, the Lock Screen and the watch unchanged.

**Built (2026-12-13), on a draft PR for the owner's look on a phone:**

- **Every surface the design drew**, behind `AppSettings.tracksSpending`, off by default:
  the Settings switch between Comparisons and Apple Health on Trends; Today's option B
  adds and the "Spent today" line, which opens the day sheet full height at its Spending
  section; the sheet with chips, Other, Where and Day; the day sheet's section; History's
  rows among each day's drinks and its ＋ menu; the Trends card; the calendar cards' line.
  `docs/design-system.md` has the measures.
- **The two glyphs**, generated into the app's own catalog with the drink glyphs'
  placement, their names checked by the generator.
- **Rendered with no taps** on an iPhone 17 Pro simulator, iOS 27.2, over a seeded store
  (16 weeks of drinks, spending since 3 March with August empty, pounds in October), from
  a scratch copy that reads launch settings: Today, the day sheet, the sheet empty, with a
  chip and with Other, History, Trends at all four ranges, the calendar's two cards and
  Settings, in light, dark and the largest text size. Rendering found four faults at the
  largest size and two in the first pass, all fixed: chips cut to "$…", "SPEND-ING",
  stacked axis labels, glyphs that did not grow, the day sheet opening with Spending below
  the fold, and "$92" over "$14.50".
- **With the switch off, pixel-identical to Phase 2's build** on the same store: Today,
  History and Trends at Week and Year to the pixel, the calendar's two pages within 2
  levels (the glass's noise).
- **Not rendered:** a failed spending read from a real failure (Today's line, below, was
  rendered from a launch setting), the share sheet itself, VoiceOver. An iPhone SE and an
  iPad Air in portrait were rendered the next morning, and both look right.
- **Reviewed the next morning (2026-12-14)** by an independent agent given the code, not
  these notes: nothing blocking, seven to fix and fourteen notes. Fixed, on the same PR:
  - Today drew no line when today's spending could not be read, which read as nothing
    spent. It now says "Today's spending couldn't be read." in the line's place, as every
    other spending surface says so in its own.
  - History's bottom inset kept 8pt of padding with nothing to undo, switch off included.
    History's empty page is now pixel-identical to Phase 2's build; the first build
    differed there by 51,404 pixels.
  - Today's day sheet read the whole drink log on every render of Today while it was open,
    and on a failed read its caption described a drink ＋ would not log. It now takes
    `counterSeed` under the standard-drink seed and reads the usual-drink seed once, when
    it opens, with no caption if that read fails. It also closes when today's read fails,
    as the calendar's does.
  - A failed read in Settings dropped spending's file from the export in silence. The file
    is offered then, so a failure shows when it is made.
  - The chart's amount axis labelled ticks at 0, 0.5, 1 and 1.5 as "$0, $0, $1, $2". A tick
    between whole amounts now takes the currency's digits (`SpendingAxis.label`, tier 1):
    "$0, $0.50, $1, $1.50", rendered.
  - Also: History reads spending only while its rows show and folds its days once a pass;
    Today's unused edit branch can no longer remove an entry without Undo; the Spent
    line's VoiceOver label sits on its button.
  - Two of the notes were fixed later the same morning:
    - Spending's Undo outlived the day sheet nowhere, where a drink's does. The calendar
      and Today now own it, as they own a drink's (ADR-0013). It shows in the sheet while
      the sheet is open, for that day only, and on the screen that opened it once it
      closes. Rendered with no taps on Today, on the calendar and in the open sheet.
    - The chart's VoiceOver value listed every drawn bar, hundreds at Year by day. It now
      lists them only up to fourteen, which covers a week's days, a quarter's weeks and a
      year's months. Every bar is also given to VoiceOver's audio graph. Not heard: the
      simulator has no VoiceOver.
  - Left as notes: an edit can move an entry to the formatter's current scale (the value
    is the same); the export writes a later version's place as blank; and "Spent today"
    is the design's wording where ADR-0066 says labels say "recorded".
- **The owner's phone test (2026-12-14), of ec97d57:** *"Yes tried them all what the
  simulator couldn't show and they're working as expected."* One change was asked for and
  made: more space under "Record no alcohol today" before the two adds. The gap is now
  24pt in all, where it was 8, and the same under a day recorded as no alcohol. That is
  with the switch on only; switch off, Today's empty day is pixel-identical to Phase 2's
  build. The review's fixes came after the build they tested.
- **The currency questions, answered and built (2026-12-14).** Both as recommended ("The
  currency questions" above; ADR-0067's amendment):
  - the code under the sheet's amount opens a list per entry: the device's currency, then
    "Used before", then "All currencies", with search (`CurrencyPicker`,
    `CurrencyChoices`, `DrinkRepository.spendingCurrencyCodesOrThrow()`);
  - the chips show only in 22 currencies (`QuickAmounts`), and elsewhere the field alone;
  - four strings in the app catalog (451 to 455), through the copy review;
  - ten tier-1 tests and one tier-2, with the failed-read and malformed-row tests widened;
  - rendered with no taps over a store holding dollars, pounds and yen: the sheet in four
    currencies, two edits, the list and three searches, five currency changes made a
    second after opening, a phone set to Japan, dark mode, the largest text size and an
    iPad Air. At the largest size the list's names broke mid-word beside their codes, so
    the code goes under the name there. Not verified: a tap in the list on a device, and
    VoiceOver.
  - Its independent review found nothing that saves a wrong amount, and eight things, all
    acted on the same day (ADR-0067's amendment, "The review"): withdrawn currencies out of
    the list, the order's tests, the button's Voice Control name, the Bosnian mark, three
    chips across at the two largest standard sizes, a chip restored after a currency round
    trip, the sheet's money rules moved into `SpendingAmountDraft` with tests, and XXX.
- **The owner's phone test of that build (2026-12-14), six asks.** Four were built the same
  day:
  - a tap on the amount at the top opens the field holding it, as Other does;
  - "Add more spending" on Today and in the day sheet once the day has an entry;
  - Trends' "Not tagged" opens the range's untagged entries, to give each a place
    (`UntaggedSpendingSheet`; ADR-0068's note);
  - press and drag on the spending chart reads one bar, as the drink chart does: the sum or
    "Nothing recorded", and the period, in the figures' place.

  The other two, other chart forms (a line, perhaps) and drinks with spending in one chart
  (a stacked bar, perhaps), are options on the design canvas, rows 5 and 6, waiting for the
  owner's pick. A stacked bar cannot carry both, since it would add drinks to dollars; the
  canvas recommends a line that breaks where nothing was recorded, and two panels on one
  time axis.
  - Verified: 529 domain tests under both build systems (13 new), 160 integration tests,
    both schemes; seven app keys (455 to 462). Rendered with no taps: Today and the day
    sheet with "Add more spending"; the amount tapped from a chip and from the dash; the
    readout at Month, Quarter and Year, an empty month included; the "Not tagged" list;
    dark mode, the largest standard sizes and the largest size. Not verified: the gesture
    under a real finger, VoiceOver, and the list's save round trip on a device.
  - A second independent review, the same evening, found nothing blocking and eleven
    things, all acted on:
    - the readout changed the card's height with the bar pressed (one line or two, chosen
      per bar): the figures and the readout now share one layout chosen by text size, one
      line each at the standard sizes, with short periods, and the card measured 0 pixels
      moved between pressed and unpressed frames;
    - on release the readout faded out showing the range's last bar, not the one let go;
    - the tick fired at every bar, 365 at Year by day; it now fires at the range's own
      grain, as the drink chart's does (ADR-0059);
    - every touch move folded the whole log again; each currency's block is its own view
      now, and a press is resolved to its bar and kept only when the bar changes;
    - "Every entry in this range has a place." was false with a second currency
      untagged; the list's empty sentence is "All of these now have a place.";
    - three draft paths bent ADR-0067's rules (text a tap on the amount supplied coming
      back in another currency, a set-aside chip dropped by a tap, a chip in an edit at
      the formatter's scale), all closed with tier-1 tests (ADR-0067's amendment);
    - the "Not tagged" sheet lived in the section, which the page builds again when it
      changes between one column and two; the Trends page presents it now;
    - the month readout said "through today" on a month's last day, where the drink
      chart does not; it follows the drink chart.
- **The merge waited for the CloudKit deploy,** since Xcode Cloud archives every merge to
  `main` for TestFlight and this is the first build that can save an entry. On 2026-12-14
  the owner said to deploy (*"Yes, deploy it"*): the probe's `CD_spentOn` had already gone
  from Development at their request, the console's review listed only spending (create
  the record type, its 21 indexes, three security roles updated), and Production then held
  the eight fields. Phase 3 merged as 715525a.
- **Trends' chart, option D (2026-12-16; ADR-0069).** The owner picked D on the Trends
  chart canvas, two tiles over one chart, and answered its four questions the same day:
  spending gets an average; the bar in progress is outlined, at every range, spending on or
  off; the tiles replace the first stat card; the other currencies and the split stay in the
  card below. Merged on 2026-12-17 at the owner's word after their phone test (#220), so it
  ships in 1.8.
  The card's own chart moved up into the chart card for the reader's first currency; every
  other currency keeps its chart in the card.
- **The calendar month, both at once (2026-12-14).** The owner looked at the canvas's rows
  5 and 6 and chose one board from them: *"Let's leave the spending trends to Bars by
  month: today's design, the reference. I can't decide at the moment and need some more
  time to think it through. But let's implement the calendar month, both at once I really
  like that design, nice job."* So Trends keeps its bars, and the month grid now shows a
  day's spending as a figure under its date on a neutral plate while the shade stays the
  drinks'. One currency's sum, the reader's own first, with "+" for another currency that
  day (ADR-0067's note); exact, smaller when too wide, shortened and marked only past half
  size; a key under the legend; VoiceOver adds "spent" and every sum. Nothing changes with
  the switch off, on the Year page or on a share image.
  - Verified: 537 domain tests under both build systems (four new, the day keys checked
    in the zones furthest east and west of UTC and in the Japanese and Buddhist calendars),
    160 integration tests, both schemes, five app keys (462 to 467). Rendered with no taps over a seeded December with a figure on
    every kind of day: light and dark on an iPhone 17 Pro, an iPhone SE (the smallest
    cells, every figure whole) and an iPad, and the largest text size. The figure measures
    18.6:1 to 21:1 on its plate on every shade in both appearances. With the switch off the
    month is pixel-identical to main's build in light and dark, and so is the Year page
    with it on. The spoken labels were read off a probe copy that prints them.
  - Found on the way and fixed: at accessibility sizes the month and year cards' "Spending
    recorded" line broke its sum mid-number ("$2,90" over "5.06"), a Phase 3 defect; the
    words now sit above the sums there, and a sum shrinks before it wraps.
  - An independent review the same evening found one defect and two notes, all acted on.
    Below a thousand, Foundation's compact form rounds with no letter ("KWD 16" for
    KWD 15.500, "AED 512" for AED 512.50), so a figure shortened there is whole units
    after "≈"; rendered as "≈ KWD 16" and "≈ AED 513" on the 17 Pro and the SE, and kept
    by the owner over tiny exact text (*"Keep ≈"*). The page
    now reads only its own days' entries as records, filtered on the stored date, and a
    cell writes its figure's text only when its body runs, so a press and drag no longer
    folds the whole spending log on every step; the Year page with spending on stayed
    pixel-identical to main's build, its card's totals included. And a test runs the keys
    under the Japanese and Buddhist calendars, which catches the two mutations the suite
    had let through.
  - Not verified: VoiceOver itself, a press and drag over the figures on a device, and the
    Duo's split page (the grid is the same view).
- **The day sheet's spending rows swipe (2026-12-17).** The owner, after logging spending
  on their phone: *"when logging spending, you can't swipe to delete an entry the same way
  you can swipe to delete a drink. I had to go into the sheet and delete it manually."*
  Today lists no spending rows of its own: "Spent today" opens the day sheet, whose rows
  sat in a scroll view, where a row's `swipeActions` do nothing before iOS 27, so an entry
  came off only through its own sheet's Remove. History's rows already swiped.
  - Built: the day sheet's spending rows take History's swipes, in the drink rows' words
    (trailing "Remove", destructive, the trash; leading "Edit", the pencil), and the
    removal is the existing `SpendingRemoval`, so its Undo is the one this phase gave the
    day sheet and, once it closes, Today and the calendar. The scroll view takes
    `rowSwipesContainer()`, iOS 27's `swipeActionsContainer()` (`DesignSystem/RowSwipes.swift`,
    compiled with the Xcode 27 SDK by `SideBySidePage`'s compiler check, since CI's runner
    still has Xcode 26.6). The calendar's day sheet is the same view, so it swipes too. A
    removal or Undo that writes nothing now says why on the Diagnostics timeline, as a
    drink's does. No string, catalog, schema or setting change. The day sheet's drink rows
    were untouched here; they followed the same day, at the owner's word (ADR-0013's
    amendment).
  - VoiceOver, read off a probe copy that prints each element's custom actions: on iOS
    27.2 the spending rows have "Edit" and "Remove" from their swipes, once each, as
    Today's drink rows have theirs; where rows outside a List cannot swipe (iOS 26, or a
    build without the Xcode 27 SDK) the row offers the same two itself, read on iOS 26.5
    as "Edit", "Remove". Invoking "Remove" through each removed the entry and offered Undo
    on both versions.
  - Verified on throwaway iPhone 17 Pro simulators (iOS 27.2 and 26.5), entries logged
    through the app and read back with `sqlite3`: from Today's "Spent today", a partial
    swipe showing Remove and a tap, and a full swipe, each removed the entry with "Removed
    $10 · Undo" under the section; Undo in the sheet, and Undo on Today after the sheet
    closed, each put it back with its place and day; the leading swipe opened "Edit
    spending"; the calendar's day sheet swiped and undid the same way. With the store
    zeroed in place under the open app, a swipe left both rows and no Undo and wrote
    "spending removal not written: … Code=259", as a drink's swipe on Today did beside it
    ("app removal not written: … Code=259"); the store was restored and the app relaunched.
    A plain tap on a row still opens the entry, and the sheet still scrolls with the
    container, at `accessibility-extra-large` in dark mode too. On iOS 26.5 a sideways drag
    opens the entry, on `main`'s build as on this one. At rest,
    Today is pixel-identical to `main`'s build and so are the day sheet's rows; only its
    glass controls (Done, −, ＋) differ, by as much as `main` differs from itself across
    two launches.
  - Tests: `RowSwipeTests` (tier 2, a source scan, as `InkTests`): one vocabulary for
    every swipe, `failedRemovals` keyed wherever a row removes by swiping, every view whose
    rows swipe outside a List placed only in a marked scroll view, and the day sheet's
    swipes with their VoiceOver fallback. Seven mutations each failed the test they
    should, one of them only after the vocabulary check read every label in a swipe.
  - Found, not fixed: at `accessibility-extra-large` the system draws the day sheet's
    Remove as the trash over a title cut to "R…", where Today's list, whose rows run to the
    screen's edge, draws "Remove" in full. VoiceOver reads "Remove"; an icon-only label at
    those sizes is the one lever, and the owner's call.
  - Not verified: VoiceOver itself, hardware, iPad, and the iOS 26.5 swipe-less rows read
    by a device.

### Phase 4: export and release

**The export is built (2026-12-13), with Phase 3:** `SpendingExport` writes
`tallyist-spending-YYYY-MM-DD.csv` beside the log's file, `date,amount,currency,place`,
the amount exactly as stored, never localized, oldest first (four tier-1 tests);
`LogExportFile` takes a kind, since one share takes items of one type, and each kind
stages in its own folder; Settings shares both while any spending exists, switch on or off,
and its footnote says so. Checked through the real `Transferable` path on the simulator:
both files written, both staging folders still there after both exports.

**The release text is drafted (2026-12-13, overnight), on its own draft PR for the owner's
review**, since merging publishes the website's policy and support page at once: the
policy's three copies (December 14, 2026: a line in "What Tallyist stores" naming every
stored fact, and the export's second file), the support page's question (with "From
version 1.8" until it is live, and Android's no), What's New (1.8), the reviewer notes
(1.8), the 1.8 spec's claims table and App Privacy reasoning (still Data Not Collected),
and the listing's "For 1.8 specifically", CloudKit deploy first. Left: the owner's
review, the deploy, and the TestFlight pass on Production. *(The review and the deploy were
done on 2026-12-14, and #206 merged as 8ff4624; the TestFlight pass is left.)*

The second CSV file and its footnote, the privacy policy's three copies ("What Tallyist
stores" gains a line, which names the tag; the date in all three), the support page,
What's New, reviewer notes, the App Privacy reasoning (still Data Not Collected: on the
device and in the reader's private iCloud), the App Store description's feature list, and
the TestFlight pass across two devices on CloudKit Production, which is the only check of
the deploy.

---

## Testing

| Tier | What lands there |
|---|---|
| 1, domain | The fold: exact sums, local-day filing across DST, the clip, per-currency totals never mixed, the split by tag with untagged money its own line, no figure for an empty window. |
| 2, repository | The V3 upgrade path from every fixture; spending reads and writes through `commit()`; a failed read and save; markers untouched by a spending save. |
| 3, simulator | Every surface in Phase 3's list; the switch off leaving the app as it was, Today included; five locales' entry and display; the export's two files. |
| 4, device | Phase 0, item 2 if a simulator could not run it; the TestFlight pass on Production; VoiceOver over an amount. |

---

## Rough size

Not estimates, comparisons with work already done here. Phase 0 is one session plus the
owner's time with the requester. Phases 1 and 2 together are about the size of ADR-0025's
schema version 2 (one optional field, its fixtures and its CloudKit step), plus a new
model. Phase 3 is about the size of one health-pairing phase (a switch, a card, a sheet,
their copy). Phase 4 is a release phase. The owner's answers add to Phases 1 and 3: a
third ADR and the fold's split for the tag, and the tag and the Today link among the
surfaces. Model (b), not chosen, would have cost more in Phase 3, because it touches the
drink sheet, the seed rule and bulk fill.

---

## Things this plan explicitly does not need

- **A budget, limit or target**, weekly or monthly. Decision 2.
- **"Money saved", or any figure set against a baseline.** "Rules that survive".
- **Cost per drink or per standard drink** under model (a): purchases and drinks are on
  different days, so dividing one by the other is a number that means nothing.
- **Location by GPS**, venue names or maps. Decision 5.
- **Currency conversion**, or any network request. Decision 6.
- **Receipt photos or scanning.**
- **Splitting a bill**, or anything involving another person.
- **A Siri or App Shortcuts intent for spending**, and any change to the existing intents.
- **Any spending figure on the widget, the watch, the complications, the Lock Screen,
  Today's hero, the share cards or the year in review.** Decisions 4 and 8.
- **Notifications.**
- **Anything in Apple Health.**

---

## What I could not verify

- **Nothing was compiled or rendered.** Every type and file named above is a proposal.
- **What 1.5 does with a record type it does not know**, or with an attribute it does not
  know on a row it edits. ADR-0022 shows that older builds read rows by the fields they
  know; whether they keep, ignore or overwrite the rest through CloudKit mirroring is not
  in this repository's record. Phase 0, item 2.
- **How CloudKit mirroring maps a `Decimal` attribute**, and whether it round-trips
  exactly. Phase 0, item 3.
- **Whether a migration run by an extension first** keeps what the mirroring container
  needs. `SchemaVersions.swift` already marks this unverified. Phase 0, item 5.
- **Demand.** One request, read second-hand. Phase 0, item 1.
- **Android's side**, beyond the contract existing and Android having no internet
  permission.
