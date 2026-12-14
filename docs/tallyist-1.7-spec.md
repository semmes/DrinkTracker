# Tallyist 1.7 — feature spec

Opened 2026-12-13 with the first 1.7 PR, Today's counter moving back within a thumb's
reach. Same shape as the 1.6 spec: the project constraints and the App Review claims are
hard rules, each feature states what it adds and what it must not become, and a claims
table, added at release, is the record of what was said to Apple and why it stays true.

**1.6 is live** (2026-12-11, by the store's version history; CLAUDE.md, the bullet "1.6 is
live, and three changes go to 1.7…"), so 1.7 is the next version people install.
`MARKETING_VERSION` is 1.7 on main from this PR's first commit. A fix that must ship in 1.6
is a 1.6.1 cut from af05924, the commit 1.6 (1) was archived from, and says so.

**The archive rule** (learned from 1.6): 1.7's build comes from a checkout up to date with
`origin/main`, at or after the bump, or from Xcode Cloud's build of `main` once its
workflow uses Xcode 27.1 or later (the listing's "For 1.7 specifically").

## Project constraints

Unchanged from `docs/tallyist-1.2-spec.md` ("Project constraints" and "Stop conditions"),
and restated platform-neutrally in the product contract (`contract/constraints.md`): no
account, no servers, no goals, streaks, scores, or advice, no user data shared between
users, no consumption guidelines, report never instruct, every new behavioural surface
optional and off or neutral.

## Carried from 1.6

Three changes merged after the commit 1.6 (1) was archived from, and ship here by the
owner's decision of 2026-12-13, with nothing said about 1.6:

| Change | Record |
|---|---|
| iPhone Duo's side-by-side layout, and its kept title | ADR-0065 and its amendment; #188, #189 |
| The in-app privacy policy's December 10 text, naming the Lock Screen widget and the control | #185; the website's copy since 2026-12-10 |
| The Lock Screen inline line's "No alcohol today" | ADR-0061's second amendment; #187 |

What's New lists the Duo layout as a change of 1.7's own, because guideline 2.3.12 asks for
significant changes to be listed; the other two need no line (the listing's "For 1.7
specifically").

## Feature A: Today's counter within reach

Added 2026-12-13, ADR-0040's amendment of that date. 1.6 moved the tab titles into the
navigation bar, which raised Today's ＋ and − by 52pt, to 184pt from the top of an iPhone
15 Pro's 852pt screen, and the owner found them harder to tap with one hand. Today alone
lowers its counter by `TodayCounterPosition.lowering`, 52pt by default, which is where 1.5
drew it; the other tabs keep 1.6's layout, and side by side the counter keeps ADR-0065's
place. Debug builds carry a menu in Settings → Diagnostics for trying 0, 52, 104 and 156pt
on a real phone, and **the owner's trial on their own phone decides the height**: a
follow-up sets the constant to it and removes the menu, before 1.7 is archived. Until then
a Release build draws 52pt, since the menu is compiled out of it.

**What it must not become:** a setting a reader sees (the height is the app's, not a
preference); a different layout on the other tabs without the owner asking for it; a
trial menu that outlives the trial.

**With it: "Add specific" becomes "Add drink type"** (2026-12-13, ADR-0034's amendment of
that date). The owner's words, so the typed-drink link cannot be confused with spending's
"Add spending". Only the words change, in the Logged-today heading and on an empty day.
It needs no spending, so it ships in 1.7 either way; the support page follows when 1.7 is
live (`docs/app-store-listing.md`, "For 1.7 specifically").

## Feature B: spending, if Phase 0 justifies it

The whole of it is `docs/tallyist-spending-plan.md`: twelve decisions answered on
2026-12-10, and Phase 0's findings in `docs/spending-phase-0-findings.md` (item 1, the
local parts of items 3 and 4, and item 6, the design, on 2026-12-13: the owner's picks and
concept B for Today's two adds). The owner decided on 2026-12-13 to build it, and Phase 1
is built: the domain, ADR-0066 to ADR-0068 and the contract's draft. Nothing a reader can
see exists yet. It changes the schema, so it brings its own TestFlight pass and CloudKit
deploy (the plan's decision 11). **Which train it ships on is open.** 1.7 can be archived
before Phase 2 puts the schema change on `main`, or wait for spending's last phase; every
build archived after Phase 2 merges carries the new schema.

## App Review consistency

Feature A and the carried changes change nothing said to Apple: no permission, data,
network or entitlement. The in-app policy catches up with the published one, which App
Store Connect already links. Feature B, if it comes, adds a privacy policy line and
reviewer notes in its release phase.
