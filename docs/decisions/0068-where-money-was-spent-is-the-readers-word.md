# 0068 — Where money was spent is the reader's word: Out, Home or nothing

**Status:** accepted · **Date:** 2026-12-13 · **Relates to:** ADR-0066 (what a spending
entry is); ADR-0067 (the amount); `docs/tallyist-spending-plan.md` (decision 5 and the
owner's answers of 2026-12-10); `docs/spending-phase-0-findings.md` (items 1, 2 and 6)

## Context

The plan recommended no location in a first version. On 2026-12-10 the owner chose a
manual tag in the first version, optional and with no default, so that a total never guesses
where money was spent, and asked for untagged money to be its own line. The labels were
left to the design: Bar / Home / Other, or Out / Home. The requester raised bar against home
only after the owner had (item 1), so the demand is the owner's reading more than the
requester's.

"Where" is a new kind of fact for this app. Nothing it records says where the reader was.

## Decision

**A spending entry may name one of two places, Out or Home, or none** (`SpendingPlace`:
`out` and `home`; "Where" in the design, 2026-12-13).

- **Optional, with nothing chosen** until the reader taps one. There is no default, and
  nothing is inferred: not from the time, the amount, the day's drinks, an earlier entry or
  anything else.
- **The reader's own pick from fixed labels.** Never GPS, a location permission, a venue
  name, a map or free text.
- **Untagged money is its own line**, "Not tagged" in the design. It is never folded into a
  place or shared out among them. For each currency, the place lines and the untagged line
  add up to the total.
- **A line with nothing recorded is not drawn**, rather than shown as $0.
- **Stored as the raw values** `out` and `home`, and nothing for no place. In Phase 0's
  item 2, an untagged record reached iCloud with no tag field at all. The place is a column
  in the export, and the privacy policy's spending line names it (Phase 4).

**Two places, not three.** "Out" covers a bar, a restaurant, a shop and a friend's house;
"Home" covers a bottle bought to drink at home. An "Other" would be a third place meaning
"not the first two", and untagged money already says that without asking the reader
anything.

## Consequences

- The split is coarse. "Out" cannot tell a bar from a shop. It answers the one question the
  owner and the requester raised: at home or not.
- A reader who never tags sees a single line, "Not tagged", equal to their total. That is
  correct, and the card does not prompt them to tag.
- A bottle bought at a shop to drink at home has no right answer. The reader decides, and
  the app keeps what they say.

## How to reopen

- **More places**, if readers ask for them. Each new label goes through the 1.4.3 review
  and the contract, and old entries keep their values.
- **A free-text place or a venue** would make the app a record of where the reader goes. It
  needs its own ADR, and the privacy policy changed first.
- **Any inference**, by time, amount or location, is refused here by name. Reopening it
  means arguing why a guess belongs in a total.

## Note: a place this build does not know (2026-12-13, Phase 2)

The place is stored as its raw value in `tagRawValue`, the name Phase 0's probe gave the
field in CloudKit. If a later version adds a place, a build that does not know it reads
that entry as having no place: the amount still counts in its currency's total and lands on
the "Not tagged" line, since there is no Other to put it under. Leaving the entry out
would make the total wrong, which is worse than a line that is briefly too broad.

An edit or an Undo on such a build keeps the place it cannot read (the review before
Phase 2 merged found the first version erased it): the sheet shows the entry as having no
place, so the reader could not have cleared it, and writing nil would erase it on every
device for good. Out or Home is replaced or cleared as the reader asks.

## Note: a place given later, from Trends (2026-12-14)

The owner, from their phone test: *"In trends when something is not tagged. Can I tap not
tagged to add a tag to it."* Trends' "Not tagged" line now opens that range's untagged
entries in its currency (`UntaggedSpendingSheet`, filtered by `SpendingSummary.untagged`,
tier 1), the newest first, each opening the spending sheet where Out or Home is one tap. An
entry leaves the list once it has a place, and the line's figure follows. The place is
still only ever the reader's tap: the list offers each entry and chooses nothing, and an
entry left alone stays untagged.

