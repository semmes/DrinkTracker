# Recording what drinking costs — Phase 0 findings

Companion to `docs/tallyist-spending-plan.md`. Research only: no product code was
written to produce any of this.

**Item 1 is answered (2026-12-13), items 3 and 4 in their local parts the same day, item
6, the design, is drawn and decided (the owner's picks, and concept B for Today's icon
buttons), and items 5, 4's simulator part and 2 (with the rest of 3) ran the same evening.
Every item has an answer; what is left is the owner's look for the same request elsewhere
(item 1). Decision 0 followed on 2026-12-13: build it (the plan's dated block; Phase 1 is
ADR-0066 to ADR-0068).** Each answer says what is true, how it is known, and what it
forces. Where a thing could
not be verified it says **unverified**, in those words, as
`docs/health-pairing-phase-0-findings.md` does. The local probes ran on macOS 26.6.2 with
Xcode 27.2 (Swift 6.4.2), as scratch programs outside the repository; no product code.

---

## Item 1: the requester and the evidence

### The requester's answers

The owner sent the plan's six questions and passed the reply on, as written, on
2026-12-13. It is recorded here without the requester's name: summarized, with their own
words quoted where the wording matters. They answered in two paragraphs, not question by
question.

| The plan's question | Their answer |
|---|---|
| What would you do with the number? | See "the actual number month to month, year to year", "in hopes of obviously watching that number decline". Not a limit: "I don't think a budget feature is necessary". |
| At a bar, each drink's price or only the tab? | Not answered as asked. An approximate amount is enough: not "down to the dollars and cents, but factors of $5 or something". |
| At home, the bottle or the glass? | Not answered. |
| Adding it later rather than when logging a drink? | They would put the amount in "when I go to enter the number of drinks taken", which they called "cool and easy". Adding it later was not ruled out or asked about further. |
| More than one currency? | Not answered. |
| How do you keep track today? | Not answered. |

Offered unprompted:

- "a graphic that shows each month's amount spent";
- bar against home, "if you really wanted to get into it", which the owner had raised with
  them ("like you were saying");
- moving "that money saved" into an investing app, which they called "way more invasive"
  and at odds with the app's privacy.

### Other evidence

- **The owner's look** through support email, App Store reviews and Android feedback: not
  reported.
- **Tallyist's US product page shows no written reviews** (read 2026-12-13).
- **Market context, not demand.** The same product page's "You Might Also Like" shelf
  (2026-12-13) lists two apps for drinkers that already handle money: "Modraly: Drink
  Counter", subtitled "Units, Spend & Calories", and "GoSober", whose description offers a
  figure for "how much money you're saving by not drinking" and "savings goals". So money
  is common in the category, and its most visible framing there is the savings figure and
  the goal, both refused by this plan.

### What the answers force, decision by decision

- **0, whether to build it: the plan stays open.** Its one stop was a budget, and the
  requester does not want one. It is still one request, answered by one person. The owner
  asked the same day to pick spending up for 1.7 and passed the answers on as context for
  product decisions, not as requirements.
- **1, entries separate from the drinks: borne out.** What they describe is one
  approximate amount for the occasion, not a price on each drink, which is model (a)'s
  spending entry.
- **2, no budget: agreed**, in their first sentence.
- **3, where it is entered: the owner's Today link is borne out.** "When I go to enter the
  number of drinks" is what the "Add spending" link beside "Add specific" gives, and the
  day sheet's section gives the same for a past day, with nothing added to ＋. The owner
  chose the link on 2026-12-10, against this plan's recommendation.
- **4, where it shows: a chart of the months, for the design.** The plan's Trends card
  gives the range's totals. They ask for each month's amount as a graphic, which at Year
  is twelve monthly bars. Two rules meet that chart and must survive it:
  - **Unknown is not zero.** A month with no entries draws no bar and must not read as $0,
    or a month the reader stopped recording would look like the decline they hope to see
    (ADR-0033's lesson: stopping logging must never look like progress).
  - **Figures, not verdicts.** "Watching that number decline" is the reader's own reading,
    and the chart lets them do it. It draws no arrow, no change from last month and no
    colour for less (ADR-0026's "never a delta between windows", ADR-0006).
- **5, the tag: no new evidence.** The requester raised bar against home only after the
  owner did, and only "if you really wanted to get into it". It stays in the first version
  by the owner's decision of 2026-12-10; this plan had recommended a later version.
- **6, currency: unanswered, unchanged.**
- **New, for item 6: quick amounts.** An approximate amount in steps of $5 argues for a
  spending sheet that offers a few amounts to tap as well as one to type, with the stored
  amount exact either way (a typed 12.50 stays 12.50). What a step is in pounds, euros or
  yen is item 4's to find out.
- **Refused: money saved, and investing it.** "Money saved" is refused by name in the
  plan's "Rules that survive". Sending money to a brokerage needs a network connection and a
  third party, and the app has neither (`docs/privacy-policy.md`, "No third-party
  services"). The requester expected as much.

### What item 1 leaves open

The bottle against the glass at home, currencies, and what they use today. The design
should not wait on them: model (a) records money that left the reader's pocket, which
covers a bottle bought for the week whether or not it is drunk that day.

---

## Item 3: how money is stored (local part)

**Apple, published.** Core Data's rules for a CloudKit-backed model list what is not
supported: "`Undefined` and `objectID` attribute types aren't supported." (*Creating a Core
Data Model for CloudKit*, read as JSON 2026-12-13). So both a `Decimal` and an `Int64`
attribute are allowed. How mirroring writes a `Decimal` into a CloudKit record is not
published: **unverified** until item 2's devices export one.

**Observed: a SwiftData `Decimal` is a double on disk.** A scratch SwiftData model with both
forms, saved to a SQLite store and read back through a new container:

- The `Decimal` attribute is a `DECIMAL` column, which SQLite treats as numeric, so a
  fractional amount is stored as a REAL, an IEEE double (`typeof` reads `real`; 1500 is
  stored as an integer).
- Read back, every amount with up to 15 significant digits came out exact: 12.50, 0.01,
  0.1 + 0.2 summed as a `Decimal`, 12.345 KWD, 1500 JPY, 48,213.75 and
  1,234,567,890,123.45. An 18-digit amount did not: 1,234,567,890,123,456.78 came back
  1,234,567,890,123,460.
- An `Int64` of minor units came back exact in every case, the 18-digit one included.

**What it forces.** The plan's "never a `Double`" rules out a SwiftData `Decimal` too,
because that is what it stores. The amount is an `Int64` of minor units beside the
currency code, and the entry also stores its own scale (2 for cents, 0 for yen, 3 for fils)
rather than deriving it from the code when read, so a stored amount never depends on the
currency table of the OS reading it. Sums stay in `Int64`, which holds about 9.2 × 10¹⁸
minor units. *(Phase 1 sums as `Decimal` instead, which is exact and adds two scales by
value: ADR-0067.)*

## Item 4: entering and showing amounts (local part)

**Observed with Foundation's formatters** on macOS, in six locales: `en_US`, `en_GB`,
`de_DE`, `ja_JP` and two with Arabic-Indic digits, `ar_EG` and `ar_SA`.

- **Each locale's default currency** (`Locale.currency`): USD, GBP, EUR, JPY, EGP and SAR.
- **Minor units** (a currency formatter's `maximumFractionDigits`): 2 for USD, GBP, EUR, EGP
  and SAR; 0 for JPY, ISK and CLP; 3 for KWD.
- **Display** (`Decimal.FormatStyle.Currency`): "$12.50", "£12.50", "12,50 €",
  "‏١٢٫٥٠ ج.م.‏" in Arabic-Indic digits with right-to-left marks, and "¥12" for 12.5 yen,
  rounded half to even, since yen have no minor unit.
- **Parsing is lenient in a way that costs a factor of 100.** Parsed with the locale's own
  number format, the other decimal separator is taken as a grouping separator and dropped,
  with no error: "12,50" reads 1250 in `en_US`, `en_GB` and `ja_JP`, and "12.50" reads
  1250 in `de_DE`, `ar_EG` and `ar_SA`. Arabic-Indic "١٢٫٥٠" reads 1250 in `en_US` and 12.5
  in the Arabic locales and `de_DE`. Full-width "１２" reads 12 everywhere.

**What it forces.** The amount cannot be free text parsed leniently: a pasted "12.50" on a
German phone would record €1,250. The field accepts only the locale's decimal separator
and no more fraction digits than the currency has (none for yen), and refuses the rest
rather than guessing. Quick amounts, the requester's "factors of $5", keep most entries
from being typed at all. Foundation has no notion of a sensible step for a currency, so the
steps (5 dollars, but not 5 yen) are the design's to set. The simulator part ran the same
evening (next section) and adds one exception: in Egypt the keypad's own decimal key is not
the app's separator.

## Item 4: the simulator part (2026-12-13)

**Run on a throwaway iPhone 17 Pro (iOS 27.2)**, with the system's region and language set
for each run: the US, the UK, Germany, Japan and Egypt. A scratch screen was added to a
copy of `main`, never this tree. It held two fields, both with `.keyboardType(.decimalPad)`:
- a strict field, which takes digits of any script, the app locale's own decimal separator
  once, and no more fraction digits than the currency has;
- SwiftUI's own `TextField(value:format: .currency(code:))`.
It also ran a table of sample strings through each of Foundation's parsers. Its
results, screenshots and code are in the untracked `Claude outputs/spending-item4/`.

**The app runs in English with the region's formats.** Tallyist ships in English only, so
iOS runs it as `en_DE` on a German phone (comma decimals, euros), `en_JP` on a Japanese one
(yen, no minor unit) and `en_EG` on an Egyptian one. The last means Latin digits and "."
for the decimal, while the phone itself shows Arabic-Indic digits.

**The decimal keypad:**
- **The US, the UK and Japan** offer "." beside the 0, and **Germany** offers ",". The key
  follows the region, and there it matches the app's separator.
- **Japan** offers "." although yen have no minor unit: the keypad does not know the
  currency.
- **Egypt** offers Arabic-Indic digits and the Arabic decimal separator, U+066B, which is
  the system's format rather than the app's `en_EG`. So the keypad's decimal key is not the
  app's separator.

**A hardware keyboard and a paste put anything in the field.** The keypad's limits are the
keypad's alone. A hardware-typed "12,50" in the US, and a pasted "12,50" and "12.50" in the
US and Germany, all reached the field as typed.

**What each parser made of it** (iOS 27.2, matching item 4's local part on macOS):
- **SwiftUI's own currency field misread, with no error:**
  - US: a hardware-typed "12,50" was saved as $1,250.00.
  - Germany: a pasted "12.50" was saved as 1,250, with the field still showing "12.50".
  - Japan: a pasted "12.5" was saved as 12.5 yen, shown as "¥12".
  - **Egypt: ١٢٫٥٠ typed on the system's own keypad was saved as EGP 1,250.00.**
- **Foundation's newer `FormatStyle` parse** did the same throughout the table. It read the
  other separator as grouping (a factor of 100), read "1.250,50" as 1.25 in the US and
  "12.5" as 12 in Germany, and read Arabic-Indic "١٢٫٥٠" as 1,250 in the US, the UK, Japan
  and Egypt.
- **The older `NumberFormatter`** refused the forms with the wrong separator, but still
  read "12.505" as 12,505 in Germany, a valid German grouping.
- **The strict field** refused every wrong form. It took the keypad's own input in the US,
  the UK, Germany and Japan (whole yen). **In Egypt it refused the keypad's decimal key**,
  U+066B, because the app's separator is ".".

**What it forces:**
- **No `TextField(value:format:)` for money**, and no `FormatStyle` or lenient parse of
  what was typed. The field is text, and the app parses it itself.
- **The parser accepts digits of any script.** It accepts as the decimal separator the app
  locale's own and U+066B, the Arabic decimal separator, which is never a grouping mark;
  it refuses every other mark. That makes the Egyptian keypad work and still refuses a "."
  in Germany.
- **A currency with no minor unit gets a keypad with no decimal key** (`.numberPad`), and
  the parser still refuses a separator that arrives by paste or hardware keyboard.
- **The sheet shows the amount as it will be stored**, formatted back from the minor units,
  so what the parser made of the text is visible before saving.

**VoiceOver: not run.** The simulator has no VoiceOver. What the app would hand it is the
formatted amount: "$24.00", "£24.00", "24,00 €", "¥24", "EGP 24.00". Foundation's
full-name presentation reads "12.50 US dollars", "12.50 British pounds", "12 Japanese yen"
and "12.50 Egyptian pounds". In Germany it reads "12,50 € euros", so it cannot be used as a
spoken label as it is. **Unverified:** what VoiceOver speaks for each, which is a device
check for Phase 3.

---

## Item 6: the design

**Drawn** on a Design canvas, https://claude.ai/artifact/EWxARWff3yxm4NXHYxvF7V, private to
the owner, with the Tallyist Design System installed. The generator, its renders and a
README are in the untracked `Claude outputs/spending-design/`. Seventeen boards in
Tallyist's look, from a made-up log and never the owner's: Today with spending, an empty
Today, the spending sheet two ways, the day sheet, History two ways, Trends two ways, the
Settings switch, the calendar's Month card with a spending line, and a fourth row of six
for the icon buttons below.

**The owner's answers before drawing (2026-12-13):** a quiet "Spent today" line on Today,
under Add spending, only once the day has an entry, which opens the day sheet; no note
field on an entry; Where is Out or Home, optional, with nothing chosen until tapped; and
both Trends versions drawn to choose from.

**The owner's picks (2026-12-13):**

- **The sheet: quick amounts as chips** ($5, $10, $20, $40, $60, $80, $100 and Other, which
  takes an exact amount), over Where and Day. Not the $5 stepper.
- **History: spending rows among each day's drinks**, and History's ＋ becomes a menu of
  "Add a drink" and "Add spending". Not one summary row a day.
- **Trends: bars by month** at Year, under the total, the entry count and the split by
  Out, Home and not tagged. A month with nothing recorded draws no bar and is never $0.
  The bars are a neutral ink, since spending never colours anything. Not totals only.
- **The calendar: yes.** The Month card gains a "Spending recorded" line, and the Year card
  matches. It never reaches the share image.
- **"Add specific" becomes "Add drink type"** on Today, so it is not confused with "Add
  spending". It needs no spending, so it was built the same day for 1.7 (ADR-0034's
  amendment of 2026-12-13), through the 1.4.3 review.

**Decided by the drawing, open to the owner:** the sheet asks for a day, not a time, so a
tab paid after midnight can go on the evening it belongs to.

**Icon buttons: B, approved by the owner (2026-12-13).** The owner asked the same day for
one or two concepts of icon buttons, so a reader sees at a glance whether they are adding a
drink or spending. Four were designed and scored by three judges (clarity and one-handed
reach; fit with the design system and ADR-0034; accessibility), and the best two are the
canvas's fourth row, "Telling drinks and spending apart", each on a day with drinks and on
an empty day. Both show only while Track spending is on. Both put the two adds side by side
under the counter, drinks first, in the same accent (money never gets a colour), with the
quiet Spent line under them and "Logged today" left as a plain heading. Neither adds a
filled or round control, so the ＋ stays the app's one filled circle.

- **A, a labelled glass pair (not picked):** two buttons on interactive glass, 175 × 48pt
  on a 402pt phone, each a glyph and its words. It would have brought a button row back
  under the counter for readers who turn spending on, and its blue words measure 4.48:1 on
  dark glass (#3987e5 on #202020), under 4.5:1, so they would have turned white in dark
  mode.
- **B, glyphs with captions (approved):** each add is a 28pt glyph over its words in the
  1.7 link's font, with no ground: ADR-0034's quiet style, with a bigger picture doing the
  work. Its blue is on the page, 5.39:1 on white and 5.77:1 on black, so it needs no new
  colour. Its risk, accepted with it: it may read less like a button, and like a second tab
  bar.

B needs two new glyphs: `tally.types`, the app's wine glass beside its mug, meaning a drink
with its type (the drop already means an untyped drink, and is the pill's Standard drink
segment); and `tally.spending`, a filled receipt with no currency sign, right in any
currency. With the switch off, Today is 1.7 with "Add specific" renamed "Add drink type".
Not chosen in the workflow: each link keeping its place with a small glyph (its order flips
between a day with drinks and an empty day, and it was the quietest answer to an ask for
icon buttons), and icon-only tiles at the end of a "Spent today" and a "Logged today" line
(the owner's words leave the screen exactly where they tell the adds apart). Still open,
for Phase 1: the Spent line at 13pt, where the boards first drew 15; and whether the
renamed link gains a VoiceOver hint. The canvas's − and ＋ are now drawn where the app draws
them, 26pt from the tile. The contrast figures are computed from the accent's two values
(#256abf light, #3987e5 dark); the dark glass's #202020 is the design workflow's reading of
the app's renders and is **unverified** here.

**What the design adds to Phases 1 to 3:** `tally.spending`, through
`scripts/make-drink-symbols.py`, which would replace the canvas's stroked stand-in on every
board, and `tally.types` for B; History's ＋ as a menu; the Trends bars by the
range's grain (ADR-0059) in a neutral ink; the calendar cards' line, from the same
per-currency fold as Trends, one line per currency. The Today label change is already
built.

**Rows 5 and 6 (2026-12-14).** After the owner's phone test asked for other ways to show
spending over time and drinks with spending, the canvas gained two rows of options. The
owner kept Trends' bars by month for now and picked one board, "The calendar month, both
at once": the month grid's shade stays the drinks' and the day's spending goes under its
date as a figure on a neutral plate. Built the same day (the plan's Phase 3 note). The
other options, a line chart among them, stay on the canvas while the owner decides.

---

## Item 5: the migration (2026-12-13)

**Answered on scratch builds and throwaway simulators; no product code.** Scratch copies
of `main` at 92f392e (`git archive`), Xcode 27.2, iOS 27.2 simulators deleted afterwards.

**The V3 the probe used** follows `Shared/SchemaVersions.swift`'s recipe, step 1: V2's live
classes frozen as stored-property-only copies in `extension DrinkTrackerSchemaV2`;
`DrinkTrackerSchemaV3` listing the live `DrinkEntry` and `AlcoholFreeDay` and a new
`SpendingEntry`; a second lightweight stage; `CurrentSchema` pointed at V3. The
`SpendingEntry` was a probe of the shape, not the design: an id, the day, when it was
recorded, an `Int64` amount in minor units, the currency code and its scale, and an
optional tag, every property defaulted or optional and nothing unique. Phase 1's ADRs set
the real fields.

**A V2 store, written the recipe's way.** A throwaway test on main's code wrote a store
through the shared open path (`.automatic`, the plan, a file): a beer, a Health import
counting two, and two days recorded as no alcohol, one of them from Health (V2's field).
Then `PRAGMA wal_checkpoint(TRUNCATE); PRAGMA journal_mode=DELETE;`. It stays in the
scratchpad: the committed V2 fixtures are Phase 2's, written then from the last V2 commit,
as the recipe says.

**Every shipped shape opens under V3 (tier 2, four tests, all passed).** The two V1
fixtures and the V2 store each opened under the V3 plan in the extensions' configuration
(`.automatic` in a process with no iCloud entitlement, which a test bundle is):
- every row came through, every no-alcohol day kept its Health sample id, and there were
  no spending entries;
- each then took two spending entries, $24.00 tagged Out and ¥9,007,199,254,740,993
  untagged (2^53 + 1, which no double can hold), and a second container on the same file
  read both back exactly;
- persistent history held both inserts, under the writer's name;
- the store kept its UUID through the migration, and its model hashes gained
  `SpendingEntry`.
The plan's own pins held too: three versions, two stages, and the frozen V2 entities
named as the live ones.

**The widget opens the upgraded store first (tier 3, the recipe's step 3).**
- **Set-up:** a throwaway iPhone 17 Pro with main's build and its Home Screen widget
  placed. Two drinks were logged by taps in the app, so the store held the app's own
  history and the 18 tables iCloud mirroring keeps. The simulator has no iCloud account,
  but mirroring writes its bookkeeping anyway.
- **The update:** the V3 build was installed over it, and the app was not opened. Five
  seconds later the widget rebuilt, with no app activation before it (`widget: read 2 ·
  Widget` in the diagnostics timeline).
- **What the widget's process did:** it ran the lightweight migration itself, in place.
  The store kept its UUID, the drinks and the app's history; the new table appeared and the
  model became 3.0.0. All 18 mirroring tables kept their rows. Core Data recorded the
  migration as a history transaction ("com.apple.coredata.schemamigrator: lightweight
  migration…", from `com.shawnsemmes.DrinkTracker.Widget`). It also set
  `PFCloudKitMetadataNeedsZoneFetchAfterClientMigrationKey` in the store's metadata: Core
  Data's own note that mirroring must fetch the iCloud zone after an upgrade, set by a
  process that does not mirror.
- **The app's first open after it:** the V3 app opened on the first rung ("shared, CloudKit
  requested"), and its mirroring started for the same store UUID. It updated its record of
  the app's model (`PFCloudKitMetadataClientVersionHashesKey`, V2's hashes to V3's) and
  turned the store's note into `needsImport = 1` on the app's zone. Then it stopped for
  lack of an iCloud account (error 134400). It set none of its recovery flags (zone
  deleted, user purge, identity loss), and its log says nothing of a reset.
- **The control:** the same store, copied to a second throwaway simulator and upgraded by
  the app first. Its final state matches the widget-first one table by table: identity,
  rows, mirroring metadata, the zone's flag, model hashes. The only differences are which
  process wrote the migration's history entry, and the model cache's archive bytes; Core
  Data reads both cached models as the same model, with identical entity hashes.

**What it forces:**
- **The recipe holds for V3** as written: an additive model through a lightweight stage.
- **The widget-first path needs no guard.** A widget, and by the same code the watch
  complication, may run the migration: Core Data marks the store for mirroring, and the
  app's next open picks the mark up. Phase 2 should put this result into the recipe's
  step 3 in `Shared/SchemaVersions.swift`, which still says "unverified".
- **`Shared/` is not a synchronized folder**, though the plan's Phase 2 says it is. Each
  file there is listed in the project file per target. So a new `Shared/SpendingEntry.swift`
  needs a membership in every target that compiles the models (the app, the widget, the
  watch app, the complication, the test bundle) and a line in
  `scripts/verify-watch-setup.py`. The alternative is to put the model in
  `Shared/DrinkEntry.swift`, which has them already. The plan is corrected.

**Not verified:**
- **With an iCloud account:** that the zone import the flag asks for runs, and that
  nothing resets. Item 2 ran on real devices but gave its test build a store of its own,
  so this stays open for the release's TestFlight pass.
- **The watch complication opening first:** the same code, but not run on a watch
  simulator.
- **A V2 build opening a V3 store**, a downgrade: not run.

## Item 2: an older build meets spending records, and the rest of item 3 (2026-12-13)

**Run on the owner's iPhone 18 Pro and Apple Watch Series 12**, both on Xcode builds, so
both synced to CloudKit's Development environment. Simulators could not stand in: signing a
simulator in to iCloud failed three times with an HTTP 503 page from Apple's sign-in server
(`gsa.apple.com`), on iOS 27.2. Other tools report Apple's sign-in server answering some
clients that way since 20 November 2026.

**The set-up.** The phone got a scratch build of `main` at 43342aa with these changes,
never in this tree:
- V3 with a probe `SpendingEntry`, on iOS only, so the watch app inside the same build
  stayed V2.
- Its own store file (`spending-probe`), so the owner's real store was left untouched for
  the owner's normal build.
- Apple Health reads and writes switched off, so no test drink could reach Health and the
  normal build's place in the Health import did not move.
- A hook read from launch arguments, which added spending entries dated 1 January 2001,
  added or removed a test drink, and wrote a report.

The watch kept the watch app it had, an Xcode build of today's app (V2, no spending
model; its debug line confirmed a Debug build). Its store and log could not be read: this
Mac could not reach the watch.

**What happened:**
- **The phone's new store imported the account's Development data** (262 drinks and 202
  no-alcohol days) and synced with no failure.
- **Two spending entries exported:** $24.00 tagged Out, and ¥9,007,199,254,740,993 untagged.
  Read straight back from the zone, they are `CD_SpendingEntry` records.
  `CD_amountMinorUnits` and `CD_minorUnitScale` arrived as 64-bit integers (NSNumber "q"),
  and the yen amount came back exact. The currency and tag are strings, and the untagged
  entry has no tag field at all.
- **The watch received them and kept syncing.** A test cocktail added to today on the
  phone reached the watch in the same sync as the two spending records, and the watch
  showed 1 drink today. The owner pressed − on the watch, and the phone lost the cocktail
  on its next sync, with that sync successful and no failure recorded.
- **Cleanup** deleted both entries, after which the zone held no spending records. The
  owner's normal build (`main` at 43342aa) was then reinstalled on the phone, and it opens
  the original store.

**What it answers:**
- **An older build with no spending model keeps syncing in both directions** when spending
  records arrive, and shows nothing of them. Apple's guide to Core Data with CloudKit says
  new record types may be added after an app ships, but not what an older app does when
  one arrives. This was seen on a real device.
- **The amount's CloudKit type is a 64-bit integer field** and round-trips exactly, which
  settles the rest of item 3. Development learned the record type from the debug build's
  export. Production learns it only when the owner deploys the schema, before the first
  TestFlight build that carries spending (CLAUDE.md, "A schema change is also a CloudKit
  step").

**Not verified:**
- **The watch's own store and log.** The evidence is what the watch showed and what
  reached the phone, not whether it kept anything of the spending records internally.
- **Production**, which TestFlight and the App Store use: the same mirroring in a
  different environment. The release's TestFlight pass covers it.
- **Item 5's zone import after an upgrade on a real device.** The phone's test build used
  its own store, so nothing was upgraded in place.
- **A downgrade.**

**Left on the phone:** the test build's unused `spending-probe` store files in the App
Group container. Nothing reads them, and deleting the app removes them.
