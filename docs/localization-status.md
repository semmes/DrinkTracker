# Localization status

**Honest summary: the app is not localized, and this document is about what was done
to make localizing it possible rather than about having done it.**

## What's in place

**String Catalogs exist, and they are populated.** `Localizable.xcstrings` ships
in the app, the widget and the core package, with `AppShortcuts.xcstrings` beside
the app's — 390 keys in all as of 2026-09-08 (the count's history is under
"Progress" below). `SWIFT_EMIT_LOC_STRINGS` was already `YES` on every
configuration, so `Text("…")` literals are emitted as localizable strings; the
catalogs were filled from a clean build's `.stringsdata` with `xcstringstool sync`
(the recipe is under "How the catalogs get populated"). An earlier version of this
paragraph, written while the files were committed empty, said the next Xcode
build would fill them; it is superseded.

**Plural forms are declared, not derived.** Six call sites used to build a plural by
appending `"s"` to `Region.unitName`. `Region` now declares `unitNamePlural` and
`unitName(for:)`, and everything routes through those.

That claim was false until 2026-08-28: a seventh site, the VoiceOver label on the
drink sheet's live estimate, still appended a literal `"s"` outside the
interpolation — welding English morphology onto a noun the package had already
translated. It is fixed, and the lesson is that "everything routes through those"
is a claim worth re-checking mechanically rather than asserting.

That is not localization. Appending `"s"` is an English rule applied by string
surgery, and it fails on an irregular noun and fails completely in languages with
more than the two plural categories English has. Centralising it means a catalog has
**one** place to replace rather than six, and a test pins that both forms exist and
differ for every region.

**Formatting is already locale-aware.** Dates go through `.formatted(.dateTime…)`,
and the calendar derives its first weekday and weekday symbols from `Calendar` rather
than assuming a Sunday-first week — tested both ways.

## What is not done

**No translations.** Source language is English and there is exactly one language.

**Interpolated strings still assume English word order.** `"\(count) drinks today"`,
`"Another \(type)"`, and similar build sentences by concatenation. Word order is not
universal, and neither is putting the number first. These need to become catalog keys
with positional format specifiers before any translation is meaningful.

**Ternary pluralization remains at the view layer.** `RecentSummaryCard` still
chooses between two hardcoded phrases on `== 1`. Correct for English, wrong for
most target languages, and the right fix is catalog plural variations — which
requires the catalog to be populated first. (`DayLogSheet` lost its ternaries in
the ADR-0013 rewrite, but its new interpolated captions — "Plus logs a
\(type), \(oz)oz at \(pct)% …" — are fresh instances of the word-order problem
above.)

**`DrinkType.displayName` and `Region.displayName` are English literals** in the
domain package. `DrinkTrackerCore` has no bundle to localize against, so these either
move to the app layer or the package gains its own resources.

## Progress (2026-08-28)

**Steps 1–4 are done, and the catalogs are populated.** As of 2026-08-28 four
catalogs carried **284 keys**: 221 in the app, 33 in the widget, 26 in the core
package, and 4 in a new `AppShortcuts.xcstrings`. Extraction and the committed
catalogs agreed exactly — zero missing, zero stale, verified key-set against
key-set.

**That count has drifted since, and the drift is hand-made.** Sessions without
a Swift toolchain cannot run the sync, so keys have been spliced into the files
directly, in the exact shape each one already uses. The app catalog went 221 →
228 with the RecentSummary plural work (PR #47), and ADR-0023 (the untyped
standard drink) took it to **235** while adding 2 to the widget's and 2 to the
core package's, and rewording one intent description in both app and widget.

**Two more catalogs exist since 2026-09-14**: the watch app's and the watch
complication's (`DrinkTrackerWatch/Localizable.xcstrings`,
`DrinkTrackerWatchWidget/Localizable.xcstrings`). The complication's holds
**35 keys** — the shared intents' strings that `Shared/LogDrinkIntent.swift`
brings to every target that compiles it (the iOS widget's 35 are the same
family plus its own view's), the Siri phrase summary that only a
device-architecture extraction emits, and, since watch Phase 6, eight of its
own, all reused verbatim — seven from the home-screen widget and the marker
sentence from Today. Two new unit nouns ("drinks" / "drink") were added for
the circular family and retired the next day when the owner removed the noun
from it on the device, which is why the complication's own keys are all
borrowed. The watch app's holds **49**: those 27
and the counter's own twenty-two (watch Phases 3 to 5, the same day) — seventeen reused
verbatim from the phone's Today, Settings, session card and calendar legend, and five new
(reviewed in `docs/copy-review-1.4.3.md` under 1.4). Both were synced with
`xcstringstool` from a **device** build's `arm64_32` `.stringsdata`, which is
the set that carries `ExtractedAppShortcutsMetadata`; syncing from a simulator
build would prune the phrase key the owner's device build wrote in Phase 1.
One trap the sync caught: an interpolated literal in `accessibilityValue`
writes a bare `%lld` key, which is no key at all — the watch uses the `Text`
overload instead (the phone's `CountStepper` still carries that key in the app
catalog, a one-line fix for a later pass). Diagnostics text on the watch is
`Text(verbatim:)` on purpose so no debug line reaches a catalog; the
complication's own strings arrive with Phase 6. Six catalogs, 475 keys.

Current: **658 keys across six catalogs**, 499 app, 41 widget, 28 core, 4 shortcuts, 51
watch app, 35 complication, re-counted 2027-01-01 after the year in review's legend (ADR-0029's
amendment of that day) put two keys into the app catalog and took three out. The policy's two keys
reworded for saving to Photos (ADR-0074) kept their `shouldTranslate` mark, so 14 are still marked. The
committed file is byte-identical to a sync from a fresh full generic build's strings data. Before that,
659 and 500 app, re-counted 2026-12-31 after heart rate around a first drink (ADR-0073)
put twenty-two keys into the app catalog and took seven out, none changed, synced from a fresh full
generic build's strings data. The lines under the card hold no-break spaces inside "last 13 weeks"
and "since Dec 1", so a translation needs its own. The policy's new key carries the old one's
`shouldTranslate` mark, so 14 are still marked. Before that, 644 and 485 app, re-counted the same day
after the Settings redesign (ADR-0072) put
sixteen keys into the app catalog and took ten out, none changed, checked against a sync from a
fresh full generic build's strings data. Three of the sixteen, "System", "Light" and "Dark", had
always been on screen and never in the catalog, because the picker took a `String`. The policy's
two new keys carry the old ones' `shouldTranslate` mark, so 14 are still marked. Before that, 638
and 479 app, re-counted 2026-12-29 after Settings' notes for a store that could
not be opened put four keys into the app catalog and took one out, synced from a fresh full
generic build's strings data into a scratch copy and diffed; the other five came out
unchanged. Before that, 635 and 476 app, re-counted 2026-12-22 after VoiceOver's name for the watch's type
picker, "Add drink type", put one key into the watch catalog, none out, synced from a fresh
full generic build's x86_64 strings data into a scratch copy and diffed; the other five came
out unchanged. Before that, 634, re-counted 2026-12-16 after Trends' tiles, the key line for the
bar in progress and spending's average sentence (ADR-0069) put ten keys into the app
catalog, none out, synced from a fresh full generic build's x86_64 strings data into a
scratch copy and diffed. Before that, 624, re-counted 2026-12-16 after the Lock Screen widget's gallery
text ("See how many drinks you've logged today.") put one key into the widget catalog,
none out, synced from a fresh full generic build's x86_64 strings data into a scratch
copy and diffed. Before that, 623, re-counted 2026-12-16 after the owner's Settings copy edits
(#218) took ten app keys out and put eight in, none changed, synced from a fresh full
generic build's x86_64 strings data into a scratch copy and diffed; after #216 merged in, the
catalog matched a fresh extraction byte for byte. Before that, 625 and 468 app, re-counted
2026-12-16 after the calendar's month dropped the line
that explained its spending figure (#216): "Under a date: the spending recorded that day. No
figure: nothing recorded." out of the app catalog, none in, none changed; the catalog, edited
by hand, matched a sync from a fresh full generic build's x86_64 strings data byte for byte.
Before that, 626 and 469 app, re-counted 2026-12-15 after Settings put two app keys in ("Set
up Apple Health" and Apple Health's never-asked footnote, none out), synced and diffed the
same way; before that, 624 and 467 app, after the Settings polish swapped four
app keys (the counter's two footnotes, the region caption, the comparisons footnote's off
form) and #206 swapped the policy's two, none net, synced and diffed the same way; before
that, after the calendar's spending figures
put five keys into the app catalog: the key under the legend, its "+" sentence, the two
cell labels with "spent" ("%@, %@, spent %@" and "Today, %@, %@, spent %@") and "no
drinks logged", none out, none changed; synced from a full generic build's x86_64 strings
data into a scratch copy and diffed. The count before that was 619, 462 app, re-counted
the same day after the second review of spending's
phone-test changes swapped one key ("Every entry in this range has a place." out, "All of
these now have a place." in), synced and diffed the same way. Before that, the same day,
the owner's phone test of spending put seven keys into the app catalog: "Add more
spending", "Opens the amount field", "Nothing recorded", "Tap an entry to choose Out or
Home.", the first form of that sentence, "Shows these entries, to choose Out or Home" and
"Opens this entry to edit it", none out, none changed; synced from a full generic build's
x86_64 strings data into a scratch copy and diffed. The count before that was 612, 455 app, re-counted the same day after spending's
currency list, ADR-0067's
amendment: "Currency", "Used before", "All currencies" and "New entries start in this
currency." into the app catalog, none out, none changed; synced from a full generic build's
x86_64 strings data into a scratch copy and diffed. The count before that was 608, 451 app,
after spending's Phase 3 (2026-12-13 and 14), which put 50 keys into the app catalog and
took none out, and which this file did not record at the time. The count before that was
558, 401 app, 40 widget, 28 core, 4 shortcuts, 50
watch app, 35 complication, re-counted 2026-12-10 after the Lock Screen's inline line took
the card's "No alcohol today", ADR-0061's second amendment of that day: "Recorded as no
alcohol", the inline line's old words, out of the widget catalog, none in, none changed;
synced from a fresh full generic build's x86_64 strings data into a scratch copy and
diffed, and the app catalog, synced the same way, came out byte-identical. The count
before that was 559, 401 app and 41 widget (the Lock Screen plan's Phase 4, the same day, swapped two app
keys, the privacy policy's sharing section and its date, both marked not to translate like
the other twelve policy keys, so the count is unchanged; re-counted 2026-12-10 after the Lock Screen card's "No
alcohol today", ADR-0061's amendment: one key into the widget catalog, none out, none
changed, synced and diffed the same way. The count before that was 558, 401 app and 40
widget, re-counted 2026-12-10 after the calendar's Month | Year
switch, ADR-0064: "Share %@", the Share control's label, in; "Days the summary covers",
"Month shown", "Last %lld days", "Share this month as an image" and "Share this year as
an image" out, all from the app catalog; none changed; synced from a fresh full generic
build's x86_64 strings data into a scratch copy and diffed, six keys moved and nothing
else. The new key carries no translator comment, since sync added it. The count before
that was 562, 405 app, re-counted 2026-12-10 after the Lock Screen's Phase 3,
ADR-0063: "Log a drink", the control's name, title and Action button hint, into the
widget catalog; none out, none changed; synced from a fresh full generic build into a
scratch copy and diffed, and the app catalog, synced the same way, came out
byte-identical. The control and its intent are iOS only, so no string reaches a watch
target. The new key carries no translator comment, since sync added it. The count before
that was 561, 405 app and 39 widget, re-counted 2026-12-08 after the Lock Screen
widget's Phase 2, ADR-0062: "Remove one drink", the −'s spoken label, into the widget
catalog, and "Remove One Drink", the title of the two non-discoverable remove intents,
into the widget and app catalogs, since `Shared/LogDrinkIntent.swift` compiles into
both; none out, none changed; synced from a fresh full generic build into scratch copies
and diffed, and both watch catalogs, synced the same way, came out unchanged. The new
keys carry no translator comment, since sync added them. The count before that was 558,
404 app and 37 widget, re-counted 2026-12-07 after the Lock Screen
widget's Phase 1, ADR-0061: two widget keys in, "Recorded as no alcohol" — the Lock
Screen's inline marker, new — and "Recorded as no alcohol today", which the
complication's view brings with it into the iOS widget extension; none out, none
changed; synced from a fresh full generic build into a scratch copy and diffed, and the
complication's catalog, synced the same way, came out byte-identical. The count before
that was 556, re-counted 2026-10-01 after Quarter and
Year could be read by day, week or month, ADR-0059: four app keys in, and one out,
"Your average", when Week and Month took "Your daily average"; none changed, synced from a fresh full generic build into a scratch copy of the
catalog and diffed. The count before that was 553, 401 app, re-counted the same
day after Trends moved onto one window, ADR-0058: seventeen app keys in, two out, none changed,
synced from a fresh full generic build into a scratch copy of the catalog and
diffed; the new keys carry no translator comment, since sync added them. The
count before that was 538, 386 app, re-counted 2026-09-26 after the tip
jar's renewal fix, ADR-0012 amended: ten app keys in, two out, none changed,
synced from a fresh full build and diffed; the two new privacy-policy keys are
marked not to translate like the two they replace. The count before that was
530, 378 app, re-counted 2026-09-26 after the
calendar's tip was reworded: one app key out, "Tip: press and hold, then drag
across days to fill a stretch at once", and one in, "Tip: Press and drag across
the calendar to fill several days at once.", none changed, synced the same way
as below, and the new key has no translator comment, since sync added it;
re-counted 2026-09-26 after the
Trends total's card named the window it covers: two app keys out, "this week"
and "this month", and two in, "last 7 days" and "last 30 days", none changed,
synced from a fresh generic full build's x86_64 `.stringsdata` into a scratch
copy and diffed before it was copied in; re-counted 2026-09-24 after the 1.4
privacy policy rewrite, ADR-0054: five app keys out and five in, all of them
the policy's own — the date and four section bodies — then four of those again
after the release review, each time synced from a fresh full build into a
scratch copy, diffed, and re-marked `shouldTranslate: false`, so the marked
count stays 14; before that, counted 2026-09-23 after the
Comparisons card became one card, ADR-0038's 2026-09-23 amendment: six app
keys in, none out, none changed — the four figure lines "%@ standard drinks a
week" / "%@ standard drink a week" / "%@ units a week" / "%@ unit a week",
whose `%@` is the figure as a styled `Text` so a translation can place it,
"US adults who drink", and "average about %lld in %lld"; synced with
`xcstringstool` from a fresh generic full build's x86_64 `.stringsdata` into a
scratch copy and diffed before it was copied in; 372 after the owner's
Settings copy pass earlier that day: fifteen app keys out, fourteen in — the
Appearance footnote retired, every other rewritten footnote replaced one for
one, and no other key touched — synced the same way as below, and the same
count after the weekly average's note that evening: its three column forms out
and three in; 373 after the
owner's device pass of the health pairing on 2026-09-22: four app keys in, none out — the
Trends range picker's "Week", "Month" and "Quarter" and its VoiceOver title
"Range", which reach the catalog because the picker is native now, where the
ComponentsKit control drew `String`s the extractor never saw; "Year" was
already the calendar's key — synced the same way as below; 369 after the
health pairing's Phase 6 earlier that day: seven app keys in, one out — the fourth row's name, which
is also its switch's title, the switch's caption, the note under the row,
the row's two sentences with their joined spoken form, and the footnote in
its fourth shape replacing the third; the "°C"/"°F" beside the figure are
Foundation's unit symbols, not keys — synced with `xcstringstool` into a
scratch copy from a fresh full simulator build and diffed before it was
copied in; 363 after Phase 5 the same evening — six in, none out: the third
row's name, its caption, the unit "ms", and the row's two sentences with
their joined spoken form; 357 app keys after Phase 4 earlier the same
day — ten in, four out: Phase 3's singular offer body and button, its "This
switch…" footnote and the note's "Two averages…" opening, replaced by the
plural and "Each row…" forms — 351 after Phase 3 on 2026-09-21, 327 on
2026-09-16). Count with `jq '.strings | length'`, not `keys[] | wc -l`: ten
app keys contain a newline and inflate a line count. **One translation-time note from Phase 4:** the sleep figure's
key is `%lldh %@m` — "6h 12m" — where the hours are `%lld` and the minutes a
pre-formatted, zero-padded `%@`; both are produced by Foundation's number
formatting in the reader's locale, so the two numerals share a digit system
(a `String(format: "%02d")` for the minutes would have been ASCII beside a
localised `%lld`, and was replaced for that reason). The "h" and "m" are the
key's to translate. The previous count was **391 keys** — 324 app, 35 widget, 28 core, 4 shortcuts (counted
2026-09-15 after the sync-honesty change: two app keys in, "Signed in to
iCloud" and its footnote, synced with `xcstringstool` from a **device**
build's `arm64` `.stringsdata` — a simulator build's set lacks
`ExtractedAppShortcutsMetadata` and the sync would have pruned the Siri
phrase key. A first attempt that day synced the app's catalog from the
*watch* target's `.stringsdata` and cut it from 322 keys to 48; `git
checkout` restored it. **The filename picks the table and the directory
picks the target — check both.**) The previous count was **389** — 322 app, 35 widget, 28 core, 4 shortcuts (counted
2026-09-10 after ADR-0038's naming amendment — the Comparisons section on
Trends: **no key was added**, because the section heading and the three card
titles reuse the four keys Settings' own switches already had, and one key
retired, the joined `"Sources: … · …"` line the combined population card
printed before each comparison got its own card and its own single source
line. **This one was removed by hand**, in the file's own three-line byte
shape, because a remote session has no Swift toolchain and so cannot run
`xcstringstool sync`: the count is right and the JSON is valid, but this
change does **not** re-establish "extraction and the committed catalogs agree
exactly", which stays a claim wanting a full GUI build plus a sync on the
owner's Mac). The previous count was **390** — 323 app, 35 widget, 28 core,
4 shortcuts (counted 2026-09-08 after ADR-0040's sync — the tab bar: the app catalog swapped one
key for one, "Year" in for the calendar's labelled year button and "Year
view", the retired icon-only button's spoken label, out; the five tab titles
are the screens' existing title keys, so nothing else moved). The previous
count, the same day after ADR-0038/0039's sync — the comparison switches and
the survey's column — was also 390: the app catalog went 303 → 323, 21 in,
one out. In: the
Settings section's title, its three switch titles and three source captions,
the footnote's two forms, "Compare with" and its three segments, the four
column sentences (lower / more × US men / US women), the note's two column
forms, and the days-only source line; plus the all-adults note re-keyed with
its drinkers share interpolated (`%lld%%`, read from the bundled file), which
is what retired the fixed "72%" key. Nothing reached the widget or the core
package: `PopulationReference.Column` carries no display name (the segments
are Settings' own keys, the `CountSeed` pattern). The previous count was
370 — 303 app, 35 widget, 28 core, 4 shortcuts, counted 2026-09-08 after the
ADR-0034 amendment's sync — the empty day says less, PR #83: the app catalog
went 302 → 303, one in, none out — "Tap the plus sign to change that.",
Today's marked-state footnote where the "Remove that record" link was; the
link's key and the seed caption's keys stay, still used by the day sheet and
the pill; nothing reached the widget or the core package. Before that,
**369** — 302 app, 35 widget, 28 core, 4 shortcuts, counted earlier the same
day after ADR-0037's sync — the cocktail measured as the whole drink.
The app catalog went 303 → 302: two in, three out. In: "Ounces in the glass"
(the cocktail Custom field's placeholder, the one place the model's noun is
spoken) and the Export footnote's 2026-09-02 wording, restored one-for-one.
Out: "Ounces of spirit" and "oz spirit" (the spirit-pour wording; the unit is
the shared "oz" again) and the footnote ADR-0035 had reworded. The three
cocktail pills are now "3 oz", "4 oz", "6 oz" — still verbatim `String`s
outside every catalog, the size-axis deferral below. Nothing reached the
widget or the core package: "Cocktail" is unchanged in all three, and the core
key's translator comment lives in code, not in the catalog. The previous count
was 370 — 303 app, 35 widget, 28 core, 4 shortcuts, counted
2026-09-07 after ADR-0035/0036's sync — the cocktail type and the glyph set.
"Cocktail" landed in three catalogs at once: the core package's by hand, since
`DrinkType.displayName` is a package `localized(...)` call and the coverage test
iterates `allCases`; the app's and the widget's from the Siri enum's
`DisplayRepresentation`, because `Shared/LogDrinkIntent.swift` compiles into
both. The app also gained "Ounces of spirit" and "oz spirit" — the cocktail
Custom field's placeholder and unit — and the Export footnote's key was
replaced one-for-one by its reworded self. No case-folded collision: the
package holds no other "cocktail". The four new size-pill labels ("40 oz
bottle" and the three "… oz spirit" pours) are `String`s rendered verbatim and
are **not** in any catalog, the standing size-axis deferral below. The
previous count was 365 — 300 app, 34 widget, 27 core, 4 shortcuts, counted
2026-09-06 after ADR-0034's sync — Home v2. The app catalog went 298 → 300: 13
in, 11 out. In: the ramp's two new legend labels ("6–9", "10+"), four Today
strings ("Add specific", "Tap to say what it was", and the two footer hints),
two VoiceOver hints ("Add what it was" on an untyped row, "Logs one now" on
both plus-pill segments — the second is load-bearing, because a segment carrying
`.isSelected` otherwise reads as picking a mode when it actually writes), the two Health-import
subtitle branches ("counted as 1 drink" / "counted as %@ drinks"), and — a real
bug fixed in passing — **three counter labels that had never reached the catalog
at all**: "Drinks today", "Drinks on this day", "Drinks per day". They were
invisible because `CountStepper.unitLabel` was a `String`, which binds
`accessibilityLabel`'s `@_disfavoredOverload` for `StringProtocol`; typed as
`LocalizedStringKey` they extract. Same family as the `Text(String)` trap below,
and worth checking wherever a view takes a caller-supplied label. Out: "6+" (now
"6–9"), and the nine strings retired with the typed disclosure and repeat row —
"Log by type — size and strength", "Log by drink type", "shown", "hidden",
"Another %@", "Another standard drink", "Log another %@, same size and
strength", "Log another standard drink", "Log %@" (the quick-add button's
label), plus "%@oz · %@%%" (the repeat row's detail; Today's new row prints the
same figures through `Text(verbatim:)`, because a key made only of "%@" and
punctuation is the trap two paragraphs down). Nothing reached the widget or the
core package. One thing the first sync caught that a later session should watch
for: a helper returning `""` for an impossible branch writes an **empty key**
into the catalog — bind the optional at the call site instead. Before that, 363 — 298 app —
counted 2026-09-06 after the ADR-0032 amendment's sync, which added seven
visible-only keys for the By weekday tables and retired none. Before *that*, 356
— 291 app — counted 2026-09-06 after ADR-0033's sync: five app keys in for the longest run with
none — "none in a row" (the scrub fact), "Longest run with none" (the card
label), "None recorded" (its zero), and the spoken pair "longest run of 1 day
with none" / "longest run of %lld days with none". The card's non-zero values
reuse the existing "1 day" / "%lld days" keys, so the run figure and a bucket's
day count cannot drift apart. Nothing reached the widget or the core package.
Before that, 351 — 286 app — counted
2026-09-05 after ADR-0028's *second* amendment, the owner's review sync: three
compact scrub captions in — "with drinks", "on those days", "with none", the
design prototype's own nouns for the one row where the calendar card's full
captions wrap — and nothing out. "Clear selection" is **kept** even though the
44pt ✕ was removed: the chart's named accessibility action still uses the
phrase, so it is live, not orphaned. Before that, 348 —
283 app — counted the same day after ADR-0028's first amendment sync, which swapped one key for one:
"Tip: tap or drag across the bars to see what each one holds" out, "Tip: drag
across the bars to see what each one holds" in — a tap does not select on
iOS 26. The three "Your average" / "Your weekly average" / "Your monthly
average" keys were **re-homed, not retired**: they left the chart's
`RuleMark.annotation` and became the header legend's noun, so they are still
live and must not be cleaned up. Nothing reached the widget or the core
package. The same count earlier that day followed the reference cards' sync —
ADR-0030/0031/0032 — which added 22
app keys and retired the one explainer key that ended "Your average covers
your last 4 weeks.", now split into the explainer and a per-window sentence;
earlier the same day ADR-0029's sync had added six app keys for the
year-in-review card — "Share as a calendar", "Share as a year in review", "%@ in review",
"Standard drinks by month", "Units by month", "the dashed line is your
average, %@" — synced from a clean build with only the app target's
`.stringsdata`: syncing the whole project's Objects-normal tree also pulls
the widget's five keys into the app catalog, which is the trap to avoid).
Before that, 321 — 256 app — counted
2026-09-03 after ADR-0028's sync on top of ADR-0027's and ADR-0026's: the bar
detail's five keys in — the tip line, "No type", "1 drink" / "%lld drinks",
"No bar selected" — and "Days with nothing logged" relabelled "Days with no
drinks logged"; ADR-0027's sync had put "Through %@", "on days with drinks",
and "Share this year as an image" in and the translatable "Tallyist" out, and
replaced the policy's "Where your data can go" paragraph and its date line
with their reworded keys, both re-marked `shouldTranslate: false`, so the
count of marked keys is still 14; ADR-0026's sync had put twelve app keys in
— the summary window's picker and headings, the "—" average's spoken form,
the year caption, and the five legend words, which `Text(String)` had kept
out of the catalog until `DayIntensity.legendKey` — and the two year-footnote
keys out; the shared "%@, through today" key serves a month and a year and
may need splitting at translation time).

**"Extraction and the committed catalogs agree exactly" was re-established on
2026-09-02** by running the sync below against a clean build on a machine with
Xcode: every catalog came back byte-identical except for one reworded footnote
key. The hand-spliced keys were right. It remains a dated claim — an absent key
falls back to the key itself, so nothing breaks when it drifts — and the sync
should be repeated before a second language.
The core package's additions are the one part already pinned:
`PackageLocalizationTests` walks `DrinkType.allCases` and fails in CI if a
display name has no key.

**How the catalogs get populated, since this cost a lot of confusion.** A build
from the command line does *not* write extracted strings back into `.xcstrings`.
It emits `.stringsdata` and stops; the write-back is an Xcode GUI behaviour. That
is why several "I built and nothing happened" sessions were not doing anything
wrong. The step is reproducible without the GUI:

```
xcrun xcstringstool sync <Catalog>.xcstrings --stringsdata <every .stringsdata for that target>
```

Two traps in that command. The **filename picks the string table** — syncing a
file named `app.xcstrings` looks for a table called `app`, finds none, and empties
the catalog. And an incremental build re-extracts only what it recompiled, so
force a full rebuild first or the sync will prune every key whose file did not
compile.

**From Xcode 27.3 the tool also re-sorts a catalog it changes** (2026-12-29): it now ignores
case and reads numbers by their value, where these files are in plain character order, so two
keys in and one out came back as 451 changed lines. Put the same keys in and out of the
file in its own order, then check that the two read the same as JSON. Whether Xcode itself now
writes the new order was not seen.

**Step 4 is decided and done** — the package owns its display names and localizes
them against `Bundle.module`
([ADR-0020](decisions/0020-the-core-package-owns-its-display-names.md)), which
also settles the CSV export: headers stay English, row values localize.

**Steps 2 and 3 are done.** Roughly thirty display helpers moved from `String` to
`LocalizedStringKey` (and the Siri dialogs to `LocalizedStringResource`).

**A silent lookup failure was found and fixed.** The core catalog filed the drink
summary line under `%1$@, %2$@oz, %3$@%% ABV`. `String.LocalizationValue` builds
its key with plain `%@` in source order, so the lookup was for a different string,
missed, and fell back to the key itself — which *is* the interpolated English, so
nothing looked wrong and a translation would simply never have appeared.
**Positional specifiers belong in a localization's value, never in a key.** A test
now rejects any key containing one.

**Eight further defects were found by audit and fixed**, all of the same family —
a sentence assembled at the call site instead of being one key:

| Site | Was | Now |
|---|---|---|
| `SectionLabel` | `let text: String` → `Text(text)`, the verbatim initializer | takes `LocalizedStringKey`; recovers ten headings and a singular/plural pair |
| `QuickLogWidget` | `countLabel: String`, so the widget's own caption reached no catalog | `LocalizedStringKey`; accessibility label is a whole key per branch |
| `TodayView`, `DayLogSheet` | hand-rolled `"≈ %@ %@"`, a placeholder-only key | `StandardDrink.liveEstimate` |
| `IntensityCell` | `"%@, %@"`; no singular branch; hardcoded English unit | region-aware `amountPhrase`; non-today branch composes verbatim |
| `DrinkDetailSheet` | `unitName` + literal `"s"` | `StandardDrink.accessibleEstimate` |
| `PopulationReferenceCard` (now `PopulationComparisonCards`) | noun injected as a bare placeholder | one whole key per region and number |
| `SessionPaceCard` | singular chosen on `count == 1` exactly | chosen on the digits actually displayed |

**The rounding rule that kept recurring.** Several of those picked the noun's form
from the raw value while showing a rounded one, so 1.02 drinks read "1 standard
drinks" — and one standard drink at the default size is the most common logged day
there is. `StandardDrink.readsAsOne` is now the single definition of that rule.

## What is still not done

**No translations.** Source language is English and there is exactly one language.

**The size axis is verbatim.** `DrinkSizeOption.label` is a plain `String` in the
core package, and `SizePill` renders it with `Text(label)`, the verbatim
initializer — so none of the twelve pill labels ("12 oz can", "16 oz pint",
"40 oz bottle", "5 oz glass", "8 oz glass", "1 oz shot", "1.5 oz shot",
"2 oz double", "3 oz", "4 oz", "6 oz", "Custom") is in
any catalog. Two things make this more than a `LocalizedStringKey` swap when
the time comes: `DrinkSizeOption.id` *is* the label, so a translated label
must stay unique within its type; and the labels carry a unit ("oz") that the
region lens does not yet re-express, so a UK build would need the size axis in
millilitres as well as in its own words. Recorded 2026-09-07, when ADR-0035
added four labels to the axis; ADR-0037 swapped the three cocktail labels for
glass sizes on 2026-09-08, and the axis is still verbatim.

**Plural variations are not filled in.** Count-bearing sentences are whole keys per
branch, which is what lets a catalog carry real variations — but the variations
themselves are a per-language job in Xcode's catalog editor, done at translation
time.

**Fractional counts do not take plural variations yet — but they can.** Where the
count is fractional it currently reaches the catalog as `%@`, and a plural rule
cannot select a category from a string: a `stringsdict` rule fed one renders
`(null)`. That much is real.

The last clause of this paragraph used to say no numeric specifier could
reproduce `StandardDrink.formatted`'s variable decimals. That was wrong, and the
recipe is written down here so translation-time work starts from the answer
rather than re-deriving it. Asking the compiler what each shape emits:

| Interpolation | Specifier | Drives a plural rule? |
|---|---|---|
| `\(StandardDrink.formatted(c))` — a `String`, today's shape | `%@` | no |
| `\(c)` — the raw `Double` | `%lf` | yes, but renders `2.500000` |
| `\(c, format: .number.precision(.fractionLength(0...1)))` | `%@` | **no** — the intuitive fix does not work |
| `\(c, specifier: "%g")` | `%g` | **yes** |

`%g` drops trailing zeros, so on a value pre-rounded the way `formatted` rounds it
— `(c * 10).rounded() / 10` — it renders exactly what `formatted` renders: 1, 2.5,
2.4 from 2.44, 1.3 from 1.3333. Verified against the current output across that
range. `specifier:` compiles on `String.LocalizationValue` as well as
`LocalizedStringKey`, so the package helpers are not shut out of it.

Two things to check when doing it, neither of which blocks: `%g` resolved through
`String(format:locale:)` follows the locale's decimal separator, so a German build
would read "2,5" where today it always reads "2.5" — a fix, but a visible one; and
the pre-rounding must stay, since raw `%g` on 1.3333 renders "1.3333".

**Do this at translation time, not before.** The change only pays off once a
language with more than two plural categories exists, it cannot be verified
without one, and it moves display formatting — which is where this project's last
run of bugs lived.

**`RecentSummaryCard`'s captions carry no count, and that is now a decision
rather than an oversight** (2026-08-28). "3" and "days with drinks" are separate
views, so a caption cannot hold plural variations — a key can only take them if
the count is inside it. Putting it there would print the number twice, directly
under the 40-point one; taking it out of the caption would dismantle the
four-figure layout ADR-0006 exists to protect. A caption under a number is doing
different work from a sentence: the number carries the meaning and the caption
names it, so a translator into a language with more than two forms picks the one
that reads best. Documented at the call site, the way `Region.unitName(for:)`
documents its own limit.

Where that trade is *not* accepted is spoken. VoiceOver fuses each number into its
caption, leaving no adjacency to carry the meaning, so the two whole-number
figures now pass a single key holding the count — fully pluralisable. The two
fractional figures deliberately do not: their value reaches the catalog as `%@`,
so a separate key would be no more pluralisable than the caption and would add a
string to translate for nothing.

The same pass fixed a live English bug the card had carried: the totals caption
was `"\(region.unitNamePlural) total"`, always plural, so a total of exactly one
read "1 standard drinks total". It is four whole phrases per region and number
now. The two day figures had always agreed with their numbers; this one had
simply never been made to follow.

**A few strings are still unreachable**, held behind ComponentsKit model
properties that demand `String`; `ButtonVM.title` is the main one.

**The privacy policy stays in English — settled, not pending**
([ADR-0021](decisions/0021-the-privacy-policy-stays-in-english.md)). Its fourteen
strings carry `"shouldTranslate": false`, so they never reach a translator and
cannot drift from the hosted copy. `Privacy Policy` and `Read this policy online`
stay translatable — navigation and an affordance rather than claims, and the
former is shared with the Settings row and the Support link.

The reasoning in one line: the claims are written to be checkable against the
privacy manifest and entitlements, and that check only works in the language it
was written for. The hosted copy now says so itself instead of implying it.

`shouldTranslate` survives `xcstringstool sync` — verified, because a marking a
routine re-sync silently dropped would be worse than none. Only for a key that
did not change, though: editing a policy sentence makes a new key, which sync
creates unmarked. Re-mark it by hand in the same commit, and check the count
(`grep -c '"shouldTranslate" : false' DrinkTracker/Localizable.xcstrings` → 14).

**Auto-generated comments are missing on the new keys, and a build will not add
them.** Xcode writes translator comments when *it* is the thing adding a key to a
catalog. `xcstringstool sync` added them first, so a subsequent GUI build found
nothing new and generated nothing — confirmed by building the pulled tree in
Xcode on 2026-08-28, which produced no catalog change at all. The 81 pre-existing
comments were preserved by the sync; the ~140 new keys have none and will not
acquire any from building.

That is the one real cost of the sync route, and it is a mild one: comments are
translator hints, not content, and Xcode's catalog editor can add them by hand.
The same build produced no catalog change of any other kind, which is the
confirmation that sync writes what the GUI would.

## The order to do it in

1. Build in Xcode once. Both catalogs populate from the existing literals.
2. Convert the interpolated sentences to catalog keys with positional specifiers.
3. Replace the `== 1` ternaries with plural variations in the catalog.
4. Decide where `displayName` lives — app layer, or resources in the package.
5. Only then add a second language.

Steps 1–4 are prerequisites. Translating before them produces strings that are
grammatical in English and broken everywhere else.

One thing step 5 will meet that steps 1–4 did not (ADR-0020's 2026-09-18
amendment): from Swift 6.4, `swift test` compiles the package catalog into the
test bundle, one `.lproj` per language, where the older build system copied the
file in and compiled nothing. The domain tests assert exact English, and until
now no translation could reach them. After the first one lands they can, on a
Mac set to that language — CI's runners are English, so CI will not be where it
shows.

## Why this is worth doing at all

The app ships three regional definitions of a standard drink — US, UK, Australian —
so it already assumes users outside one country. Shipping an English-only interface
to a feature set built around international differences is an odd place to stop.
