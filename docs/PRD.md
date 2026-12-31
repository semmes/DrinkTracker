# Drink Tracker — how we iterate

**Status:** active · **Supersedes:** the design brief and design plan referenced by
early commits, neither of which is in this repository.

This document is the durable source of truth for what Drink Tracker is, what it
refuses to be, and how a change to it gets proposed, verified, and recorded. The
README tells you how to build and run the app. This tells you how to change it.

It cites code by file and symbol rather than by line number, on purpose: line numbers
in a long-lived document are drift waiting to happen, and drift is one of the problems
this document exists to fix.

---

## 1. What this is

**North star:** an accurate answer to *how much am I actually drinking*.

Everything follows from the word *accurate*. Friction produces under-logging, and
under-logging makes the answer a lie. That is why logging is one tap on Today's
counter and one from a widget or the control, why every control in the drink sheet is optional
refinement rather than a gate, and why corrections are as cheap as the original log.

**What it refuses to be**, and where each refusal is currently upheld:

| Refusal | Upheld in |
|---|---|
| No account, no sign-in | `RootView` routes onboarding straight to Today; identity is the user's existing iCloud account |
| No goals, no targets | `TrendsView` — the chart's rule mark is labelled as the reader's own average on its bars' scale, "Your daily average", "Your weekly average" or "Your monthly average" ([ADR-0059](decisions/0059-quarter-and-year-can-be-read-by-day-week-or-month.md)), never a limit |
| No streaks, no congratulation, no warning | `TrendsView.summaryCards` counts days without framing them as wins — the longest run with none is a maximum over the range shown, counted only from days recorded as alcohol-free, never stored and never a current count ([ADR-0033](decisions/0033-a-run-of-no-alcohol-days-is-counted-from-the-record.md)); `SettingsView.aboutSection` says so in as many words |
| No celebratory framing of volume | [ADR-0001](decisions/0001-repeat-logging-is-not-party-mode.md) |
| No blocking on a failed dependency | `HealthKitService` fails silently; the log lives in SwiftData regardless |

These are not stylistic preferences. App Store guideline 1.4.3 rejects apps that
encourage excessive alcohol consumption, and on a drink-tracking app the framing is
what gets reviewed. See [ADR-0001](decisions/0001-repeat-logging-is-not-party-mode.md)
for the full reasoning; it applies to every user-visible string, not just the one that
prompted it.

---

## 2. Invariants

The rules a change must not break. Each one's failure mode is stated because most of
them fail *silently* — that is precisely why they are written down.

**1. The fast path is one tap in the app, one tap or press from a widget or the control.**
`TodayView`'s counter acts on the log directly: plus records a seeded drink, minus
removes the most recent (undoable). The typed path is one "Add drink type" link —
in the Logged-today heading, or under the counter on a day with nothing in it
yet — which opens `DrinkDetailSheet`
on an untyped standard drink so it asks for a type first — the persisted
disclosure and its four quick-add buttons were retired in 1.3, see
[ADR-0009](decisions/0009-count-first-logging.md) and its amendment.
Today's plus-mode pill shows which drink ＋ is following and offers the other in
one tap; **both of its segments log, and neither stores a mode** — the selection
is derived from the day's own newest repeatable entry, which is what keeps this
invariant true for the widget (ADR-0034).
`QuickLogWidget`'s ＋ runs `LogOneDrinkIntent`, the counter's mirror: the same seed
rule, read from the App Group, so one tap cannot mean different things in the
widget and the app ([ADR-0023](decisions/0023-the-counter-can-log-an-untyped-standard-drink.md)).
The Lock Screen widget's ＋ and the "Log a drink" control run the same rule through
`CounterIntent.logOne` (ADR-0061, ADR-0063), each from an intent of its own with no
parameter (ADR-0062).
*Failure mode:* every added step is paid in entries that never get logged, which
defeats the north star.

**2. Edit-after, not gate-before.**
The time control appears only when editing an existing entry or adding one
retroactively — `DrinkDetailSheet.showsTimeControl`. The type picker appears when the
presentation opens without a type — "Add drink type" opens on an untyped standard drink
(ADR-0034) — and then **stays for the whole presentation**: `DrinkDetailSheet.asksType`
is decided once at init, never re-read from the draft. The picker is the app's own
`DrinkTypePicker` (five types, each its glyph over its name — ADR-0035, ADR-0036),
and it never hides a segment.
*Failure mode:* a control added "just for completeness" to the quick-add path is a tax
on the most common action in the app. And a question gated on live state withdraws
itself the moment it is answered — the sheet reads as having pushed a second page, with
no way back to a different answer (the "Add specific" report, 2026-09-07).

**3. Region is a display lens, never frozen onto an entry.**
Entries record the region they were logged under as provenance, but totals are always
computed in the *current* region — `LoggedDrink.standardDrinks(in:)`,
`AppSettings.effectiveRegion`.
*Failure mode:* freezing per-entry units makes any total a sum of UK units and US
standard drinks, which is not a number that means anything.
See [ADR-0002](decisions/0002-region-is-a-display-lens.md).

**4. App Group identity is computed, never written as a literal.**
`AppGroup.identifier` derives from the running bundle; the entitlements derive from
`BUNDLE_ID_PREFIX` in `Config/Signing.xcconfig`.
*Failure mode:* a literal that drifts out of step with the entitlement does not fail
the build. It hands the app and the widget two separate stores, and the only symptom
is the widget showing a stale zero — or, since ADR-0047, its unavailable glyph when
it is the widget's own identity that drifted and its App Group does not resolve.

**5. Every process opens the store with identical configuration.**
`SharedModelContainer.make()` takes no options for exactly this reason — the app,
its widget, the watch app and its complication all open the store through it and
nothing else (four processes since the watch's Phase 1, 2026-09-14). `open()` is the
same ladder for a caller that wants the rung back; it is not a second configuration.
*Failure mode:* two processes that open one store on different terms can disagree
about its schema — one migrating it under the other — and neither fails loudly.
**Identical configuration does not by itself stop two processes from both managing
sync**: any process holding the iCloud container entitlement mirrors, and two of them
mirroring one store is the multiple-container collision Apple's TN3164 warns against. So
the entitlement decides who mirrors, and the rule is **one process per device, the
app** (ADR-0047 for the phone; ADR-0055 for the watch). The phone app and
the watch app hold the iCloud container, CloudKit and `aps-environment`; the
widget extension (the Home Screen and Lock Screen widgets and the control) and the
watch complication hold the App Group alone, and read and
write the store without mirroring. `scripts/verify-watch-setup.py` checks it in CI:
the two apps must hold the three keys, and either extension holding any of them fails
the build rather than mirroring beside its app. *(Until ADR-0055 the watch complication
held the container and mirrored beside the watch app, open in ADR-0041; if ADR-0055 is
ever reversed, that is the state again.)* This invariant's earlier failure mode, that a
mirrored store opened without CloudKit "silently fails to write", is **retracted**
(ADR-0004, 2026-09-16 amendment): it was never observed, it was written while the
widget was failing for a different reason, and on 2026-09-16 the widget extension —
which holds no iCloud container and so opens the store without mirroring — wrote rows
the app displayed. The other half, that such a write reaches CloudKit through its
app's mirroring, has been seen only on the watch, on an Xcode build of ADR-0055 and
CloudKit Development: the watch app sent the complication's writes only once it was
opened, one after 21 minutes 46 seconds (ADR-0055's section "Measured on the owner's
devices"). On the phone it is still unread. TN3163 names a context save, or a
remote-change notification the running app observes, as what schedules an export;
nothing documented bounds the delay after an extension's write (ADR-0004's tier-4
item; ADR-0055's device check, on a TestFlight build, before 1.4 ships).

**6. HealthKit is a mirror, never a dependency.**
`HealthKitService` returns `nil` rather than throwing; `DrinkStore.backfillHealthKit`
sweeps up anything the widget logged without a sample. And Health follows the log:
`DrinkStore.save` writes the row before its sample and never waits for Health to do it, and
a sample whose drink the log does not hold is retracted (ADR-0004's third 2026-09-16
amendment). Every sample carries its entry's id, so that Health keeps one for each drink
even when two devices write it, which has been seen on one device and not yet on two (its
second 2026-12-22 amendment). The app replaces only a sample that proved to be its own (ADR-0016),
and an edit's sample is in Health before the old one goes, so the app never leaves Health without a
drink it had given it. That is what lets one thing come back: a drink somebody deletes in Health
leaves the log at the next foreground (ADR-0071). Any doubt keeps the drink.
*Failure mode:* a denied permission that blocks a log turns a Health integration into
a reason the app stopped working; a sample written ahead of a store save that then
fails is a drink in Health the log never held, which nothing in the app can see; and an
edit that deletes before it writes reads as somebody's deletion, and loses the drink.

**7. Quantity saves N separate entries, never one entry carrying a count.**
`DrinkDraft.makeLoggedDrinks(region:)` → `DrinkStore.save(_ drinks:)`.
*Failure mode:* a count-bearing entry cannot be partially removed, gets one HealthKit
sample for several drinks, and makes history dishonest.
See [ADR-0003](decisions/0003-quantity-saves-separate-entries.md).

**8. Copy stays factual and countable.**
"drinks today", "Record no alcohol today", "Tap a drink to say what it was". No
encouragement to reach a number, nothing that reads as a reward for volume. The
strings that carry this live in `TodayView`'s counter area, `PlusModePill` and
`CounterSeedCaption` (what ＋ will log), `TodayDrinkRow`, `DayLogSheet`, and
`PeriodDetailView` (a Trends bar's facts, never its distance from the average line).
*Failure mode:* guideline 1.4.3, applied by a reviewer rather than by us.

**9. The domain layer stays free of UI and persistence.**
`DrinkTrackerCore` is pure value types. SwiftData's `@Model` macro only expands inside
Xcode, so keeping the math out of it is what makes the math testable without a
simulator.
*Failure mode:* untestable arithmetic in an app whose entire value proposition is that
the arithmetic is right.

**10. The intensity ramp is one hue, and changes to it are validated, not eyeballed.**
`IntensityPalette` is the only place in the app that defines literal colours — a
deliberate, narrow exception to `GlassTokens` defining none, because in a heatmap the
colour *is* the data — with one named companion, `ShareCardInk`: the ground and inks
of an exported image, which has no host surface to inherit from (ADR-0027). It carries magnitude in **lightness**, which is the one channel
that survives every form of colour vision deficiency and greyscale. Alcohol-free sits
off the ramp entirely, with an outline as a second encoding channel.
*Failure mode:* a hue-based ramp (green→yellow→orange→red is the tempting one) is
unreadable for ~8% of men and delivers a verdict besides — see invariant 8. Both
failures are invisible to anyone with normal colour vision reviewing the diff, which
is exactly why the check has to be mechanical. See [ADR-0007](decisions/0007-one-hue-intensity-ramp.md).

---

## 3. Change classes

Not every change deserves the same ceremony. Four classes, with what each requires:

| Class | Example | Requires |
|---|---|---|
| **Fix** | The widget's intent never dispatches | Reproduction stated; the tier of verification that actually proves it (§4); test if the fault is testable |
| **Enhancement** | Longer trend ranges | Tier 1 test if it touches domain math; Tier 3 verification with concrete numbers; README updated if it changes how the app is used |
| **New surface** | A new screen or widget family | All of the above, plus an explicit check against every invariant in §2, plus a Dynamic Type and VoiceOver pass |
| **Product decision** | Whether Spirit's default should hit 1.0 | An ADR in `docs/decisions/`, whether or not any code changes. If code changes, the test that pinned the old behaviour is updated in the same commit, never deleted quietly |

A change that is a fix *and* a product decision is both — resolving the Spirit default
means an ADR and a test change.

---

## 4. Definition of done

Four tiers, ordered by what each can actually prove. The point of naming them is that
**simulator-green is routinely mistaken for verified**, and several of this app's most
important behaviours cannot be observed in a simulator at all.

**Tier 1 — Domain.** `cd DrinkTrackerCore && swift test` (226 tests in 23 suites, counted 2026-09-07.)
Pure value-type math: standard-drink formulas, regional definitions, draft behaviour,
trend grouping. Runs anywhere, no simulator, no signing. **Every change to a formula,
a default, or a grouping rule lands with a test here.**

**Tier 2 — Integration.** The `DrinkTrackerTests` target, against an in-memory
`ModelContainer`. SwiftData's `@Model` macro only expands inside Xcode, so anything
about *rows* has to live here rather than in the package. Covered:
- `DrinkRepository.saveOrThrow` overwriting by id rather than inserting a duplicate —
  the single line that makes editing replace an entry's contribution to the daily
  total instead of doubling it.
- Deletion, and undo restoring the entry at its *original* id and timestamp.
- Day scoping and totals, including that a total is expressed in the caller's region
  rather than the one stored on the entry (invariant 3).
- The HealthKit backfill queue: only unsynced entries, oldest first.
- Health import classification (ADR-0025): a positive sample is a count-based
  entry, a zero on a blank day is a read-only marker carrying the sample id,
  a zero yields to a day with entries while a positive clears a same-day
  marker (evidence beats assertion), one sweep's deletions are applied before
  its additions so a correction in the other app lands, and each mirror
  follows its own sample's deletion and nothing else's. A sweep applied in steps
  comes to what one sample at a time comes to, and two devices' imports of one
  sample come down to one entry, the same on both (`HealthSweepTests`).
- A drink deleted in Health (ADR-0071, `HealthDeletionTests`): which drinks name a
  sample, and that only one still reading as it did when Health was asked goes.
- A store that fails, as distinct from one with nothing in it (`FailedReadTests`,
  `FailedWriteTests`): a real store file overwritten under its open container, so a
  read throws, or overwritten from inside a save, so the reads answer and only the
  save fails; then restored, saved and read back fresh. A failed read throws rather
  than reading as an empty day, a write changes nothing until its reads have
  answered, a failed save leaves nothing for a later save to deliver, and a Health
  sweep that could not read replays whole (ADR-0004's 2026-09-16 amendments).
- The schema upgrade: real V1 store files, written by the last V1 commit,
  reopen intact under the migration plan.
- `AppSettings` round-tripping through defaults, including `storedRegion()`'s
  nil-to-US fallback and the skipped-vs-chose-US distinction. (The calendar
  summary window's tests left with the window picker, ADR-0064.)

Its tests run side by side but make their stores one at a time, through
`oneStoreAtATime`: on iOS 26, Core Data can end the whole process, with no test failing,
when two new stores are made at once. `OneStoreAtATime.swift` says why, and a test there
looks for any made outside it.

It is a standalone bundle with no `TEST_HOST`, so it reaches `Shared/` but not the
app target. `DrinkStore.backfillHealthKit` itself is therefore **still uncovered** —
testing it needs a host app, which drags signing and app launch into CI. Its
repository half is covered here, including the compared sample-id record it and
`DrinkStore.save` share; the HealthKit half, and the order `DrinkStore.save` writes
the log and Health in, are not.

**Tier 3 — Simulator.** Build the app scheme, then exercise the specific interaction and
**state the observed numbers in the commit message.** The existing commits already do
this well — "logging 3 wines took the total from 5.9 to 8.9, and removing one took it
to 7.9" is a claim someone can check. This tier codifies that as required rather than
habitual.

**Tier 4 — Device only.** Cannot be established any other way:
- Widget intent dispatch (a tap actually reaching `LogDrinkIntent.perform()`)
- Shortcuts and Siri (Shortcuts is not installed in the Simulator)
- Real HealthKit writes and sample retraction
- CloudKit sync between two devices signed into the same account
- Signing, provisioning, and the App Group entitlement under real provisioning

**A claim about Tier 4 behaviour that was only checked in a simulator is not a
verified claim, and must be written down as unverified.** The README's widget section
is the model here: it says exactly what was established and exactly what was not.

---

## 5. Workflow

1. Branch from `main`.
2. Open a **draft PR** early. `semmes/drinktracker` has had zero PRs and zero issues to
   date — every commit landed directly on `main`. The PR is where a change gets
   examined before it becomes history.
3. CI must be green — `.github/workflows/ci.yml` runs `swift test` on
   `DrinkTrackerCore` and an `xcodebuild` build of the `DrinkTracker` scheme.
   That one scheme covers both targets: the widget extension is a target
   dependency of the app and is embedded by the same build.
4. Self-review against §2. A new surface reviews every invariant; a fix reviews the
   ones it touches.
5. Merge to `main`.

`.github/pull_request_template.md` carries the short version of this checklist.

**Distribution is not part of this loop.** Xcode Cloud archives and uploads to
TestFlight; Actions never produces a shippable build. One upload path on purpose —
see [ADR-0008](decisions/0008-two-ci-systems-with-one-job-each.md).

**Commit messages** follow the convention the existing history already sets: what
changed, *why the alternative was rejected*, and what was actually observed. That
history is the reason this repository is legible eight commits in; it is worth keeping.

---

## 6. Where knowledge lives

The README currently does five jobs — orientation, design doc, decision log, status
report, and bug tracker — and grows with every feature commit. It has already drifted:
it claimed 19 tests when there were 24, and cited two design documents that are not in
the repository. Splitting the jobs is what stops that recurring.

| File | Job |
|---|---|
| `README.md` | How to build, run, and sign it. Current status and known issues. Orientation only. |
| `docs/PRD.md` | This document: invariants, process, roadmap. |
| `docs/decisions/NNNN-*.md` | One record per settled decision. |

**The rule:** a decision that took an argument to reach gets a record. The README links
to it rather than re-explaining it, so the reasoning has exactly one home and cannot
half-change in one of two places.

An ADR is not immutable — it is *durable*. Superseding one is a normal act, done by
writing a new record that says what changed and why. Silently contradicting one is not.

---

## 7. Roadmap

Three iterations. New user-facing features are deliberately last: the app already does
what it set out to do, and the open risks are all about whether it does it *correctly*.

### Iteration 1 — Confidence

**Goal:** nothing important is both load-bearing and unverified.

- **a. Resolve the widget's one-tap logging.** ✅ Done — verified working on a
  device (2026-08). The fault was parameter resolution, not dispatch: a non-optional
  `@Parameter` with no default is one the system may need to *prompt* for, which a
  widget cannot do, so the tap was abandoned before `perform()`. Fixed with
  `default: .beer`. The diagnostics that isolated it (including "Intent last built
  by") remain in Settings for Debug and TestFlight builds.
- **b. Integration tests.** ✅ Done — the `DrinkTrackerTests` target and the Tier-2
  tests listed in §4, run in CI on a simulator. Remaining: `DrinkStore` and
  `HealthKitService` need a host-based target, which is deliberately deferred.
- **c. CI.** ✅ Done — `.github/workflows/ci.yml` runs the domain tests and an
  unsigned simulator build on every PR, plus `.github/pull_request_template.md`
  carrying the §2/§4 checklist. This one comes first on purpose: nothing else in
  this iteration can be verified from a machine without a Swift toolchain, and CI
  is what turns "I believe this builds" into evidence.
- **d. Decide the three spec discrepancies** the README documents as implemented
  literally and pinned by test. Each becomes an ADR; where the answer changes
  behaviour, a default change and an updated test in the same commit.
  - The consequential one is **settled**: the one-drink invariant is real, Spirit
    defaults to the 1.5 oz shot, and Other is a documented exception. See
    [ADR-0005](decisions/0005-spirit-defaults-to-the-1_5-oz-shot.md). This adds a
    standing constraint — a new drink type either lands on 1.0 at its default or
    documents why it doesn't.
  - Still open: the UK "0.28 fl oz / 8 g" mismatch (currently derived from grams,
    which is the published definition) and whether that needs saying anywhere
    user-facing.
- **e. Verify CloudKit sync** across two devices on one account, or downgrade the
  claim to unverified. The fallback gap found alongside it is fixed — the CloudKit
  fallback now lives in `SharedModelContainer.make()` so both targets take the same
  ladder, keeps the App Group, and records which rung it landed on. See
  [ADR-0004](decisions/0004-a-failed-store-degrades-to-memory.md). The device
  verification it depends on is still outstanding.

**Exit criteria:** CI green on every PR; Tier-2 tests cover the four behaviours in §4;
the widget is either working or documented with device evidence; three ADRs written;
the CloudKit claim is either verified or marked unverified.

### Iteration 2 — Ship-readiness

**Goal:** the app could be submitted without discovering compliance work late.

- **`PrivacyInfo.xcprivacy`.** Required, and this app writes alcohol consumption to
  HealthKit — about as sensitive as health data gets.
- **String Catalog migration.** Every user-visible string is hardcoded English while
  the app supports US, UK, and Australian unit definitions. That mismatch is not
  subtle.
- **Dynamic Type and VoiceOver audit** across all five surfaces. Some of this is
  already handled deliberately (`FlowLayout` exists so size pills survive large type);
  the audit confirms it holds everywhere.
- **A 1.4.3 copy review** of every user-visible string against §1, as a single pass
  with a written result.
- **App Store metadata**: description, screenshots, privacy nutrition labels, age
  rating.

**Exit criteria:** a submittable build, with the copy review recorded.

### From the first real run (2026-08)

Found by actually launching it, which is the point of Tiers 3 and 4.

- **`remote-notification` background mode was missing.** CloudKit logged
  `BUG IN CLIENT OF CLOUDKIT` on launch. Without it, mirroring only reconciles on
  foreground rather than on push, so a second device's changes arrive late or not at
  all. Fixed via `INFOPLIST_KEY_UIBackgroundModes`; `aps-environment` was already in
  the entitlements. **Still unverified** — proving push-driven sync needs two signed-in
  devices, which is 1(e).
- **`make()` does not throw when iCloud is unavailable.** It succeeds and mirroring
  fails asynchronously, so the fallback ladder never runs for the common case and
  `storeMode` was reporting a wish. Fixed by asking `CKAccountStatus` directly. See
  the amendment on [ADR-0004](decisions/0004-a-failed-store-degrades-to-memory.md).
- **Sync-state UI for release builds.** ✅ Done — `CloudStatusRow` in
  `SettingsHealthSection.swift`, with a button for each thing wrong since ADR-0072,
  always visible, mapped from a machine-readable status code the probe records.
- **Schema migration plan.** ✅ Done (2026-08) — `AlcoholFreeDay` was added to the
  schema after the store already existed, absorbed by lightweight migration with
  nothing pinning that. Now pinned: `DrinkTrackerSchemaV1` + an empty
  `DrinkTrackerMigrationPlan` (`Shared/SchemaVersions.swift`) go through every
  store-opening site, and `SchemaMigrationTests` (tier 2) proves an unversioned
  store reopens intact under the plan and pins the schema shape attribute by
  attribute — an unversioned model change now fails a test. The V2 recipe
  (additive vs shape change, and why CloudKit stops the latter) is written in
  the same file.

### Iteration 3 — Depth

**Goal:** the deferred features, re-examined against §2 rather than assumed.

Currently in the README's "Not built" list, plus what has come up since:
- **Calendar and year view.** ✅ Done, pulled forward ahead of the rest of this
  iteration on request. Brought `AlcoholFreeDay`, the intensity ramp
  ([ADR-0007](decisions/0007-one-hue-intensity-ramp.md)), and the 30-day summary
  that stands in for a score ([ADR-0006](decisions/0006-a-summary-not-a-score.md)).
- **Export.** ✅ Done (2026-08) — one CSV of the whole log from Settings, via the
  share sheet; rendered in `DrinkTrackerCore` and pinned by tier-1 tests. See
  [ADR-0015](decisions/0015-export-is-a-csv-of-the-log.md) for why CSV and not a
  summarising PDF (ADR-0006's boundary).
- **Longer trend ranges.** ✅ Done (2026-08) — Quarter (13 calendar weeks) and Year
  (12 calendar months), calendar-bucketed, the average over completed buckets only.
  Invariant 3 pinned by `regionLensOverAYear`; the day loop's behaviour across a
  midnight daylight-saving change pinned by a Santiago test after the 1.2 review.
- **Widget size/ABV choice.** Explicitly rejected once, as the widget mirrors the
  sheet's fast path. Reopening it needs an ADR, not just an implementation.
- **Bulk edit.** Adjacent ground is now covered: bulk *fill* (drag-select blank
  days, one answer for all) shipped with the calendar, and deliberately never
  touches a recorded day
  ([ADR-0011](decisions/0011-bulk-fill-never-touches-a-recorded-day.md)). Bulk
  *edit* of recorded days remains unbuilt and needs its own confirmation design.

**Not scheduled until Iterations 1 and 2 close.**

---

## 8. Open questions

| Question | Trigger for deciding |
|---|---|
| Are `drink-tracker-design-brief.md` and `drink-tracker-claude-design-plan.md` recoverable? If not, this document is the source of truth and should absorb anything still only in them. | Before Iteration 1(d) — the spec discrepancies are decided against the brief's own text. |
| Does iPad get a distinct layout, or does it stay a scaled iPhone app? | Before Iteration 2's App Store metadata; iPad screenshots force the answer. |
| Should the widget's defaults ever be configurable? | Iteration 3, and only via an ADR that addresses why the fast-path argument no longer holds. |
| ~~Is there a second widget family or a Control Center control worth having?~~ **Planned (2026-09-23):** `docs/tallyist-lock-screen-plan.md` — the three Lock Screen families as the watch complication moved to `Shared/`, a − under ADR-0043's rule, and an optional iOS 18 control; 1(a) was resolved (ADR-0047), which was this row's trigger. Seven owner decisions gated its Phase 1; the owner answered all seven as recommended on 2026-12-07, and it is the first feature of 1.6. **Phase 1 built the same day** (ADR-0061): the three families on the iPhone and iPad Lock Screen. **Phase 2, the −, on 2026-12-08** (ADR-0062), and **Phase 3, the control, on 2026-12-10** (ADR-0063): "Log a drink" for the Lock Screen, Control Center and the Action button, built to log one drink on a locked phone (the locked press is the owner's device check). The same day it gained today's count in a badge at the drop's top right, after the owner's first device pass found a press changed nothing on the screen (ADR-0063's amendment). **Shipped in 1.6 (2026-12-11)**, all four phases; the owner's locked-phone check passed before submitting. | After 1(a) — a widget whose intent dispatch is unresolved is not a foundation to build on. |
| Should Tallyist record what drinking costs? One user asked to track money spent on alcohol (2026-12). **Planned for a decision (2026-12-07):** `docs/tallyist-spending-plan.md`. **Its twelve decisions answered (2026-12-10)**, nine as recommended: spending entries on a day, separate from the drinks, each with an optional location tag the reader picks (never GPS), entered from the day sheet, History and a link on Today, all behind a switch that starts off; no budget (§1's "no goals, no targets"), no "money saved" and no conversion; 1.7 at the earliest. **The requester answered (2026-12-13):** not a budget; totals month to month and year to year, a chart of the months, and an approximate amount entered when they log drinks (`docs/spending-phase-0-findings.md`). **Phase 0 ran the same day, and the owner decided to build it (2026-12-13).** Phase 1 is built: the domain in `Spending.swift`, ADR-0066 (a record of its own, never a budget or "money saved"), ADR-0067 (exact minor units, never converted) and ADR-0068 (Out, Home or nothing), and the contract's draft. | Phases 2 to 4 of that plan: the schema and repository, the surfaces, and export and release, for 1.8 (the owner, 2026-12-13). Phase 2 merges only after 1.7 is archived, which it was on 2026-12-13. **Phase 2 is built** (2026-12-13): schema version 3 with `SpendingEntry`, and the repository's reads and writes. **Phase 3 is built on a draft PR**, every surface behind "Track spending", with the export's second file. |
| Can Trends say anything about the evening itself, for people who take the watch off at night? The owner asked (2026-12) whether the hours before and after a logged drink could be compared instead of relying on overnight data. **Planned for a decision (2026-12-29):** `docs/tallyist-daytime-watch-plan.md`. Its answer: the readings are there, but the hours after a drink have to be set beside the same hours on days recorded as no alcohol, because an ordinary evening fools a plain before and after. **Phase 0 ran (2026-12-31):** `docs/daytime-watch-phase-0-findings.md`. Enough of the owner's evenings count, and they approved the card: the new rows in one card with the overnight ones. **The owner said to build it the same day**, off until somebody turns it on and in a release of its own after 1.9. The arithmetic and the read are in (ADR-0073), with nothing on screen. | 1.9 going out. The card and the privacy policy change together after it. |
| ~~Should a degraded store mode be visible in a release build?~~ **Resolved (2026-08):** Settings now carries an always-visible iCloud row on the Health-row model — syncing / not syncing and why / not saving at all — with factual copy per §1. See `CloudStatusRow` in `SettingsHealthSection.swift`. |
