# 0070 — A no-alcohol record is a date, read back from the instant it stores

**Status:** accepted · **Date:** 2026-12-22 · **Relates to:** ADR-0011 (the backstop);
ADR-0025 (a Health zero is one of these records); ADR-0058 (Trends' window); ADR-0066
(a spending entry's date)

## Context

A no-alcohol record (`AlcoholFreeDay`) stores one instant: the first moment of its day, in
the time zone it was made in. Everything that asked whether a day was recorded compared that
instant with the first moment of the day *here*. The two are equal only in a zone that shares
the clock. So a reader who flew from New York to London, or moved there, found every
no-alcohol day of their log blank: on the calendar, on Today, on Trends, in the export and on
the watch. Each of those days could then be recorded a second time, or filled with drinks by
a drag. Flying home put them back.

The records had carried this as a known limit since the 1.2 review ("alcohol-free markers
stored as instants"; ADR-0058's readings), and a review of the whole repository listed it as
item 12 on 2026-12-21, proposing a new stored field.

**A new field was the obvious repair, and it costs more than it looks.** It is schema version
4 and a CloudKit Production deploy; a 1.8 build cannot open a store it has migrated; and
every record already stored, and every one a 1.8 device goes on writing to the same account,
has no such field, so the date would still have to be worked out from the instant for those.

**The instant is nearly enough by itself.** A date's first moment comes, in one zone or
another, from 14 hours before UTC's own to 12 hours after it. That is 26 hours, but nearly
every zone keeps to the same 24 of them, which belong to one date only.

## Decision

**A no-alcohol record is about a date, and is that date wherever it is read.** The owner
chose this over the new field on 2026-12-22 ("go with your picks", given both).

`MarkerDay.start(of:in:)`, in the core package, reads it:

1. An instant that is the first moment of a day here is that day. This is every record made
   here, and exactly what was read before.
2. Otherwise, the date is the one UTC is on 13 hours and 59 minutes later, and the day is the
   first moment of that date here.

Nothing asks a record's instant which day it is: the screens and the export go through
`AlcoholFreeDay.start(in:)` or `marks(_:in:)`, and the repository fetches `MarkerDay.reach`
to each side and then asks. `AlcoholFreeDayTests` reads the screens' sources for one that
does not.

## Consequences

- **No schema change and no CloudKit step.** What is stored is what 1.8 stores, so a 1.8
  device on the same account reads its own records as it always did.
- **At home nothing changes.** The Calendar and Trends drew the same pixels before and after.
- **Four zones are a day out when read from anywhere else**, of the 443 Foundation lists:
  Kiritimati (14 hours ahead of UTC, whose midnight is also Honolulu's for the date before),
  and Midway, Niue and Pago Pago (11 behind, whose midnight is also Auckland's in summer for
  the date after). At home there they are right, by the first rule. Before this, a record
  made in any zone was on no day at all once its reader had left it.
- **A drink still moves and a record does not.** A drink is an instant, so one logged at 08:00
  on the 4th in Tokyo is on the evening of the 3rd in New York. It cleared the 4th's record
  where it was logged; back home the 3rd can hold both a record and that drink, and the drink
  wins, as it does while two devices' writes merge (`DayIntensity.bucket`, ADR-0015).
- **A record made or taken back away from home is made or taken back at home**, which it was
  not before.
- Reading a record costs a little more than reading its instant: about a microsecond at home
  and two or three away, on the Mac it was measured on.
- The product contract moves *entries* to another day when the zone changes
  (`domain/aggregation.md`) and does not mention these records, so nothing there is wrong.

## Verification

- Tier 1 (`MarkerDayTests`): records made in every zone Foundation lists but the four, on a
  winter and a summer date, read in eight zones from Honolulu to Auckland; every zone at home;
  the four; a day with no midnight (Santiago); the Buddhist and Japanese calendars.
- Tier 2 (`AlcoholFreeDayTests`): recording, filling, taking back, logging a drink and taking
  in Health's samples, all in another zone than the record's.
- Put back piece by piece, the old reading fails them, in the package, in the repository and
  in each screen.
- Tier 3, on an iOS 27.2 simulator: one log with eight no-alcohol days made in New York,
  opened in Tokyo and in London. Before, the calendar showed none of them and its card counted
  0; after, all eight on their dates.
- **Not seen:** a phone that has really changed zone with the app open, and the watch.

## How to reopen

- A reader in one of the four zones reports it, or a zone people live in moves to 14 hours
  ahead or 11 behind.
- Schema version 4 comes for another reason. Then store the date beside the instant, as a
  spending entry does (ADR-0066), and keep this rule for the records without one.
