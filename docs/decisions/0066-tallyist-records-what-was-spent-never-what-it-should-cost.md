# 0066 — Tallyist records what was spent, never what it should cost

**Status:** accepted · **Date:** 2026-12-13 · **Relates to:** ADR-0006 (a summary, not a
score); ADR-0007 and ADR-0034 (the intensity ramp belongs to the standard-drink total);
ADR-0027 (what a share image may carry); ADR-0033 (unknown is not zero); ADR-0053 (no
baseline); ADR-0058 and ADR-0059 (the Trends window and the chart's grain); ADR-0067 (the
amount and its currency); ADR-0068 (where it was spent); `docs/tallyist-spending-plan.md`;
`docs/spending-phase-0-findings.md`

## Context

One user asked the owner for a way to track how much they spend on alcohol. The plan
(2026-12-07) set out twelve decisions, and the owner answered them on 2026-12-10, nine as
recommended. Phase 0 then asked the requester six questions and measured the platform (the
findings, 2026-12-13). The requester wants "the actual number month to month, year to
year", "a graphic that shows each month's amount spent", and to put in an approximate
amount when they log drinks. Asked, they said a budget was not necessary. On 2026-12-13 the
owner decided to build it (decision 0). Their own look for the same request elsewhere
(support email, App Store reviews, Android feedback) has not been reported.

Three things made this a decision rather than a feature request.

- **Spending does not line up with drinks.** A round bought for four, a tab with the tip on
  it, a case bought on Sunday and drunk all week, a bottle bought on a day recorded as no
  alcohol, a drink someone else paid for. A price on each drink (the plan's model (b), and
  how the requester first put it) is wrong or awkward for every one of those. It also
  reaches the fast path's neighbours: the day template (ADR-0023), Health imports and bulk
  fill.
- **Money invites the figures this app refuses:** a budget, a limit, "money saved". A saved
  figure needs a baseline the reader never spent, which is the problem ADR-0053 refused for
  wrist temperature, made into a headline and a reward.
- **A purchase belongs to a day, not to an instant.** A tab paid at 01:00 belongs to the
  evening before, and the reader knows which. A drink is an instant, and a no-alcohol
  marker is a start-of-day instant from the zone it was written in (ADR-0058's "markers
  stored as instants" limit); both read onto a different day once the reader changes zone.
  *(Since 2026-12-22 the marker does not: ADR-0070.)*

## Decision

**A spending entry is a record of its own**, separate from the drinks: an amount in one
currency (ADR-0067), on a day the reader picks, with an optional place (ADR-0068). It has no
note and no time of day (the owner's answers of 2026-12-13). Nothing in the drink log
changes: not `DrinkEntry`, ＋ or −, the day template, the plus-mode pill, bulk fill, the drink
sheet, the widgets, the watch, the complications, the Lock Screen, the "Log a drink"
control, Siri, App Shortcuts or Apple Health. Saving a spending entry never clears a
no-alcohol marker.

**The day is a date on the calendar** (`CalendarDate`), named in ISO terms ("2026-12-13")
whatever calendar the reader uses, and read onto the reader's calendar in the device's
current zone. So an entry stays on its date when the reader travels. Its key is
`startOfDay` of the date's local noon, the key the package's one day walk produces, so it
files onto the same day as a drink logged that day, including on a day whose midnight does
not exist (Santiago, Havana, Cairo, Beirut). Noon is never skipped, so the key does not
depend on how a skipped midnight is resolved. Years run from 1583 to 9999: Foundation's
Gregorian calendar is Julian before 15 October 1582, and from 1583 it agrees with ISO
8601's on which dates exist. The store keeps the ISO form (Phase 2), and it also keeps the
instant each entry was recorded, which orders a day's entries and is never shown or
summed.

**What it never is:**

- a budget, a limit or a target, or anything "over" one;
- "money saved", or any figure set against a baseline;
- a cost per drink or per standard drink, since a purchase and the drinks it paid for are
  often on different days;
- a figure on a share image or the year in review (decision 8);
- shown on Today's count, the watch, the widgets, the complications, the Lock Screen, the
  control, Siri or App Shortcuts (decision 4);
- a colour. No cell, band, tile or bar takes a colour from money, and no amount turns red;
  the bars are a neutral ink (the design, 2026-12-13);
- negative or zero. An amount is money that left the reader's pocket, so there is no refund.
  A mistake is corrected by editing or removing the entry.

**Unknown is not zero** (ADR-0033). Where nothing was recorded there is no figure, not $0:
a currency with no entries has no total, a place with no entries has no line, and a bar
with no entries is not drawn. Labels say "recorded".

**On Trends** (decision 4): one card for the range picked, following ADR-0058's window,
which for spending is cut at spending's own first entry while spending is younger than the
range, so a reader who starts mid-quarter reads "Since Nov 3". The card holds each
currency's total and entry count, the split by place with untagged money its own line, and
bars at the chart's grain (ADR-0059). Like the drink chart's, the bars cover the whole
range. The calendar's Month and Year cards gain a line from the same totals (the design,
2026-12-13). The day sheet lists the day's entries, and History shows them among each day's
drinks.

**Behind a switch** (decision 7): "Track spending", off by default, per device. Off hides
every spending surface and every way in. Entries already recorded are kept, sync, and are
in the export (decision 9, a second CSV file).

**The arithmetic is the core package's**, in `Spending.swift`: `CalendarDate`,
`MoneyAmount`, `SpendingRecord`, `SpendingSummary.totals` and `.fold`, `SpendingFold.bars`
and `AmountParser`, with their tier-1 tests in `SpendingTests`.

## Consequences

- The drink log stays exactly as simple as it is. The cost is that there is no cost per
  drink and no split by drink type: a reader who wants to know what beer cost them cannot
  find out.
- Spending is entered on its own, from the spending sheet: Today's add under the counter,
  the day sheet, or History's ＋ menu. The requester asked to enter it "when they log
  drinks". Today's add sits beside the drinks' own, which is as close as a separate record
  comes.
- A date has no time, so within a day, spending rows are ordered by when they were
  recorded, after the day's drinks (the design's History).
- A date's key is only as good as the reader's calendar's `startOfDay`. The review before
  this merged found that on macOS 26 the Vikram calendar, new in that release, puts the
  noon of 9 July 2024 on the 10th in Kolkata. Drinks inherit the same fault through the
  day walk. Whether iOS shares it, and whether a reader can choose that calendar, is
  unverified.
- An entry dated after the reader's today, made in Tokyo and read the same moment in
  Honolulu, is in no Trends window until the reader's day reaches it. That is the price of
  an entry that never changes date.
- There is one more model in the store: schema V3, its fixtures and a CloudKit deploy
  (Phase 2). Phase 0 showed that every shipped store opens under it, and that a build
  without it keeps syncing when spending records arrive.
- A reader who returns a bottle edits or removes the entry; nothing records a refund.

## The review before the PR

An independent review read the code and these three records without being told what to
expect. It ran probe tests and mutations in scratch copies of the package.

**No wrong result for any realistic input.** It compared a date's key with the day walk's
in all 443 zones from 1990 to 2030, and in 16 calendars across 10 zones whose midnights
are skipped, and found no difference. Sums were exact, and nothing from before the range
or after today reached a total or a bar.

**What it found, all fixed here:**
- No test used a zone further from UTC than −10 or +9. So a key built at UTC's noon, or in
  the machine's zone, passed every test, and two such faults passed only on a machine set
  to UTC, as GitHub's runners are. The tests now cover zones from −12 to +14.
- No test put an entry outside the window into a bar: one before the range in Year's
  first week, or one dated after today in its last month.
- A date before 1583 is the same date to ISO 8601 but not to Foundation, whose Gregorian
  calendar is Julian before 15 October 1582. Dates now start in 1583, and an instant
  before the common era, which Foundation counts upward from 1 BC, gives no date.
- `CurrencyDigits` is the formatter's data, not ISO 4217's: Apple shows HUF, IDR, COP and
  PKR with no fraction digits where ISO lists 2. ADR-0067 now says so, and why that is
  the right data for the field. An invalid code now gets no digits rather than a guessed 2.
- The fold now keeps its calendar, so its bars cannot be read in another one.
- Two comments were wrong. A key built from midnight does not land on the day before
  here: Foundation resolves a skipped midnight forward, to 01:00. Noon is kept because it
  does not depend on that.

**The mutations, run again on the fixed code:** 26 changes to `Spending.swift`, each
applied alone. Every one fails the suite but building the key from midnight, which gives
the same keys on this OS for the reason above. Six that depend on the zone were also run
with the machine set to UTC, and all six fail.

**Found and not fixed**, because it is not spending's: the Vikram calendar, new in macOS
26, puts the noon of 9 July 2024 on the 10th in Kolkata. This was seen on this Mac. The
drink log's day walk has the same fault (Consequences above).

## How to reopen

- **A price on each drink** (model (b)): if readers ask for cost per drink in numbers that
  outweigh the cases above. It would need a rule for the day template (＋ never copies a
  price) and coverage on every total; the plan's "If decision 1 is (b)" is the starting
  point.
- **A time of day**: if the date proves too coarse, for example two purchases in a night
  that the reader wants in order. An optional time would sit beside the date, never replace
  it.
- **A note**: the owner declined one on 2026-12-13. Reopen on a reader's request, with the
  privacy policy's spending line changed in the same change.
- **Anything on the refused list** needs its own ADR that answers the reason given here.
  For a budget, that means ADR-0006's "a summary, not a score", and why a target would not
  be a target.

## Note, 2026-12-13 — no reader can choose the Indian calendars

The Consequences and the review above left two questions open: whether iOS shares the
Vikram fault, and whether a reader can choose that calendar. Both were answered the same
night (CLAUDE.md, the bullet "The Indian calendars break the day walk…"). iOS shares it:
iOS 26.5 fails on the same days as macOS 26.6.2, under Bangla, Gujarati, Kannada, Marathi
and Telugu too, and iOS 27.2 is right for Vikram and Bangla but files two leap months of
Gujarati, Kannada, Marathi and Telugu a month late. No reader can choose one: iOS, iPadOS
and watchOS offer only Gregorian, Japanese and Buddhist, macOS 26.6.2's Language & Region
pane leaves out all eleven calendars added in the OS 26 releases (read from its binary),
no locale defaults to one, and the Indian calendars are offered only as alternate calendars, which leave
`Calendar.current` Gregorian. So `CalendarDate.dayKey(in:)` and the day walk never meet the
fault, and nothing in this ADR changes. If an OS later offers one of these calendars as
the system calendar, the reopen is in that bullet.

## Note: the store (2026-12-13, Phase 2)

Schema version 3 adds `SpendingEntry` (`Shared/DrinkEntry.swift`). It stores the date as
`date`, the ISO string, and `recordedAt`, which an edit keeps, so an entry keeps its place
among the day's. Six of its stored names are the ones Phase 0's probe already created in
CloudKit Development, so their types match; `date` is new. A row whose stored facts make no
entry is left out of every figure, never guessed at. A spending write touches no drink and
no no-alcohol marker. The plan's Phase 2 note has the rest, including the CloudKit step.


## Note, 2026-12-16 — an average of what was recorded (ADR-0069)

The owner chose an average for spending on Trends. It is a mean of what was recorded, not a
figure to aim at: the finished bars with something recorded, in one currency, never the bar
in progress and never a bar with nothing in it, which would count unknown as zero. It is
printed as a sentence under the chart ("Average $290.13 a month, from 8 months with
spending.") and never drawn as a line across the bars, where on money it could read as the
limit this ADR refuses. No comparison is made against it, and no colour.
