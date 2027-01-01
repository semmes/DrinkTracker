# Drink Tracker

**Being mindful.**

Native iOS/iPadOS drink tracking app.

**Working on this?** Read [`docs/PRD.md`](docs/PRD.md) first — it holds the invariants
any change has to respect, what counts as verified, and the roadmap. Settled decisions
live in [`docs/decisions/`](docs/decisions/), and the visual language in
[`docs/design-system.md`](docs/design-system.md). This README covers building,
running, and current status.

## Running it

```bash
open DrinkTracker.xcodeproj
```

Xcode resolves ComponentsKit on first open. Then pick a simulator and run. From the
command line:

```bash
xcodebuild -project DrinkTracker.xcodeproj -scheme DrinkTracker -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

## Keeping a clone in step with main

Changes land on `main` continuously. To pick them up without watching for a
notification:

```bash
./scripts/sync-main.sh            # check once, fast-forward if behind
./scripts/sync-main.sh --watch    # keep checking, ctrl-C to stop
./scripts/install-sync-agent.sh   # run it via launchd, no terminal needed
```

**It refuses more often than it acts, on purpose.** It will not touch anything if
you have uncommitted work, if you are on a branch other than `main`, or if the
update isn't a clean fast-forward — it says why and exits quietly. A watcher that
can eat your changes is worse than no watcher, and one that shouts every minute
gets turned off. `contract/` follows the commit `main` pins by the same rule:
forward only, and not while it holds work of yours.

macOS notifications say what landed. When the update touches `project.pbxproj`,
`Package.resolved`, or a scheme, it says so explicitly:

> **Xcode caches the project file.** If those change while the project is open,
> Xcode can keep showing the old target list, and the next build is against stale
> structure. Close and reopen the project when the notification mentions it.

Pulling is not building. Every sync still needs ⌘R to reach the device, and a
widget change needs the widget removed and re-added — iOS caches extensions
aggressively enough to give a convincing false negative.

## Naming

Three names, currently not all the same:

| Where | Value |
|---|---|
| App Store listing | **Tallyist** |
| Home screen icon | **Tallyist** (`INFOPLIST_KEY_CFBundleDisplayName`) |
| Bundle identifier | `com.shawnsemmes.DrinkTracker` |
| Repository, targets, types | `DrinkTracker` |

"DrinkTracker" was unavailable on App Store Connect, so the **listing** was renamed
to Tallyist. That is deliberately the only thing that changed.

**The bundle identifier was not touched, and shouldn't be casually.** `AppGroup.identifier`
is computed from the running bundle (invariant 4), so changing it moves the App Group
and the iCloud container — the app would open a new, empty store and the existing log
would appear to vanish. It isn't deleted, it's just somewhere the app no longer looks.
Any future bundle rename needs a migration, or an explicit decision to abandon what's
there.

The home screen label now matches the listing. The bundle identifier and codebase
deliberately do not — see below — so the icon says Tallyist while the internals stay
`DrinkTracker`. The app icon is a generated placeholder (white tally marks on the
ramp's dark blue, `scripts/make-app-icon.py`); replace `AppIcon.png` when a real one
exists.

## Signing and provisioning

Everything derives from two values in [`Config/Signing.xcconfig`](Config/Signing.xcconfig).
Both targets read it, so the bundle identifiers, the App Group, and the iCloud
container cannot drift apart.

```
DEVELOPMENT_TEAM  = TN2VF665NJ       # 10-character Team ID (not a secret)
BUNDLE_ID_PREFIX  = com.shawnsemmes  # a domain you control
```

Both are filled in, so a device build needs nothing beyond an Apple ID signed into
Xcode. Fork this and you'll want your own `DEVELOPMENT_TEAM`.

Derived automatically:

| | |
|---|---|
| App | `$(BUNDLE_ID_PREFIX).DrinkTracker` |
| Widget | `$(BUNDLE_ID_PREFIX).DrinkTracker.Widget` |
| App Group | `group.$(BUNDLE_ID_PREFIX).DrinkTracker` |
| iCloud container | `iCloud.$(BUNDLE_ID_PREFIX).DrinkTracker` |

`AppGroup.identifier` is computed from the running bundle rather than hardcoded, so
a Swift literal can't fall out of step with the entitlement — a mismatch wouldn't
fail the build, it would silently give the app and the widget separate stores.

**Simulator needs nothing.** It doesn't require signing at all — verified: the App
Group container is created and the SwiftData store lands inside it.

**For a device you need a paid Apple Developer Program membership** ($99/yr; the free
tier does not grant App Groups or iCloud). Then:

1. Xcode → Settings → Accounts → add your Apple ID.
2. Team ID is already set in `Config/Signing.xcconfig`.
3. Select the **DrinkTracker** target → Signing & Capabilities → confirm your team is
   picked and "Automatically manage signing" is on. Repeat for
   **DrinkTrackerWidgetExtension**.
4. Build to the device. Automatic signing registers both App IDs, the App Group, and
   the iCloud container for you.

If step 4 reports the App Group can't be created, register it once by hand at
[developer.apple.com](https://developer.apple.com/account) → Identifiers → App Groups,
using exactly the name in the table above, then rebuild.

## Design systems installed

| Package | Version | How | Used for |
|---|---|---|---|
| [ComponentsKit](https://github.com/componentskit/ComponentsKit) | 1.7.1 (up-to-next-major) | SPM, remote | `SUButton`, `SUCard`, `SUSlider`, `SUSegmentedControl` |
| AutoLayout | 1.x | transitive dep of ComponentsKit | — |
| SwiftUI / Swift Charts / SwiftData / HealthKit | system | — | UI, trend charts, storage, Health sync |

ComponentsKit is themed once in `DrinkTracker/DesignSystem/AppTheme.swift` so it sits
inside Apple's material system rather than introducing a second visual language:
accent pinned to system blue, shadows pulled back because Liquid Glass surfaces carry
their own depth. Its stock container radii (16/20/26) already match iOS 26 continuous
corners, so those are left alone.

`GlassTokens.swift` holds spacing, radii, and type roles. It deliberately defines **no
colors** — everything uses system semantic colors so the app inherits Liquid Glass's
automatic light/dark and vibrancy behaviour. Verified in both appearances.

### Where each system is used

The plan's Open Question #1 asked how widely to use ComponentsKit. Current split:

- **ComponentsKit** — buttons everywhere, the ABV slider, and all trend-screen cards.
  No progress bars: `SUProgressBar` was removed from the rest-day card because a bar
  that fills implies a target, and this app doesn't set them. See
  [the copy review](docs/copy-review-1.4.3.md).
- **Native SwiftUI** — size pills (bespoke per the brief), the sheet itself, and the
  drink-type picker: five real buttons in a segmented-control track, each the
  type's glyph over its name, folding to rows at accessibility sizes
  ([ADR-0036](docs/decisions/0036-the-drink-types-wear-their-own-glyphs.md)).
  The glyphs are the app's own symbol set, generated into the asset catalog by
  `scripts/make-drink-symbols.py` from the SVGs in `docs/design/icons/icons/`,
  and the tab bar's five glyphs (`tally.tab.*`) from `docs/design/bottom-nav/icons/`
  by the same script (ADR-0040 amendment).
- **Swift Charts** — `BarMark` plus a dashed `RuleMark` for the average. Deliberately
  inside the mark set Swift Charts renders well natively; no radial or multi-axis
  charts, per the plan.

The drink-detail sheet uses a native `.sheet` with `.presentationDetents` rather than
ComponentsKit's `SUBottomModal`, so it gets real system detents, drag-to-dismiss, and
accessibility behaviour for free.

## Layout

```
DrinkTracker.xcodeproj      four targets: the app, its widget extension, the
                            watch app and its complication (plus the test bundle)
DrinkTrackerCore/           Swift package — pure domain logic, no UI, no persistence
  Sources/                    Region, DrinkType, StandardDrink, LoggedDrink,
                              DrinkDraft, TrendSummary, DayIntensity,
                              CalendarGrid, RecentSummary, SessionPace,
                              PopulationReference (+ bundled JSON), LogExport,
                              DisplayStrings (+ the package's string catalog),
                              Spending (dates, amounts, totals and the strict
                              amount parse; ADR-0066 to ADR-0068, nothing on
                              screen yet)
  Tests/                      150 tests, all passing
Shared/                     compiled into the app, both widgets and the watch app
                              (and, minus the intents, the test bundle)
                              AppGroup, AppSettings, DrinkEntry + AlcoholFreeDay
                              + SpendingEntry (SwiftData), SchemaVersions (V3),
                              DrinkRepository,
                              LogDrinkIntent (all four intents), IntensityPalette
                              (the ramp — invariant 10), DayIntensity+Legend
                              (the legend's order and words — app and watch),
                              SessionDots (the sitting's dots — watch app and
                              complication), CloudKitStatusProbe,
                              Assets.xcassets (the thirteen tally.* symbols,
                              AccentColor, AccentFill)
DrinkTrackerTests/          xctest bundle — 52 tests, the SwiftData layer in-memory
DrinkTracker/               App target
  DesignSystem/               AppTheme, GlassTokens, FlowLayout, CountStepper,
                              AppearancePreference
  Persistence/                DrinkStore (HealthKit-aware wrapper)
  Services/                   HealthKitService, DrinkTrackerShortcuts, TipJar,
                              WatchContextPublisher (the settings bridge to a
                              paired watch, ADR-0041)
  Features/                   Navigation (the tab bar), Onboarding, Today,
                              DrinkDetail, Calendar, Trends, History, Settings
DrinkTrackerWidget/         Widget extension target — the Home Screen widget,
                            the Lock Screen widget (the watch complication's
                            counter from Shared/, ADR-0061) and the "Log a
                            drink" control (ADR-0063)
DrinkTrackerWatch/          watchOS app target — the counter over the shared
                            store (watch Phase 3: CounterView, CounterTile,
                            CounterDisc, WatchBandLegend, StorageWarningStrip,
                            WatchHaptics, WatchLayout; Phase 4: TypePickerView;
                            Phase 5: SessionDotRow) and the phone's region
                            and counter seed received over WatchConnectivity
                            (Phase 2, WatchContextStore); phases 4 to 6 of
                            docs/tallyist-watch-plan.md follow; its CLAUDE.md
                            scopes a session to the watch
DrinkTrackerWatchWidget/    watchOS complication target — the four accessory
                            families (watch Phase 6, CounterComplication)
```

`Shared/` sits outside the file-system-synchronized groups and is added to each
target's compile phase explicitly. That's deliberate: a synchronized folder belongs
to exactly one target, so shared sources have to live outside them.

### App Group

The app, the widget, the watch app and its complication share
`group.com.shawnsemmes.DrinkTracker` — both the SwiftData store and `AppSettings`.
**Every process opens the store through `SharedModelContainer`'s one ladder —
`make()`, or `open()` where the caller wants the rung back — which takes no options**,
so none can drift from the others (PRD invariant 5). **On each device the app is the
one process that mirrors the store** (ADR-0047 for the phone; ADR-0055 for the watch).
The widget extension (the Home Screen and Lock Screen widgets and the "Log a drink"
control) and the watch complication hold the App Group and no iCloud
container, so they open the store without mirroring: their writes land, and reach
CloudKit only through their app's own mirroring. TN3163 names a context save, or a
remote-change notification the running app observes, as what schedules an export. On
the owner's devices, on an Xcode build of ADR-0055 (CloudKit Development), the watch
app exported the complication's writes only once it was opened, one after 21 minutes
46 seconds; no bound is documented, and ADR-0055's device check was due on a
TestFlight build before 1.5's release (1.4 never was). 1.5 went live on 2026-10-19
with no result recorded, so the check now runs on the App Store build.
`scripts/verify-watch-setup.py` fails CI if either extension regains the iCloud
container. Until ADR-0055 the complication held the
container and mirrored beside the watch app (ADR-0041's 2026-09-15 amendment). An
older note here said such writes "silently fail"; that was never observed and is
retracted (ADR-0004, 2026-09-16 amendment).

The domain layer is a separate package on purpose: SwiftData's `@Model` macro only
expands inside Xcode, so keeping the math in plain value types makes it testable
without a simulator. `DrinkEntry` is a thin SwiftData shell that maps to and from
`LoggedDrink`.

```bash
cd DrinkTrackerCore && swift test
```

The SwiftData layer is tested separately, because `@Model` only expands inside Xcode:

```bash
xcodebuild test -project DrinkTracker.xcodeproj -scheme DrinkTracker \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:DrinkTrackerTests
```

Both run on every pull request — see [`.github/workflows/ci.yml`](.github/workflows/ci.yml).

### Two CI systems, one job each

| | |
|---|---|
| **GitHub Actions** | Domain tests, simulator build, integration tests — every pull request |
| **Xcode Cloud** | Archive, sign, and upload to TestFlight |

Verification stays on Actions because it is fast and costs nothing; distribution
moved to Xcode Cloud because it authenticates from the Apple ID already in Xcode, so
**no signing secrets live in this repository.** See
[ADR-0008](docs/decisions/0008-two-ci-systems-with-one-job-each.md).

If Xcode Cloud's source-control step asks for access to the **componentskit**
organisation, skip it. That is a third party nobody here can authorise, and it is not
needed: both packages are public, and the Actions build resolves them on every run
with no credentials. Only `semmes/DrinkTracker` has to show a checkmark.

**Build numbers** are stamped by [`ci_scripts/ci_post_clone.sh`](ci_scripts/ci_post_clone.sh):
the repo pins every target at build 1 for reproducible local builds, and Xcode Cloud
overwrites that with its own always-increasing `CI_BUILD_NUMBER` before archiving —
TestFlight refuses any build number it has already seen. Local and Actions builds
never run the script and stay at 1.

`ITSAppUsesNonExemptEncryption` is declared `NO` in the app target, so TestFlight
builds skip the per-build export-compliance question. That answer is load-bearing:
the app ships no encryption beyond Apple's own frameworks (HTTPS, CloudKit,
HealthKit). If that ever changes, remove the key and answer honestly in App Store
Connect.

## Known spec discrepancies

Three places where the brief contradicts itself. Two are now settled decisions with
records; the remaining one is implemented **as literally written**, with tests
pinning the behaviour so nothing is silently "corrected".

1. **~~Spirit and Other defaults don't hit 1.0 standard drinks.~~** *Settled.* The
   one-drink invariant is real, and Spirit now defaults to the 1.5 oz shot — 0.6 fl
   oz of ethanol at 40%, the US definition exactly. Cocktail (1.3) rests on the same
   fact from the other side: it is measured as the whole drink in the glass, and its
   default of 4 oz at 15% is that same 0.6 fl oz — the standard pour, mixed — with
   pills of 3, 4 and 6 oz
   ([ADR-0037](docs/decisions/0037-a-cocktail-is-measured-as-the-whole-drink.md),
   which reversed ADR-0035's spirit-pour model on the owner's review).
   Other stays at 8 oz @ 10% as a
   deliberate exception: it has no presets and no typical serving to anchor to, so
   its default seeds the Custom field rather than describing a real drink. See
   [ADR-0005](docs/decisions/0005-spirit-defaults-to-the-1_5-oz-shot.md).

2. **The UK figures don't describe the same quantity.** The brief says "0.28 fl oz /
   8g". 8 g of ethanol is ~0.343 US fl oz, not 0.28 — and 0.28 fl oz is ~6.5 g. The
   published UK unit is 8 g, so the code derives from grams and ignores 0.28.

3. **Region is a display lens, not a property of the drink.** The brief doesn't say
   what happens to history when someone changes region. Totals are always computed in
   the *current* region — see
   [ADR-0002](docs/decisions/0002-region-is-a-display-lens.md).

## Notes

- **Deployment target is iOS 26.0, not 27.** The newest SDK on this machine is iOS
  26.5, and ComponentsKit gates its `BackgroundStyle.liquidGlass` at iOS 26.0. Liquid
  Glass is the iOS 26 design language, so everything the brief asks for is available.
  If you move to an iOS 27 SDK, bumping `IPHONEOS_DEPLOYMENT_TARGET` is the only change.
- **Swift language mode is 5.** The compiler is Swift 6.3; bumping to language mode 6
  is likely to surface strict-concurrency work in ComponentsKit, not in this code.
- **No account creation anywhere**, per the brief. Identity is the user's existing
  iCloud account via SwiftData + CloudKit. If iCloud is unavailable the app falls back
  to a local store rather than blocking.
- **HealthKit failures are silent by design.** The log lives in SwiftData, so denied or
  unavailable Health degrades the app to local-only rather than blocking a log.
- **Tone guardrails** are respected: no streaks, no goals, no congratulation or warning.
  The chart's average line is labelled "Your daily average" (or weekly, or monthly, by
  its bars), never a target, and the rest-day
  card counts days without framing them as wins.

## The widget's one-tap logging — resolved

**Verified working on a device (2026-08).** The fault was never dispatch or
registration: `LogDrinkIntent.drinkType` was a non-optional `@Parameter` with no
default, and a parameter the system cannot resolve is one it wants to *ask* about —
which Shortcuts can do and a home-screen widget cannot. The tap was abandoned during
parameter resolution, before `perform()` was entered: no crash, no log, identical at
every widget size. `default: .beer` made resolution infallible, and the button's own
value still wins when it arrives.

The diagnostic scaffolding that found it stays: **Settings → Diagnostics** (Debug and
TestFlight builds) shows the App Group status, store mode, iCloud sync state, which
process last built an intent, and what the last tap did. The full protocol lives in
[`docs/device-test-widget-dispatch.md`](docs/device-test-widget-dispatch.md).

## Getting around

Five tabs — Today, Calendar, Trends, History, Settings — each the prototype's
own glyph with its name, in the system's own tab bar (along the bottom on
iPhone, the top on iPad)
([ADR-0040](docs/decisions/0040-navigation-is-a-tab-bar-and-settings-is-a-page.md)).
The app opens on Today every launch, and nothing about the selection is
stored: Today is where ＋ is, and a launch that landed elsewhere would put the
fast path one tap further away. Each tab keeps its own stack — the privacy
policy and the tip jar are pushed under Settings, which is a page like the
other four rather than a sheet, in six headed groups of the same cards
([ADR-0072](docs/decisions/0072-settings-is-headed-groups-of-cards-with-a-button-for-each-thing-wrong.md));
the calendar's year is a page of its own switch, not a pushed screen
([ADR-0064](docs/decisions/0064-the-calendar-shows-a-month-or-a-year-and-share-follows-the-page.md)).
Each tab's title sits large inside the navigation bar's own row rather than
under an empty one (ADR-0040's 2026-12-10 amendment). Today carries no chrome
of its own.
The bar is the system's: it takes the accessibility sizes, the VoiceOver
traits and the iPad form from iOS rather than drawing them, and it neither
minimises on scroll nor carries a badge. On iPhone Duo closed it runs down the
side, as every system bar there does.

On a window wider than tall — iPhone Duo open or half open, iPad in landscape,
on iOS 27.1 and later — Today, the calendar and Trends put their two halves
side by side: the counter beside the day's drinks, the month beside its card,
the chart beside its cards, the panes meeting at the Duo's fold
([ADR-0065](docs/decisions/0065-a-wide-window-puts-a-pages-two-halves-side-by-side.md)).
Every iPhone, and the Duo closed, keeps the one page it always had.

## Count-first logging

Today leads with a single counter that **is** the day's log: plus records a drink
the moment it's tapped, minus removes the most recent one (undoable, same as a
swipe-delete), and standard drinks appear as a caption underneath. One tap per
drink, no confirm step. On an empty day, "Record no alcohol today" makes the zero
explicit — and deleting your last drink deliberately does *not* auto-mark the day,
because removing an entry says nothing about abstinence.

By default a counted drink is one standard drink with no type stated — the region's
own definition, exactly 1.0 in every region — and the type, size, and strength can
be added afterwards or left out (ADR-0023). Describing a drink makes ＋ repeat *it*
for the rest of that day, "Record a standard drink instead" is the way back, and
each day starts over. Settings → "What the counter logs" restores the older rule:
the type you log most often, at the size and strength you last logged it
(`DrinkDraft.quickCount` — the same rule the calendar's day sheet and the widget
use, shared code). Every entry is a real, individually editable drink with its own
HealthKit sample, per ADR-0003.

**The typed path is one link.** "Add drink type", beside "Logged today", opens the
drink sheet on an untyped standard drink — so it asks what it was, then offers
size and strength. The "Log by type" disclosure, its four quick-add buttons and
the `prefersDetailedLogging` preference were retired in 1.3; see
[ADR-0009](docs/decisions/0009-count-first-logging.md) and
[ADR-0034](docs/decisions/0034-the-counter-carries-the-days-colour.md).

A drink saved onto a day marked alcohol-free clears the marker — evidence beats
assertion, enforced in `DrinkRepository.saveOrThrow` so the app, calendar, and
widget all agree.

## Logging several of the same drink

Called **repeat logging**, never "party mode" — a settled decision, not a placeholder.
Read [ADR-0001](docs/decisions/0001-repeat-logging-is-not-party-mode.md) before
touching any of this copy.

- **The counter.** Repeated taps on Today's ＋ are the primary way to log several —
  each tap is its own entry.
- **One-tap repeat.** Once you describe a drink, Today's pill shows two log
  buttons — "Standard drink" and that drink's own name, with the one ＋ is
  following marked. Tapping either logs it: a *new entry*, not an edit, and no
  stored mode, since the highlight is derived from the day's newest entry.
- **Backfilling a count.** The calendar's day sheet carries the same live counter
  as Today: plus logs a drink dated that day, minus removes the day's most recent
  (undoable) — see [ADR-0013](docs/decisions/0013-the-day-sheet-counter-is-the-days-log.md).

The drink sheet itself no longer carries a "How many" stepper — the counter made it
a second way to do the same thing, and removing it clears the sheet for size and
strength, which are its actual job.

However it is said, several drinks save as **N separate entries**, never one entry
with a count — see
[ADR-0003](docs/decisions/0003-quantity-saves-separate-entries.md).

## Correcting the log

Logging is one tap from the widget and two from the app, so logging the wrong thing
is easy — correcting it has to be just as easy.

- **Today** lists what you've logged today under the metric. Swipe left to remove,
  swipe right or tap to edit.
- **History** (its own tab) shows every day, grouped, with the day's total in each
  header. Same swipe actions.
- **Removing is undoable** for 10 seconds via a bar at the bottom. Undo re-saves the
  same entry by id, so it returns to its original position and time rather than
  appearing as a new drink at the current time. It also rewrites the HealthKit
  sample the deletion retired.
- **Adding a forgotten drink**: the `+` in History opens the sheet with a drink-type
  picker and a date/time control, so it lands where it actually happened.
- **The sheet opens full when it carries the time control** — an edit, or a
  retroactive add from History or the calendar — so the date and time are in
  view without a drag; the counter's "Add drink type" keeps the half-height sheet.
- **The calendar's day sheet lists a day the way Today does**: the same row,
  with "Tap to say what it was" on an untyped drink, the time and a chevron.

The counter's path is deliberately untouched by this: ＋ asks nothing, still one
tap. The type picker appears in every presentation of the sheet but the
counter's — "Add drink type" (an untyped draft), History's and the calendar's `+`,
editing an entry, adopting a Health import — and stays for the whole presentation
(PRD invariant 2, `DrinkDetailSheet.asksType`); the time control appears only
when editing an existing entry or adding one retroactively — the cases where
"now" is the wrong answer.

## Siri, Shortcuts, and hands-free logging

Four App Shortcuts, so the log is reachable without touching the screen —
which is also the accessibility path for anyone who can't
([ADR-0019](docs/decisions/0019-siri-logging-splits-instant-from-conversational.md)):

- **"Log a beer in Tallyist"** — instant, at the type's defaults.
- **"Log a drink in Tallyist"** — typeless, seeded like Today's counter.
- **"Log drinks in Tallyist"** — conversational: Siri asks which drink and how
  many; size and strength can ride along from a configured shortcut.
- **"Record no alcohol in Tallyist"** — marks today, and says so.

The **"Log a drink" control** reaches the same write from the Lock Screen, Control
Center and the Action button, on a locked phone too, by the counter's seed rule
([ADR-0063](docs/decisions/0063-a-control-logs-one-drink-from-a-locked-phone.md)).

The split between the first and third is load-bearing. `LogDrinkIntent` (the
widget's) must never have a parameter the system could prompt for — a widget
can't answer, and the tap is abandoned before `perform()` ever runs, which is
exactly the failure that once broke one-tap logging. Its new size/ABV/quantity
parameters are optional or defaulted for that reason. `LogDrinksIntent` is the
opposite by design: no defaults, so Siri asks. Voice-supplied values get the
app's own bounds (`DrinkDraft.forIntent`, tier-1 tested) — ABV clamps to the
type's range, quantity to the counter's 12, and N drinks are N separate
entries, never a count on one. Every reply states what was written; Siri never
speaks unprompted, and no notification exists on any of these paths.

## Session pace

Off by default, in Settings. While a sitting is active — a drink logged
within the last 4 hours — Today shows a card with three flat facts: drinks
this session, when it started, time since the last. A fourth line, the
rolling two-hour count, appears at 3 or more, styled with weight only. The
card reports pace because pace, not time-since-last, is the variable that
matters: a since-last stopwatch reads calmest exactly when a run is fastest.
It never runs outside a session (that would be a streak), persists nothing
about gaps, and sends no notifications — settled law in
[ADR-0017](docs/decisions/0017-session-pace-reports-a-window-not-a-streak.md).
Sessions are runs of absolute timestamps (`SessionPace` in the core package,
clock injected, tier-1 tested), so midnight and DST can't split them, and a
backdated entry can't resurrect one.

## The population reference

Trends carries one comparison line once four weeks of history exist: the
user's weekly average against the Alcohol Research Group's **2020 National
Alcohol Survey** distribution of weekly drinks — "That's lower than roughly
30% of US adults who drink." A bundled JSON in the core package, no network
call ever; the comparison runs in grams so the regional unit setting can't
skew it; the renormalization to adults-who-drink is stated in the file, the
UI note, and pinned row-by-row in tier-1 tests. Source and year are always
visible. No thresholds, no guidelines, no other users — see
[ADR-0018](docs/decisions/0018-population-reference-is-a-bundled-statistic.md).

**The comparisons cover the range the reader chose**
([ADR-0058](docs/decisions/0058-trends-compares-the-range-the-reader-chose.md)):
every figure under the range picker reads one set of days, the chart card's
own, so the weekly average is the range's total over its weeks — the number
the Quarter line's legend prints, seven times the per-day average — and the drinking
days are the header's own days with drinks out of the range's days. At Week
the figure is the week's own total, and its sentence says "You logged 13.2
standard drinks in the last 7 days." rather than calling one week an average;
the note says which days the figure covers and, at Week, Month and Quarter,
that the survey asked about a year (its column is drinks per week averaged over
the previous twelve months); while the log is younger than the range the note
names the days since the first record and nothing more. While the log is younger than the range the
comparisons cover the days since the first record and say "Since Aug 12".
Until 1.5 the two population comparisons covered their own window instead,
four weeks and then twelve months once the record was a year old, whatever the
picker said
([ADR-0030](docs/decisions/0030-the-population-comparison-covers-the-surveys-window-and-a-complete-year.md),
retired on Trends). A year that has ended, with a record, gets the same
comparison on the calendar's Year page under its summary card, from the same summary and
the same function — never on a share card. Beside the volume comparison sit two more published, dated
statistics, each a descriptive figure and never a threshold: how many days
the user logged drinks on against a mean for US adults who drink
(NESARC-III, 2012–13; a mean, so two counts and never a percentile —
[ADR-0031](docs/decisions/0031-a-drinking-days-reference-as-a-mean.md)),
and, on a new **By weekday** card, what was logged on each day of the week
with the user's Friday-to-Sunday and Monday-to-Thursday days counted beside
a published rate of days with a drink (Liang and Chikritzhs, 2015, on NHANES
2005–10, whose definition of the weekend the bundled file carries —
[ADR-0032](docs/decisions/0032-trends-reports-the-log-by-weekday.md)). No
rank, no busiest day, no verdict. Region-matched references for the UK and
Australia were sought and not found: every published band is the national
guideline, so those users stay compared against US adults, as the card
says. The sources the app may draw on, and the rule that excludes
guidelines, definitions and risk figures, live in the product contract
(`semmes/tallyist-product`, `platform/sources.json`).

**The comparisons are the reader's to show**
([ADR-0038](docs/decisions/0038-the-comparisons-are-the-readers-to-show.md)):
Settings → Comparisons carries three switches, on by default — the weekly
average (Trends and the calendar's Year page together), the drinking days, and the
weekend rate — each naming its source, and all three wait for 28 days of
record, at every range, Week included (ADR-0058; the weekend comparison used to
wait for four weeks of range instead, and so never showed at Week). **And they are named where they
are shown** (the same record's 2026-09-10 amendment): the bottom of Trends
carries a `COMPARISONS` heading over one card with a segment per switch, in
the switches' order and carrying their titles — Weekly average, Drinking
days, and "Days with a drink" for the weekend switch — so a reader can see
which control governs what, and each segment names the days it covers. The
section resolves all three gates itself and the heading is the literal
disjunction of them, so it never heads an empty space; each segment names the
one source behind it, replacing a joined source line whose wording used to
depend on which switches were on. The seven By weekday rows stay outside the heading:
they are the reader's own log, gated by nothing, and the word *comparison* over
them would draw the rank the card exists to refuse. The app never chooses a
comparison by what the figures say, and never rotates them — the record says
why. **The weekly average can read the survey's men's or women's column**
([ADR-0039](docs/decisions/0039-the-weekly-average-can-read-the-surveys-mens-or-womens-column.md)):
all three of the table's columns are bundled, each renormalised by its own
abstainer share and pinned at tier 1; "Compare with" (All adults · Men ·
Women) chooses the column, the sentence names it, and the note's drinkers
share follows the file. A choice of reference stored on the device, not a
fact about the reader: no gender is asked, and no column the survey does not
print is offered.

## Calendar: month and year

The chart on Trends answers *how much*. The calendar answers *which days*.
Trends spans four ranges: rolling 7- and 30-day windows with daily bars, and
calendar-bucketed **Quarter** (last 13 weeks, weekly bars) and **Year** (last
12 months, monthly bars) — the trailing week/month is partial, "so far", like
the current month in the year calendar. The dashed average line matches the
bars' scale: per day at Week and Month; at Quarter the range's weekly figure,
its total over its weeks, seven times the per-day average and the number the
weekly-average comparison prints, so the screen shows one weekly average
and the line can dip a little in a week that has not reached its weekend yet
(ADR-0058); at Year the mean of the *completed* months only, so it never sags
just because a new month started. At Quarter and Year a filter button beside
the line's legend cuts the bars by day or week, and Year's by month too, and
the line follows: per day over daily bars, the weekly figure over weekly
bars ([ADR-0059](docs/decisions/0059-quarter-and-year-can-be-read-by-day-week-or-month.md)).
Each visit to Trends opens on the range's own bars, and nothing is stored.
Totals are always expressed in the current region, a year of history included
(invariant 3). The same figures everywhere; still no deltas, no targets.
Drag across the bars and the chart card's header reads one bar at a time —
the day, week, or month, its total, and for a week or month its days with
drinks, the average on those days, and the longest run of days recorded as
no alcohol inside it; a zero bar says whether it was recorded as no alcohol
or simply not logged, and a selection held with VoiceOver shows a fuller
block with what was logged by type. The average line's own value sits in a
legend beside the range's — two facts, never a delta — and a bar is never
reported by its distance from that line
([ADR-0028](docs/decisions/0028-a-trends-bar-reports-its-own-facts.md) and
its amendments). The bar still in progress, the one holding today, is
outlined over a light fill and keyed under the chart ("December is still in
progress."); every finished bar is filled, a final total. With Track spending
on, two tiles take the header's place, standard drinks and spending, and the
one picked is what the chart draws; reading a bar fills both with its period,
and spending's chart says its average in words, over the finished bars with
something recorded
([ADR-0069](docs/decisions/0069-trends-shows-drinks-or-spending-under-two-tiles.md)).
Under the chart, the range's own cards — its total, its
per-day average, days with no drinks logged, and the **longest run with
none**, counted only from days recorded as alcohol-free, so a day with
nothing logged ends it, and the card reads "None recorded" at zero, never 0
([ADR-0033](docs/decisions/0033-a-run-of-no-alcohol-days-is-counted-from-the-record.md))
— then the **By weekday** card and the population reference's lines
described above. While the log is younger than the range, every one of those
figures that divides by a count of days — the line, the per-day card, days with
no drinks logged, the weekday rows and the comparisons — counts only the days
since the first record, and the total card says "since Aug 12": a day before
anything was recorded is not a day without a drink. The bars keep the range
([ADR-0058](docs/decisions/0058-trends-compares-the-range-the-reader-chose.md)).

- **Month or Year** — a switch at the top of the calendar, the way the range
  picker heads Trends, and everything under it covers what it chose: the grid,
  the card and Share. It opens on Month every visit and is never stored
  ([ADR-0064](docs/decisions/0064-the-calendar-shows-a-month-or-a-year-and-share-follows-the-page.md)).
- **Month** — every day shaded by how much was logged. Tap any past day to
  record it. Future days are dimmed and inert; a calendar you can scroll forward
  into invites logging drinks that haven't happened.
- **Year** — twelve months at once, three across. A day is 12.5 to 15.5pt on a
  phone, far below a touch target, so no day is tappable: a month is, and opens
  in Month, where days are edited. Its arrows keep the month, so switching back
  lands on that month of the year read.
- **The card** — under the grid it covers the month shown (whole when past,
  through today when current); under the twelve months, the year shown. Future
  days are never counted as unlogged, the window's day count sits beside its
  title, and an average over no drinking days prints "—". Same figures, no
  delta between windows. The rolling 30 days it once defaulted to are Trends'
  Month range
  ([ADR-0006](docs/decisions/0006-a-summary-not-a-score.md),
  [ADR-0026](docs/decisions/0026-the-calendar-summary-covers-the-window-you-choose.md)
  and its amendment).
- **Recording a past day** is a count, not a size and a strength. Reconstructing
  exact volumes days later is guesswork, and demanding precision someone doesn't
  have produces worse data than accepting the number they do remember. It seeds
  type, size, and ABV from what you usually log, and every entry it creates stays
  individually editable.
- **The day sheet's counter is the day's log** — the same live ± as Today: plus
  records a seeded drink dated that day the moment it's tapped, minus removes the
  day's most recent entry (undoable). An empty day's "Record no alcohol" button
  makes the zero an explicit statement, same as Today
  ([ADR-0013](docs/decisions/0013-the-day-sheet-counter-is-the-days-log.md)).
- **Filling several days at once** — touch and hold a day, then drag across a run
  of days; an action bar offers one answer for all of them — **Mark no drinks** in
  one tap, or **Log drinks…** for a counted answer through the bulk sheet. Days
  that already have a record are never touched by a bulk fill (the selection wash
  itself shows which days will be written); the per-day sheet remains both the way
  to change a recorded day and the VoiceOver path
  ([ADR-0011](docs/decisions/0011-bulk-fill-never-touches-a-recorded-day.md)).

### Sharing a month, a year, or a year in review

The Share control under each card renders the period on screen, "Share
December 2026" or "Share 2026", as an image — the period's name, where the record
stops ("Through September 2") and how many days it covers, the calendar's
four figures (days with drinks, days with none, total, average on days with
drinks) with unlogged days named, the grid (twelve mini grids for a year),
the six-entry legend, a small wordmark — through the system share sheet
([ADR-0027](docs/decisions/0027-the-calendar-shares-a-month-or-a-year-as-its-own-figures.md)).
Every figure is one the calendar already shows for that period, from the
same function; the old per-week average is gone. One-way and user-initiated every time: the PNG is built at
share time from raw data (no temp file, nothing persisted, nothing recorded
about whether or where it went), renders in the app's current appearance,
and carries no identifying metadata (orientation, resolution, and pixel
dimensions only — verified by chunk inspection). No comparison to anyone.
The sheet's Save Image, which is iOS's own, puts the picture in Photos. The app can
be allowed to add there, never to look
([ADR-0074](docs/decisions/0074-a-picture-is-saved-to-photos-by-ios-and-tallyist-can-only-add.md)).

A year that has ended, with something recorded in it, has a second picture:
the **year in review**
([ADR-0029](docs/decisions/0029-a-complete-year-shares-its-months-as-bars.md)).
Its Share control becomes a two-item menu — "Share as a
calendar", "Share as a year in review" — and the review card carries the
same four figures over a chart of the year's twelve monthly totals, each bar
the month card's own total, with the Trends chart's monthly average (total
÷ 12) as a dashed line and a legend for it under the months. The year in progress keeps its one-tap calendar
share; nothing prompts anyone to share. Arithmetic in `YearInReview`
(`DrinkTrackerCore`), tier-1 tested; the design reference is
`docs/design/Share_cards/`.

### Alcohol-free days are recorded, not inferred

`AlcoholFreeDay` is a separate model because **"no entries" and "no alcohol" are
different facts**. Every day before the app was installed has no entries; treating
that as abstinence would have the year claim a history that never happened. So
the calendar has five states, not four, and blank means *no record* — the year
says so in as many words, and its card prints how many of its days are actually
accounted for.

The repository refuses to mark a day that already has drinks. Keeping a dormant
contradictory marker would be worse than refusing: it would reassert itself the
moment those entries were removed, claiming abstinence the user never stated.

The person recording can also be the user in *another* app
([ADR-0025](docs/decisions/0025-a-health-zero-is-a-recorded-no-alcohol-day.md)):
a `numberOfAlcoholicBeverages` sample with a value of zero is that app's way
of recording the same fact, and it mirrors here as a marker carrying the
sample's id — read-only ("From Apple Health", no remove control), removed when
the sample is, cleared by a logged drink like any marker. A day with no Health
record stays blank; nothing is inferred.

### The colour ramp

`IntensityPalette` is the only place in the app that defines literal colours,
with one named companion, `ShareCardInk` — the ground and inks of an exported
image, which has no host surface to inherit from (ADR-0027) —, and
[`GlassTokens`](DrinkTracker/DesignSystem/GlassTokens.swift) still defines none. The
exception is narrow and deliberate: in a heatmap the colour *is* the data, and data
has to be specified rather than inherited from the system.

A green→yellow→orange→red ramp — the obvious choice, and what comparable apps use —
is wrong twice over. Under protanopia and deuteranopia those hues collapse toward
the same yellow-brown, and they sit at similar lightness so nothing survives to
separate them; the worst pair in it is *no alcohol* against *1–2 drinks*, which is
the distinction the calendar most needs to carry. It also delivers a verdict, which
the tone rules and `QuickLogWidget` both rule out.

A single blue hue stepped light→dark fixes both. Lightness survives every form of
colour vision deficiency **and** greyscale, and darker reads as *more*, not *worse*.

| | 1–2 | 3–5 | 6–9 | 10+ |
|---|---|---|---|---|
| Light | `#86b6ef` | `#2a78d6` | `#0d366b` | `#05172e` |
| Dark | `#184f95` | `#3987e5` | `#9ec5f4` | `#cde2fb` |

The fourth band arrived in 1.3 (ADR-0034). Light `#05172e` is the family's
**floor** — no room for a step beneath it — so a fifth band would mean
re-spacing the ramp rather than extending it.

Both modes pass monotone lightness, adjacent ΔL ≥ 0.06, light-end contrast ≥ 2:1,
and single-hue checks. Dark is stepped independently against the dark surface rather
than inverted, because an inverted ramp falls outside the band at both ends.
**Re-validate these values if you change them; don't eyeball them.**

Alcohol-free is deliberately *not* a step in that ramp — palest blue would read as
"a small amount of drinking" rather than "none". It gets a neutral fill plus an
outline, so it stays separable from both neighbours with no colour at all.

## Exporting the log

Settings → Export log hands the whole record to the system share sheet as one
CSV — the answer to "show this to my doctor"
([ADR-0015](docs/decisions/0015-export-is-a-csv-of-the-log.md)). Chronological,
three row shapes in one timeline: drinks logged here (with volume and ABV),
drinks imported from Apple Health (count only — nothing invented, per
[ADR-0014](docs/decisions/0014-health-import-is-count-based-and-read-only.md)),
and days recorded as alcohol-free. Totals are expressed in the *current* region
with a per-row `unit` column naming it; volume and ABV ride along so the math
can be rechecked. The file is rendered by `LogExport` in `DrinkTrackerCore`, so
its exact shape is pinned by tier-1 tests; generation happens at share time,
off the main actor, and nothing leaves the device unless the user picks a
destination.

## Privacy

`PrivacyInfo.xcprivacy` ships in **all four** bundles — the app, its widget, the
watch app and the complication — because Apple evaluates each bundle separately,
and the app's manifest does not cover an appex or the watch app.

All four declare no tracking and an empty `NSPrivacyCollectedDataTypes`. The drink log is
health data, but it leaves the device only through the user's own private CloudKit
database and their own HealthKit store: there is no account system, no server, and no
networking code in the app at all. Each declares `NSPrivacyAccessedAPICategoryUserDefaults`
with reason `1C8F.1`, Apple's App Group reason, for `AppGroup.defaults`; the app adds
`CA92.1`, the app-only reason, for the one setting kept in its standard suite (the
appearance `@AppStorage`). Before 1.5 all four named `CA92.1` alone and called it the App
Group case, which Apple's reason list does not support.

The Apple Health figures on Trends (ADR-0048 to ADR-0053, ADR-0073) add nothing to either list:
they are read on the device for one render and never stored or sent, so they are not
collection in Apple's sense (`docs/health-pairing-phase-0-findings.md` quotes the
definition).

**If a backend is ever added, `NSPrivacyCollectedDataTypes` stops being empty** and the
App Store nutrition labels change with it.

Every user-visible string has been reviewed against App Store guideline 1.4.3 — see
[`docs/copy-review-1.4.3.md`](docs/copy-review-1.4.3.md), which records what was
changed and what was checked and left alone.

### The privacy policy

[`docs/privacy-policy.md`](docs/privacy-policy.md) is the canonical policy. It is
published from the separate public repository `semmes/Tallyist`, and that URL —
not a file in this repository — is what App Store Connect points to (ADR-0024):

    https://semmes.github.io/Tallyist/privacy/

The same text ships natively in the app (`PrivacyPolicyView`, Settings → About →
Privacy Policy) because guideline 5.1.1 wants the policy accessible *inside* the
app too, and a native screen works offline and respects Dynamic Type. **All three
copies change together** — the canonical file here, `PrivacyPolicyView`, and the
published copy in `semmes/Tallyist` — and a policy edit that touches only some of
them is a bug.

## The tip jar

Settings → **Buy me a drink**: a $4.99 consumable at quantity 1–10 (Apple's
per-transaction cap, stated in the UI) and two auto-renewing subscriptions
(monthly / yearly), all through In-App Purchase — guideline 3.1.1 rules out
Apple Pay for digital tips, and the StoreKit sheet is the same one-confirm
experience anyway. Tips unlock nothing; if the user allows notifications, a local
notification reminds them a week before each renewal so cancelling first is
always realistic. Design
reasoning and the 1.4.3 review of the metaphor: [ADR-0012](docs/decisions/0012-the-tip-jar.md),
[copy review](docs/copy-review-1.4.3.md).

**Simulator testing works today**: `DrinkTracker.storekit` is wired into the
shared scheme, so purchases run against the local StoreKit test environment
with no App Store Connect setup. **Real devices and TestFlight need App Store
Connect**: sign the Paid Applications agreement (banking + tax under
Agreements), then create the three products with exactly the IDs in ADR-0012's
table. The code reads prices from StoreKit, so price changes in App Store
Connect need no code change.

Because the subscriptions auto-renew, guideline 3.1.2(c) (which points to
Schedule 2 of the Apple Developer Program License Agreement) and Apple's
subscriptions page apply: the app links
Apple's standard EULA ("Terms of Use") and the privacy policy beside the
subscription controls and in Settings → About, and the App Store description
must state each subscription's title, duration, and price alongside the same
two links — paste-ready metadata lives in
[`docs/app-store-listing.md`](docs/app-store-listing.md).

## Localization

**The app is not localized yet, but the catalogs are populated.** Four string
catalogs (app, widget, the core package's own, and `AppShortcuts.xcstrings`) hold
370 keys (303 / 35 / 28 / 4, counted 2026-09-07), kept in exact agreement with extraction by running
`xcrun xcstringstool sync <Catalog>.xcstrings --stringsdata …` against a clean
build's `.stringsdata` files — a command-line build emits those but never writes
back into a catalog; only the Xcode GUI does. Language choice and translation are
deferred by decision.

Plural forms are declared per region (`Region.unitNamePlural`, `unitName(for:)`)
rather than built by appending `"s"`, which six call sites used to do. That isn't
localization; it means a catalog has one place to replace instead of six.

[`docs/localization-status.md`](docs/localization-status.md) lists what remains and
the order to do it in — interpolated sentences and `== 1` ternaries both need the
catalog populated first.

## Health works in both directions

Tallyist writes its entries to Apple Health, and — since
[ADR-0014](docs/decisions/0014-health-import-is-count-based-and-read-only.md) —
reads back what *other* apps recorded there, so a switcher's history appears
automatically. External samples carry only a count and a time, so imported
entries are **count-based** (one beverage = one drink, in every region — no
invented volume or strength) and **read-only** (HealthKit forbids deleting
another app's samples, so a Tallyist-side edit could never propagate; change
the drink where it was logged and the mirror follows, deletions included).
A drink of the log's own follows as well: delete it in the Health app and it
leaves Tallyist the next time the app opens
([ADR-0071](docs/decisions/0071-a-drink-deleted-in-health-leaves-the-log.md)).
Clearing all of Tallyist's data out of Health leaves a log of more than three days alone.
The sync is an anchored query on the foreground sweep, deduped by sample UUID,
with the app's own samples filtered out by source so backfill and import can
never echo into each other. Zero-valued samples are the other app's no-alcohol
days and mirror as markers on the same terms
([ADR-0025](docs/decisions/0025-a-health-zero-is-a-recorded-no-alcohol-day.md));
the anchor carries a generation, so an install that walked past zeros under
1.1's reading walks history once more and picks them up.

The one door out of read-only is **adoption**
([ADR-0016](docs/decisions/0016-adoption-turns-an-import-into-a-typed-entry.md)):
tap or swipe a single-count import in History ("Add details") and type in the
real type, size, and strength. The entry is rewritten in place — same
identity, same timestamp, same external sample id — and joins the standard-
drink math under the region lens. Health is never touched: the external
sample stays the Health record, and the kept sample id blocks both re-import
duplication and a backfill echo. If the other app deletes its sample, the
drink goes with it, as one of the log's own does. Multi-count imports
("3 drinks") stay read-only — splitting them has no honest Health story yet
(the ADR says why, and how to reopen).

Beyond the alcohol category, Tallyist reads five more types, **read-only and only
behind switches that start off**: resting heart rate, sleep, heart rate variability
and sleeping wrist temperature, shown on Trends as the reader's own averages on nights
with drinks logged and nights recorded as no alcohol
([ADR-0048](docs/decisions/0048-a-drinking-night-is-not-a-calendar-day.md) to
[ADR-0053](docs/decisions/0053-wrist-temperature-is-the-reading-not-a-change-from-a-baseline.md)),
and heart rate by the hour, shown there as averages in the two hours before a day's first
drink and the three after, beside the same hours on days recorded as no alcohol
([ADR-0073](docs/decisions/0073-the-hours-around-a-first-drink-are-set-beside-the-same-hours-on-no-alcohol-days.md)).
They are asked for through their own request, never the beverage one, read for one
render and discarded: nothing from them is stored, synced or written back
([ADR-0049](docs/decisions/0049-health-context-is-read-never-stored.md)).

## Not built

- **The widgets and the control offer no size/ABV choice** — one tap or press logs the
  counter's drink. That is intentional (it mirrors the sheet's fast path), and corrections happen
  in the app.
- **No remove control.** The "Log a drink" control only logs. A removal from a locked
  phone is one the reader cannot check against the drink it takes; the − sits beside the
  count, on the widgets (ADR-0063, the Lock Screen plan's decision 4).
- **No sitting on the Lock Screen.** No session dots and no Live Activity: the Lock
  Screen shows today's count and nothing else (the plan's decision 5, ADR-0017).
- **No bulk edit.** Entries are managed one at a time. (Export shipped —
  see "Exporting the log".)
- **No score.** A single figure summarising 30 days is a target, and the cheapest way
  to protect a target is to stop logging. See
  [ADR-0006](docs/decisions/0006-a-summary-not-a-score.md).
- **No social or sharing features.** Not requested, and comparison is a verdict by
  another route.
