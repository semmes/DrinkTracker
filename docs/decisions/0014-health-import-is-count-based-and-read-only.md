# 0014 — Health import: count-based, read-only, deduped by sample

**Status:** accepted · **Date:** 2026-08 · **Relates to:** ADR-0002, ADR-0003,
ADR-0011, PRD invariants 3 and 7 · **Amended by:** ADR-0025 — a zero-count
sample, which this record never mentioned and the code silently dropped, is now
a read-only no-alcohol marker, and deletion sync removes that marker as it
removes a count-based mirror (the sync-mechanics bullet below predates it);
and ADR-0071 — a drink of the log's own whose sample is deleted in Health now
leaves the log too

## Context

Tallyist wrote to Apple Health from day one but never read from it, so drinks
recorded by other apps — a user's history from whatever they used before —
were invisible. The request: anything alcohol-related in Health should appear
in Tallyist automatically.

The obstacle is that `numberOfAlcoholicBeverages` samples carry only a count
and a timestamp. No type, no volume, no ABV — and Tallyist's entire math runs
on grams derived from volume × ABV, re-expressed through the region lens
(ADR-0002).

## Decision

**Imported drinks are count-based: one beverage counts as exactly one drink,
in every region.** No conversion to a default-size drink — that would be
invented precision wearing real numbers. `LoggedDrink.countedDrinks` carries
the external count; when set, `standardDrinks(in:)` returns it unchanged under
any lens, because "a drink" from an unknown source is one drink under any
lens. The UI says what it knows: "From Apple Health · counted as 2 drinks",
never a fabricated "12oz · 5%". (User decision, from two options presented.)

**Imported entries are read-only.** No edit (there is nothing truthful to put
in the size and strength fields) and no delete in Tallyist — HealthKit only
lets an app delete its *own* samples, so a Tallyist-side delete could never
propagate and the two stores would disagree forever. Change or delete the
drink in the app that logged it (or in Health), and the mirror follows via
deletion sync. The Today counter's minus skips imported entries for the same
reason.

**Sync mechanics:**

- An anchored HealthKit query runs on the same foreground sweep as the
  HealthKit backfill; the anchor persists in the App Group, so the first run
  imports all history and later runs handle only changes, including deletions.
- The app's own samples are filtered out by source bundle — importing them
  back would double every drink. The two directions can't collide: backfill
  only touches entries with **no** sample id, imports always arrive **with**
  one (the external sample's UUID, which is also the dedup key).
- Deletion sync removes only count-based mirrors. A Tallyist-written sample
  deleted in the Health app does *not* delete the log entry: the log is the
  source of truth for the app's own records (the mirror direction never
  inverts). *(Reversed on 2026-12-22 by ADR-0071.)*
- Imports route through `saveOrThrow`, so an imported drink clears a same-day
  alcohol-free marker exactly like a logged one — evidence beats assertion,
  whichever app recorded the evidence. Calendar bulk fill skips days with
  imported entries automatically (they have entries; ADR-0011 already refuses).
- Imported shells never seed the quick-log template (`mostLoggedType` /
  `mostRecentDrink` exclude them) — the counter's plus must template on data a
  person actually entered.

## Consequences

- A switcher's history appears on first launch after granting Health access,
  and totals may change materially the moment it lands. That is the feature
  working, and the Settings Health footnote says it in advance.
- Totals now mix gram-derived and count-based figures. Honest but coarser:
  a UK user's imported "3 drinks" is 3 units, though the source app may have
  meant US standard drinks. The alternative — guessing — was worse.
- Read authorization is invisible by design in HealthKit (denied reads look
  like an empty store), so import is best-effort and silent, matching the
  app's existing Health posture.
- Two devices importing the same external samples dedup by sample UUID; if a
  future Health change breaks UUID stability across devices, the dedup key
  needs a second look. *(Not so when both import before iCloud has brought
  either the other's row; the amendment below.)*

## Amendment, 2026-12-22 — two devices can both import a sample, and a sweep goes in steps

**The Consequences were wrong about two devices.** An import looks for the sample's UUID in its
own store. When Health reaches a second device before iCloud does, which is a new iPad's first
launch, it finds nothing there and imports everything the iPhone already had. The rows then meet,
and every one of those drinks counts twice, in entries this record makes read-only. Nothing the
reader could do in Tallyist removed them.

**Decision: one entry for each Health sample, chosen the same way on every device**
(`HealthMirrors.merge`, tier 1).

- The entry with the smallest id stays, whatever else is known of it. The rule needs nothing but
  the rows, so two devices holding the same rows keep the same one, and one that holds only some
  of them never removes the last. If each kept its own, both would delete the other's, and once
  those deletions met the drink would be gone.
- What the reader has said of a drink (ADR-0016) is theirs and is never lost. Said of an entry
  that goes, it is taken over by the one that stays. A second entry they described stays as it is.

As first written, a described entry was kept instead, whatever its id. A review found the two
rules at odds: an iPhone that knows both entries as imports removes the iPad's, while on the iPad
the reader has described it and the iPad removes the iPhone's. Neither was left, and no device
imports a sample twice. The tests now try every order in which the news can travel between two
devices, up to four steps.

It runs when the app's root appears and whenever an iCloud import ends while the app is running
(`StoreRoot`), because iCloud is the only way a second row arrives. A log with nothing from Health
pays for one read that finds nothing, 0.1 ms on this Mac. Ten imports among 10,000 drinks cost
about 1 ms, and 3,000 among 600 about 30.
No-alcohol markers are left alone: two on one day read as one, and whatever clears a day clears
both.

*Accepted:* if one device removes a duplicate while the other's reader is describing that same
entry, and the removal arrives before the entry that stays, the description goes with it. What is
left is the other import, which can be described again. An edit sheet that is open on an entry
while it is taken over saves a second drink, as one already did for an entry another device
removed. And until the pass has run, the widget and the watch count both.

**A sweep is applied a hundred samples at a time**, each step saved, with a yield between
(`DrinkRepository.applyNextStep`). Every sample used to cost up to four fetches and a save on the
main actor, all in one go. On an iPhone 17 Pro simulator, Today left the main thread silent for
2.8 seconds while a first import of 3,000 samples landed; it is now silent for 21 ms at most, and
the whole import takes 0.28 seconds where it took 1.8. Nothing else about a sweep changes:
deletions before additions, a throw at the first failure, and the anchor committed only after the
last step (ADR-0025's second 2026-09-16 amendment). What the reader records between two steps
counts in the next, since each step reads the days it touches. A tier-2 test holds the steps to a
one-at-a-time model over twelve random logs.

**Not verified:** two devices sharing an iCloud account. The rule is tested on two stores given
each other's rows, and the pass in the running app over duplicates planted in its store.

## How to reopen

If users ask to "claim" an imported drink — turn it into a full Tallyist entry
with a real size and strength — that is an *adoption* flow, not an edit: it
creates precision that must be typed in, and it has to retire the mirror
without deleting the external sample. Design it as its own change; don't relax
read-only to get there.
