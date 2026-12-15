# 0067 — An amount is minor units in its own currency, never converted

**Status:** accepted · **Date:** 2026-12-13 · **Relates to:** ADR-0066 (what a spending
entry is); invariant 3 (region is a lens); `docs/spending-phase-0-findings.md` items 2, 3
and 4; `docs/privacy-policy.md` ("No third-party services")

## Context

How an amount is stored, summed, entered and shown. Phase 0 measured each.

- **Storage (item 3).** A SwiftData `Decimal` is stored as a double: a `DECIMAL` column
  that SQLite fills with a REAL. Amounts came back exact up to 15 significant digits, and an
  18-digit amount came back rounded. An `Int64` came back exact every time.
- **Sync (item 2).** On the owner's devices, a probe build's `Int64` amount and its scale
  reached CloudKit Development as 64-bit integer fields. ¥9,007,199,254,740,993 (2^53 + 1,
  which no double can hold) came back exact. The watch's build, which has no spending
  model, kept syncing when the records arrived.
- **Entry (item 4).** Every lenient reader misreads, with no error. Foundation's
  `FormatStyle` takes the other decimal separator as grouping: "12,50" reads 1,250 in the
  US, and "12.50" reads 1,250 in Germany. SwiftUI's own
  `TextField(value:format: .currency(code:))` saved 12.50 as 1,250 in three regions, on an
  Egyptian phone from the system keypad's own keys. The app runs in English with the
  region's formats (`en_DE`, `en_JP`, `en_EG`), and in Egypt the keypad types Arabic-Indic
  digits and U+066B while the app's separator is ".".
- **Currency.** The app has no networking code of its own, so it cannot hold an exchange
  rate. And a currency cannot be a display lens the way region is (invariant 3): a region
  re-expresses one physical fact in another unit, but $9 has no offline re-expression in
  pounds.

## Decision

**Stored:** an amount is an `Int64` count of its currency's minor units, how many decimal
places those units have (0 to 4, ISO 4217's range), and the currency's three-letter code
in upper case (`MoneyAmount`). The scale is stored with each amount, never looked up when
the amount is read, so a stored amount does not depend on the currency table of the OS that
reads it. For the same reason the code's form is checked, not whether this OS lists it: a
currency added to ISO 4217 after an OS shipped is still three letters. Never a `Double`,
and not a stored `Decimal`, which is a double on disk. An amount is positive (ADR-0066).

**Summed:** as `Decimal`, minor units × 10^−scale. That is exact to 38 digits, and it adds
two amounts of one currency at different scales by their value. This replaces the
findings' "sums stay in `Int64`" (item 3), which could overflow and could not add two
scales.

**Never converted, never mixed.** Totals are per currency, one `SpendingTotal` each,
ordered by code in the domain; the app may put the reader's own currency first. Nothing
holds an exchange rate, and nothing adds two currencies. A reader who spends in two
currencies sees two totals.

**A new entry's currency** is the device's (`Locale.current.currency`), stored with the
entry. Whether and how the sheet offers another one, for a purchase abroad, is Phase 3's to
draw: the canvas did not, and the domain takes any three-letter code. *(Drawn and decided on
2026-12-14: a list per entry, the amendment below.)* A new entry's scale
is the number of fraction digits Foundation's currency formatting shows the currency with,
read in the POSIX locale (`CurrencyDigits`): 2 for USD, GBP, EUR and EGP, 0 for JPY and
ISK, 3 for KWD. That is Apple's data, not ISO 4217's. For a few currencies ISO lists a
minor unit nobody uses and Apple shows none: on macOS 26, HUF, IDR, COP and PKR take 0
where ISO 4217 says 2. Following the formatter keeps the field and the display in
agreement, so the field never takes a digit the amount would be shown without. Android's
platform data may differ; each platform follows its own, and the stored scale travels with
each amount.

**Entered:** the design's quick amounts come first (chips from $5 to $100, then Other), so
most entries are never typed. *(Only in the currencies the amendment of 2026-12-14 lists;
in any other, the field alone.)* Other is a plain text field that the app reads with its own
strict parser (`AmountParser`):

- digits of any script: Latin, Arabic-Indic, Persian, full-width;
- at most one decimal separator, either the app locale's own or U+066B, the Arabic decimal
  separator, which is never a grouping mark;
- no more fraction digits than the currency's minor unit, and no separator at all for a
  currency without one, which also gets a keypad with no decimal key (`.numberPad`);
- spaces around the amount trimmed; grouping marks, the other separator, signs, symbols,
  spaces inside, and anything too large for 64 bits refused, never skipped or guessed.

No `TextField(value:format:)` and no `FormatStyle` parse for money. Before saving, the
sheet shows the amount as it will be stored, formatted back from the minor units. That
preview is the defence against a misplaced digit; there is no upper limit below 64 bits.

**Shown:** by the app, with `Decimal.FormatStyle.Currency` in the reader's locale. The core
package holds no formatted amount. What VoiceOver should say for an amount is Phase 3's to
check on a device: Foundation's full-name form reads "12,50 € euros" in Germany, so it
cannot be the spoken label as it is (item 4).

## Consequences

- An amount is exact from the field to iCloud and back, and every sum is exact.
- A reader who travels sees a total per currency, never a single figure. That is honest and
  needs no network. It is also less useful than a converted total, which this app cannot
  make.
- The strict field refuses some forms a reader might type, such as "1,250.00" in the US.
  The quick amounts and the formatted preview keep that from being a burden. If readers
  report refused input, the reopen below is the route.
- Until Phase 3 decides how to pick another currency, an entry made abroad is in the phone's
  currency, not the one paid in. *(Decided on 2026-12-14: the amendment below.)*
- An amount is three stored fields, and Android's contract carries the same three.

## How to reopen

- **Conversion** needs exchange rates: a network request, or a bundled table that goes out
  of date. Either changes what the privacy policy says about networking, so reopen only
  with that change argued.
- **A more forgiving field**, if readers report refused input in numbers: accept the
  locale's grouping mark in its own positions only, never the other separator, and keep the
  preview.
- **A different stored type**: only if SwiftData stops storing a `Decimal` as a double,
  shown the way item 3 showed that it does.

## Amendment (2026-12-14): another currency per entry, and quick amounts where they fit

Phase 3 put two questions to the owner, each with three options and a recommendation, in
semmes/DrinkTracker#205's description. The answer to both: *"Yes, as recommended."*

**Another currency, for a purchase abroad: a list per entry.** The code under the sheet's
amount, the design's "USD ▾", opens a list (`CurrencyPicker`, ordered by `CurrencyChoices`):

- the device's currency first, with "New entries start in this currency." under it;
- then "Used before": the log's other currencies, the most recently recorded first, by when
  each entry was written (`DrinkRepository.spendingCurrencyCodesOrThrow()`), so the last
  trip's currency comes first;
- then "All currencies": every other code in Foundation's `Locale.commonISOCurrencyCodes`
  (159 on macOS 26.6, every one named), by its name in the reader's language, except the
  six withdrawn ones that list still holds (HRK, BGN, ANG, CUC, SLL and VEF);
- search over names and codes, ignoring case and accents.

Each currency appears once. The entry's own currency is listed even when no list holds it,
such as a code an OS added later, and a withdrawn currency stays reachable through "Used
before" for an entry already in one. If the log's currencies cannot be read, "Used before"
is left out. That costs a search, never a figure, so ADR-0004's rule for figures does not
apply. A device whose region has no currency, which Foundation reports as XXX (Antarctica's
on iOS 27.2), starts new entries in US dollars, as a device with no currency at all did.

A pick is that entry's alone and nothing stores it, so the next new entry starts in the
device's currency again and a trip leaves nothing behind. An edit starts in the entry's own
currency and keeps its stored scale while that currency stays. Changed, it takes the
formatter's scale for the new one, as a new entry would. Not taken: the device's currency
only (convert in your head), and a list that remembers the last pick until it is changed
back.

**Quick amounts: only where $5 to $100 is the right money.** The chips, 5, 10, 20, 40, 60,
80 and 100 whole units, show only in a currency whose unit is worth from half a US dollar to
one and a half (`QuickAmounts`). The list was drawn once, from 2025's exchange rates, and
does not follow them. The rates are the reasoning; nothing holds one and nothing converts
an amount. It has 23 currencies:

- the seven the answer named: USD, EUR, GBP, CAD, AUD, NZD and CHF;
- the Singapore dollar, which sits among them;
- the currencies pegged at par to one of those: BSD, BMD and PAB to the US dollar; GIP, FKP
  and SHP to the pound; BND to the Singapore dollar;
- the currencies pegged inside the range: the Cayman dollar at $1.20, the Jordanian dinar
  at about $1.41, the manat at about $0.59, the Bosnian mark (pegged to the euro) at about
  $0.59, the Caribbean guilder and the Aruban florin at about $0.56, and the Belize and
  Barbados dollars at $0.50.

Left out are the withdrawn currencies Foundation still lists (ANG, replaced by XCG in 2025;
BGN, by the euro in 2026; CUC, in 2021). So is every currency outside the range. Below it a
chip is the wrong money (¥5, ₩100). Above it the chips overshoot: 100 Bahraini dinars is
about $265.

In any other currency the amount field alone is the amount, so there is never a wrong chip.
Not taken: chips scaled by a built-in table of prices, which guesses at prices, and chips
from the reader's own recent amounts, which change under the reader.

**Changing the currency with an amount already chosen:**

- a chip carries over to a currency that has them ($20 becomes €20);
- to a currency without chips, the choice moves to the field and keeps anything typed in it,
  so $20 never becomes ¥20, and the chip is set aside: it comes back on a change to a
  currency with chips while the field is still empty;
- an amount typed before a change to a currency with fewer decimal places stays as typed and
  reads as no amount, the dash with Save off, until it is corrected. The strict parser
  refuses it and never trims it, the rule above.

Every rule above about the amount is `SpendingAmountDraft`'s, a value in the core package
that the sheet draws; it and `CurrencyChoices` are tested at tier 1.

### The review (2026-12-14)

An independent review of the build found nothing that saves a wrong amount, scale or
currency, and these, all acted on the same day:

- the list offered the six withdrawn currencies, and a search for "Netherlands",
  "Croatia" or "Bulgaria" found only the old guilder, kuna or lev, which would have filed a
  round in Amsterdam under a currency no one uses; they are left out, as above;
- the tests could not tell a sort by name from a sort by code, and three more changes to
  the order went unseen; the fixtures now catch all four;
- the currency button's Voice Control name was "Currency" while it shows "USD", so "Tap USD"
  reached nothing (WCAG 2.5.3); its input labels now include the code and the name;
- the Bosnian mark was missing by the list's own rule; it is the 23rd currency;
- at the two largest standard text sizes four chips across cut an amount written with its
  code to "CHF 1…"; they go three across there;
- a chip changed to a currency without chips and back was lost; it is set aside and
  restored, as above;
- the sheet's money rules had no test at any tier; they are `SpendingAmountDraft` now;
- XXX was taken for a currency, above.

Not taken: focusing the field on its own where it is the only input. The owner's phone test
the same day made the amount at the top a way into the field instead.

A second review the same evening, of the phone test's changes, found three paths in the
draft that bent the rules above, all closed with tier-1 tests:

- a tap on the amount wrote the chip's amount into the field; picking another chip then
  left that text behind, hidden, and a change to a currency without chips brought it back
  as the amount (MX$40 after $40, the tap, then $60). Text the tap supplied now goes when
  a chip is picked without changing it, and a change to a currency without chips clears
  the field when a chip was the choice;
- a tap on the amount in a currency without chips dropped a chip set aside; the tap now
  only moves focus there;
- a chip in an edit stored at a scale other than the formatter's saved at the formatter's
  scale; chips now take the edit's scale while its currency stays, and such an edit opens
  on its chip.

### Consequences

- An entry made abroad is in the currency paid, at the cost of one more tap when it is not
  the device's; a reader who records a week abroad picks it for each entry.
- A reader whose currency is outside the list types every amount, as the design's Other
  did.
- Four strings reached the app catalog: "Currency", "Used before", "All currencies" and
  "New entries start in this currency.".
- A withdrawn currency is not found by search. It still heads the list on a device whose
  region reports it, and stays under "Used before" for an entry already in it.
- The list is static. A currency that moves far from the range keeps or lacks chips until
  the list is changed.
- Android's contract carries the same list and the same order (semmes/tallyist-product#13).

### How to reopen

- **Add a currency to the list** when readers who spend in it ask for chips; its unit should
  sit in the range, or the chips are the wrong money.
- **Remember the last pick** (the option not taken) if readers report picking the same
  currency for every entry of a long trip.
- **Chips for every currency**, by a table or by recent amounts, if readers outside the list
  ask for them; either needs its own argument about what a chip may claim.

## Note (2026-12-14): one figure under a date, and the one place a sum is shortened

The calendar's month grid shows a day's spending under its date (the owner's pick of the
design canvas's "The calendar month, both at once"), and a cell has room for one figure.
So the cell shows one currency's sum, the reader's own first by this record's ordering,
and a "+" after it on a day with spending in another currency. The other sums are never
added in, and VoiceOver says every one ("spent $24 and £10"); the day sheet lists them.

A sum is written as everywhere else, `SpendingMoney.text`, with nothing rounded away. A
figure too wide for the cell is drawn smaller, never below half its size. Only one that
fits at none of those sizes is shortened, and the cell marks how. From a thousand up it is
Foundation's compact name, "$1.2K", "₩154K", "Rp 250K", whose letter says so. Below a
thousand it is whole units after "≈", "≈ KWD 16", the app's mark for an approximate
figure, because the compact name rounds there with no letter at all: the review of the
same evening found "KWD 16" for KWD 15.500 and "AED 512" for AED 512.50. The owner kept
the "≈" that evening (*"Keep ≈"*) over the other way out, the exact sum drawn at whatever
size fits, however small. That is the one place a sum is shortened. It meets won, rupiah and dong sums on most days, and a sum
written with a currency's code and its cents on a small phone. A sum already whole, or
one that would round to nothing, is written exactly. The cell measures each size itself,
so an exact figure is never cut short.
