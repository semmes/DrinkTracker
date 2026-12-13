# Tallyist 1.6 — feature spec

Opened 2026-12-07 with the first 1.6 PR, the Lock Screen widget's Phase 1. Same shape as
the 1.2, 1.3 and 1.4 specs: the project constraints and the App Review claims are hard
rules, each feature states what it adds and what it must not become, and a claims table,
added in Phase 4, is the record of what was said to Apple and why it stays true.

**1.5 is live** (2026-10-19, by the store's version history; CLAUDE.md, the bullet "1.5 is
approved and live…"), so 1.6 is the next version people install. `MARKETING_VERSION` is
1.6 on main from this PR's first commit. Xcode Cloud archives every commit on main, so a
fix that must ship in 1.5 is a new build cut from a commit before e016c43 (the bump; no
record names the commit 1.5's own build came from), and says so.

**1.6 is live** (2026-12-11, 16:49 UTC, by the store's version history; CLAUDE.md, the
bullet "1.6 is live, and three changes go to 1.7…"). Its build, 1.6 (1), was
archived on the evening of 2026-12-10 from a checkout at af05924 (#183), so it carries
Features A and B and Phase 4's release text, but not Feature C (#188, #189), the in-app
privacy policy's December 10 text (#185) or the inline line's "No alcohol today" (#187).
All three are on `main` and ship with 1.7, by the owner's decision of 2026-12-13. The train is closed:
a later build needs a higher version.

## Project constraints

Unchanged from `docs/tallyist-1.2-spec.md` ("Project constraints" and "Stop conditions"),
and restated platform-neutrally in the product contract (`contract/constraints.md`): no
account, no servers, no goals, streaks, scores, or advice, no user data shared between
users, no consumption guidelines, report never instruct, every new behavioural surface
optional and off or neutral.

## Feature A: the Lock Screen widget

The whole of it is `docs/tallyist-lock-screen-plan.md`: what the platform allows, the
seven decisions and the owner's answers (2026-12-07), the rules that survive to the Lock
Screen, the architecture and five phases. `docs/lock-screen-phase-0-findings.md` wins
where it and the plan disagree.

| Phase | State |
|---|---|
| 0 — the platform, measured, and the design | **Done 2026-12-07.** No product code: the content boxes, vibrant contrast, the inline line, a control, the iPad, Dynamic Type; the owner's verdict on the renders. |
| 1 — the shared accessory layer, and the three families | **Done 2026-12-07, ADR-0061.** The complication's timeline and view in `Shared/`; `LockScreenCounter` (circular, rectangular, inline) at the owner's sizes; `LockScreenCard` in the core package; the watch pixel-identical. Recorded at the head of the plan's Phase 1. |
| 2 — the − | **Done 2026-12-08, ADR-0062**, and the small widget's − 2026-12-09. `DrinkRepository.removeRemovableNewest(on:)` is shared by the watch and both widgets. The − is on the Lock Screen rectangle and on both Home Screen widget families. Each surface has its own parameterless intent type, so Diagnostics can tell them apart. **The small Home Screen widget's − followed on 2026-12-09** (the owner's option B, ADR-0062's amendment): its row cannot hold a second disc beside the count, so the count and its words go across the top and the − and the ＋ in a row beneath, 44pt each, the − well away from where the ＋ used to be. Option A, the − under the ＋, was built first and set aside when a tap where the ＋ used to be removed a drink. Recorded at the head of the plan's Phase 2. |
| 3 — the control | **Done 2026-12-10, ADR-0063.** `LogDrinkControl`, "Log a drink" with the drop, for the Lock Screen, Control Center and the Action button. Its intent, `ControlLogOneDrinkIntent`, is its own parameterless type declaring `.alwaysAllowed` (Apple's default, written down). Being a control rather than a widget's button is what lets it log one drink by the counter's seed rule on a locked phone: a press-and-hold on the Lock Screen, a tap in Control Center. The locked press itself is the owner's device check. No remove control. **Since the owner's first device pass the same day it carries today's count** (ADR-0063's amendment): the drop with the count in a badge at its top right, "9+" above nine, the plain drop at 0, concealed on a locked phone's Lock Screen, and asked to read again after every write that changes the count and, with a widget placed, after midnight. Recorded at the head of the plan's Phase 3. |
| 4 — release | **Done 2026-12-10.** The privacy policy's widget bullet names the Lock Screen widget and the control, and that the control logs on a locked device (three copies, dated December 10, 2026); the support page's two answers say "From version 1.6"; the listing's What's New (1.6), reviewer notes (1.6) and version-page reminders; the claims table below; design-system's Lock Screen widget and control rows, the README, PRD invariant 1. Recorded at the head of the plan's Phase 4. |

**What it must not become:** a standing number on the most public surface the phone has
that reads as a score (constraint 3 — today's count and nothing else, resetting at
midnight; no session, no total, no ≈ figure); a Live Activity for a sitting (ADR-0017's
second rule); a configurable widget (PRD §8); a second sync path (the extension holds no
iCloud container, ADR-0047); a Health writer (the extension has no HealthKit).

## Feature B: the calendar's Month | Year switch

Added 2026-12-10, ADR-0064: the owner chose concept B of three drawn on a design canvas
(`https://claude.ai/artifact/D9o51MHWwzxCAREHqfyN4Z`) for moving the calendar's Share
and Year buttons out of the navigation bar. A Month | Year switch heads the calendar, and
the grid or the twelve months, the card and a labelled Share control under it cover what it
chose. The year page and the toolbar go, and so does the "Last 30 days | Month shown"
window picker (ADR-0026's amendment). With it, the five tab roots draw their titles inside
the navigation bar (ADR-0040's amendment of the same day), which gives every tab 52pt.

**What it must not become:** a second window chooser beside the switch (the rolling 30 days
are Trends' Month range); a remembered mode (the switch resets each visit, like Trends'
grain); a nudge to share (Share is a control under the card, never a prompt, badge or
banner, ADR-0027); a share image carrying anything the page above it does not show.

## Feature C: iPhone Duo

Added 2026-12-10, ADR-0065: the owner asked for the app to be ready for iPhone Duo. Apple's
checklist found nothing to modernize — a launch screen, every iPad orientation, no
`UIRequiresFullScreen`, none of the APIs it replaces — and the closed Duo already worked,
the system's tab bar running down the side. Open, the pages stretched across the wide inner
display and half open the fold ran through Today's count, so on a window wider than tall
Today, the calendar and Trends now put their two halves side by side, meeting at the fold,
on iOS 27.1 and later. Every iPhone keeps the one page it had. The App Store build must be
made with Xcode 27.1 or later to carry it (ADR-0065's consequences). *(1.6 (1) was made with
Xcode 27.2, but from af05924, before this merged, so 1.6 as shipped does not have it: on the
Duo it uses the whole screen with each page stretched. The live What's New, the owner's own,
says "Added support for iPhone Duo". ADR-0065's note, 2026-12-13.)*

**What it must not become:** a different app on a bigger screen (each pane is the phone's
own content, nothing new is shown); a layout that moves when the Duo folds (the panes meet
at the fold whether or not it is folded); a stored layout preference.

## App Review consistency

Nothing in Phases 1 to 3, or in Features B and C, changes what was said to Apple: no new
permission, no new data, no network, no entitlement. Phase 3's control logs a drink from a locked phone, which the
reviewer notes say in Phase 4 (ADR-0063). The privacy policy's "Widgets and complications" bullet ("The
home-screen widget shares the app's storage on the same iPhone or iPad, and the watch
complications share the watch app's storage on your watch. Nothing about that sharing
leaves the device.") stays true of the Lock Screen widget, which is a second widget in the
same extension, and Phase 4 names it there. App Privacy stays **Data Not Collected**.
Phase 4 adds the claims table. *(Done 2026-12-10: the bullet is now "Widgets, the control
and complications", and the table is below.)*

## Claims (Phase 4, 2026-12-10)

What 1.6's reviewer notes, What's New, privacy policy and support page say, and where each
is true. Checked against `main` at 6c92dbe plus this change, and reviewed adversarially
before merging (its corrections are in CLAUDE.md's bullet "The Lock Screen's Phase 4…").
*(2026-12-13: every row below is true of the build that shipped, 1.6 (1) from af05924,
whose code is 6c92dbe's for every surface named here. "Privacy policy" means the
website's copy: the copy inside 1.6 (1) is September 26's, which names only the Home Screen
widget and says nothing untrue of the others. The owner's locked-phone check passed before
submitting: ADR-0063's note.)*

| Claim | Said in | True because |
|---|---|---|
| The 1.0 response's four claims hold: no goals, streaks, scores or advice; no user-generated content shared between users; no accounts; no external services | Reviewer notes | Unchanged since 1.5; `docs/tallyist-1.4-spec.md`'s claims tables re-verified them against the build, ADR-0033's longest run included. 1.6 adds no figure, account, server or sharing path |
| No new permission, entitlement, background mode, data type or third-party code | Reviewer notes | `git diff 36ec5e6` (1.5's code) over every `*.entitlements`, `PrivacyInfo.xcprivacy`, `Info.plist`, `Package.resolved` and `Package.swift` is empty; the project file's other changes are two files moved into `Shared/`, each a member of the iOS widget extension and the watch complication (ADR-0061), and `MARKETING_VERSION` |
| App Privacy: Data Not Collected | Reviewer notes, the App Privacy answers | Nothing new is read, stored or sent; the reasoning of `docs/tallyist-1.4-spec.md` ("App Privacy") stands |
| The widget extension holds the App Group only | Reviewer notes, privacy policy | `DrinkTrackerWidget.entitlements` holds `com.apple.security.application-groups` and nothing else (ADR-0047); the extension links no HealthKit |
| Today's count in the three Lock Screen widget sizes, the same count as the app and the Home Screen widget | What's New, reviewer notes | `LockScreenCounter` offers `.accessoryCircular`, `.accessoryRectangular` and `.accessoryInline`; `CounterProvider` reads today's drinks from the shared store (ADR-0061) |
| The rectangle has a ＋, and a − on a day with a drink | What's New, reviewer notes | `LockScreenCard.drawsRow`; `LockScreenLogOneDrinkIntent` and `LockScreenRemoveOneDrinkIntent` (ADR-0062). A redacted card draws no row |
| The Lock Screen widget's buttons act only on an unlocked phone | Reviewer notes, support page | Apple's rule for a widget's buttons on a locked device, quoted in the plan's "What the platform allows"; the widgets' intents declare no policy of their own (ADR-0063). Not yet seen on hardware |
| The − removes only today's newest drink, never one Health holds; a drink Tallyist saved to Health is removed in the app, one from another app where it was recorded | Reviewer notes, support page, What's New | `DrinkRepository.removeRemovableNewest(on:)` over `LoggedDrink.removableNewest`, which refuses an import and a drink with a Health sample (ADR-0043, ADR-0062), tier 1 and tier 2. Today's − skips imports and removes the newest Tallyist drink (`TodayView`); an import is deleted in its own app or the Health app (ADR-0014, and the support page's answer on deleting data) |
| The Home Screen widget gains the −, on both sizes, dimmed when there is nothing it may remove; on the small size the − and ＋ sit under the count | What's New, reviewer notes | `QuickLogWidget` (ADR-0062 and its amendment, option B) |
| The control goes on the Lock Screen, in Control Center or on the Action button | What's New, reviewer notes, support page | A `StaticControlConfiguration` in the widget bundle; seen in all three galleries, and assigned to the Action button in Settings, on the simulator (ADR-0063). Not yet pressed through the Action button on hardware |
| The control logs one drink, chosen by the same rule as the app's ＋ | Reviewer notes | `ControlLogOneDrinkIntent` runs `CounterIntent.logOne`, which calls `DrinkRepository.logOneDrink` and so `nextQuickDrink`, the function Today's ＋ calls (ADR-0042). Its Health sample is written when the app next comes forward, as for every widget drink |
| The control adds a drink on a locked device; it removes no drink and opens nothing | Reviewer notes, What's New, privacy policy, support page | `ControlLogOneDrinkIntent` declares `.alwaysAllowed` and `openAppWhenRun` false, pinned by `WidgetIntentTests`; the widget bundle holds no remove control. On a day recorded as no alcohol its drink replaces that record, as every ＋ does (`saveOrThrow`, ADR-0063), and the reviewer notes say so. The locked press is the owner's device check, listed before submitting |
| The control's symbol shows today's count, up to 9+ | Reviewer notes, What's New | `LogDrinkControl.TodaysCount` and `ControlCount.symbolName(for:)` (ADR-0063's amendment); seen on the owner's phone on 2026-12-10 |
| Counts are privacy-sensitive | Reviewer notes | `.privacySensitive()` on every count in `CounterComplicationView` and on the control's template; what a locked phone draws is not yet seen |
| The calendar switches between a month and a year, its card covers the month or year shown, and Share sits under it; the last 30 days are on Trends | What's New, reviewer notes | `CalendarView` and `CalendarYearContent` (ADR-0064); Trends' Month range is the last 30 days (ADR-0058) |
| Share sends only through the system share sheet | Reviewer notes, privacy policy | `ShareLink`, as since ADR-0027; ADR-0064 moved the control under the card, not the path |
| Nothing about the widgets' storage sharing leaves the device | Privacy policy | The extension has no networking code and no iCloud container |
