# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

Adults who drink and want an accurate answer to how much they actually drink. They
log in the moment, often one-handed, often mid-evening, from wherever is closest: the
app's counter, a Home Screen or Lock Screen widget, the "Log a drink" control, the
Action button, or the Apple Watch. They are not in a sobriety or recovery program, and
the app does not treat them as if they were. Secondary: the same reader later, looking
back over a week, month, quarter or year to see the pattern.

## Product Purpose

North star: an accurate answer to *how much am I actually drinking*. Friction produces
under-logging, and under-logging makes the answer untrue, so logging is one tap,
every detail is optional refinement after the fact, and corrections cost no more than
the original log. Success is a record complete enough that its totals, calendar and
trends can be trusted. Source of truth: `docs/PRD.md`.

## Positioning

Accurate and neutral. One-tap logging on every surface the platform offers, no account
or sign-in, the log kept on the device and the reader's own iCloud (App Privacy: Data
Not Collected), and no goals, streaks, congratulation or warnings. It shows the reader
their own pattern and leaves the conclusion to them. Comparisons with published US
surveys are the reader's to switch on and are stated as two figures, never a verdict.

## Operating Context

- iPhone (iOS 26+; iPhone Duo and iPad side-by-side layouts on iOS 27.1+), Apple Watch
  (watchOS 26+) with complications, Home Screen and Lock Screen widgets, a Control
  Center / Lock Screen / Action button control, Siri App Shortcuts.
- Apple Health: drinks written per entry; other apps' alcohol samples imported
  read-only; resting heart rate, sleep, HRV, wrist temperature and heart rate around a
  day's first drink shown beside the log on Trends behind switches that start off.
- Related surfaces in other repositories: tallyist.co (`semmes/Tallyist`) and the
  Android app. They are not governed by this file.
- Every user-visible string passes the App Store guideline 1.4.3 tone review
  (`docs/copy-review-1.4.3.md`); on a drink tracker the framing is what gets reviewed.

## Capabilities and Constraints

- Five tabs: Today (counter), Calendar (Month | Year), Trends (Week, Month, Quarter,
  Year), History, Settings. Tip jar (one-time and two recurring tips) that unlocks
  nothing.
- The ten invariants in `docs/PRD.md` §2 bind every change: the fast path stays one
  tap; edit-after, never gate-before; region (US standard drinks, UK units, etc.) is a
  display lens, never frozen onto an entry; HealthKit is a mirror, never a dependency;
  colour is validated with contrast math, never eyeballed.
- Unknown is not zero: an unlogged day is never shown as a day without alcohol, and a
  failed read never draws a confident 0.
- Settled decisions live in `docs/decisions/` (ADRs); reopening one engages its "How
  to reopen" section.
- Terminology: "standard drink" (region's definition), "recorded as no alcohol",
  "Add drink type", "Your daily/weekly/monthly average".
- Spending tracking is decided and being built for 1.8 (`docs/tallyist-spending-plan.md`,
  ADR-0066 to ADR-0068); its Phase 2 schema change merges only after 1.7 is archived.

## Brand Commitments

- Name: Tallyist on the App Store; the bundle identifier stays
  `com.shawnsemmes.DrinkTracker` permanently.
- Voice: factual, concise, natural; no celebration, no judgment, no exclamation marks
  (one exception: the storage-failure warning), no em dashes in new copy. The owner's
  own wording ships verbatim.
- Lines in use: "See your own pattern." (website, films, App Store art).
- Existing visual system is recorded in `docs/design-system.md`; this file does not
  restate it.

## Evidence on Hand

- Live on the App Store (1.6, 2026-12-11) and Google Play; 1.7 is ready to archive
  (What's New and reviewer notes drafted). Listing text in `docs/app-store-listing.md`.
- App Store screenshot sets and films (untracked, `Claude outputs/`); website device
  images built from Apple's bezels.
- One user's spending request and answers (`docs/spending-phase-0-findings.md`).
- No written App Store reviews, testimonials, usage analytics or press quotes exist.
  Do not invent any.

## Product Principles

1. Accuracy over engagement: every added step is paid for in entries never logged.
2. The reader draws the conclusions; the app states facts, never verdicts, targets or
   praise.
3. Unknown is not zero, and a failure is said plainly rather than drawn as a figure.
4. Every surface agrees: one seed rule, one fold, one set of words across app, widget,
   watch and share images.
5. Private by construction: no account, nothing collected, nothing sent.

## Accessibility & Inclusion

- Text contrast is measured, not judged (invariant 10); secondary ink is the floor for
  instructional text, and iOS 27 glass is checked in both appearances, including after
  a live appearance switch.
- Dynamic Type through the accessibility sizes, with tables folding to reviewed
  sentences; VoiceOver labels that follow what is drawn, including redaction.
- 44pt minimum touch targets on watch and widgets; Reduce Motion honoured.
