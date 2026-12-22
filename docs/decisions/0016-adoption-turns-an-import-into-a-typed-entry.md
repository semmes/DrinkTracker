# 0016 — Adoption turns an import into a typed entry, and never touches Health

**Status:** accepted · **Date:** 2026-08-26 · **Relates to:** ADR-0014 (its
reopen path), ADR-0003 / PRD invariant 7, invariant 6 · **Amended by:** ADR-0071
(an adopted drink leaves the log when its sample is deleted)

## Context

ADR-0014 made imported Health drinks count-based and read-only, and named the
one legitimate door out: an *adoption* flow, where the user types in the real
size and strength — "creating precision that must be typed in", never relaxing
read-only to get there. The user asked for that flow (2026-08-26).

The design questions were where the typed facts go, what happens to the
mirror, and what Health sees.

## Decision

**Adoption rewrites the imported entry in place: same identity, same
timestamp, same external sample id — with the user's typed type, size, and
strength, and `countedDrinks` cleared.** Clearing the count is the single
switch that flips every downstream behaviour: the entry joins the real
standard-drink math under the region lens, renders like any logged drink, and
stops being treated as a mirror.

**Health is never touched.** Adoption goes through `DrinkStore.adopt`, not
`save`: `save` retires the old sample and writes a fresh one, and both halves
are wrong here — the old sample is *another app's* (HealthKit wouldn't let us
delete it, and it is the legitimate Health record), and writing our own would
double-count the drink in Health. The log learns; Health already knows.

**Keeping the external sample id is load-bearing twice.** It is the dedup key,
so a re-delivered sample (reset anchor, second device) finds the adopted entry
and inserts nothing — the count cannot resurrect. And its presence keeps the
entry out of the HealthKit backfill, so no second sample is ever written.

**Deletion sync no longer removes it.** `removeImportedEntries` only deletes
count-based rows; an adopted entry has typed-in facts and is Tallyist's own
record now. If the source app deletes its sample, the user's typed entry
stays — the mirror direction never inverts (ADR-0014's rule, inherited).
*(Reversed on 2026-12-22 by ADR-0071: it goes too, unless Health holds the drink
under another sample.)*

**Only single-count imports are adoptable** (`LoggedDrink.isAdoptable`). A
"3 drinks" sample cannot become one typed entry without breaking invariant 7
(quantity is N separate entries, never a count on one), and splitting it into
N entries has no honest Health story: only one entry can carry the sample id,
and the others would backfill fresh Tallyist samples on top of the external
one. Multi-count mirrors stay read-only.

**Surface:** the same conventions as editing — tap or leading-swipe
("Add details") on the imported row in History opens the detail sheet in an
adoption mode: type picker, size, strength, no time control (the sample's
timestamp is the one fact the import already has; adoption adds facts rather
than revising them), primary action "Save details".

## Consequences

- A switcher can upgrade their imported history one drink at a time, and each
  adopted drink starts responding to the region lens like everything else.
  Totals can change at the moment of adoption — from the flat count of 1 to
  what the typed facts compute — which is the feature being honest.
- Adoption is one-way. There is no "un-adopt": the count was the absence of
  facts, and facts, once stated, are edited like any entry's (the normal edit
  path opens up because the entry is no longer imported). The Health sample
  still exists unchanged, so nothing is lost at the source.
- After adoption, editing the entry goes through `DrinkStore.save`, which
  retires "its" sample and writes a Tallyist one. That converts the Health
  record from the external sample to ours — acceptable, because the user is
  now actively curating this entry in Tallyist — but it means the external
  app's sample is deleted only if HealthKit permits (it doesn't, for another
  app's data), leaving the external sample in place alongside ours. **This is
  the one known wrinkle:** an adopted-then-edited drink can appear twice in
  Health (once per app), never in Tallyist. Recorded here honestly; fixing it
  would need `save` to know an entry's sample is foreign, which is a
  follow-up if real use hits it.
- No schema change. Adoption is a value-level rewrite of fields that already
  exist, which is why it could ship before the next `VersionedSchema` bump.

## Amendment (2026-09-02): editing an adopted entry leaves Health alone

The wrinkle above had a second half, found in the 1.2 release review before
any user reported it. `DrinkStore.save` did not only write a Tallyist sample
beside the foreign one; it overwrote the row's `healthKitSampleID` with the
new sample's id — or with nil, when Health was not authorized at the time.
That id is the dedup key `importExternalSample` matches a re-delivered sample
against, and the guard that keeps the row out of the backfill queue. With it
gone, a second device, or a reinstall with a reset anchor, inserted a fresh
count-based mirror next to the typed entry: a duplicate in Tallyist, which
the consequences above say never happens. Remove-then-Undo took the same
path.

*Correction (2026-09-07):* it did not. `DeletionCoordinator.undo` re-saves
the deleted `LoggedDrink` *after* the hard delete, so `save` found no row
under its id and the retire switch below never ran — the undo took the
fresh-sample branch instead, wrote a Tallyist sample beside the other app's,
and overwrote the foreign id (or set it nil when unauthorized, queuing a
backfill). The 1.3 release review found it. `save` now decides which sample
to retire from the stored row's id *or, when the row is gone, the value's
own* — `HealthSampleRetirement` in the core package, every branch pinned at
tier 1 — so an undone adoption takes the same `foreign` → keep-the-id path
as an edit. The HealthKit half stays tier 4: adopt an import on a device,
Remove, Undo, and count the samples in the Health app.

**Decision.** `HealthKitService.deleteSample` now reports what it did:
`retired` (gone, or never there), `foreign` (another app's sample, which
Health would refuse and the app must not want to delete), or `kept`
(unauthorized, or the delete failed). `DrinkStore.save` writes a replacement
sample only after `retired`; after `foreign` or `kept` the row keeps the id it
had and nothing is written. Editing an adopted entry therefore changes what
the log knows and touches Health not at all, exactly as adoption itself does.
An edit made while Health access is revoked no longer orphans the previous
sample either: the row keeps pointing at it, and the next authorized edit
retires it as before.

The trade is that an adopted entry's time, if edited, is not reflected in
Health. That record belongs to the app that wrote it, and correcting it there
is the route the support page already gives.

Pinned at tier 2 (`editedAdoptionKeepsDedup`): a re-saved adoption that keeps
its foreign id is found by a re-delivered sample and stays out of the backfill
queue. The `deleteSample` outcome itself needs HealthKit, so it is tier 4 —
adopt, edit, and count the samples in the Health app.

## Amendment, 2026-12-22 — a sample the app may not see is still another app's

The amendment above read ownership off a query: a sample found under the row's id was ours or
`foreign`, and one not found was `retired`, "gone, or never there". With read access off, neither
holds. Apple: "If they denied permission, attempts to read data from HealthKit return only samples
that your app successfully saved to the HealthKit store." The other app's sample is there and does
not show, so editing an adopted drink wrote ours beside it and overwrote the foreign id: this
record's first wrinkle again, for anyone who lets Tallyist write to Health and not read it.

**Decision: the app replaces only a sample Health has shown to be its own.**
`HealthKitService.retireSample` asks Health to delete this app's sample for the entry and reads the
answer from how many it deleted. Health deletes nothing else ("Your app can delete only those
objects that it has previously saved to the HealthKit store"), so the answer is the same whatever
the reader allows it to read. One is `retired`, and the save writes a replacement. None is
`notOurs`, which stands for both of the cases the app cannot tell apart, another app's sample and
none at all: the row keeps the id it had and nothing is written. `foreign` is gone, since nothing
asked for the difference. *(Since ADR-0071 an edit asks what Health holds before it writes, and
deletes after; `HealthKitService.ownSamples`. The rule is the same: Health always shows the app
what the app wrote.)*

**Undo no longer leans on "not there".** A removal that retired our sample gives Undo a drink that
names none, so putting it back writes a fresh one; any other removal leaves the id as it was
(`HealthSampleRetirement.sampleIDForUndo`).

**The cost:** a drink whose own sample has gone from Health some other way, because the reader
deleted it there or the phone was restored without its Health data, is not put back by an edit. It
used to be. Health then goes without a drink the reader took out of it, where the alternative puts
one in twice that they never see. No stored field was needed, so no schema step. *(Since ADR-0071
a drink the reader deleted in Health leaves the log.)*

**Verified** on a throwaway iPhone 17 Pro (iOS 27.2) with a second app standing in for the other
one, writing allowed and reading denied. An adopted drink edited, removed and undone: 1.8's code
left two samples in Health and a row naming its own; this leaves the other app's alone, and the row
still names it. The app's own drinks were edited, removed and undone under the same access with one
sample at each step. The decision is pinned at tier 1.

## How to reopen

- Multi-count adoption (splitting "3 drinks" into three typed entries) needs
  an answer for the Health-echo problem first — some way for N−1 entries to
  be excluded from backfill without carrying the sample id. That is a schema
  conversation (a "foreign sample" marker), and it goes through the
  `SchemaVersions.swift` recipe.
- The adopted-then-edited wrinkle above becomes worth fixing the moment a
  real user reports double counting in Health: give `DrinkStore.save` a way
  to know a sample id is foreign and skip the retire half. *(Done, by the
  2026-09-02 and 2026-12-22 amendments.)*
- If readers miss drinks in Health that they expect an edit to put back, the
  change to weigh is a stored "ours" beside the sample id, which is a schema
  step. Reading "not found" as "gone" again is not: it doubles drinks for
  anyone who denies the read.
