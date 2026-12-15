# Tallyist 1.8 — feature spec

Opened 2026-12-13 with spending's Phase 2, the first change after 1.7 was archived. Same
shape as the 1.7 spec: the project constraints and the App Review claims are hard rules,
each feature states what it adds and what it must not become, and a claims table, added at
release, is the record of what was said to Apple and why it stays true.

**1.7 is live** (2026-12-14, build 1.7 (1), archived from 92ba3e4; CLAUDE.md, the bullet
"1.7 is approved and live…"). `MARKETING_VERSION` is 1.8 on main from this PR's first
commit. A fix that must ship as a 1.7.1 is cut from 92ba3e4, not from `main`, and says so.

**Going back from 1.8 is not clean** (the Phase 2 review): a 1.7 build cannot open a store
that a 1.8 build has migrated, and falls to its in-memory rung until it is updated again.
So test a 1.7 fix on a device or simulator that has never run a 1.8 build, or delete the
app first, and tell a TestFlight tester not to go back to the App Store build over a 1.8
beta.

**The archive rule** (learned from 1.6): 1.8's build comes from a checkout up to date with
`origin/main`, at or after the bump, made with Xcode 27.1 or later (ADR-0065), or from
Xcode Cloud's build of `main` once its workflow uses that Xcode.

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

It changes no figure a reader can reach before the next era change, so What's New needs no
line for it. #199 and #200 are records only.

## Feature A: spending

The whole of it is `docs/tallyist-spending-plan.md`, with ADR-0066, ADR-0067 and ADR-0068.
The owner decided on 2026-12-13 to build it and to ship it in 1.8, after 1.7.

- **Phase 1**, the domain, is in 1.7's build as code nothing calls.
- **Phase 2**, schema version 3 and the repository, opens this train. A reader still sees
  nothing: no screen, no string and no setting.
- **Phase 3**, the surfaces, behind "Track spending", off by default and per device, built
  on a draft PR for the owner's look on a phone, with the export's second file.
- **Phase 4**, the release text: the privacy policy's three copies, the support page,
  What's New, the reviewer notes and the App Store description.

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

## App Review consistency

The 1.7 spec's claims hold until spending's surfaces land. Phase 4 adds the claims table:
the privacy policy's new line, App Privacy (still Data Not Collected), the reviewer notes
and What's New.
