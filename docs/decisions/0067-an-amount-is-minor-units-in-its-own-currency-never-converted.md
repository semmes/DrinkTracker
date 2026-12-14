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
draw: the canvas did not, and the domain takes any three-letter code. A new entry's scale
is the number of fraction digits Foundation's currency formatting shows the currency with,
read in the POSIX locale (`CurrencyDigits`): 2 for USD, GBP, EUR and EGP, 0 for JPY and
ISK, 3 for KWD. That is Apple's data, not ISO 4217's. For a few currencies ISO lists a
minor unit nobody uses and Apple shows none: on macOS 26, HUF, IDR, COP and PKR take 0
where ISO 4217 says 2. Following the formatter keeps the field and the display in
agreement, so the field never takes a digit the amount would be shown without. Android's
platform data may differ; each platform follows its own, and the stored scale travels with
each amount.

**Entered:** the design's quick amounts come first (chips from $5 to $100, then Other), so
most entries are never typed. Other is a plain text field that the app reads with its own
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
  currency, not the one paid in.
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
