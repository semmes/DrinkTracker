# Tallyist 1.7 — feature spec

Opened 2026-12-13 with the first 1.7 PR, Today's counter moving back within a thumb's
reach. Same shape as the 1.6 spec: the project constraints and the App Review claims are
hard rules, each feature states what it adds and what it must not become, and a claims
table, added at release, is the record of what was said to Apple and why it stays true.

**1.6 is live** (2026-12-11, by the store's version history; CLAUDE.md, the bullet "1.6 is
live, and three changes go to 1.7…"), so 1.7 is the next version people install.
`MARKETING_VERSION` is 1.7 on main from this PR's first commit. A fix that must ship in 1.6
is a 1.6.1 cut from af05924, the commit 1.6 (1) was archived from, and says so.

**Ready to archive (2026-12-13).** The counter's height is kept at 52pt and its trial
removed; spending moves to 1.8; What's New (1.7) and the reviewer notes are drafted in
`docs/app-store-listing.md`; the side-by-side layout was seen on an iPad in landscape for
the first time (ADR-0065's note). What is left is the owner's: archive from an up-to-date
checkout, then paste and submit.

**Live since 2026-12-14** (14:43 UTC, the store's version history; CLAUDE.md, the bullet
"1.7 is approved and live…"). Its What's New is the owner's own, recorded in
`docs/app-store-listing.md`.

**Submitted for review (2026-12-13).** Build 1.7 (1), archived from the main checkout at
92ba3e4, #198's merge and `main` at the time, with Xcode 27.2 (CLAUDE.md, the bullet "1.7
is submitted for review…"). The uploaded build carries the side-by-side layout, the in-app
policy's December 10 text and the inline line's "No alcohol today". A fix 1.7 needs from
here is cut from 92ba3e4, not from `main`.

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
place. Debug builds carried a menu in Settings → Diagnostics for trying 0, 52, 104 and
156pt on a real phone. **The owner kept 52pt on 2026-12-13** ("the counter height fix looks
good"), and the menu is removed before 1.7 is archived; a Release build never had it.

**What it must not become:** a setting a reader sees (the height is the app's, not a
preference); a different layout on the other tabs without the owner asking for it; a
trial menu that outlives the trial.

**With it: "Add specific" becomes "Add drink type"** (2026-12-13, ADR-0034's amendment of
that date). The owner's words, so the typed-drink link cannot be confused with spending's
"Add spending". Only the words change, in the Logged-today heading and on an empty day.
It needs no spending, so it ships in 1.7 either way; the support page follows when 1.7 is
live (`docs/app-store-listing.md`, "For 1.7 specifically").

## Feature B: spending moves to 1.8

The whole of it is `docs/tallyist-spending-plan.md`. The owner decided on 2026-12-13 to build
it (decision 0), and on the same day that it ships in **1.8, after 1.7** (decision 11). Phase
1, the domain, merged into 1.7's `main` as code nothing calls: no store, no screen and no
string, so 1.7 carries it without a word to anyone. Phase 2's schema change merges only
after 1.7 is archived, so that 1.7 brings no CloudKit step and no TestFlight pass of its own.
A 1.7 fix after that is cut from the commit 1.7 was archived from.

## App Review consistency

Feature A and the carried changes change nothing said to Apple: no permission, data,
network or entitlement. The in-app policy catches up with the published one, which App
Store Connect already links. Feature B, if it comes, adds a privacy policy line and
reviewer notes in its release phase.

## Claims (2026-12-13)

What 1.7's reviewer notes and What's New say, and where each is true, checked against
`main` at d04b780 plus the change that removed the counter trial.

| Claim | Said in | True because |
|---|---|---|
| The 1.0 response's four claims hold: no goals, streaks, scores or advice; no user-generated content shared between users; no accounts; no external services | Reviewer notes | Unchanged since 1.6. 1.7 adds no figure, account, server or sharing path; spending's Phase 1 code is in the build, but nothing calls it and it has no screen |
| On iOS and iPadOS 27.1 and later, a window wider than tall shows Today, the calendar and Trends side by side | Reviewer notes, What's New | `SideBySidePage` and `SideBySideLayout` (ADR-0065): wider than tall with both panes at least 320pt, behind `#if compiler(>=6.4.1)` and `if #available(iOS 27.1, *)`. Seen on the open Duo (ADR-0065) and on an iPad in landscape (its note of 2026-12-13) |
| On iPhone Duo the halves meet at the fold | Reviewer notes | `SideBySideLayout` takes the fold's division as the gap, folded or not (ADR-0065) |
| History and Settings are unchanged | Reviewer notes | Neither uses `SideBySidePage`; each is one list |
| The plus and minus sit lower on Today | Reviewer notes, What's New | `TodayCounterPosition.lowering`, 52pt, on a page that is one list (ADR-0040's amendment and its note of 2026-12-13) |
| The typed-drink link is named "Add drink type" | Reviewer notes | `TodayView` and the app catalog (ADR-0034's amendment of 2026-12-13) |
| No new permission, entitlement, background mode, data type, third-party code, account or server | Reviewer notes | `git diff af05924` (1.6's archive commit) over every `*.entitlements`, `PrivacyInfo.xcprivacy`, `Info.plist`, `Package.resolved` and `Package.swift` is empty, and the project file's only change is `MARKETING_VERSION` |
| App Privacy stays Data Not Collected | Reviewer notes | Nothing new leaves the device; the policy's claims are unchanged |
