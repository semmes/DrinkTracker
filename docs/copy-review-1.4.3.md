# Copy review — App Store guideline 1.4.3

**Date:** 2026-08 · **Scope:** every user-visible string in the app, the widget, and
the Info.plist usage descriptions · **Reviewer:** Claude (Opus 5)

Guideline 1.4.3 rejects apps that encourage excessive alcohol consumption. On a
drink-tracking app the *framing* is what gets read, so this is a pass over the words
rather than the features. PRD §1 and ADR-0001 are the standard being applied.

This is a required gate before submission (PRD §7, Iteration 2). It should be re-run
whenever user-visible copy changes materially.

## Verdict

**Two findings, both fixed in the same commit as this document.** Everything else
passes.

Neither finding was a case of celebratory language — the copy has been careful about
that from the start. Both were subtler: one inaccurate claim, and one *visual*
element saying something the words were careful not to.

---

## Finding 1 — A privacy claim that wasn't accurate

**Where:** `HealthContextView`, the screen shown immediately before the HealthKit
permission prompt.

**Was:**
> Your log is stored in Health, on this device. Nothing is sold, shared, or used for ads.

**Problem:** "on this device" is not true. The SwiftData store is CloudKit-mirrored
(`SharedModelContainer.make()` passes `cloudKitDatabase: .automatic`), so the log
follows the user's iCloud account across their devices — that is a deliberate
feature, and the README describes it as such.

This is not a 1.4.3 issue; it is worse. It is an overstated privacy guarantee, on the
one screen whose entire job is informed consent, immediately before a health-data
permission dialog. A reviewer comparing the copy against the entitlements would find
the contradiction quickly.

**Now:**
> Your log stays in your own iCloud account and Apple Health. There's no account to
> create and no server to send it to — nothing is sold, shared, or used for ads.

Every clause is checkable: no account system exists (`RootView` routes onboarding
straight to Today), the CloudKit database is the user's own private one, and the app
contains no networking code.

---

## Finding 2 — A progress bar is a goal

**Where:** `TrendsView.summaryCards`, the "Days with nothing logged" card.

**Was:** the count, plus an `SUProgressBar` whose `maxValue` was the length of the
period and whose `currentValue` was the number of days with nothing logged.

**Problem:** the words were careful and the picture wasn't. A bar that fills has a
full state; a full state is a target; and a target for "days you didn't drink" is a
goal. The app's own About screen says it "doesn't set goals, keep streaks, or offer
advice", and the README claims the rest-day card "counts days without framing them as
wins" — which the bar quietly contradicted.

This is the kind of thing a copy review catches only if it looks past the copy.
Nobody wrote a goal; a component with a progress semantic was reused for a count.

**Now:** the count alone. It says everything the bar said, without implying a
direction to move in.

---

## Passed

Recorded so a future reviewer can see what was considered rather than re-deriving it.

| Area | Sample | Why it passes |
|---|---|---|
| Onboarding | "See how much you're actually drinking… No lectures, just your own picture." | States the product's purpose; explicitly disclaims advice |
| Trends | "Your average" | Named as an average, never a limit or target |
| Trends | "Days with nothing logged" | Factual. Not "sober days", not "clean days", not "streak" |
| Repeat logging | "Another beer", "How many", "3 of these", "Log 3 drinks" | Countable and flat — see ADR-0001 |
| Calendar | "Record no alcohol", "No alcohol", "Not logged" | Describes a day, never the person |
| Calendar | "Blank days are days without a record, not days without alcohol." | Corrects a reading that would flatter the user |
| Summary card | "18 days with drinks · 34 total · 2.8 on days you drank" | Components, not a composite — see ADR-0006 |
| About | "It doesn't set goals, keep streaks, or offer advice." | States the constraint to the user directly |
| Widget | "See today's total and log a drink in one tap." | Describes function, promises nothing |
| Health usage strings | "…so your data stays in one place that you control." | Accurate; matches what the entitlements actually do |

## Things deliberately absent

Checked for and confirmed missing: streaks, day counters framed as achievements,
congratulation on low numbers, warnings on high ones, comparison against other users,
any target or recommended limit, any colour that grades a day (see ADR-0007), and any
composite score (ADR-0006).

## Note on the intensity ramp

The calendar's colours were reviewed as copy, because they make a statement the same
way words do. A red-for-heavy, green-for-clear ramp is a verdict rendered in colour,
and it was rejected partly on those grounds. See ADR-0007.

---

## Addendum (2026-08): the iCloud status row

New release-visible strings in `SettingsView.iCloudSection`, reviewed against the
same standard on addition:

| String | Note |
|---|---|
| "Syncing with iCloud" / "Not syncing — no iCloud account" | States of the system, not of the person |
| "Not saving — storage unavailable" | The one deliberately alarming line: "nothing is being saved" is the most important sentence this screen can say, and softening it would be the failure |
| Footnotes | Each says what the state means for *the user's data* and what, if anything, they can do — never blame, never urgency beyond the facts |

No 1.4.3 exposure: none of these strings reference drinking behaviour at all.

---

## Addendum (2026-08): the onboarding refresh and the calendar action bar

The prototype handoff replaced most onboarding copy and added the calendar's
selection bar. All new strings reviewed against the same standard on arrival.
(`HealthContextView` is `PrivacyView` since this change.)

| String | Note |
|---|---|
| "Your drinks, tallied" / "One tap per drink, like tick marks on a napkin, except this napkin does charts. No goals, no lectures, no judgement." | Personality without advocacy: it describes the mechanism and disclaims judgment outright. Nothing invites drinking; a tally is what the app *is* |
| "(that's five)" | A joke about counting, not about drinking |
| "Your tab is nobody's business" / "…We couldn't peek even if we wanted to." | Every clause checkable: private CloudKit database, no account, no server, no networking code. Reviewed as a privacy claim the way Finding 1 was — it survives the same test |
| "Share with a doctor if you choose. Your Apple Health data can give a provider the full picture of your drinking, daily to yearly" | The one place the app mentions a clinical use, framed as the user's choice. Factual and empowering, not diagnostic |
| "How big is a drink, anyway?" / "…Pick your region so the math pours right. Not sure? Skip it, no quiz later." | "Pours right" is wordplay about arithmetic, not an invitation. "No quiz later" honours the no-lectures promise |
| "Start tallying" / "Sounds good" / "Finish up" / "I'll decide later" | Verbs about using the app, none about drinking |
| "N days selected" / "Days that already have a record are kept" / "Mark no drinks" / "Log drinks…" | Factual in both directions, same register as the day sheet (ADR-0011). "Mark no drinks" states a fact being recorded; it carries no praise |

No new 1.4.3 exposure. The tone rules held: the personality lives in *how the
mechanism is described*, never in encouragement or judgment of the behaviour
being recorded.

---

## Addendum (2026-08): the tip jar

"Buy me a drink" inside an alcohol tracker is the riskiest phrase the app has
shipped, so every string got the full review (ADR-0012 has the design
reasoning).

| String | Note |
|---|---|
| "Buy me a drink" (Settings row, screen title) | Unambiguously about money the moment it's opened: the first body line prices it. The drink is the developer's, not the user's — no consumption is invited |
| "Tallyist is free, private, and has nothing to sell you… Tips unlock nothing — everyone gets the whole app." | The anti-paywall statement, before any price appears |
| "N × $4.99 · App Store limit is 10 per purchase" | The cap stated as a fact of the platform, not scarcity marketing |
| "Received — thank you. That keeps Tallyist free." | Gratitude without celebration; no exclamation mark (voice rule) |
| "That didn't go through. Nothing was charged." | The failure case leads with the fact the user cares about |
| "A drink every month / every year" · "cancel any time" | Cadence of a payment, not of drinking |
| "Tallyist will remind you a week before, so cancelling first is always realistic." | The pro-user promise, stated as the reason for the notification permission |
| Renewal notification: "Your recurring tip renews on <date>. Cancel any time in the App Store — the app stays the same either way." | A reminder *to cancel*, delivered before money moves — the voice's "states of the system" rule applied to billing |
| "…tips appear nowhere in your drink log." | The two ledgers never mix, said outright |

No 1.4.3 exposure found: every "drink" in this feature is priced in dollars,
and no string connects tipping to consuming.

---

## Addendum (2026-08): the day sheet's live counter

ADR-0013 rewrote every string in `DayLogSheet`; all reviewed here. Note the
Passed table above still cites "How many" and "Log 3 drinks" — those strings
left the app with the batch model this addendum replaces.

| String | Note |
|---|---|
| "Drinks" (section label) / "Drinks on this day" (VoiceOver) | A count named factually; no target implied. The label is hidden from VoiceOver so the stepper announces once |
| "Plus logs a beer, 12oz at 5% — editable afterwards. Minus removes the day's most recent drink." | Mechanism described in both directions; no invitation, no warning. The Other type reads "a drink" so the article always scans |
| "Record no alcohol" / "Recorded as no alcohol" / "Remove that record" | The zero as an explicit statement, same register as Today's "Record no alcohol today"; states a fact, carries no praise |

No new 1.4.3 exposure: every string says what the control does to the record,
never anything about the drinking.

---

## Addendum (2026-08): the export row

ADR-0015 added one section to Settings; every new string reviewed here.

| String | Note |
|---|---|
| "Export" (section title) / "Export log" (row label) | Names the action on the record, nothing about the drinking |
| "Saves your whole log as a CSV file spreadsheets can open — every drink, drinks counted from Apple Health, and the days you recorded as no alcohol. Totals are in your current unit; each drink's size and strength are included so the numbers can be rechecked." | States what the file contains and in what unit; no suggested audience, no suggested conclusion. "Recorded as no alcohol" keeps the calendar's register — a fact the user stated, not praise |
| CSV cell strings: "No alcohol recorded", "Imported drink", "Tallyist", "Apple Health", unit names ("US standard drink", "UK unit", "Australia standard drink") | The file is the record restated. No aggregate appears that a reader didn't compute themselves — the ADR-0006 boundary applies to the export by construction |

No 1.4.3 exposure: the export contains counts and physical facts, and the copy
around it describes the file, never the behaviour.

---

## Addendum (2026-08): quarter and year trend ranges

Two picker items and the strings around them; all reviewed here.

| String | Note |
|---|---|
| "Quarter" / "Year" (range picker) | Named periods, no invitation |
| "Last 13 weeks" / "Last 12 months" (chart label) | Says exactly what the bars are — calendar buckets, current one partial — rather than a rounder "90 days" the chart doesn't literally show |
| "Your weekly average" / "Your monthly average" | Same register as the existing "Your average": possessive and factual, never a target. The line averages completed periods only, so a fresh week can't read as a drop |
| "last 13 weeks" / "last 12 months" (stat label) | Value + noun, matching "this week" / "this month" |

No 1.4.3 exposure: longer ranges add no comparison, delta, or judgment — the
same three counts over more days. The year view was checked against ADR-0006's
boundary: no year-over-year framing exists anywhere in it.

---

## Addendum (2026-08): import adoption

ADR-0016's flow; every new string reviewed here.

| String | Note |
|---|---|
| "Add details" (leading swipe on an adoptable import) | Names what the action collects, parallel to "Edit" on logged rows. No suggestion the import is wrong or lesser |
| "From Apple Health, <date> at <time>" (sheet subtitle) | Provenance and the one fact the import carries, stated once where the user is about to add the rest |
| "Save details" (primary action) | A verb phrase about the record, same register as "Save changes"; not "Claim" or "Upgrade", which would editorialise |

No 1.4.3 exposure: adoption collects size and strength for a drink already
recorded; nothing invites drinking, and the count-to-facts change is shown as
arithmetic, never celebrated.

---

## Addendum (2026-08): appearance setting

1.2 Feature A; four strings.

| String | Note |
|---|---|
| "Appearance" (section) / "System" / "Light" / "Dark" | Platform-standard display vocabulary, no invitation |
| "The widget follows the device's appearance either way." | States the one boundary of the setting as a fact, so nobody hunts for a widget option that deliberately doesn't exist |

No 1.4.3 exposure: a display preference with no relationship to drinking.

---

## Addendum (2026-08): session pace

1.2 Feature B (ADR-0017); the spec's own copy rule — report, never
instruct — restated as this review's bar.

| String | Note |
|---|---|
| "3 drinks this session" / "1 drink this session" | A count and a noun. "Session" names the sitting without praising or warning about it |
| "Started 8:56 AM" | A timestamp |
| "Last drink just now" / "Last drink 47 min. ago" | Elapsed time as context, shown only during an active session — outside one it would be a streak (ADR-0017 rule 1) |
| "3 in the last 2 hours" | The pace fact, weight-styled only: no color, no icon, no exclamation. States a window and a count; sets no threshold and passes no judgment |
| "Session pace" / "Show session pace" (Settings) | Named factually; off by default |
| "Shows how many drinks you've logged in the current sitting." | A description, not an invitation — the footnote is the entire pitch |

No 1.4.3 exposure: every string is a measurement of the record. The card
never congratulates a slow pace or warns about a fast one, in either copy
or styling.

---

## Addendum (2026-08): population reference

1.2 Feature C (ADR-0018). The spec's copy rules applied verbatim.

| String | Note |
|---|---|
| "Your average is about 4.1 standard drinks a week." | The user's own number, "about" carrying the estimate honestly |
| "That's lower than roughly 30% of US adults who drink." / "That's more than roughly 95%…" | "Lower than" / "more than", never "better than" or "worse than"; no praise or alarm in either direction. "Roughly" absorbs the source's rounding |
| "No drinks in the last 4 weeks." | The zero case as a fact, with no comparison attached — there is nothing honest to compare |
| "Source: Alcohol Research Group, 2020 National Alcohol Survey" | Always visible, never buried (spec acceptance criterion) |
| Expanded note ("A published population statistic, not data from other Tallyist users — nothing about your log leaves this device. …recalculated to cover only the 72% who reported drinking… Your average covers your last 4 weeks.") | Says what it is, what it is not, how it was derived, and the privacy fact, in that order |

No 1.4.3 exposure: a descriptive comparison with no threshold, no guideline,
and no direction the number "should" move. Checked against constraint 5's
line — the card states where the user sits, never where to sit.

---

## Addendum (2026-08): the month share card

1.2 Feature D; the card's contents and its one entrance.

| String | Note |
|---|---|
| "August 2026" / "15.4 standard drinks" / "3.5 standard drinks a week" | The month restated: name, total, average. No comparison to anyone, no trend arrow, no caption editorializing the numbers |
| Legend ("No alcohol · 1–2 · 3–5 · 6+") | Same factual buckets as the in-app calendar |
| "Tallyist" (wordmark) | Text alone — the mark never locks up with text (design-system.md) |
| "Share this month as an image" (toolbar accessibility label) | Names the action; the button is the feature's only entrance — no prompts, no nudges |

No 1.4.3 exposure: the image is the user's own record, exported at their own
initiative, containing nothing evaluative and nothing about anyone else.

---

## Addendum (2026-08): 1.2 release copy

The What's New (1.2) block, the reviewer notes, the description's two changed
lines, and the privacy policy's new bullet; all reviewed here.

| String | Note |
|---|---|
| What's New (1.2), whole block | Feature statements only: what exists, where the switch is, what stays on-device. "Off by default" said plainly twice; no invitation to use any of it, no exclamation marks |
| "…a published population reference: your weekly average beside a 2020 national survey…" | Names the mechanism and the boundary ("computed on your device… nothing about your log leaves your phone") without promising insight |
| "Export your whole log as a CSV any time; it's your record" (description) | The ownership fact carries the pitch; no "share with your doctor" framing that would imply a health workflow |
| "Weekly, monthly, quarterly, and yearly totals with your own average — never a target" | Existing bullet extended; the "never a target" clause kept |
| Privacy policy, "Export and sharing" bullet (both copies) | States creation-on-request, destination-by-user, no copy, no identifier, no record of sharing — each claim checkable against the code |

No 1.4.3 exposure found. Reviewer notes are addressed to App Review, not
users, but were held to the same register anyway.

---

## Addendum (2026-08): Siri and Shortcuts

ADR-0019. Everything here is **spoken as well as read**, so the voice register
was reviewed too: a phrase that scans as neutral text can still land as
encouragement when Siri says it aloud.

| String | Note |
|---|---|
| "Log a beer in Tallyist" / "Add a beer in Tallyist" (phrases) | Imperative the *user* speaks, not the app — the app never initiates. Names the action on the record |
| "Log drinks in Tallyist" / "Record no alcohol in Tallyist" | Same register as the in-app controls they mirror |
| "Which drink?" / "How many?" (request dialogs) | Questions about the record, asked only because the user started the exchange. No suggestion, no default nudged aloud |
| "Logged: Beer, 12oz, 5% ABV." / "Logged 2: Wine, 5oz, 12% ABV each." | A statement of what was written, built on `summaryLine` so voice and screen render a drink identically. Deliberately not "Got it" or "Nice" — confirmation, never approval |
| "Recorded today as no alcohol." | The fact, matching Today's "Record no alcohol today" — and now only spoken when the write actually persisted (ADR-0019) |
| "Nothing was logged." | The honest answer to a request for zero drinks. It was written as an unreachable branch and the review made it reachable: the alternative was inventing a drink and announcing it |
| "Today already has drinks logged, so it wasn't recorded as no alcohol." | The refusal as a **state of the record**, not an error and not a correction of the person. Evidence beats assertion, said out loud |
| Intent titles/descriptions ("Log a Drink", "Logs a drink using its default size and strength.") | Shortcuts-facing chrome; factual |

No 1.4.3 exposure: nothing spoken invites a drink, praises one, or comments on
quantity. Checked against the 1.2 spec's App Review table — no notifications
exist on any of these paths, and Siri never speaks unprompted.

---

## Addendum (2026-08-28): localization steps 2–3

No copy changed. This is recorded because the change *touched* almost every
user-visible string in the app, and "we didn't reword anything" is the claim
that most needs evidence.

Roughly thirty display helpers moved from `String` to `LocalizedStringKey`, so
their literals reach the string catalog instead of passing through `Text`'s
verbatim initializer. A mechanical comparison of every string literal in the
thirteen changed files, before and after, found no word, punctuation mark, or
capital letter altered. Four sentences were *restructured* without changing
what they render:

| Site | Restructure | Rendered result |
|---|---|---|
| `RecentSummaryCard` | `"\(n) \(n == 1 ? "day has" : "days have") nothing logged either way."` split into two whole sentences | identical — and now a translator gets sentences rather than a verb fragment |
| `IntensityCell` | the amount phrase hoisted into each branch | identical |
| `DayLogSheet` | two `Text` values interpolated instead of concatenated | identical; drops a fragment key that began with a space |
| `YearView` | `"\(name): " + parts.joined(…)` folded into one interpolation | identical |

One rendering bug was found and fixed before it shipped: as a `String`,
`"Nothing recorded in \(year)"` interpolated the year plainly; as a key it
became `%lld` and resolved through `String(format:locale:)`, which groups
digits — the caption would have read "2,026" beneath a title reading "2026".
The year now goes in as text.

The tip-jar title "Buy me a drink" is flagged for the eventual translator, not
changed: it is an English idiom that puns on the app's subject, and a literal
translation could read as asking for alcohol rather than a tip. It wants a
translator note in the catalog when languages are chosen.

---

## Addendum (2026-08-28): localization defects, and a plural that was wrong

Copy changed here, which is why this entry is longer than the last one. Every
change is a grammatical agreement fix — no sentence was reworded, no word added
or removed, and nothing gained a tone it did not have.

**The pattern.** Several labels chose between "drink" and "drinks" by testing the
*unrounded* value while displaying a *rounded* one. `StandardDrink.formatted`
rounds to one decimal, so a day of 1.02 standard drinks displays "1" and then read
"1 standard drinks". This is not an edge case: the fast-path default logs exactly
one US standard drink, so the most common day there is was the ungrammatical one.
The noun now agrees with the digits actually on screen.

| Surface | Was | Now |
|---|---|---|
| Today's precise figure | "≈ 1 standard drinks" | "≈ 1 standard drink" |
| Day sheet's precise figure | "≈ 1 standard drinks" | "≈ 1 standard drink" |
| Widget caption | "≈ 1 standard drinks" | "≈ 1 standard drink" |
| Session pace | "1 drinks this session" | "1 drink this session" |
| Weekly average (population card) | "about 1 standard drinks a week" | "about 1 standard drink a week" |
| Drink sheet, VoiceOver | "Approximately 1 standard drinks" | "Approximately 1 standard drink" |
| Drink sheet, VoiceOver, UK | "Approximately 1 units" | "Approximately 1 unit" |

The UK row was wrong at *every* count, not just at one: that label appended a
literal "s" to the singular noun, so it always said "units" — including when the
count was one.

**One wording change, in a VoiceOver label only.** The calendar cell spoke a
hardcoded "standard drinks" regardless of region, so a UK user heard "standard
drinks" while the screen beside it said "units". The cell now names the region's
own unit. Nothing sighted users read changed; this is the spoken label agreeing
with the visible one.

**Reviewed against 1.4.3.** Nothing here celebrates, judges, or congratulates. No
exclamation marks were introduced. The words are the same words — "1 standard
drink" is the same register as "1 standard drinks", only correct. No new claim is
made about the user's drinking, and no number changed: only the noun agreeing
with it.

---

## Addendum (2026-08-28): the last-30-days card

**One agreement fix.** The card's totals caption was built as
`"\(region.unitNamePlural) total"` — always plural — so a total of exactly one
standard drink read "1 standard drinks total". It now agrees with its number, the
way the two day-count captions beside it always have. Observed on screen at a
total of 1: "1 / standard drink total".

| Surface | Was | Now |
|---|---|---|
| Last 30 days, totals caption | "1 standard drinks total" | "1 standard drink total" |
| Same, UK units | "1 units total" | "1 unit total" |

No wording changed. The caption is the same phrase with the noun in the form the
number calls for.

**One spoken change, no visible one.** VoiceOver reads each figure as a single
phrase, and it used to assemble that phrase from the two views — number, pause,
caption. The two whole-number figures now supply the sentence directly, so the
pause between the number and its caption goes away: "1 day with drinks" rather
than "1, day with drinks". The words are identical. The two fractional figures are
untouched and still read as before.

**Reviewed against 1.4.3.** No word was added or removed anywhere here, nothing
celebrates or grades, and no exclamation marks were introduced. A caption naming
what a number counts is as factual after the change as before it.

---

## Addendum (2026-08-28): the privacy policy stays in English

**One word of copy changed: a date.** "Last updated August 27, 2026." became
"Last updated August 28, 2026." in both copies, per the rule that the two move
together.

The substantive change is to the hosted copy only, and it makes a sentence true
rather than changing what the policy claims. It used to read "The same text ships
inside the app." It now names the hosted page the authoritative version and says
the in-app copy stays English even where the interface is translated, and why —
so that what it claims can be checked against the privacy manifest and
entitlements.

That is a factual statement about how the document is maintained, in the same
register as the rest of it: no reassurance, no promise beyond what can be
verified. See [ADR-0021](decisions/0021-the-privacy-policy-stays-in-english.md).

**Nothing was added telling the reader the policy is in English.** There is no
second language yet, so the line would currently describe nothing. It belongs with
the first translation, and the ADR says so.

---

## Addendum (2026-08-29): the count-first seed refuses an empty template

**No in-app copy changed.** The fix is behavioural (ADR-0022). Today's rows and
its repeat control gained an imported-entry branch, but every string in it —
"Add details", "Edit", "Remove" — already existed on the History screen and is
already in the catalog; the change is which rows they attach to. No key was
added, removed, or reworded.

**One listing paragraph added,** to What's New (1.2):

| Line | Reads |
|---|---|
| What's New (1.2), new final paragraph | "Fixed: with drinks imported from Apple Health in the log, one-tap logging could copy one of them — an entry that records a count and a time, but no size or strength — and add it as an empty drink." |

**Reviewed against 1.4.3.** It states what went wrong and what it produced, in
the same register as the feature statements above it: no apology, no
reassurance, no claim about how rare it was or how much better things now are.
"Fixed:" labels the paragraph rather than congratulating anyone, and the
description of an import — a count and a time, no size or strength — is the
same factual line ADR-0014 and the reviewer notes already use. No exclamation
marks.

**Nothing here grades the user's drinking,** which is the axis 1.4.3 actually
polices for this app. The paragraph is about the app's own bookkeeping.

---

## Addendum (2026-08-29): logging a standard drink with no type

New user-visible copy for ADR-0023. The feature exists because a user said the
type question was the friction, so the copy's whole job is to describe two
recording behaviours without recommending either.

| Where | Reads |
|---|---|
| Settings section title | "What the counter logs" |
| Picker options | "Standard drink" / "My usual drink" |
| Footnote, standard-drink setting | "One tap records one standard drink, with no type. You can add the type, size, and strength later by tapping the entry, or skip it — the drink counts either way." |
| Footnote, usual-drink setting | "One tap records the type you log most, at the size and strength you last logged it. Tap the entry to change any of it." |
| Drink type name, and the summary line (row title, CSV entry, Siri reply, "last logged") | "One standard drink" |
| Row detail | "8:15 PM · no size or strength recorded" |
| Sheet button, adding a type to an untyped drink **already on the record** | "Save details" |
| Shortcuts intent description | "Logs one drink, the same way the app's counter does." |
| Today's repeat control, untyped | "Another standard drink" (VoiceOver: "Log another standard drink") |
| Day sheet caption, untyped seed | "Plus logs one standard drink, with no type — editable afterwards." |
| Bulk fill caption, untyped seed | "Each logged as one standard drink, with no type — edit any of them afterwards." |

**Reviewed against 1.4.3.** Nothing here sets a target, grades a drink, or
implies one setting is the responsible choice. The two footnotes are the risk
and were written against it: both describe what gets recorded and stop. The
standard-drink footnote could easily have read "for when you don't want to
fuss with details" — an editorial about the user — and instead states the
mechanism and the fact that skipping costs nothing, which is the reassurance
the user actually asked for and is verifiable rather than soothing.

**"or skip it — the drink counts either way"** is the one clause doing
persuasive work, and it earns its place: the report's worry was that a drink
logged without details might not be tracked properly. That sentence answers a
factual question about the app's behaviour. It is not encouragement.

**"no size or strength recorded"** describes an absence without calling it
incomplete. "Missing size" or "details needed" would turn a row the user chose
into a chore the app is nagging about — a small version of exactly the goal
framing this app refuses.

**Neither option is named as the default in the interface.** The picker shows
two options with no badge, no "recommended", and no ordering claim beyond
reading order.

**The last three exist because the first draft printed the definition back.**
The repeat row rendered "Another one standard drink · 0.6oz · 100%" — not a
phrase, and a serving the user never poured — and the two calendar captions
described the *habit* seed while the ＋ was writing an untyped drink, which
made them false statements about the app's own behaviour rather than merely
awkward ones. Each now has an untyped branch that says what gets logged and
stops, in the same shape as the typed sentence beside it ("— editable
afterwards" is the existing pattern, kept).

**No exclamation marks.** No celebration on adding details, and adding them
produces no confirmation beyond the row changing.

**One phrase was changed by the build, not by review.** The drink type was
going to be called "Standard drink", matching the Settings option. In the core
package that key is a build error: `xcstringstool` derives a Swift symbol per
key and folds case, so it collides with the region unit name "standard drink" —
the same family as the "≈" collision already recorded in
`StandardDrink.liveEstimate`. The type is "One standard drink" instead, which
also turns out to be the better line, since it is the whole summary a row needs
and one key now serves both. The Settings picker keeps "Standard drink": it is
an app-target string, naming an option rather than an entry.


---

## Addendum (2026-08-31): the default seed remembers the day

The owner's tier-3 review turned the default into day-scoped memory
(ADR-0023 revision), which changed two strings and added one.

| Where | Reads |
|---|---|
| Settings footnote, standard-drink option (replaces the previous one) | "One tap records one standard drink, with no type — add the type and size later or skip them, it counts either way. Once you describe a drink, the next taps record another of it for the rest of the day. Each day starts back at a standard drink." |
| While ＋ follows a described drink — inside Today's "Log by type" disclosure, and under the day sheet's caption | "Record a standard drink instead" |
| What's New (1.2) lead paragraph | reworded to state the follow and the daily reset |

**Reviewed against 1.4.3.** The footnote states three mechanics and stops —
no verdict on either behaviour, and "describe a drink" names the user's act
rather than grading it. "Each day starts back at a standard drink" is the
sentence doing the most work: it states the reset as a fact of the control,
not as a fresh start, a streak, or anything a day could fail at.

**"Record a standard drink instead"** follows the "Record no alcohol today"
precedent: an action label naming exactly what gets written. "Instead"
carries the one fact that matters at that moment — it diverges from what ＋
would do — without calling either choice better. It exists only while ＋ is
following. On Today it was moved into the "Log by type" disclosure at the
owner's direction (2026-08-31), keeping the counter area clear of a tap
target beside the last-logged line's Edit; the last-logged line itself keeps
the follow state readable.

**No exclamation marks; nothing celebrates, warns, or resets a score.**

---

## Addendum (2026-08-31): the policy names its own public record

Moving the published policy and support page to `semmes/Tallyist` (ADR-0024)
changed three user-visible sentences and one date. Two of them ship inside the
app.

| Where | Reads |
|---|---|
| Privacy policy, "Changes to this policy" (in-app and published) | "This policy is published in a public repository at github.com/semmes/Tallyist; every change to it, and its date, is visible in that repository's history." |
| Privacy policy, "Contact" (published copy) | "Questions about this policy can be raised as an issue on the app's public issue tracker: https://github.com/semmes/Tallyist/issues." |
| Support page, footer | "This page and the privacy policy are published in a public repository, where every change to them stays visible in the history." |
| Privacy policy footer date, all three copies | "Last updated August 31, 2026." |

**Reviewed against 1.4.3.** None of this text is about drinking, so the
guideline's usual risk — a health claim, a judgment, a target — isn't in play.
What it is instead is a **claim about verifiability**, which this project holds
to a stricter standard than tone: the previous sentence said the policy lives in
the app's public source repository, and that was about to stop being true. The
replacement states a narrower fact that will stay true whatever happens to the
source: it names the repository that publishes the policy, and says its history
is public. It promises a record, not openness in general.

"Every change to it, and its date" is deliberate. The old sentence claimed only
that changes were visible; the new one commits to the dated history a reader
would need to actually check a claim against a version of the app.

The support page's footer previously told users the app's full source code lived
alongside it. That sentence was removed rather than reworded — it was an
invitation to inspect the source, and this change is precisely what makes such
an invitation something the project may not be able to honour.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks. Nothing here grades the reader or the app.

## Addendum (2026-09-02): the export footnote after ADR-0023

| Where | Reads |
|---|---|
| Settings → Export, footnote | "Saves your whole log as a CSV file spreadsheets can open — every drink, drinks counted from Apple Health, and the days you recorded as no alcohol. Totals are in your current unit. Size and strength are included for every drink you described; a standard drink logged without a type carries only its count." |

**Why it changed.** The previous sentence promised "each drink's size and
strength" — true when it was written, and false once the counter's default
became an untyped standard drink whose stored definition the export
deliberately leaves blank (ADR-0023). The replacement states what the file
holds and why a row can be blank, without suggesting the user should have
described the drink.

**Reviewed against 1.4.3.** Factual, no judgment, no exclamation marks. "Every
drink you described" names the user's own act as the reason a row has detail;
"carries only its count" states the limit rather than apologising for it.

## Addendum (2026-09-02): What's New (1.2), the way back

| Where | Reads |
|---|---|
| What's New (1.2), first paragraph | "Once you describe a drink, the next taps record another of it for the rest of the day, and "Record a standard drink instead" is the way back; each day starts back at a standard drink." |

**Why it changed.** The sentence promised "one tap back to plain standard
drinks". After the control moved into Today's "Log by type" disclosure
(ADR-0023 revision), a default-configured user reaches it in two taps there and
one on the calendar's day sheet. The replacement names the control instead of
counting taps, which stays true wherever it sits.

**Reviewed against 1.4.3.** Still a description of a mechanism, not a target;
no judgment about which drink anyone should record.

## Addendum (2026-09-02): a Health zero is a no-alcohol day (ADR-0025)

| Where | Reads |
|---|---|
| Day sheet and Today, under "Recorded as no alcohol" / "Recorded as no alcohol today", when the marker came from Health | "From Apple Health" (the existing label imported drinks carry; replaces the "Remove that record" button) |
| Settings → Apple Health, footnote (access allowed) | "Your log is written to Health as alcoholic beverages, and what other apps record in Health appears here: their drinks, counted as logged, and a day they recorded as zero drinks, shown as no alcohol. Change access in the Health app under Sharing." |
| Settings → Apple Health, footnote (access not allowed) | "Your log is kept in the app either way. Turn access on in the Health app under Sharing to save to Health and to see what other apps have recorded there." |
| Privacy policy, "What Tallyist stores" (all three copies) | "Days recorded as alcohol-free — by you, or by another app that recorded zero drinks in Apple Health." |
| Privacy policy, Apple Health bullet (all three copies) | "…including drinks that other apps recorded there, which then appear in your Tallyist log, clearly labeled, and days they recorded as zero drinks, which appear as no-alcohol days." |
| Privacy policy footer date, all three copies | "Last updated September 2, 2026." |
| Support page, "How do I record a day where I didn't drink?" | "…Tallyist records the second only when you say so — here, or in another app that writes a zero to Apple Health (see below)." |
| Support page, "I used another app before" | "A day the other app recorded there as zero drinks appears as a no-alcohol day, labeled the same way; a day it recorded nothing for stays blank." and "That includes a no-alcohol day that came from Health: it has no remove control in Tallyist, and logging a drink on that day replaces it." |
| Settings → Export, footnote | "Saves your whole log as a CSV file spreadsheets can open — every drink, drinks counted from Apple Health, and the days recorded as no alcohol, here or in Apple Health. Totals are in your current unit. Size and strength are included for every drink you described; a standard drink logged without a type carries only its count." |
| What's New (1.2) | "And a day another app recorded in Apple Health as zero drinks now appears as a no-alcohol day, labeled "From Apple Health"." |

**Reviewed against 1.4.3.** Every sentence describes a mechanism: what the
other app wrote, what Tallyist shows for it, and what can change it. "Zero
drinks" is the other app's own figure, not a characterisation of the day;
"no alcohol" is the app's existing name for the recorded fact, and it is
stated as recorded, not achieved. The read-only marker is explained by where
the record lives ("logging a drink on that day replaces it"), which tells the
user the one thing they can do without suggesting they should.

**Why "From Apple Health" is reused rather than a new sentence.** It is the
label the imported drink already carries in History, so a no-alcohol day from
the same source reads the same way, and one catalog key serves both. The
"Remove that record" button it replaces would be a promise the app cannot
keep for another app's sample.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## Addendum (2026-09-03): the summary window (ADR-0026)

| Where | Reads |
|---|---|
| Calendar → picker above the summary card, VoiceOver label (the Picker's title; hidden by the segmented style) | "Days the summary covers" |
| Same picker, segment 1 (existing key, Trends' chart title) | "Last 30 days" |
| Same picker, segment 2 | "Month shown" |
| Summary card heading, rolling window (unchanged key) | "Last 30 days" |
| Summary card heading, a past month (locale date format, no key) | "August 2026" |
| Summary card heading, the month in progress | "September 2026, through today" |
| Summary card heading, a past year (year view; the year as text, no key) | "2025" |
| Summary card heading, the year in progress (year view; same key as the month) | "2026, through today" |
| Beside a month or year heading | "31 days" · "2 days" · "1 day" · "245 days" |
| Summary card, the average when no day in the window has drinks — displayed / spoken | "—" / "No days with drinks to average" |
| Year view, caption under the legend (the retained second sentence of the retired footnote) | "Blank days are days without a record, not days without alcohol." |
| Year view, retired | "%lld of %lld days in %@ have something recorded. …" and "Nothing recorded in %@ yet. …" — removed with the card's unlogged line taking their job |
| Calendar and year legend (wording unchanged; the five words are now catalog keys) | "No alcohol" · "1–2" · "3–5" · "6+" · "Not logged" |
| What's New (1.2), appended to the export/share paragraph | "The calendar's summary can cover the last 30 days or the month shown, and the year view carries the same four figures for the year." |
| Reviewer notes (1.2), new bullet | "The calendar summary reports the user's own counts and totals over a chosen span — the last 30 days, the month shown, or the year shown. It compares nothing to any other period or person, sets no target, and is not shared or sent anywhere." |

**Reviewed against 1.4.3.** Every string names a span or a count. "Month
shown" describes the grid on screen, not a period of the user's life, and
stays true on a past page where "This month" would not. "Through today"
states where the record stops and nothing about where it is going — it was
chosen over "so far", which reads as a report in progress. The day count
beside a month or year title is what keeps the three day-counts checkable
now that the window is not always 30. The em dash names a figure that does
not exist rather than inventing a zero; its spoken form says why. No
comparison between windows exists to describe: one window is on screen at a
time, and switching crossfades the digits rather than rolling them, so no
motion draws a direction between two windows.

**Why the year footnote went.** "N of 365 days … have something recorded"
beside a card whose unlogged line counts elapsed days would put two
denominators on one screen for the year in progress. The card's line is the
same reasoning (ADR-0006) over days that exist; the sentence about blank days
stays because at 11pt cells the legend's "Not logged" swatch needs the words.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## Addendum (2026-09-03): month and year share cards (ADR-0027)

| Where | Reads |
|---|---|
| Month card title (locale date format, no key) | "September 2026" |
| Year card title (the year as text, no key) | "2026" |
| Both cards, under the title, only while the period is in progress | "Through September 2" |
| Both cards, beside it (the in-app card's own count line) | "2 days" · "31 days" · "245 days" |
| Both cards, figures 1–3 (the in-app card's keys) | "12 / days with drinks" · "9 / days with none" · "38.5 / standard drinks total" (UK: "units total"; singular at a displayed 1) |
| Both cards, figure 4 | "3.2 / on days with drinks" |
| Both cards, figure 4 when no day has drinks | "—" |
| Both cards, under the figures, only when non-zero (the in-app sentence) | "11 days have nothing logged either way." |
| Month card, weekday header (locale symbols, no key) | "S M T W T F S" |
| Both cards, legend (the in-app keys, "Not logged" now included) | "No alcohol · 1–2 · 3–5 · 6+ · Not logged" |
| Both cards, wordmark (verbatim; the translatable key is retired) | "Tallyist" |
| Year view toolbar, share button accessibility label | "Share this year as an image" |
| Share sheet preview titles | "September 2026" / "2026" |
| Suggested filenames | "tallyist-2026-09.png" / "tallyist-2026.png" |
| Removed from the month card | "3.5 standard drinks a week" |
| Privacy policy, "Export and sharing" bullet, all three copies | "…the calendar can render a month or a year as an image." |
| Privacy policy footer date, all three copies | "Last updated September 3, 2026." |
| What's New (1.2), the export/share sentence | "Export your whole log as a CSV from Settings, and share any month or year as an image from the calendar — the grid and the same four figures the calendar shows: days with drinks, days with none, the total, and the average on days with drinks." |
| Reviewer notes (1.2), the CSV/share bullet | "The CSV export and the month and year share images are user-initiated, one-way exports of the user's own data through the system share sheet, with no identifiers in the files. Each image carries only the user's own calendar and the four figures the app already shows for that period, with unlogged days stated — no comparison to anyone, no goal, no score." |

**Reviewed against 1.4.3.** Each string is a number and a noun, or a
mechanism. "Through September 2" states where the record ends as a fact —
not "today", which is stale the moment the image is sent, and not "so far",
which implies a total still to come. "On days with drinks" replaces the
in-app "on days you drank" because the image is read by someone who is not
its subject; it reuses the first figure's own phrase so the reader sees
which count the average divides by. The unlogged sentence is required on an
image others read: two day-counts that do not sum to the period leave a
remainder a reader will take as alcohol-free. Nothing on either card grades
a number, compares it to anyone, or ends in an exclamation mark.

**Why "a week" went.** The figure was not on the in-app calendar, so a
reader could not check it; it divided by the whole month even on the 2nd;
and drinks-per-week is the unit consumption guidelines are quoted in, so it
invited the threshold comparison spec constraint 5 refuses.
## Addendum (2026-09-03): a Trends bar reports its own facts (ADR-0028)

| Where | Reads |
|---|---|
| Trends chart card, under the chart while nothing is selected | "Tip: tap or drag across the bars to see what each one holds" |
| Detail header, a day bar (system date format, no key) | "Sunday, September 6" — and "Today" beneath (existing key) when it is |
| Detail header, a week bar (system interval format, no key) | "Aug 30 – Sep 2, 2026" |
| Detail header, a month bar (ADR-0026's heading) | "August 2026" · "September 2026, through today" |
| Detail header, under a week or month title (the calendar card's count line) | "4 days" · "7 days" · "1 day" |
| Detail body, a day with drinks (the amount in the current unit) | "3.2 / standard drinks" · "1 / unit" |
| Detail body, a day recorded as no alcohol (existing key, the day sheet's) | "Recorded as no alcohol" |
| Under it, when the marker came from Health (existing key) | "From Apple Health" |
| Detail body, a day with nothing recorded (the legend's own word) | "Not logged" |
| Detail body, a week or month bar | the calendar card's four figures and its unlogged line, unchanged |
| Composition row names | "Beer" · "Wine" · "Spirit" · "Cocktail" (since ADR-0035) · "Other" (package names) · "No type" · "From Apple Health" |
| Composition row, count under a typed or untyped name | "1 drink" · "2 drinks" |
| Composition row, trailing amount (existing package phrase) | "2 standard drinks" · "1.75 units" |
| Clear button VoiceOver label; the chart's named action (existing key) | "Clear selection" |
| Chart VoiceOver value when nothing is selected | "No bar selected" |
| Chart VoiceOver value, a selected bar (composed from localized parts) | "Today, Sunday, September 6, 3.2 standard drinks" · "Aug 30 – Sep 2, 2026, 4 days, 1 standard drink" · "Tuesday, August 25, no alcohol" |
| Trends card, relabelled | "Days with no drinks logged" (was "Days with nothing logged") |
| What's New (1.2), appended to the Trends paragraph | "Tap a bar — or drag across the bars — to see what it holds: the day, week, or month, its total, what was logged by type, and for a week or month, days with drinks, days recorded as no alcohol, and days with nothing logged." |
| Reviewer notes (1.2), new bullet | "Tapping a bar on Trends shows the facts behind it — the period's dates, its total, and what was logged by type, from the user's own log; for a week or month, the same four figures the calendar's summary card shows, computed over the bar's own days by the same code. Nothing is compared to a target, to the average line, or to other people; nothing about the selection is stored; nothing leaves the device." |

**Reviewed against 1.4.3.** Every line is a count, an amount, or the name
of a period. The deliberate absence is anything relative to the average
line — no number, no "above" or "below", no arrow, no colour on either side
of it — any rank, and any adjective; "spike", "dip", "unusual", and
"insight" appear nowhere, each would characterise a bar. "No type" is
ADR-0023's own vocabulary and describes an absence without calling the
record incomplete. "Not logged" is the legend's word, so a blank bar and a
blank cell read the same; it is not "no drinks", because an unlogged day is
not a day without alcohol. The bucket figures reuse the calendar card's
reviewed copy unchanged, and the count line under a week or month title is
what keeps its three day-counts checkable.

**Why the Trends card was relabelled.** It counts every zero-total day,
markers included; once the block above it can say "Recorded as no alcohol"
for such a day, "Days with nothing logged" contradicted it on one screen.
The new label is literally what is counted.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.


## 1.3 — The year in review (ADR-0029)

| Where | Copy |
|---|---|
| Year view share menu, first item (the shipped year card) | "Share as a calendar" |
| Year view share menu, second item | "Share as a year in review" |
| Share sheet preview title for the review (the year as text) | "2025 in review" |
| Card chart caption, first phrase, per region | "Standard drinks by month" · "Units by month" |
| Card chart caption, second phrase, after a middle dot (the value as every drink figure prints); absent when the average is 0, since no line is drawn then | "the dashed line is your average, 41.7" |
| Card header, figures, unlogged sentence (existing keys, unchanged) | "2025" · "365 days" · "days with drinks" · "days with none" · "standard drinks total" · "on days with drinks" · "49 days have nothing logged either way." |
| Axis ticks and month initials (numbers and the calendar's own symbols, no key) | "0" · "34.5" · "69" · "J F M A M J J A S O N D" |
| Menu VoiceOver label (existing key) | "Share this year as an image" |
| What's New (1.3) and reviewer notes (1.3) | as in docs/app-store-listing.md |

**Reviewed against 1.4.3.** Every line is a count, a total, the name of a
period, or the name of a picture. "your average" is the Trends chart's own
register for the same line (ADR-0028: described as an average, never as a
target) and the only possessive on the card; the figure caption keeps
ADR-0027's "on days with drinks". Nothing names the tallest month, ranks a
month, or relates one bar to another or to the line — "above", "below",
"more", "less", "up", "down" appear nowhere. The menu items name what each
picture is, not what to do with it; no line invites the share. No
exclamation marks.

**House voice intact.** Factual, no celebration, no judgment.

## 1.3 — Reference cards: the window, the year, drinking days, weekdays (ADR-0030, ADR-0031, ADR-0032)

| Where | Copy |
|---|---|
| Trends population card, first line, twelve-month window (existing key, unchanged) | "Your average is about 4 standard drinks a week." |
| Trends population card, no drinks in the twelve-month window | "No drinks in the last 12 months." |
| Note, which span the average covers | "Your average covers your last 4 weeks." · "Your average covers your last 12 months, the span the survey asked about." |
| Trends population card, drinking days, the user's own | "You logged drinks on 9 of the last 28 days." · "You logged drinks on 96 of the last 364 days." |
| Trends population card, drinking days, the reference (a mean, whole days) | "US adults who drink average about 7 in 28." · "US adults who drink average about 88 in 364." |
| Trends population card, source line | "Sources: Alcohol Research Group, 2020 National Alcohol Survey · NIAAA, NESARC-III, 2012–13" |
| Note, the drinking-days figure | "Drinking days come from NESARC-III, 2012–13: a published mean among US adults who drank in the past year, scaled to the same number of days." |
| Year view comparison, first line (the year as text) | "In 2025, your average was about 4 standard drinks a week." · "In 2025, your average was about 1 unit a week." |
| Year view comparison, a year with no drinks | "No drinks logged in 2025." |
| Year view comparison, second line (existing key) | "That's lower than roughly 35% of US adults who drink." |
| Year view note, the span | "Your average covers all of 2025." |
| By weekday card, label | "By weekday" |
| By weekday row (the calendar's name, the package's amount phrase, and the day count) | "Friday · 4 standard drinks · 4 of 4 days" · "Monday · 0 standard drinks · 0 of 1 day" |
| By weekday card, the user's split on the paper's definition | "Friday to Sunday: 6 of 13 days with a drink." · "Monday to Thursday: 4 of 17 days." |
| By weekday card, the published rate | "Among US adults, 31 of every 100 Friday-to-Sunday days include a drink, and 24 of every 100 other days." |
| By weekday card, source line | "Source: Liang and Chikritzhs, 2015 (NHANES 2005–10)" |
| By weekday note | "A published rate from a national dietary survey of US adults, 2005 to 2010, drinkers and non-drinkers together: days with a drink of 10 grams of alcohol or more, per 100 person-days, with the weekend as the study defined it. Not data from other Tallyist users." |
| What's New (1.3) paragraph and reviewer notes (1.3) bullet | as in docs/app-store-listing.md |

**Reviewed against 1.4.3.** Every sentence is a count of days, an average,
a share of a population, or the name of a source with its year. "About"
marks every published figure as approximate; "lower than" and "more than"
are the only relations, and only against the distribution ADR-0018 already
admits. No sentence names a busiest day, ranks a weekday, calls a count
high or low, or relates the user's days to the published rate in words —
the two figures sit one above the other and the reader does the reading.
No threshold appears anywhere: the drinking-days figure is a mean, the
weekend figure a rate, and the heavy-episode rate the paper also reports
is not carried. Denominators are named in the notes (adults who drink;
adults who drank in the past year; all adults, drinkers and non-drinkers
together). No second-person imperative, no encouragement, no warning, no
exclamation marks.

**House voice intact.** Factual, no celebration, no judgment.

---

## 1.3 — The scrub readout moves into the chart card's header (ADR-0028 amendment)

| Where | Copy |
|---|---|
| Trends chart card header, nothing scrubbed — the range name (existing keys) | "Last 7 days" · "Last 30 days" · "Last 13 weeks" · "Last 12 months" |
| Header, average-line legend — the `RuleMark` annotation's own keys, moved out of the plot and joined to the line's value by a middle dot (existing keys, re-homed) | "Your average · 1.4" · "Your weekly average · 7.5" · "Your monthly average · 14.8" |
| Header, the range's own total and its second clause (the noun from the package, the count from the calendar card's count-bearing key) | "97" · "standard drinks · 42 days with drinks" · "1 unit · 1 day with drinks" |
| Header, discoverability line (one key for all four ranges, replacing the 1.2 line) | "Tip: drag across the bars to see what each one holds" |
| Header while scrubbing, the bar's title (system date formats, no key) | "Aug 9 – 15, 2026" · "Wednesday, September 2" · "September 2026, through today" |
| Header while scrubbing, the note beside the title — a bucket's day count, or "Today" on the day it is (existing keys; never suffixed "through today", which a month title already carries) | "7 days" · "4 days" · "1 day" · "Today" |
| Header while scrubbing, a bar with drinks (the amount in the current unit) | "7" · "standard drinks" · "1" · "standard drink" |
| Header while scrubbing, a day recorded as no alcohol; under it when Health's (existing keys) | "Recorded as no alcohol" · "From Apple Health" |
| Header while scrubbing, a day with nothing recorded (the legend's own word) | "Not logged" |
| Header while scrubbing, a day bar's entry count (existing keys) | "1 drink" · "3 drinks" |
| Header while scrubbing, a week or month bar — three of the calendar card's four figures, in its own captions, unchanged | "3 days with drinks" · "2.3 on days you drank" · "2 days with none" · "— on days you drank" |
| Header while scrubbing, spoken (composed from localized parts; carries the unlogged line the row has no room to print) | "Aug 9 – 15, 2026, 7 days, 7 standard drinks, 3 days with drinks, 2 days with none, 2 days have nothing logged either way." |
| Below the chart, a stepped selection (the shipped block, all existing keys) | unchanged from 1.2 |
| Reviewer notes (1.3), new bullet | as in docs/app-store-listing.md |
| Retired | "Tip: tap or drag across the bars to see what each one holds" |

**Reviewed against 1.4.3.** Every line is a count, a total, the name of a
period, or the name of a gesture. The average line's label left the plot and
became a legend, and it says exactly what it said inside the plot, with the
line's own value added beside the range's own: two independent figures, one
never subtracted from the other. It is not a delta, is never signed, and no
direction word appears — "above", "below", "more", "less", "up", "down" are
absent, as are "spike", "dip", "streak" and "record". Nothing ranks a bar or
characterises one. "Not logged" is the legend's word, so a blank bar and a
blank cell still read the same. The three compact facts reuse the calendar
card's captions unmodified rather than abbreviating them, so one figure never
carries two vocabularies on one screen. The tip line names the gesture and
invites nothing; it loses "tap" because on iOS 26 a tap does not select.

**Why "N none in a row" was not built.** The design's third scrub figure was a
longest run without a drink. `docs/tallyist-1.2-spec.md` stops on "A streak
counter or a longest-gap record", and ADR-0027 names a longest gap as a stop
condition: a run is a number that can be protected, which is the under-logging
incentive ADR-0006 exists to refuse. The slot takes ADR-0006's own second
figure, days with none, in the calendar card's words.

**What the 1.2 note now over-promises.** The 1.2 What's New says a *tap* on a
bar shows what was logged by type. On iOS 26 an instantaneous tap does not
select at all, and a touch selection ends when the finger lifts, so the type
breakdown is reached through the stepped (accessibility) selection rather than
a tap. 1.2 is submitted and frozen; the 1.3 reviewer note states the behaviour
as it is, and no 1.3 What's New line is added, because a reader who never saw
the old placement has nothing to be told.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

---

## 1.3 — The owner's review of the bar readout (ADR-0028's second amendment)

| Where | Copy |
|---|---|
| Scrub facts row — the prototype's own compact nouns, replacing the calendar card's full captions in this row only | "3 with drinks" · "2.3 on those days" · "2 with none" · "— on those days" |
| Scrub figure, a day recorded as no alcohol (new: the zero is printed, the words name which zero it is) | "0" · "standard drinks" · "Recorded as no alcohol" |
| …when the marker came from another app (existing key, now beside the zero rather than instead of it) | "Recorded as no alcohol · From Apple Health" |
| Scrub figure, a day with nothing recorded either way — unchanged, and deliberately still no numeral | "Not logged" |
| Retired from the screen | the 44pt ✕ and its "Clear selection" button label (the chart's named action keeps the phrase) |

**Reviewed against 1.4.3.** The three compact nouns are counts and a
prepositional phrase; none characterises a day. Printing "0 standard drinks" for
a day the user recorded as alcohol-free is factual — it is the true total of a
day they described — and it is paired with the words that say the day was
recorded, so it can never be read as the app assuming abstinence on a day it
knows nothing about. That is the distinction the owner drew: *"0 is the same as
alcohol free where the user made the decision not to have alcohol… vs. the user
not interacting with the app and it's unknown to us or not logged."* An unlogged
day still says only "Not logged". No superlative, no direction word, nothing
phrased against the average line, no exclamation marks.

**A bounded exception, recorded rather than assumed.** ADR-0026 requires one
vocabulary per figure across summarising surfaces. The scrub row now says "with
drinks" where the calendar card says "days with drinks". The register differs
because the geometry does — three facts on one line under a 28pt figure, read
while a finger is moving, where the full captions come to the whole content
width and wrap — and no surface shows both sets at once. The full captions
remain on the calendar card, the year view, and the block below the chart.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

---

## 1.3 — The longest run with none (ADR-0033)

| Where | Copy |
|---|---|
| Scrub readout, third fact — the design prototype's own, taking the slot the count of marked days held | "1 none in a row" · "0 none in a row" |
| Scrub readout, spoken (the displaced count is still spoken, so nothing is lost on that path) | "…, 4 days with drinks, 2 days with none, longest run of 1 day with none" |
| Trends summary card, label | "Longest run with none" |
| Trends summary card, value | "9 days" · "1 day" · "None recorded" |

**Reviewed against 1.4.3.** "Longest" names the statistic — it is a maximum —
and nothing else in the phrase evaluates it. Deliberately absent: "best",
"record", "streak", "personal best", "so far", any comparison with another
window, any reaction when the figure moves, and any current or ongoing run. It
never counts forward from today; an ever-growing "time since last drink" is
ADR-0017's rule 1 and stays refused. The figure does not celebrate when it rises
and says nothing when it falls; it sits in the same type as the counts beside
it.

**Why zero says "None recorded".** A bare 0 reads as a run of length nothing,
which invites the reader to think the app knows they drank every day. The figure
counts what was *recorded*, so its zero states the absence of records, not the
absence of abstinence. A user who never marks a day sees it permanently, and
that is the honest reading rather than a fault to paper over.

**Why it counts only marked days, in one sentence for the reviewer.** The
alternative — counting every day with no drinks logged — would mean the cheapest
way to grow the number is to stop using the app. This definition can only be
grown by recording more, which is the direction the app wants and the test
suite pins exhaustively.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

---

## 1.3 — The By weekday card becomes two tables (ADR-0032 amendment)

Seven new strings, all of them **labels for figures that already shipped**. No
figure is new, no denominator changed, and no sentence was reworded.

| Where | Copy |
|---|---|
| Column head over the amounts | the region's own plural, uppercased — "STANDARD DRINKS" / "UNITS" |
| Column head over the day counts | "Days with a drink" |
| Section label, second table | "Days with a drink" (the same key) |
| Column heads, second table | "Your log" · "US adults" |
| Row labels, second table | "Friday to Sunday" · "Monday to Thursday" |
| Ratio cell — the user's own | "5 of 13" · "18 of 37" |
| Ratio cell — the published rate | "31 of every 100" · "24 of every 100" |

**Reviewed against 1.4.3.** Every string is a noun phrase naming a column or a
span of days. Nothing evaluates, compares, ranks or reacts. Deliberately absent:
"most", "least", "highest", "biggest", "peak", "heaviest", any weekday named as
a maximum, any word placing the user's figure against the published one, and any
label that would make the two columns read as a score against a target. "Your
log" and "US adults" name *whose figure it is* — the columns are two facts side
by side, not a bracket the user falls inside.

**Why the reviewed sentences are still here.** The three prose lines this table
replaces visually — "Friday to Sunday: 20 of 39 days with a drink.",
"Monday to Thursday: 10 of 52 days.", "Among US adults, 31 of every 100
Friday-to-Sunday days include a drink, and 24 of every 100 other days." — are
now the comparison table's spoken label, and they are what the card prints at
accessibility sizes. A screen reader hears the sentences exactly as reviewed;
the table is a way of showing them, not a rewording. No reviewed string was
retired.

**Why alignment instead of a sentence.** ADR-0032 forbids the copy from naming a
busiest day. Two aligned numeric columns let the reader see the shape of their
own week without any string doing the comparing — the layout carries what the
words are not allowed to say, which is the inverse of finding 2 above, where a
picture said something the words had been careful not to. Checked in that light:
the columns encode no target and have no full state, the rows are in the
calendar's order rather than sorted by size, and no row is emphasised over
another.

**One typographic distinction, and it is factual.** The user's counts are
rounded numerals; the published rates are default SF. That says "you made this
one, a survey made that one" and nothing else — it is not emphasis, and neither
face reads as better.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

---

## Home v2 — Today's redesign (ADR-0034, 2026-09-06)

Six genuinely new strings, and a longer list of strings that were *not* written
because a reviewed sentence already said the thing.

| String | Where | Read |
|---|---|---|
| "Add specific" | Logged-today heading | The typed path. Factual, no verb aimed at the reader's habits. |
| "Tap to say what it was" | An untyped row's subtitle | An affordance, in the slot every other row uses for a fact. See the note below — this one is not free. |
| "Tap a drink to say what it was — left alone it counts as one standard drink." | Footer, when any row is untyped | States the consequence of doing nothing, which is the point: nothing is owed. |
| "Tap a drink to change what it was." | Footer, otherwise | Same shape, no untyped rows to explain. |
| "Add what it was" | An untyped row's VoiceOver hint | The spoken half of the subtitle above. Imperative because a hint is by convention the action, and the label still carries the fact ("no size or strength recorded") — so the hint adds the way in and nothing else. |
| "Logs one now" | Both plus-pill segments' VoiceOver hint | Load-bearing: the selected segment carries `.isSelected`, which on its own reads as picking a mode. Both segments write, and this is the sentence that says so. |

**Reused rather than written**: "counted as 1 drink" / "counted as %@ drinks"
are `DrinkRow`'s shipped Health-import wording (reviewed 2026-08, ADR-0014),
lifted out of the "time · …" sentence because Today's row prints the time in
its own column. Same words, one fewer interpolation.

**"Tap to say what it was" is the one that needed argument.** It sits where
every other row prints a fact, and it is adjacent in kind to "Missing size" and
"details needed" — both rejected earlier in this document as "a chore the app is
nagging about". Three things separate it. It is not a deficiency label: it names
an action the reader may take, not a state they are in. It appears only on rows
the reader created *by choosing not to answer*, so it cannot accuse them of an
omission they did not make deliberately. And the footer directly beneath it says
the row is complete as it stands. The underlying fact survives verbatim in the
accessibility label ("no size or strength recorded"), which is where a screen
reader gets it. If it reads as nagging in use, the one-line revert is to show
that fact visibly instead.

**"Add specific" collides mildly with "Add details"**, which is the swipe action
on the same screen for filling in an existing row. "Add" therefore means two
things a few points apart: create a described drink, and describe an existing
one. Recorded rather than resolved — the fallback name is the retiring "Log by
type", which is longer and reads like a mode.

### Strings deliberately not written

- **"Or tap + — one tap is one standard drink."** (the drawn zero-state
  caption). True only under `counterSeed == .standardDrink`; under the usual
  drink seed ＋ logs a beer. Replaced by `DayLogSheet`'s already-reviewed,
  seed-aware sentence — "Plus logs one standard drink, with no type — editable
  afterwards." — now shared by both surfaces as `CounterSeedCaption`, so the two
  cannot word the same rule differently.
- **"+ adds a beer · 16 oz · 5.4%"** (the drawn pill caption). Same sentence,
  same shared view. The drawing's version also welds an English article and
  English casing onto a package-localized noun.
- **"Standard"** (the drawn pill segment). The entity already has a name in the
  catalog — "Standard drink" in Settings, "One standard drink" in the package —
  and a third would be a third.
- **"Removed a drink"** (the drawn undo text for an untyped row). The shipped
  bar already reads "Removed one standard drink", because
  `DrinkType.unspecified.displayName` is a whole sentence. A new key to say
  strictly less.

### Retired

"Log by type — size and strength", "Log by drink type", "shown", "hidden",
"Another %@", "Another standard drink", "Log another %@, same size and
strength", "Log another standard drink". **"Record a standard drink instead"
stays live** — the day sheet still uses it.

The legend labels "1–2" / "3–5" are reused unchanged; "6+" becomes "6–9" and
"10+" is new, on the calendar, the year view, the share cards and Today's hero
legend at once, because all of them read `DayIntensity.legendKey`. En dashes,
matching the existing keys — an ASCII hyphen would mint a duplicate key for a
visually identical string.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

### Listing copy (2026-09-07)

The What's New (1.3) paragraph for Home v2, one sentence in it reworded on the
1.3 release review, and the sentence the same review added for ADR-0033's
figure — which belongs with "The longest run with none" above and is reviewed
here because the three landed in one pass.

| Where | Copy | Read |
|---|---|---|
| What's New (1.3), the Today paragraph | "The Today screen is rebuilt around the counter. The number now sits on the same colour scale the calendar uses, so a day reads the same on both, and a legend names the bands. The calendar's scale gains a step: the top band splits into 6–9 and 10+ instead of one open-ended 6+. Under the counter, a control shows which drink plus is repeating and logs a plain standard drink instead in one tap. Add specific opens the full drink sheet whenever you want it." | Feature statements only: what moved, what it now reads the same as, what one tap does. No invitation to log more, no word for what a band *means*, no exclamation marks. |
| The scale sentence, reworded | was "heavy days split into 6-9 and 10+ instead of one open-ended 6+"; now "the top band splits into 6–9 and 10+ instead of one open-ended 6+" | "Heavy" graded the day — the one evaluative word in the block, and the kind of verdict the legend itself never makes. The band is now named as a band, with the legend's own en dash; an ASCII hyphen would have printed a range the app itself never prints. |
| What's New (1.3), the longest-run sentence | "Trends also gains a card for the longest run of days recorded as no alcohol in the range shown; it counts only days marked that way, so a day with nothing logged does not extend it." | Names the figure by the statistic's own name and states its rule in the reader's terms — "marked" is the calendar's own verb ("Mark no drinks"). "Recorded", not "achieved"; no "streak", "best" or "so far"; the last clause says what not logging does, which is the fact the reviewer needs and the reader is owed. |

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.3 — The Add-specific sheet's primary action (ADR-0034 amendment, 2026-09-07)

No new string. One existing reviewed string moves off one path, and another
existing reviewed string takes it — which is a copy change even though no words
were written, because it changes what a button tells the reader it is about to
do.

**What was wrong.** `logButtonTitle` returned "Save details" for *any* untyped
draft. Today's "Add specific" opens on one, so the button said "Save details"
before the reader had given any detail — over a drink that is not on the record
yet, and whose button writes exactly what ＋ writes. The word named something
nobody had done.

| Path | Was | Now |
| --- | --- | --- |
| "Add specific", before a type is picked | "Save details" | **"Log drink"** |
| "Add specific", after a type is picked | "Log drink" | "Log drink" |
| Untyped row → "Tap to say what it was" | "Save details" | "Save details" |
| Health import → "Add details" (adoption) | "Save details" | "Save details" |
| Editing any typed entry | "Save changes" | "Save changes" |

**Why "Save details" is right where it stays.** ADR-0016 fixed it as adoption's
primary action, and ADR-0023 borrowed it for the untyped row on purpose: there is
nothing recorded to correct, only facts to add, and "Save changes" would imply
something was there to change. Both of those are rows that already exist. A new
drink is not, so it takes the verb the app already uses for writing one.

**A second thing this fixes.** The title used to change mid-sheet — "Save
details" until the first tap on a type, "Log drink" after — so the button
restated itself while the reader was still deciding. It is now fixed for the
whole presentation, the same discipline `asksType` applies to the picker above
it.

*2026-09-07, ruling B of the 1.3 release review:* the untyped-row path had the
same flip one row down — "Save details" until the first type tap, "Save
changes" after — so the title is now decided once per presentation (a stored
`let` in the sheet's initialiser) and "Save details" holds for the whole of
that path, as the table above already claimed. Same three literals, still
outside the catalogs.

**Reviewed against 1.4.3.** "Log drink" is factual and already in use on this
button; it sets no target, grades nothing, and reads the same for a first drink
and a tenth. Nothing here celebrates, judges, or counts up to anything.

**Not in any catalog, and knowingly so.** These three titles are
`ComponentsKit.ButtonVM.title` literals, which demand a `String` — the gap
`docs/localization-status.md` already records ("A few strings are still
unreachable"). The app catalog stays at 300 keys; this change adds and retires
none. All eight `SUButton(model: .primary(…))` titles in the app share that gap
and want one pass, not a one-off here.

## 1.3 — A fifth drink type, its pours, a beer size, and the glyph set (ADR-0035, ADR-0036, 2026-09-07)

New strings, and one existing string reworded. Every one is a name or a
measurement of the user's own record; none sets a target, grades, or counts
toward anything.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Cocktail" | The picker's fifth segment, the sheet header, Today and History row titles, the Trends composition row, the CSV `entry` column and Siri's reply ("Logged: Cocktail, 1.5oz, 40% ABV.") through the package's `displayName`; Siri's parameter list through the intent enum's own title, a second key held in the app and widget catalogs | A category name, like "Beer". No framing. |
| "1.5 oz spirit" · "2 oz spirit" · "3 oz spirit" | Cocktail's size pills | Sizes, stated as sizes, with the noun that says what is measured (ADR-0035: a cocktail is its spirit). Not in any catalog — `DrinkSizeOption.label` is verbatim, the standing size-axis deferral. |
| "Ounces of spirit" · "oz spirit" | Cocktail's Custom field placeholder and unit | The same noun at the one place the glass-size trap opens; every other type keeps "Ounces" / "oz". Two new app keys. |
| "40 oz bottle" | Beer's third size pill | A retail size, named the way the can and the pint are. At beer's default 5% it is 3.33 standard drinks in one tap — a correct figure for one physical bottle, stated nowhere as anything but a size; the row reads "40oz · 5%" like any other. Verbatim, like the other pills. |
| "Plus logs a cocktail, 1.5oz at 40% — editable afterwards." | `CounterSeedCaption`, when the day is following a cocktail | The existing sentence over the new name; `.other` is still the one type worded "a drink". |
| Export footnote (reworded) | Settings → Export | Gains "— for a cocktail they are the spirit poured and its strength" so the file's columns are described truthfully for the type whose size is a pour, not a glass. Factual; the file is the one surface read across a desk from someone else (ADR-0015). |
| "Drink" (existing key, new use) | VoiceOver label of the type picker's container | The section's own word; the section label is now a heading so the two read as heading and control, not an echo. |

**Not copy, but seen by a reader:** the eight drink glyphs (ADR-0036) replace SF
Symbols on every surface that names a type. They are marks, not messages — a
vessel per type, a drop for the untyped drink, a heart for Health, an outlined
ring-and-check for a day recorded as no alcohol — and they carry no colour of
their own, so nothing about them reads as a verdict (invariant 10 untouched).
Every glyph beside text is decorative to VoiceOver; the text is the label.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.3 — The cocktail is measured as the whole drink (ADR-0037, 2026-09-08)

The owner's review of the shipped type control: the cocktail's sizes should
"better represent a mixed drink rather than a shot of a spirit". Three pill
labels change, one placeholder replaces another, one footnote returns to its
reviewed wording, and every sentence that prints a cocktail's figures prints
different numbers. None of it sets a target, grades, or counts toward
anything.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "3 oz" · "4 oz" · "6 oz" | Cocktail's size pills, replacing "1.5 oz spirit" · "2 oz spirit" · "3 oz spirit" | Sizes, stated as sizes — the three the owner named — in the same "N oz" shape as every other pill and with no vessel noun, since no one vessel fits a mixed drink. Verbatim `String`s outside every catalog, the standing size-axis deferral. |
| "Ounces in the glass" | Cocktail's Custom field placeholder, replacing "Ounces of spirit" | Says what the number is, at the one place a reader might type the pour instead (the trap ADR-0037 accepts). Factual; no instruction beyond the field's own. One new app key; "oz spirit" retires with it and the unit is the shared "oz". |
| Export footnote (restored) | Settings → Export | Returns to its 2026-09-02 wording, reviewed above. The clause ADR-0035 added ("— for a cocktail they are the spirit poured and its strength") described a model that no longer exists; a cocktail's two columns are now the same shape as every other typed drink's. |
| "Plus logs a cocktail, 4oz at 15% — editable afterwards." | `CounterSeedCaption`, when the day is following a cocktail | The existing sentence over the new figures. |
| "Logged: Cocktail, 4oz, 15% ABV." · "Cocktail · 4oz · 15%" | Siri's reply and the row detail, at the defaults | The same templates over the whole drink's facts — a drink, not a shot. |

**Reviewed against 1.4.3.** The 15% is a default the user can move, like
beer's 5% and wine's 12%, and the sheet shows the estimate change as they do.
Nothing here celebrates, judges, or compares to a threshold. The under-count
the model admits — a pour typed into Custom — is a measurement question,
recorded in ADR-0037; the placeholder is the copy that answers it.

## 1.3 — The comparisons are the reader's to show, and the survey's column (ADR-0038, ADR-0039, 2026-09-08)

New strings for Settings → Comparisons and the population sentences that now
name their column. Every one states what a control does or where a figure
came from; none recommends a setting, and none says anything about the
reader.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Comparisons" | The Settings section title | A noun naming what the section holds. |
| "Weekly average" · "Drinking days" · "Weekend and weekdays" | The three switch titles | Each names the comparison it shows, in the words the cards already use. No "show me", no "see how you compare". |
| "Alcohol Research Group, 2020 National Alcohol Survey" · "NIAAA, NESARC-III, 2012–13" · "Liang and Chikritzhs, 2015 (NHANES 2005–10)" | The switch captions | The sources, as the cards' own source lines print them: a figure is never shown without saying where it came from, and that holds for the switch that shows it. |
| "Published US statistics your own figures are shown beside, each bundled with its source and year — never data from other Tallyist users, and nothing about your log leaves this device. The survey behind the weekly average prints its table for all adults, for men and for women; Compare with picks the column your average is placed against. It is a choice of reference, not a question about you, and it stays on this device. The other two figures are published for all adults only." | The section footnote while the weekly average is shown | Facts about the sources and the control. "Not a question about you" states what the picker is not, which is the one thing a reader might otherwise assume. Nothing here says which column to choose. |
| "Published US statistics your own figures are shown beside, each bundled with its source and year — never data from other Tallyist users, and nothing about your log leaves this device. A comparison that is off no longer appears on Trends or the year view." | The section footnote while the weekly average is off | The same first sentence; the second states the effect of a switch, not a reason to flip it. |
| "Compare with" | The picker's title and its spoken label | Names the control's question — which reference — and nothing about the reader. |
| "All adults" · "Men" · "Women" | The picker's segments | The survey's own column names. The default segment is the whole table; no segment exists for a column the survey does not print (ADR-0039). |
| "That's lower than roughly N% of US men who drink." · "That's more than roughly N% of US men who drink." · the same pair for "US women" | The population card and the year comparison, when a column is chosen | The shipped sentence with the column named in the source's own word. "Lower than", never "better than"; no congratulation, no warning, either direction, whichever column — the 1.2 spec's rule unchanged. |
| The note's first paragraph, "…among US men, recalculated to cover only the 75% who reported drinking…" and the same for "US women … 69%" | The source note under the card, when a column is chosen | The shipped note with the column and its own abstainer share; the number is read from the bundled file, so the sentence cannot state a figure the table does not. |
| "Source: NIAAA, NESARC-III, 2012–13" | The card's source line when only the drinking days are shown | The source, alone, because it is the only one on screen. |

**Not copy, but seen by a reader:** the Week range's By weekday card no
longer carries the comparison table (ADR-0032 amendment) and prints nothing
in its place — silence below a floor, the population card's own precedent,
rather than a sentence saying the range is too short, which would read as
the app withholding.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.3 — The empty day says less (ADR-0034 amendment, 2026-09-08)

The owner's review of Today: the caption under "Record no alcohol today" and
the marked state's "Remove that record" link are gone from the home screen, and
one sentence replaces the link. The drink sheet and the day sheet keep their
microcopy.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Tap the plus sign to change that." | Today, under "Recorded as no alcohol today", for a marker the user set (a Health-mirrored marker still reads "From Apple Health") | The owner's wording. An instruction about a control, not about drinking: it says how to change the record, sets no target, grades nothing, and does not celebrate the marker. One new app key. |
| "Plus logs one standard drink, with no type — editable afterwards." and its seed variants | *Removed from* Today's empty day. Still shown by the pill on Today once a described drink exists, and by the day sheet, through the same `CounterSeedCaption` | No copy change — the sentence is unchanged where it still appears, and the key stays in the catalog. |
| "Remove that record" | *Removed from* Today's marked state. Still the day sheet's control | No copy change; the key stays in the catalog. |

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.3 — The tab bar (ADR-0040, 2026-09-08)

The owner's design moves the four toolbar buttons off Today into a five-tab
bar with a word under each glyph, makes Settings a page, and gives the
calendar's year button its word. One string is new; four existing keys become
visible where they were only spoken, and Today's title names its tab; two
controls retire.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Year" | The calendar's toolbar, beside a calendar glyph, opening the year view | A noun naming the destination, the owner's own word. No instruction, no figure. One new app key; "Year view", the icon-only button's spoken label, retires with the icon-only button. |
| "Today" · "Calendar" · "Trends" · "History" · "Settings" | The five tab titles, with their glyphs | The screens' existing titles, already reviewed as navigation titles — four of them also as the toolbar buttons' spoken labels; now visible in the bar. Nouns; no key added. |
| "Done" | *Removed from* Settings, which is a tab and not a sheet | No copy change; the key stays in the catalog through the day sheet. |

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.3 — The comparisons are named on Trends (ADR-0038 amendment, 2026-09-10)

The owner's review: the three comparisons had titles and switches in Settings
and none on Trends. Trends now carries a `COMPARISONS` heading with one titled
card per switch. **No string is new** — all four words were already reviewed
above, as the Settings section title and its three switch titles, and they are
reused verbatim so a reader meets the same word in both places. One string
retires.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Comparisons" | *Now also* the section heading over the three cards at the bottom of Trends, having been the Settings section title | A noun naming what the section holds — the same review as its first use. It heads only cards that are on screen: with every comparison off, the heading is not rendered either. It names three published statistics, never the reader's own weekday rows, which sit outside it. |
| "Weekly average" · "Drinking days" · "Weekend and weekdays" | *Now also* the three card titles on Trends, in the switches' order; "Weekly average" also titles the year view's comparison card | Each names the comparison it titles, in the words its switch already used. A title, not a claim: none says how the figure turned out, none ranks the three, and their order is fixed — ADR-0038 refuses ordering by what the numbers say. |
| "By weekday" | The weekday card's title, unchanged in wording; now sentence case rather than uppercase | No copy change; case and weight only. The card holds one table since the weekend comparison moved out, so it takes the shared sentence-case `CardTitle` (footnote regular) rather than the uppercase-tracked label it used to carry, which retired with the split. |
| "Days with a drink" | Kept above the weekend comparison table as a caption, having been that block's section label; still the weekday table's third column head | No copy change, and the key stays in the catalog through both uses. It says what "6 of 13" and "31 of every 100" count, which the column heads "Your log" and "US adults" do not. Shown only in the table form — the stacked sentences say it themselves — and hidden from VoiceOver, which hears it in the table's spoken sentences. |
| "Source: Alcohol Research Group, 2020 National Alcohol Survey" · "Source: NIAAA, NESARC-III, 2012–13" · "Source: Liang and Chikritzhs, 2015 (NHANES 2005–10)" | One under each card, replacing the joined line | The rule is unchanged — a published figure is never shown without saying where it came from — and each line now names exactly the one body of work behind the card it sits under, matching that switch's caption word for word. |
| "Sources: Alcohol Research Group, 2020 National Alcohol Survey · NIAAA, NESARC-III, 2012–13" | *Retired.* It was the combined card's source line when both comparisons shared one card | Its wording was a function of which switches were on. With one source per card there is nothing left for it to say. One app key removed (323 → 322). |

**Not copy, but seen by a reader:** the weekend comparison moved out of the By
weekday card into its own titled card under the heading, so a reader's
Friday-to-Sunday split no longer sits directly beneath the seven rows it comes
from. Nothing is reworded, added or ranked by the move.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.3 — The weekend card is titled by its measure (ADR-0032 amendment, 2026-09-10)

The owner's review: "Weekend and weekdays" over the "Days with a drink" head
read as one long title, and the rows already name the split. **No string is
new**; one reviewed string moves up, one leaves the card and stays in Settings.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Days with a drink" | *Now* the weekend comparison card's title, having been the `.caption` head over its table; still the weekday table's third column head | No copy change. A noun phrase naming what the two rows count; no claim, no rank, no verdict. It stands alone now, so the card says what it holds in one line and the rows say which days. |
| "Weekend and weekdays" | *No longer* the card's title; still the Settings switch that shows the card | No copy change. The switch names the split a reader can turn off; the card names the measure. |

**Not copy, but seen by a reader:** the two rows and the published rate are set
at the weekday table's own sizes (subheadline labels, footnote rate), so the
two tables read as one instrument. Nothing is reworded.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — The watch's counter (ADR-0042, ADR-0043, ADR-0045, 2026-09-14)

The Apple Watch companion app's home surface: today's count in the day's
band, ＋, −, the unit word, the region's figure, the four bands named, and a
hint slot that carries a two-second toast. Most of what it says is the phone's
Today counter reused word for word — the watch catalog gets its own copy of
each key, and every reused string is listed so the reuse is checkable. **Four
strings are new.** One string the design named ("Hold ＋ to say what it was")
is not shown until Phase 4 builds the picker it points at, and is reviewed
there.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Tap again to show the count" | The hint slot for about two seconds after a tap on the tile hides the numeral (ADR-0045) | Says how to reverse what the tap just did, and nothing about why one might hide a count. Names the count as a count. No judgment about the number withheld. |
| "Remove that drink on the phone" | The hint slot for about two seconds after a touch on the dimmed − when today's newest entry is one the watch may not remove — a Health-owned or Health-mirrored entry (ADR-0043) | Names the one place the removal can happen and nothing else. "That drink" points at the entry the − would have taken, not at the reader. States a limit of the wrist plainly rather than hiding the control, and does not call the entry a mistake. |
| "Region not set yet" | The ≈ line's slot, on a day with drinks, until the phone has sent its settings for the first time (ADR-0041) | Reports a fact about the setting, not about the reader. Replaces a US figure that would otherwise print as if chosen. "Yet" says the phone will send it; it does not tell the reader to do anything. |
| "Not saved" | The hint slot for about two seconds when a write fails — a ＋ or a no-alcohol record the store refused | The shortest honest statement that the tap did not land, so a failed log is not mistaken for a logged one. No apology, no instruction, no exclamation mark: the storage strip below already covers the one case house voice permits one. |
| "drinks today" · "drink today" | The unit word under the tile; singular from the count | Reused verbatim from Today. |
| "≈ %@" (the region's figure through `StandardDrink.liveEstimate`) | The line under the unit word | Reused verbatim; the same function the phone and the medium widget read. |
| "1–2" · "3–5" · "6–9" · "10+" | The four legend labels under the counter, hidden with the numeral | Reused verbatim from the calendar's legend (ADR-0034), now from a `Shared/` file so the two cannot drift. "Not logged" and "No alcohol" travel with them into the catalog and are not drawn on the wrist. |
| "Record no alcohol today" | The empty day's button, in the ≈ line's place (the owner's decision on the design's first question) | Reused verbatim from Today. |
| "Recorded as no alcohol today" · "Tap the plus sign to change that." · "From Apple Health" | The marked day's two lines | Reused verbatim from Today (ADR-0034 amendment, ADR-0025). |
| "Not saving — storage unavailable" | The strip at the bottom of the counter while the store is in memory (ADR-0004) | Reused verbatim from Settings. The one exception house voice grants stays unexercised: the phone's wording carries no exclamation mark, and neither does this copy of it. |
| "Drinks today" | The counter's VoiceOver label; the value is the count | Reused verbatim from `CountStepper`. |

**Not copy, but felt:** a logged drink is acknowledged by a haptic and nothing
on screen — `.click` for a touch, a distinct `.directionUp` for a Double Tap
so an unintended pinch announces itself, `.failure` for a refusal, never
`.success`, which reads as praise for the act (invariant 8).

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — The watch's type picker (ADR-0042, 2026-09-14)

Phase 4 of the watch plan: a hold on ＋ opens the one screen beyond the
counter, five tiles naming the drink types, and a tap logs that type at its
defaults and returns. **One string is new**, the hint the design named and
Phase 3 held back until the picker it points at existed. The five type names
are the core package's own reviewed words, drawn verbatim.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Hold ＋ to say what it was" | The counter's hint slot, whenever no toast is showing | Names the gesture and what it leads to, in the counter's own voice ("Tap to say what it was" is the phone's row hint, ADR-0034): "what it was" asks for a fact about the drink, not a reason for it. Tertiary ink at 10pt — an aside, not an instruction. No judgment, no exclamation mark. |
| "Beer" · "Wine" · "Spirit" · "Cocktail" · "Other" | The five tiles, each under its glyph; also each tile's VoiceOver label | Reused verbatim from the core package's `DrinkType.displayName`, the same words the phone's type control shows (ADR-0035, ADR-0037). `Text(verbatim:)`, so no second copy of the keys. |

**Not copy, but seen by a reader:** the picker has no title of its own — the
tiles say what it is — and the system's back chevron is the only chrome.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — The watch's session dots (ADR-0044, 2026-09-14)

Phase 5 of the watch plan: while a sitting is active and the watch's own
switch is on, the counter's bottom slot shows one dot per drink in the session
and a line with the count and the time since the first drink. **No string is
new.** The switch is the phone's own words, the spoken sentence is the phone
card's own, and the line itself is two numbers and a dot.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Show session pace" | The switch at the bottom of the counter's scroll, off by default | Reused verbatim from Settings (ADR-0017). Names what the switch shows, not why a reader would want it. |
| "%@ drink this session" · "%@ drinks this session" | The row's VoiceOver label; singular from the displayed digits | Reused verbatim from the phone's session card (ADR-0017). A count, flat, of the current sitting only. |
| `5 · 1h 12m` | The line under the dots | Not copy: the count and the elapsed time from the system's own formatter, joined by a middle dot. The count is the user's figure in rounded semibold; the time is the clock's in default SF. No word that could carry a judgment. |

**Not copy, but seen by a reader:** the dots are shaded by the same ramp as
the calendar from the 3–5 band up and ringed below it; hidden or under
Always-On the row is eight rings whatever the count, and the line is gone. Nothing pulses, nothing is red, and nothing appears when the
sitting ends — the row stops existing (ADR-0017's rules, unchanged).

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — The watch's complications (ADR-0046, 2026-09-14)

Phase 6 of the watch plan: four complication families showing today's count
in the day's band, the sitting as dots on the rectangular card, and a ＋ there
that logs one drink. The complication is named by the home-screen widget's
own two strings. **Two strings are new** — the unit nouns the circular disc
has room for; everything else is reused.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "drinks" · "drink" | Under the count in the circular family, 9pt in the band's ink at full strength; the plural alone while redacted | The bare noun, singular from the count. The disc is too small for "drinks today", and the face is today's by construction. A count of things, not a claim about them. |
| "Tallyist" · "See today's count and log a drink in one tap." | The complication's display name and description in the face and Smart Stack pickers | Verbatim the home-screen widget's two strings. The name was reviewed for 1.0; the description's earlier review row read "today's total", and the widget's code has said "count" since the counter became count-first (ADR-0034) without a row of its own — so this is the first review of the shipped wording. It states what the widget shows and what its one control does; the one-tap log is the rectangular card's, and the other three families show the count alone. |
| "drinks today" · "drink today" | The rectangular card's unit word and the corner family's curved label; the plural alone while redacted or while the store cannot be opened, on every family that uses it | Reused verbatim from Today and the widget. The plural under redaction is deliberate: a singular noun beneath a glyph is a count of one. |
| "%lld drinks today" · "%lld drink today" | The inline family's line, and the spoken label of the circular, corner and rectangular families | Reused verbatim from the home-screen widget's spoken label (ADR-0011). Whole keys carrying the count. The corner's curved label does not carry the count, which would print past redaction. |
| "Recorded as no alcohol today" | Every family on a day recorded as no alcohol: the inline line, the corner's curved label, the rectangular card's words, and the spoken label of the disc families, beside the alcohol-free glyph | Reused verbatim from Today (ADR-0034 amendment). States the record, awards nothing. |
| "Log one drink" | The rectangular ＋'s VoiceOver label | Reused verbatim from the home-screen widget. |

**Not copy, but seen by a reader:** off the wrist every family redacts to the
drop glyph and the plural words with the figure gone, never a blank; the
sitting's dots go to eight rings; a store that cannot be opened shows the
same form with no ＋. Nothing on a face accumulates: the dots leave when the
sitting ends, and the count resets at midnight.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — The owner's device pass of the watch (2026-09-15)

Three edits after an evening on real hardware. **No string is new**, one is
reused from a surface that already carries it, and two retire.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Beer" · "Wine" · "Spirit" · "Cocktail" · "Other" | *Now also* the counter's hint slot for about two seconds after a pick from the type picker, naming what was just logged | Reused verbatim from the core package's `DrinkType.displayName` — the same words the picker's own tiles, the phone's rows and Siri already use, drawn through `Text(verbatim:)` so no second key exists. A noun naming the type, with no count and no verdict: it says what was saved, not how much or how it compares. The owner asked for "1 standard beer"; the count goes because one pick is one drink and the numeral above already says so, and "standard" goes because it would be true only under a US lens (invariant 3). |
| "drinks" · "drink" | *Retired* from the circular complication, which showed the bare noun under its count | The owner removed it on the device: a 50pt disc reading "1 drink" is a sentence where a glance wants a number. The noun survives everywhere it was already said — the corner's curve, the card, the inline line, and what every family speaks to VoiceOver — so nothing a reader needs is lost. Two keys leave the complication's catalog, 37 → 35. |
| "Show session pace" | Unchanged in wording; now shown only on a day with a drink logged, or once the switch is on | No copy change. A control that governs a row which cannot exist on a dry day should not be on a dry day's screen — and this app does not put a session surface in front of someone who is not having one. |

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — The app stops claiming a sync it has not seen (2026-09-15)

The owner's phone and watch drifted apart on cellular for an evening while
Settings said "Syncing with iCloud". That row was printed from
`CKAccountStatus` alone, which only means *signed in* — `CloudKitStatusProbe`
says so in its own comment. The app now records what
`NSPersistentCloudKitContainer` actually did, and the strong claim is made
only where data has moved. **Two strings are new**; the existing pair is
unchanged and now earned.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Signed in to iCloud" | Settings → iCloud, when an account is available but nothing has synced on this device yet | States what is known and stops there. It is not a warning and not a failure: an account is signed in, and no transfer has been seen. The plain `icloud` glyph replaces the tick for the same reason — a tick is the claim in glyph form. |
| "Your log is on this device. Nothing has synced yet — iCloud will keep trying on its own." | The footnote under that row | Two facts and no instruction: where the log is, and that the retry is the system's, not the reader's. It deliberately does not tell them to check Wi-Fi or a setting — the app does not know which of several device settings is in play, and guessing would send a reader to the wrong place. |
| "Syncing with iCloud" · "Your log follows your iCloud account across your devices." | Unchanged wording; now shown only once an import or export has actually completed on this device | No copy change, and the sentence is true for the first time: it was previously printed on the strength of an account existing. |
| "Last synced" · "Last sync failure" | Two rows in the Diagnostics section, test builds only | Field labels, not sentences. They name the third question the app never asked — not what the store was opened with, not whether an account exists, but whether anything moved. |

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — Today and the watch counter stop drawing a read they did not make (2026-09-16)

When the store cannot be read, Today's hero and the watch counter used to draw
a confident 0 — the claim that nothing was logged, which is the one thing a
failed read does not know. They now draw the unavailable state the home-screen
widget and the complication already draw (the drop glyph and "drinks today",
no figure, no controls), with one sentence under it. **One string is new**;
the other is reused.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Today's drinks couldn't be read." | Under the glyph on Today and on the watch counter, while today's read has failed | A fact about what happened, in the past tense, and nothing past it: no apology, no alarm, no instruction and no promise. It does not say the drinks are lost (they may not be), does not say "try again" (the app cannot say when that would work), and does not blame the device or the reader. It names *today's drinks* rather than "your data" because today is the only thing these screens read. No exclamation mark — this is not the storage-failure warning, which remains the one exception: that one says nothing is being saved, while this one says a read failed. |
| "drinks today" | The unit word under the glyph, always plural | Reused verbatim from the same place on both screens and from the widget's unavailable state. Plural because no count is known; a singular noun under a glyph would read as a count of one. |

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — The rest of the app stops drawing a log it did not read, and a save that fails says so (2026-09-16)

Calendar, the year view, History and Trends folded the whole log from queries
that hand back no rows when their first fetch fails, so a store that could not
be read drew as a calendar of blank days, "Nothing logged yet" and a week of
zeros. They now draw the glyph and one sentence in place of their content. And
the drink sheet, which closed as if a drink had been logged when its save
failed, stays open and says it was not saved. **One string is new**; the other
is reused.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Your log couldn't be read." | Calendar, the year view, History and Trends, in place of their content, while the log's read has failed | Today's sentence, widened to what these screens read: they fold the whole log, not today's drinks, so "Today's drinks" would be false on them. A fact in the past tense and nothing past it — no apology, no alarm, no instruction, no promise, and no claim that anything is lost. "Your log" is the app's existing name for the record ("Your log follows your iCloud account across your devices"). No exclamation mark. |
| "Not saved" | The drink sheet, above its button, after a press that wrote nothing; also spoken as a VoiceOver announcement | Reused verbatim from the watch, where it is the same event (reviewed under 1.4 with the counter). It states the outcome of the reader's own press and stops: the sheet stays open over their draft and the button is still there, so no instruction is needed, and none is given. It does not say why — the app knows only that a save failed, and a guess would send a reader to the wrong place. |

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — Apple Health beside the log: resting heart rate (ADR-0050, ADR-0051, 2026-09-21)

The first figure the app shows that is not a quantity of alcohol: two averages
of the reader's own resting heart rate, over the nights they logged drinks and
over the nights they recorded as no alcohol, in one card at the bottom of
Trends, behind a switch that is off by default and a one-time offer. The plan
(`docs/tallyist-health-pairing-plan.md`, "Copy") adds two rules on top of house
voice for this batch — **no comparative adjective, ever** (not worse, better,
lower, higher, improved), and **name the source and the span in the UI** — and
asks for a second pass, "because the failure mode is a sentence that reads
neutral in isolation and judgmental beside a number". The first pass is the
table; the second follows it. **Every string is new** except two reused
keys: "From Apple Health", the provenance line on imports and markers, now
also a section heading; and "Drinks", the day sheet's section label, now a
column head. "Resting heart rate" is one new key shared by the card and the
switch. The batch also covers one string a reused part brought to the card
unreviewed — the shared source line's VoiceOver hint — which the review
caught and the card now replaces.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "From Apple Health" | The section heading over the card and the offer, on Trends | Names the source, the plan's second rule, and nothing else: not "Your body", not "Health insights". It is the same heading whether the card or the offer sits under it, so the heading never promises a figure. |
| "Your averages" | The card's title, and the offer's | The owner's own title (design README, decision 3), replacing "The night after", which implied a sequence and so sat one step from "the effect of". It names what the figures are — averages, the reader's — and claims no order between them. |
| "Drinks" · "No drinks" | The two column heads, uppercased by the table | The owner's short heads (README, decision 2). Two nouns and a negation; neither carries a direction, and the source note and the spoken sentence carry the long definitions the heads stand for. |
| "Resting heart rate" | The row's name on the card; the switch's title in Settings; the first words of the spoken row | The metric's own name, as the Health app prints it. Shared between the surfaces so a reader meets one word in both places. |
| "36 and 48 nights" (`%@ and %@ nights`) | Under the row's name, the two numerals a step darker | The counts that let a reader weigh the two averages, which is the honest alternative to the app weighing them. Two numbers and a noun; no "only", no "just". The count is never below fourteen, so the noun is always the plural. |
| "bpm" | Beside each figure | The unit the Health app uses. The figure is a whole number, as Health shows it; no decimal that would claim a precision the average does not have. |
| "From Apple Health, last 7 days" · "…last 30 days" · "…last 13 weeks" · "…last 12 months" | The source line under the row, one key per range | The plan's second rule in the population reference's form: source and span, stated as a fact about the figure. The span is the range's own name. |
| "Two averages of your own Health data over the nights counted here, read from Apple Health on this device. Drinks means nights you logged drinks. No drinks means nights you recorded as no alcohol; a night with nothing logged is in neither column. A night without a reading is not counted. Tallyist keeps none of it." | The source disclosure, open | Five sentences that define the card and stop. The two middle ones carry the whole definition of the columns now that the heads are short, and they are written to the domain exactly (ADR-0048): "recorded as no alcohol", never "every other night", because a night with nothing logged is in neither column — the README's own draft said "every other night" and asked to be rewritten to match. "Read … on this device" is the claim this document's Finding 1 refused for the *log*, which mirrors to iCloud; it is true here, because nothing this feature reads is written anywhere (ADR-0049), and the sentence after it says so. No adjective anywhere. |
| "On nights you logged drinks, 62 beats per minute, over 36 nights." · "On nights recorded as no alcohol, 58 beats per minute, over 48 nights." | The card at `.xLarge` and above, where the table folds to sentences; and, joined with the row's name, what VoiceOver speaks for the row | The long phrases the short heads stand for. "On nights you logged drinks", never "because you drank" (the plan's rule 2); "over" is the span of the count, not a comparison. Read one after the other they still carry no word that relates them — the second pass below reads them beside their numbers. |
| "36 nights with drinks logged and 48 recorded as no alcohol, last 13 weeks" (one key per range) | The offer's caption, the only real numbers on it | The reader's own counts, from the log alone, and the span. "Recorded as no alcohol" rather than the README's "without", for the source note's reason. |
| "Apple Watch records this every day. Tallyist can show it here, beside your log. It is read from Apple Health on this device and never stored." | The offer's body; its VoiceOver label | Three facts: who records the figure, what the app would do with it, what it does not do. "Beside your log" is the whole claim — adjacency, not analysis. "Apple Watch", not "your watch": the offer is shown on the strength of the log alone, and a reader without a watch is a reader too. Singular ("this", "it"), because one metric ships; the README's plural is for the phase that has more than one. |
| "Show this on Trends" | The offer's primary button | A verb phrase that says exactly what the tap does and where. Not "Enable", not "Connect Health", not "See how drinking affects you" — the last of which is the sentence this feature exists not to say. |
| "Not now" | The offer's text button | The design's own wording, and a new key (the app's one earlier decline is onboarding's "I'll decide later", which promises a later question; this one must not). It is final — nothing asks again — and the button does not say so, because "Not now" is what a reader taps and a reader who wants the figure later has the switch. |
| "Explains these figures" | The VoiceOver hint on the card's source line | The shared `SourceDisclosure` says "Explains this comparison" by default, and the review found it spoken on this card — the one word ADR-0050's title exists to refuse. The card now passes its own hint: what the line opens is an explanation of two figures, and the sentence says no more than that. |
| "Apple Health on Trends" | The Settings section's title | Where the figure appears and where it comes from; the section sits directly after Comparisons, which it resembles, and is named so the two are not confused. |
| "One figure a day, from your watch" | The switch's caption | The README's own caption: what the metric is and where it comes from. Here "your watch" is right — a reader on this screen has chosen to look. |
| "This switch puts one figure from Apple Health beside your log on Trends. Read on this device, never stored, never sent." | The section's footnote | The README's footnote with "Each" made "This" — one switch ships, and "each" over one switch reads as a promise of more — and its third sentence, about wearing the watch to bed, left out until the phase that ships a metric it is true of (the README names that sentence as the one place the app may say it). "On this device", not "on this iPhone": the app runs on iPad. Three claims, each checkable against the code (ADR-0049). |
| "Last Health read" · "none yet" | A Diagnostics row, test builds only | A field label and its empty value. The row carries the metric's name, a day count and a duration — never a value — so this is the one line the pairing writes, and it says what it is. |

**Second pass — each sentence beside its number.** The plan's failure mode is
copy that is neutral alone and a verdict next to a figure, so this pass reads
the card as it renders, with the seeded 62 and 58 in it.

- *"Your averages" over "62 bpm" and "58 bpm"*: the title says what the two
  are and does not say which is which kind. The heads under it are the nouns
  "Drinks" and "No drinks"; a reader who knows that a lower resting heart rate
  is generally the better one supplies that themselves. The app does not
  supply it: no colour, no bold on one figure, no arrow, no sign — the plan's
  rule 1, held by the layout rather than by the words.
- *"36 and 48 nights"* under the name: this is the line most likely to be read
  as a caveat ("only 36"), and it is not worded as one. It states the two
  counts the averages are over, in the same voice as "of 51" in the weekday
  table.
- *The spoken row*: "Resting heart rate. On nights you logged drinks, 62 beats
  per minute, over 36 nights. On nights recorded as no alcohol, 58 beats per
  minute, over 48 nights." Two sentences of the same shape, and the shape is
  what keeps them level — no "but", no "compared with", no "while". A screen
  reader hears two facts in the order the columns sit.
- *The source note's "Tallyist keeps none of it"*: a claim about the app, not
  about the reader, and one the code makes true (the App Group plist diffed
  before and after a read changes in the breadcrumb and the two switches
  only).
- *The offer beside "– –"*: the placeholders say nothing to VoiceOver, so the
  spoken offer is the body, the title, the row's name and the counts — and the
  counts are the reader's own drinking, not a health figure, so the offer
  cannot leak the answer before the question.
- *"every day"* in the offer's body is the figure's cadence — one resting
  heart rate a day, the same claim as the switch's caption — not a promise
  that every day will have one; a day the watch is not worn has none and is
  not counted, which the source note says.

No comparative adjective anywhere in the batch, spoken or shown; "over" and
"beside" are prepositions of span and position. No exclamation marks. Nothing
here says what the reader should do about either figure.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — Apple Health beside the log: sleep (ADR-0050 and ADR-0051 amended, 2026-09-22)

The second row of the pairing's card: time asleep, over the same two columns
as resting heart rate, behind its own switch, with the offer now covering both
rows. The plan's two rules for this feature apply again — **no comparative
adjective, ever**, and **name the source and the span** — and the plan's own
warning is sharper for sleep than for a heart rate: "6h 12m on nights with
drinks, 7h 04m on nights without" is the plan's own example of a verdict no
sentence has to deliver. So the second pass below reads every sentence beside
those two figures. **Six strings are new and four are replaced — ten keys
in, four out** (the sleep row's two sentences and their joined spoken form
are three keys; the Diagnostics labels are verbatim and not keys); the
replaced ones are Phase 3's singulars, which the design wrote in the plural
for the phase that has more than one row, and the note's first sentence,
which now covers any number of rows. Nothing else on the card or in
Settings changed.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Sleep" | The second row's name on the card and the offer; the second switch's title in Settings | The metric's own name, as the Health app prints it, one key shared by the surfaces as "Resting heart rate" is. Not "Sleep quality", not "Rest" — a noun for a quantity the reader already tracks elsewhere, with no adjective attached. |
| "Time asleep on nights you wear your watch" | The switch's caption | The README's own caption. It names the figure the way the Health app does ("Time Asleep") and where it comes from; "on nights you wear your watch" says when a figure exists and nothing about whether the reader should wear it. |
| "Each switch puts one figure from Apple Health beside your log on Trends. Read on this device, never stored, never sent. Sleep comes from nights you wear your watch to bed." | The section's footnote (replaces Phase 3's "This switch puts…") | "Each", now that two switches ship — the README's own word, held back in Phase 3 because "each" over one switch reads as a promise of more. The third sentence is the README's, cut to the one metric it is true of: the plan ("What the watch can and cannot supply") says the wear-to-bed ask "should appear in the copy once rather than as a recurring prompt", and the README names this footnote as the one place the app may say it. It is a statement of where the figure comes from, in the same voice as "Read on this device"; it does not ask the reader to do anything, and nothing else in the app repeats it. |
| "6h 12m" (`%lldh %@m`) | The figure cell, minutes zero-padded | The design's own format: whole hours and minutes, the minutes always two digits so a column of them aligns — "7h 04m" under "6h 12m" — from one rounding to the nearest minute (tier 1). No unit word beside it: the figure carries its own, where "62" needs "bpm". |
| "On nights you logged drinks, 6 hours, 12 minutes asleep, over 36 nights." · "On nights recorded as no alcohol, 7 hours, 4 minutes asleep, over 48 nights." | The card at `.xLarge` and above, where the table folds to sentences; and, joined with the row's name, what VoiceOver speaks for the row | The resting heart rate sentences' shape with the figure spoken in full — the system's own words for a duration, in the reader's language — and "asleep" after it, the state the figure measures. Two sentences of the same shape, and the shape is what keeps them level: no "but", no "compared with", no "longer", no "less". The second pass reads them side by side below. |
| "Sleep. On nights you logged drinks, … asleep, over … nights. On nights recorded as no alcohol, … asleep, over … nights." | The row's VoiceOver label, one key | The name, then the two sentences above, whole, for the reason the resting heart rate key is whole: a translation orders the spoken row as its own language does. |
| "Each row is two averages of your own Health data over the nights counted here, read from Apple Health on this device. Drinks means nights you logged drinks. No drinks means nights you recorded as no alcohol; a night with nothing logged is in neither column. A night without a reading is not counted. Tallyist keeps none of it." | The source disclosure, open (replaces the note beginning "Two averages of your own Health data…") | One phrase changed — "Each row is two averages" for "Two averages" — so the note is true of a card with any number of rows; every other sentence is Phase 3's, reviewed then. It deliberately does not define sleep here: the switch's caption already says what the figure is, and a sentence about a row the reader has switched off would be a sentence about nothing. |
| "Apple Watch already records these. Tallyist can show them here, beside your log. They are read from Apple Health on this device and never stored." | The offer's body (replaces the singular "Apple Watch records this every day…") | The design README's own body, in the plural it was written in, with Phase 3's two changes kept: "Apple Watch" for "Your watch" (the offer is shown on the log alone, and a reader without a watch is a reader too) and "on this device" (the app runs on iPad). "Already records" is a statement about the watch; the offer still asks nothing of the reader but the tap. |
| "Show these on Trends" | The offer's primary button (replaces "Show this on Trends") | The README's plural, for the same reason. Still a verb phrase that says exactly what the tap does and where, and still not "Enable", not "Connect Health", not a promise of what the reader will learn. |
| "Last Health read (sleep)" · "Last Health read (resting heart rate)" | Diagnostics rows, test builds only, one per metric read | Field labels, verbatim `String`s like every row beside them. Two rows because a render that shows two rows makes two reads, and one line would keep only whichever finished last — the owner asked for the cost, and a cost per query is what answers it. |

**Second pass — the sleep sentences beside their numbers.** The plan's own
example of the verdict is these two figures, so this pass reads the card as
it renders with the seeder's 6h 12m and 7h 04m in it — written from the
code and the strings while the render was owed, then read again against the
rendered card later the same day (2026-09-22, once the simulator was
granted; CLAUDE.md's Phase 4 render bullet), where each claim below held:
the two figures sit in their columns with nothing between them, and the
folded sentences at AX5 read exactly as quoted here.

- *"Sleep" over "6h 12m" and "7h 04m"*: the row's name says what is
  measured; the heads say which nights; nothing on the row says which figure
  is the one a reader would want. A reader who holds that more sleep is
  better supplies that themselves. The app supplies neither the word nor the
  52 minutes — no colour, no bold, no arrow, no sign, and no difference
  computed anywhere (the plan's rule 1, and the domain's `PairedFigures` has
  no field for one).
- *The two rows together*: "62 bpm · 58 bpm" above "6h 12m · 7h 04m" is two
  facts about two nights' bodies, in one direction a reader may read as a
  story. The card does not tell it: the rows are the reader's own choice of
  switches, in the Settings order, with no line drawn between them and no
  sentence that spans them.
- *"6 hours, 12 minutes asleep, over 36 nights"*: "asleep" is the state the
  figure measures, not a quality of it — the word the Health app uses ("Time
  Asleep"). "Over" is the span of the count, as before. The comma the
  system's duration formatter puts between hours and minutes makes the
  sentence comma-heavy; it was kept over a hand-built "6 hours 12 minutes"
  because the formatter's words are the reader's language's, and a
  hand-built phrase would be English's.
- *"Sleep comes from nights you wear your watch to bed"*: the one place the
  app says it, and it is a fact about where the figure comes from — the
  same sentence shape as "Read on this device, never stored, never sent" —
  not a request. Nothing prompts a reader who does not wear the watch to
  bed; their row is absent, as the design says.
- *The offer's "these"*: the offer now shows two rows with "– –" in both and
  says "records these"; a reader who accepts gets both switches, and turns
  off the one they do not want in Settings (the owner's decision, 2026-09-19).
  The counts under the rows are still the log's, so the offer still cannot
  leak an answer before the question.

No comparative adjective anywhere in the batch, spoken or shown. No
exclamation marks. Nothing here says what the reader should do about either
figure, or about their watch.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — Apple Health beside the log: heart rate variability (ADR-0052; ADR-0049, ADR-0050 and ADR-0051 amended, 2026-09-22)

The third row of the pairing's card, behind a floor twice the others' and
shown at Quarter and Year only. **Six strings are new — six keys in, none
out**: the row's name (also the switch's title), its caption, the unit, and
the row's two sentences with their joined spoken form. Nothing else on the
card, the offer or in Settings changed, and the footnote is not extended
(the second pass says why).

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Heart rate variability" | The third row's name on the card and the offer; the third switch's title in Settings | The metric's own name, as the Health app prints it under Heart. Not "HRV": the reader meets the same words on the card, the switch and in the Health app. |
| "Shown at Quarter and Year" | The switch's caption | The README's own caption. It says where the row exists and nothing about why; the floor is not named, because a caption explaining the row's absence would be the caveat the rule refuses. |
| "ms" | The unit beside the figure, in the caption face | The Health app's own unit. Whole milliseconds, by the same rounding as beats per minute. |
| "On nights you logged drinks, 38 milliseconds, over 37 nights." · "On nights recorded as no alcohol, 48 milliseconds, over 48 nights." | The card at `.xLarge` and above, where the table folds to sentences; and, joined with the row's name, what VoiceOver speaks | The resting heart rate sentences with the unit swapped and spelled out — "milliseconds" is what VoiceOver says for "ms". No adjective, no direction. |
| "Heart rate variability. On nights you logged drinks, … milliseconds, over … nights. On nights recorded as no alcohol, … milliseconds, over … nights." | The row's VoiceOver label, one key | The name, then the two sentences, whole, for the reason the other rows' keys are whole. |

**Second pass — the sentences beside their numbers.** The plan's warning is
sharpest for this figure — "noisy enough night to night that a reader can
easily construct a story from randomness" — so this pass reads the row as it
renders with the seeder's 38 and 48 in it.

- *"Heart rate variability" over "38 ms" and "48 ms"*: two figures, two
  counts, and a reader who holds that more variability is better supplies
  that reading themselves. The app supplies no word, no sign and no colour;
  the floor behind the row is what stands in for the sentence a cautious
  app would otherwise write.
- *The caption's "Shown at"*: a statement of where, not a promise of when. A
  reader at Quarter with twenty nights a bucket sees no row and no
  explanation, which is the states table's rule for every row.
- *The footnote, unchanged*: the design's sentence would have said this
  figure "comes from nights you wear your watch to bed"; its samples are
  the day's, so the sentence would have been untrue, and it stays sleep's.

No comparative adjective anywhere in the batch, spoken or shown. No
exclamation marks. Nothing here says what the reader should do about the
figure.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — Apple Health beside the log: wrist temperature (ADR-0053; ADR-0049, ADR-0050 and ADR-0051 amended, 2026-09-22)

The fourth and last row of the pairing's card: the watch's overnight wrist
temperature, as the reading, in the unit the reader's Health app shows. The
design gave this row's sign its own line here, because a signed deviation
"still sits close to rule 1"; the line is below, and says why there is no
sign. **Seven strings are new and one is replaced — seven keys in, one out**:
the row's name (also the switch's title), its caption, the note under the
row, the row's two sentences with their joined spoken form, and the footnote
in its fourth shape. The unit symbols "°C" and "°F" are Foundation's own and
not keys.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Wrist temperature" | The fourth row's name on the card and the offer; the fourth switch's title in Settings | The metric's own name, as the Health app prints it. Not "Skin temperature", not "Temperature": the Health app's noun, so a reader finds the same words there. |
| "One figure a night, from your watch" | The switch's caption | Resting heart rate's caption with the night in place of the day, which is what the reading is (one aggregated sample a night, Apple's own description). It names no watch model: the plan says the caption must not, and a watch that cannot measure it is the no-data state. Replaces the design's "Set against your own median", which described a figure this row does not show. |
| "36.62" beside "°C" (or "97.92" beside "°F") | The figure cell | A reading to the hundredth of a degree, the Health app's precision for this type, in the unit the reader's Health app shows. No sign, no "+", no "−": the figure is the reading, not a change (ADR-0053). |
| "Wrist temperature is the overnight reading your watch records. Apple Health shows it as a change from a baseline of its own." | Caption under the rows while the wrist temperature row is on the card | Two sentences, each a fact: what the figure is, and why the same night reads differently in the Health app — the one sentence on the card about another app, there because the plan's cross-check is that app. "A baseline of its own" states whose statistic the deviation is without saying how it is made, which Apple does not publish. Not "your baseline", which would claim a number the app does not have. |
| "On nights you logged drinks, 36.62 degrees Celsius, over 37 nights." · "On nights recorded as no alcohol, 36.30 degrees Celsius, over 48 nights." | The card at `.xLarge` and above, where the table folds to sentences; and, joined with the row's name, what VoiceOver speaks | The resting heart rate sentences with the reading spoken in full by Foundation's own unit words ("degrees Celsius", "degrees Fahrenheit"). No adjective, no direction, no sign. |
| "Wrist temperature. On nights you logged drinks, … over … nights. On nights recorded as no alcohol, … over … nights." | The row's VoiceOver label, one key | The name, then the two sentences, whole, for the reason the other rows' keys are whole. |
| "Each switch puts one figure from Apple Health beside your log on Trends. Read on this device, never stored, never sent. Sleep and wrist temperature come from nights you wear your watch to bed." | The section's footnote (replaces the sleep-only third sentence) | The third sentence names the two metrics it is true of: sleep and wrist temperature are what the watch takes during sleep. Heart rate variability stays out of it (ADR-0052: its samples are the day's). Still the one place the app says "wear your watch to bed", and still a statement of when a figure exists, not an instruction. |

**The sign, on its own line, as the design asked.** The design drew "+0.21"
beside "−0.08", a change from the reader's own median over the range, and
warned that the sign "still sits close to rule 1". It sits on it: measured
against a median of the same nights, the two columns' averages land on
opposite sides of zero unless they barely differ or the readings are
skewed, and their signs together state which column is the higher one —
the direction of the difference, which is the one thing rule 1 says the app
never signs — and two signed deviations are read against each other even
when they happen to share a sign (the arithmetic is ADR-0053's).
So the row carries no sign and no baseline. "36.62" beside "36.30" is two
readings, the idiom of "62" beside "58"; the reader subtracts, as ADR-0050
says they will, and the app has said nothing.

**Second pass — the figures beside their numbers.** Read as the row renders
with the seeder's readings in it.

- *"Wrist temperature" over "36.62 °C" and "36.30 °C"*: two figures and two
  counts. A reader who knows that alcohol raises overnight wrist temperature
  supplies that; the app supplies neither the word nor the 0.32.
- *The note beneath*: it explains a difference between two apps' numbers,
  not a difference between the two columns. "A change from a baseline of its
  own" describes the Health app's figure and makes no claim about the
  reader.
- *The caption's "One figure a night"*: a statement of cadence, as resting
  heart rate's is. It does not say the reader should wear the watch to bed;
  the footnote says where the figure comes from, once.

No comparative adjective anywhere in the batch, spoken or shown. No
exclamation marks. Nothing here says what the reader should do about the
figure, or about their watch.

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 2026-09-22 — the owner's device pass of the four rows

Four findings (CLAUDE.md, "The owner's device pass of the four rows…");
one touches copy. The Trends range picker became a native segmented
control, so its four names reach the catalog for the first time — the
ComponentsKit control it replaced drew `String`s the catalog never saw —
and the control gained a VoiceOver label.

| String | Where | Review |
|---|---|---|
| "Week" · "Month" · "Quarter" · "Year" | The Trends range picker's four segments; "Year" is the calendar's existing key, the other three new | Named periods, no invitation — the Iteration-3 review's own line for "Quarter" / "Year", now holding for all four as keys. |
| "Range" | The picker's title: hidden by the segmented style, spoken by VoiceOver | Names the control and nothing more. Not "Time range", not "Period"; the one word that says what the four segments choose between. |

Nothing else in the pass changed a string. The per-range floors (ADR-0048's
2026-09-22 amendment) show the existing rows and the existing offer at Week
and Month under their existing source lines — "From Apple Health, last 7
days", "…last 30 days", reviewed with Phase 3 — and the ink change is
colour, not words. House voice intact.

## 2026-09-23 — the Settings copy pass

The owner's edits to the Settings page: remove the Appearance footnote, put
the counter's two captions in the owner's words, rewrite the Comparisons
footnote without em dashes and in more natural language, and make every other
footnote more concise. **Nothing new is claimed.** Each replacement states the
facts it replaces in fewer words — 542 words out, 419 in — and one fact the
owner's wording would have dropped, the counter's day rule, is kept as a
second sentence, the owner's choice when asked. Fifteen app keys out,
fourteen in, 373 → 372.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "The widget follows the device's appearance either way." | *Retired* from Settings → Appearance, which now has no footnote | The owner removed it. The widget still follows the device (1.2 spec, Feature A); nothing on screen says so now. |
| "One tap records a standard drink, you can update and define the type if you want, or leave it as is. Once you describe a drink, one tap repeats it for the rest of the day." | Settings → What the counter logs, under Standard drink | The owner's first sentence, punctuation as written. The second is the day rule (ADR-0023's revision), kept at the owner's choice: without it the first is untrue on any day ＋ repeats a drink the reader described. It says what a tap writes. "If you want, or leave it as is" offers the detail without asking for it. |
| "Records the type you log the most, the size and strength stay until you change it." | The same, under My usual drink | The owner's wording, and true of ADR-0009's rule: the most-logged type, repeated at the size and strength of its most recent entry. "The most" is how often a type is logged, not how much was drunk. |
| "Your figures are compared on this device with published US statistics built into the app, never with data from other Tallyist users. Compare with picks which of the survey's columns your weekly average sits beside. It's a choice of reference, not a question about you, and it stays on this device. The other two sources publish figures for all adults only." | Settings → Comparisons, footnote while the weekly average is on | The same facts as before: published US statistics, bundled, never other users' data, what Compare with is and is not (ADR-0039's words kept), and why the other two have no column to pick. The first sentence now says *where the comparing happens*. "Nothing about your log leaves this device" was true of a comparison but reads alone as untrue of a log that syncs to iCloud. Nothing recommends a column or a comparison. |
| "Your figures are compared on this device with published US statistics built into the app, never with data from other Tallyist users. A comparison that's off doesn't appear on Trends or the year view." | The same, while the weekly average is off | The same first sentence. The second states what a switch does, not a reason to flip it. |
| "Totals are shown in this unit. Changing it recounts past days too. What you drank doesn't change." | Settings → Standard drink size | ADR-0002's lens in three sentences: every day is recounted, the stored facts are not touched. ADR-0002 carries a note. |
| "You skipped this during setup, so totals use the US definition until you pick one." | The same, before a region is chosen | A fact and when it ends. The rows beneath are the only prompt. |
| "Your log is on this device. Nothing has synced yet, and iCloud will keep trying." | Settings → iCloud, signed in with nothing synced | The 2026-09-15 sentence without its em dash or "on its own": still two facts and no instruction, and the retry is still the system's, not the reader's. |
| "Your log is kept on this device. Sign in to iCloud in the Settings app to sync it." | Settings → iCloud, no account | "Sign in to", the verb, for "Sign into"; "across devices" goes, because syncing already means that. An instruction about a system setting, not about drinking. |
| "Your log is kept on this device. iCloud is restricted, for example by Screen Time or a device profile." | Settings → iCloud, restricted | The second "on this device" goes. |
| "The app couldn't open its storage, so drinks you log won't be kept. Restarting the app usually fixes this." | Settings → iCloud, footnote while the store is in memory | The same warning, plainer. The label above it, "Not saving — storage unavailable", is unchanged: it is the one alarm house voice allows, and the watch's storage strip uses the same words. |
| "Your drinks are saved to Health as alcoholic beverages. Drinks other apps save there appear in your log, and a day they record as zero shows as no alcohol. Change access in the Health app under Sharing." | Settings → Apple Health, access allowed | The same three facts (ADR-0014, ADR-0025), with the privacy policy's verb, "saved", which the row above already uses ("Saving to Health"). "Your drinks" rather than "your log": imports are not written back. |
| "Your log is kept in the app either way. Turn on access in the Health app under Sharing to save drinks there and see what other apps record." | Settings → Apple Health, access not allowed | Shorter. The instruction is about a permission, and "either way" still says nothing is lost by leaving it off. |
| "Saves your whole log as a CSV file that spreadsheets can open, including drinks from Apple Health and days recorded as no alcohol. Totals use your current unit. Size and strength appear for drinks you described." | Settings → Export | ADR-0015's claims in 36 words for 58. "For drinks you described" carries what the dropped clause said: an untyped standard drink, like a Health import, has only its count. |
| The Diagnostics footnote, "Tap the widget's log button, then come back here. …" | Settings → Diagnostics, test builds only | The same meaning, without the em dash or semicolons. |

**Unchanged, because they were already short or are labels, not
microcopy:** Session pace; the Apple Health on Trends footnote and its four
captions (reviewed with Phase 6); the three source captions; "Your log
follows your iCloud account across your devices."; "…will sync when iCloud
is available again."; "…kept on this device either way."; "Your log is kept
in the app."; About; and the status labels, whose em dashes are separators
("Not syncing — no iCloud account"). **Not on this page:** the Trends source
notes keep "not data from other Tallyist users — nothing about your log
leaves this device"; the owner's pass was the Settings page's. *(Changed later
the same day, in the next section.)*

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 2026-09-23 — the weekly average's note takes the same wording

The owner asked for the change above in the Trends source notes as well. Only
one note had an em dash or the claim: the weekly average's, which Trends and
the year view share and which has one form per survey column. Its first
sentence now has the shape of the Settings footnote. The derivation sentence
after it, the disclosure ADR-0018 requires and partly quotes, is unchanged. The drinking-days and weekend notes had neither, so they are
unchanged too. Three app keys out, three in; 372 app keys.

| String | Where | Reviewed against 1.4.3 |
| --- | --- | --- |
| "Your average is compared on this device with a published population statistic, never with data from other Tallyist users. Percentages come from the survey's distribution of weekly drinks among US adults, recalculated to cover only the N% who reported drinking, and compared by grams of alcohol." · the same for "US men" and "US women" | The note under the weekly average's source line, on Trends and the year view | The same facts, with no em dash. It says where the comparing happens where it used to say "nothing about your log leaves this device", which read alone as untrue of a log that syncs to iCloud. It still says the figure is published and is not other users' data. The derivation is word for word, so the note still discloses the renormalisation and the grams. It states what the percentage is and adds no verdict about the reader. |

**House voice intact.** Factual, no celebration, no judgment, no exclamation
marks.

## 1.4 — The comparisons in one card, the day counts drawn (ADR-0038 amended; notes on ADR-0018, ADR-0031, ADR-0032; 2026-09-23)

The owner asked for the three comparisons in a single card segmented by their
titles, with the figures "more concise, clear and visually interesting", then
reviewed a first build before anything was committed: the people row went,
and the bars gained a full-width track. Six new strings, and the bars and
tracks reviewed as copy — the way the intensity ramp was, because a picture
makes a statement the way words do (Finding 2 is the precedent: a bar said
what the words were careful not to).

| String | Where | Review |
|---|---|---|
| "%@ standard drinks a week" · "%@ standard drink a week" · "%@ units a week" · "%@ unit a week" | The weekly-average segment's figure line, the figure set large | The reviewed sentence's figure and noun — "Your average is about 19.3 standard drinks a week." — without the verb. The noun agrees with the displayed digits, per region, as the sentence's keys do. No "only", no "just", no "already": a quantity and a rate. |
| "US adults who drink" | The drinking-days segment's second row label | The population as the reviewed sentence names it. Not "Average drinker" or "Typical adult", which would typify a person; the survey's population, named. |
| "average about 7 in 28" (and "…88 in 364") | That row's figure | The same sentence's predicate, split at its verb: the row reads "US adults who drink · average about 7 in 28", which is the reviewed sentence. "Average" says it is a mean; "about" says it is rounded to whole days. |

Existing keys reused, each in the sense it was reviewed in: "Your log" and "US
adults" (the weekend table's heads, now its row labels — and "Your log" also
heads the drinking-days row), "Friday to Sunday" and "Monday to Thursday" (now
column heads), "%lld of every 100", "Last 28 days" / "Last 12 months" / "Last 30
days" / "Last 13 weeks" (the chart card's own titles, naming each segment's
span).

**The bars and their tracks, reviewed as copy.**

- *The bars.* Each is its figure's share of its own days — "16 of 28" fills
  sixteen twenty-eighths of its track — and sits in a labelled row with its
  figure printed above it. Every scale holds two bars, the reader's and a
  published one; no bar is drawn alone.
- *The tracks, and Finding 2.* Finding 2 took a progress bar off the day
  count because a bar filling a drawn container has a full state, and a full
  state reads as a target. The first build of this card drew its bars with
  no track for that reason. The owner reviewed it and ruled for the track
  (*"so users can see where the bar chart ends and how much of it they have or
  haven't filled"*), and ADR-0038's amendment records the ruling and its cost.
  Read as copy, the difference from the finding's bar is the second bar on
  the same scale: the full state is where two facts are measured, not a
  finish line for one, and nothing on the card names a direction to move in.
  The day-count card keeps its bare number.
- *The colours.* The reader's bars take the accent, as the reader's bars on
  the Trends chart do; a published figure's bar is secondary ink; each track
  is its bar's ink as a faint wash, as the Trends chart's selection rail is.
  Blue is not "good" and grey is not "normal" — neither colour is ever the
  only thing that says whose a bar is, and the numeral rule still separates
  the reader's rounded counts from a published default-SF figure.
- *Removed at the owner's review:* a row of twenty people under the weekly
  average's sentence, the sentence's share in full ink. It had no marker for
  the reader on purpose — a marker on a least-to-most line is a gauge — and it
  is gone; the sentence carries the share, as it always has.

**Second pass — the card as it renders**, on three logs:

- *About 19 a week, 16 of the last 28 days:* "19.3 standard drinks a week",
  "That's lower than roughly 10% of US adults who drink."; a blue bar filling
  most of its track over "16 of 28", a grey one a quarter along over "average
  about 7 in 28". The reader sees that their bar is longer. The card says
  nothing about it.
- *Seventy a week:* the drinking-days bar fills its track, "28 of 28", beside
  the published quarter. No red, no warning glyph, no word added — the facts,
  at the size they are.
- *No drinks in the window:* the figure line is replaced by the reviewed "No
  drinks in the last 4 weeks.", and the reader's tracks stand empty beside the
  published bars. An empty track is not praised; nothing on the card calls it
  good.

No comparative adjective anywhere, drawn or written. No exclamation marks.
Nothing on the card tells the reader what to do. House voice intact.

## 1.4 release — the policy, the purpose string and the listing (ADR-0054, 2026-09-24)

The pairing's Phase 7 and the watch's Phase 8, reviewed as one batch because
they are one release. Every string below is either shown to a user (the
purpose string, the policy in the app and at its URL, What's New, the
description, the support page) or addressed to App Review (the notes, held to
the same register as before). The tests for each: factual; no celebration, no
judgment, no exclamation mark; no health claim or promise; no word that makes
a figure a verdict ("better", "worse", "improve"); never "monitoring" (the
regulated-medical-device definition's word, Phase 0 findings); no watch model
named; and, for the policy, every sentence checkable against the build.

**The purpose string** (`NSHealthShareUsageDescription`, Debug and Release;
not in a catalog, since no `InfoPlist.xcstrings` exists):

> "Tallyist reads the drinks other apps record in Health to show them in your
> log, and the drinks it saved so editing or removing one also updates Health.
> If you turn them on, it also reads resting heart rate, sleep, heart rate
> variability and wrist temperature to show your averages beside your log on
> Trends. These are read on this device and never stored."

Passes. It names every type the sheet lists above it, which the old text did
not (it was about alcohol alone, seen above the pairing's four-type sheet on a
scratch simulator). "If you turn them on" is true: nothing asks for these
types until a switch is turned on or the offer is accepted. "Your averages" is
what the card shows, and "beside your log" is where. "These are read on this
device and never stored" is scoped to the four on purpose: imported alcohol
drinks *are* stored in the log, so a sentence covering everything read would
be false. No benefit is claimed.

**The privacy policy** (`docs/privacy-policy.md` and `PrivacyPolicyView.swift`,
dated September 24, 2026; five in-app keys changed, then four of them again
after the release review, all re-marked `shouldTranslate: false`, ADR-0021). Each new or changed sentence, with what
makes it true:

- "for the Tallyist app on iPhone, iPad and Apple Watch" — the app is
  universal (`TARGETED_DEVICE_FAMILY = 1,2`) and ships a watch app.
- "A short diagnostic record, such as when your log last synced, when a widget
  last logged a drink, and when the app last read from Apple Health. It holds
  none of the figures read for Apple Health on Trends, and it is never sent
  anywhere." — `Diagnostics` in `Shared/AppGroup.swift`: sync times, a
  twenty-line timeline that also keeps the times of widget, complication and
  Siri logs and today's count at each widget build (a count that includes
  Health imports), and per Health read a metric name, day count, duration,
  process and time. That is why the sentence covers only the four Trends
  types; the first draft's "never holds anything read from Health" did not
  survive the review.
- "If you use Tallyist on Apple Watch, the watch keeps its own copy of your log
  in the same way." — the watch app opens its own App Group store (ADR-0041).
- "Your settings are not synced through iCloud." — `AppSettings` is App Group
  defaults, deliberately not CloudKit.
- "…in the Health app, or in the Settings app under Privacy & Security." — the
  old "in the Health app under Sharing" stays true on iOS 27 (Sharing → Apps
  lists apps), and the Settings route is the one the pairing's render passes
  used; both are named rather than one path that may move.
- The Apple Health on Trends paragraph — the four types and the unit
  (`HealthKitService.readTypes(for:)`, `preferredTemperatureUnit()`); one switch
  each, off by default, or the one-time offer (ADR-0051); "read on your device
  when Trends shows it … and then discarded. None of it is saved in the app,
  synced to iCloud, written back to Health, or sent anywhere" (ADR-0049, the
  pairing request's `toShare: []`); "Tallyist reads no other Health data" —
  true again, after a complete list.
- The Apple Watch paragraph — `WatchContext` carries region and counter seed,
  a format version and the time it was sent: "with the time it sent them.
  Nothing else about you travels that way" names the timestamp and leaves the
  version, which is not about the reader (the first draft's "Nothing else
  travels that way" was literally false); "no drink ever does" (ADR-0041); the
  watch holds no HealthKit entitlement; backfill writes the watch's drinks to
  Health "by Tallyist on your iPhone or iPad, if you allow it there, the next
  time you open it after they have synced" — backfill runs on any device with
  Health share permission, and only when the app comes to the foreground.
- "Widgets and complications … Nothing about that sharing leaves the device."
  — the sharing is the App Group store; the sync of what is in it is the
  iCloud bullet's.
- "…the two settings your iPhone sends to your own watch…" in the network
  sentence — the one new transfer.
- "Deleting the app removes everything it stored on that device. On Apple
  Watch, deleting the watch app removes the watch's copy." — one group
  container per device.
- "Nothing Tallyist reads for Apple Health on Trends is ever stored, so there is
  nothing of it to delete." — ADR-0049.

No sentence promises a sync time. The policy stays in the owner's no-em-dash
style in its new sentences; the unchanged ones keep theirs.

**What's New (1.4)** (`docs/app-store-listing.md`): passes. "Tallyist is now on
Apple Watch" states availability. "Each is off until you turn it on, and
none of these figures is stored" is two facts, the second limited to the four
figures like the purpose string, because imported alcohol drinks are stored
(the first draft's "nothing read from Health is stored" was false). "Record
today as no alcohol" is the watch button's own reviewed "Record no alcohol
today"; the watch cannot mark another day. "Easier to read" and "switch
on a single tap" describe the iOS 27 repairs, measured and verified on the
owner's phone (ADR-0050's amendment). Not in it, deliberately: "streak" (1.3's
shipped text used it; the description disclaims it), and any sync timing.

**The description for 1.4, (A) and (B):** passes. (A) changes one bullet and
adds one, in the reviewed description's own shape. (B) is the owner's live
text with four corrections, each a fact: "one tap"; the watch named; "Your log
lives on your device and syncs through your own private iCloud. Saving to
Apple Health is optional." for "Everything lives in Apple Health on your
device", which the policy contradicts; and the 3.1.2(a) paragraph restored.
The Health sentence in both says what is shown and that it is read on the
device and never stored; it claims no benefit.

**The support page** (`docs/support.md`, mirrored on merge): two new entries.
"From version 1.4" keeps each true while 1.3 is the version people install.
"An Apple Watch records them, so without one Health may have none and Trends
shows nothing" says why the section can be empty without naming a model or
implying fault. Passes.

**The reviewer notes (1.4):** addressed to App Review, held to the register of
1.2's and 1.3's. What each feature does, then what it does not do. The closing
line is rewritten rather than repeated, because 1.4 adds a permission.

**Rows the coverage audit found missing, reviewed now.** These shipped before
this batch without a row of their own.

- The App Intents' own strings, compiled into both watch targets since the
  watch's Phase 1 and in the app and widget catalogs since 1.2: "Log One
  Drink", "Log Drinks", "Record No Alcohol Today", "Records today as a day with
  no alcohol.", "Logs one or more drinks, asking for the type and how many.",
  "Drink Type", "Drink", "Size (ounces)", "Strength (% ABV)" and
  "Log ${quantity} ${drinkType}". Title case where the system's intent titles
  are title case, sentences where they are descriptions. Each names an action
  or a parameter and nothing else. Pass.
- `CFBundleDisplayName` "Tallyist" for the watch app and the complication: the
  product name. Pass.
- Diagnostics rows, shown only in debug and TestFlight builds: "Widget
  timeline", "nothing recorded yet", "never on this device", "none since the
  last success", "Last Health read (heart rate variability)" and "Last Health
  read (wrist temperature)". Plain labels for the reader who is testing. Pass.
- The watch session row's spoken elapsed time, the system formatter's full
  style ("1 hour, 19 minutes"): a duration and nothing else. Pass.

**Changed after the release review (2026-09-24).** An adversarial review of
the batch (five lenses, each finding put to a skeptic) confirmed 43 findings;
the copy they changed, each now a fact:

- Policy, both copies: "The drinks you log: type, size, strength, when, and
  the region you logged each one under" (each row stores its region, so
  "Your settings are not synced through iCloud" is true only once that is
  listed); "if you open the tip jar or leave a tip, Apple's own App Store
  product and purchase processing" (opening Buy me a drink fetches products
  whether or not a tip is left), with "related to Tallyist" restored in the
  in-app copy so the two make the same claim; "on the same iPhone or iPad"
  for the widget; and "Any entry you logged can be deleted in the app,
  individually. A drink or a no-alcohol day that another app recorded in
  Apple Health is deleted in that app or in the Health app, and Tallyist
  follows." (imports have no remove control, by ADR-0014 and ADR-0025; the
  old sentence predated this batch and was republished with it).
- Description (A): "on nights you logged drinks and on nights you recorded as
  no alcohol", What's New's wording, for "nights with and without drinks",
  which the second column is not. Description (B): "On iPhone, pick a size",
  because the watch logs a type at its defaults.
- What's New: "the drinking days and weekend figures, yours and the published
  ones, are drawn as bars"; the weekly average has no bar.
- The reviewer notes, rewritten to 3,793 characters for the 4,000-character
  field: "records today as no alcohol"; "watchOS redacts them on a locked
  watch" in place of an Always-On claim that depends on a setting the wearer
  controls; the attached screenshot named as a simulator with sample Health
  data, three rows; the policy URL written out; the Diagnostics rows' process
  and time named; the Week gate stated as the five days it counts.
- Support: "Check the Health app → Sharing → Apps → Tallyist", matching the
  new entry's route, which was verified on iOS 27.

No exclamation marks, no em dashes in any new sentence, no benefit claimed.

No exclamation marks anywhere in the batch. House voice intact.

## The website's support page, and the policy's two web-only lines (ADR-0024 amended, 2026-09-24)

The owner's site design (untracked, at `docs/design/marketing-design-handoff/` in
the owner's checkout) brought a new support page and two lines of the policy that
the website says its own way. Both are published at `tallyist.co` through the
mirror. Neither ships in the app. The tests are this file's own: factual; no
celebration, no judgment, no exclamation mark; no health claim or promise; and
every claim checkable against the build or the policy.

**The policy, website copy only.** The canonical text keeps both lines as they
were. The app's copy keeps the first and has never had a Contact section.

| Where | Reads on the website |
|---|---|
| "Changes to this policy" | "This policy is kept under version control; every change to it, and its date, is recorded." |
| "Contact" | "Questions about this policy can be sent to tallyist@gmail.com." |

The first is narrower than the sentence it replaces, and the 2026-08-31 addendum
above held that sentence to a claim about verifiability. The website's version
still promises a dated record of every change, which is true, but no longer says
where a reader can see it. That is the owner's choice (the handle off the site),
and the app's copy still names the public repository. Both pass as facts. Neither
grades anything.

**The support page** (`docs/support.md`, mirrored on merge). Its answers follow
the site's platform state; the page carries only its own state's text.

- Introduction, the design's: "Tallyist records the drinks you log and shows them
  back to you as a calendar, totals, and charts. It does not set goals, give
  advice, or say what is too much. It needs no account and has no servers." Pass.
- "Email support" over "tallyist@gmail.com", and the bug-report line without its
  parenthesis. Pass.
- The design's eleven questions, kept in its words except where a fact needed
  changing:
  - "Do I need an account?" In state 3, "No account is required on either
    platform. On iPhone there is nothing to sign in to. On Android, Tallyist asks
    for no sign-in, and has no permission to use the internet.": the contract's
    fixed Android wording in its own words, with the internet clause kept to
    Android, since an iPhone app has no such permission to lack. In states 1 and
    2 the answer is the design's first two sentences alone. In every state the
    design promised a Google sign-in that Android 1.0 does not ship.
  - "Where is my data?" "On your devices, in your own private iCloud if iCloud is
    on for Tallyist, and in Apple Health if you let Tallyist save to it." Health
    was missing, and the policy lists it. In state 3 the Android sentence is the
    contract's `privacy.body.android` storage line; the design's Google Drive
    backup is not built.
  - "Does Tallyist give advice?" "published US surveys", plural: the app names
    and dates three sources. The design said "a published US survey".
  - "What does the tip jar unlock?" "Tallyist never sees your payment details",
    the policy's words. The design's "never sees it" is not quite true: Apple
    tells the app that a purchase completed.
  - "Can I use it without Apple Health?" "Logging, the calendar, Trends, History,
    and export all work without it." The design's "everything works without it"
    stops being true with 1.4, whose figures on Trends come from Health.
  - "How do I change the standard drink size?" The design's answer, with the
    grams the earlier page gave (14 g, 8 g, 10 g) and "It never changes what you
    logged, only how it is counted." (ADR-0002). "Recounts past days" alone could
    be read as rewriting them.
  - "How do I delete my data?" "Any entry you logged can be deleted in the app.
    A drink or a no-alcohol day that another app recorded in Apple Health is
    deleted in that app or in the Health app, and Tallyist follows.", the
    policy's words since the 1.4 release review. The design's "Any entry can be
    deleted in the app" is not true of an import, which has no remove control
    (ADR-0014, ADR-0025). Once the watch app is live the answer adds the policy's
    "On Apple Watch, deleting the watch app removes the watch's copy."
  - "Is there an Apple Watch app?" and "Is there an Android app?" The design's
    answers per state: "It is coming with Tallyist 1.4. It will require the
    iPhone app and watchOS 26 or later." until the watch app is live, then "Yes.
    It installs with the iPhone app. watchOS 26 and later."; "Not yet. It is
    coming, with the same rules." until Android is, then "Yes, on Google Play.
    Same app, same rules."
  - The rest as designed. Pass.
- The earlier page's how-to answers, carried over without their em dashes or bold
  type. Changes of substance:
  - "How do I record a day without a drink?" (was "…where I didn't drink?"): "On
    Today, with the counter at zero, tap Record no alcohol today."
  - "What does press and drag on the Calendar do?": "record them as no alcohol",
    the app's words, for "mark them alcohol-free".
  - "How do I cancel a recurring tip?" names the tip jar's own button first, "in
    Tallyist under Settings → Buy me a drink → Manage or cancel", then the iOS
    Settings route. The tips half of the old question is the design's tip-jar
    answer now.
  - "Does my log sync between my devices?": "shows the sync state", not "the live
    sync state". Since ADR-0004's 2026-09-15 amendment, Settings says it is
    syncing only once something has moved.
  - "What do the calendar colours mean?": "A day recorded as no alcohol gets an
    outline", the app's term, for "Alcohol-free days".
  - The watch and Apple Health on Trends answers keep "From version 1.4" until
    the watch app is live. The watch answer now opens "The watch app logs a drink
    when you tap the plus", so that the prefix comes and goes at a word boundary.
  - "I used another app before" keeps both sentences the design's shorter answer
    had dropped: entries that count more than one drink stay as they are, and a
    no-alcohol day from Health has no remove control and is replaced by logging a
    drink on it.
- Removed: the issue tracker section, with its GitHub account and "issues are
  public" sentences, and the footer sentence about the public repository.

No exclamation marks and no em dashes in any new or changed sentence. House
voice intact.

## The website's own pages: home, Apple Watch and Press (ADR-0056, 2026-09-24)

The site design's copy for `tallyist.co`, built on the draft `semmes/Tallyist#1`.
None of it ships in the app. The same tests as the rest of this file apply: factual;
no celebration, no judgment, no exclamation mark; no health claim or promise; and
every claim checkable against the build, the policy or the contract.

**Kept as the design wrote it** (each checked against the app): the hero ("Count
what you drink. See your own pattern." and its lead line); "From what’s on tap, to
on tap." with its paragraph; "Say what it was, when you feel like it."; "Yesterday
counts too."; "Session pacing" and its paragraph (the switch is off by default, and
the card sets no limit and sends nothing); "Phones away." and its line; the eight
"Everything else." items; "No account required", "No analytics" and "Your own
storage"; "Free. All of it."; the Apple Watch page's heading and lead; and the press
page's paragraph, icon rule and contact lines. Pass.

**Changed where a fact needed it:**

- **Platform list:** "Apple Watch · Coming with Tallyist 1.4" and "Android ·
  Coming", the handoff README's wording. The prototype had "Coming soon" and
  "Coming soon!", and a list item cannot carry an exclamation mark.
- **Calendar:** "1 to 2 standard drinks", not "drinks", in the caption and the
  description. The calendar's bands are standard drinks (ADR-0034). The sentence
  about the line labelled "Your average" moved to Trends, because the calendar has
  no such line.
- **Trends:** "optional references from published US surveys, each named and dated
  in the app". The app cites three (the Alcohol Research Group, NESARC-III and
  NHANES), where the design said one. Added: "The dashed line is your own average,
  not a target."
- **Android:** "Android is coming." and the contract's fixed wording, "No account
  is required. Tallyist asks for no sign-in, and has no permission to use the
  internet." The design offered an optional Google sign-in, which Android 1.0 does
  not ship. In state 3, the storage line is the contract's `privacy.body.android`.
- **"Yours, and only yours.":** "Apple Health is optional, and the app works
  without it", because 1.4's figures on Trends need Health, so "everything works"
  would not be true. "No servers" now reads "Tallyist runs none. Your log never
  reaches the developer." The design's "there is nowhere for your log to go" was
  untrue of the reader's own iCloud and Health.
- **"Free. All of it.":** the design's "cheers!" is removed; no exclamation marks.
- **Closing section:** "Available on the App Store", Apple's own phrasing, as a
  link in place of a second badge (ADR-0056).
- **Apple Watch page:**
  - The banner reads "Coming with Tallyist 1.4. Requires the iPhone app and
    watchOS 26 or later." The design had "Coming soon", which would outlive the
    release.
  - "Today’s count, on the face or in the Smart Stack." The design's picture is the
    Smart Stack, and its card has its own plus.
  - "Off until you turn it on." is added to the dots, because the session row
    appears only once a switch is on.
  - The design's "in the order you logged them" is dropped: every dot takes the
    window's band, so the order carries nothing.
  - The hiding sentence says what each surface does: "In the app, tap the count to
    hide it, and it hides by itself when you lower your wrist. On the watch face, it
    hides while the watch is locked, as it is once you take it off." The design said
    the face redacts "when your wrist drops". ADR-0045 says it does not: the app
    redacts in Always-On, and a complication redacts on a locked watch.
- **Footer:** "Tallyist is available for iPhone and iPad" (and Apple Watch from
  state 2), and Apple's trademark credit line (ADR-0056).
- **"This website" (privacy page):** adds "On iPhone and iPad, Safari may show its
  own App Store banner at the top of a page, with details Safari fetches from
  Apple."
- **Alt text:** true to the pictures. The calendar's text says standard drinks, and
  the Smart Stack is named as the Smart Stack.

**Found in the design's screenshots, not fixed here:**

- The small Home Screen widget shows "drinks tod…" for "drinks today" (the widget
  picture on the home page). That is the app's own widget truncating its label.
- The Smart Stack picture shows the stack in edit mode, with its Edit button.

No exclamation marks and no em dashes in any new or changed sentence. House voice
intact.

## 2026-09-24 — "Coming soon" on the website

The owner's wording for `tallyist.co`, in place of "Coming with Tallyist 1.4" for
the watch app and "Coming" for Android. The site's own pages change in
`semmes/Tallyist#3`; the support page is generated from `docs/support.md` and
changes here.

- **Home page:** both platform rows read "Apple Watch · Coming soon" and "Android ·
  Coming soon", and the watch section's eyebrow reads "Coming soon". The Android
  heading stays "Android is coming."
- **Apple Watch page:** the banner reads "Coming soon" beside "Requires the iPhone
  app and watchOS 26 or later.", and the closing line reads "Coming soon. Requires
  the iPhone app and watchOS 26 or later."
- **Support page:** "Is there an Apple Watch app?" answers "It is coming soon. It
  will require the iPhone app and watchOS 26 or later.", and "Is there an Android
  app?" answers "Not yet. It is coming soon, with the same rules."

This reverses the choice recorded in the section above, where the design's "Coming
soon" was set aside because it "would outlive the release". That cost now rests on
the state switch alone: "Coming soon" names no release, so on the day the watch app
is live `platform_state` has to go to 2, or the site goes on saying it is coming.
The step is in the 1.4 reminders in `docs/app-store-listing.md`. The support page's
how-to answers keep "From version 1.4" until then, because they tell a reader which
update to look for.

A plain status: no celebration, and no exclamation mark (the prototype's "Coming
soon!" was never used). Pass.

## 2026-09-25 — "to one tap" on the website

The owner's wording for `tallyist.co`, changed in `semmes/Tallyist#4`. None of it
ships in the app.

- **Home page:** the second section's heading reads "From what’s on tap, to one
  tap." in place of "From what’s on tap, to on tap.", which the review of the
  website's own pages above kept as the design wrote it. The paragraph under it
  is unchanged.

The second half now names what its section shows, and claims nothing the review
above had not already checked against the app: the paragraph says "The Today
screen and the Home Screen widget both log a drink with a single tap.", and the
hero's lead line says "One tap per drink". The heading appears nowhere else on the
site, and the link preview carries the hero, not this line.

A plain description, like its paragraph: no celebration, no judgment, no
exclamation mark and no em dash. Pass.

## 2026-09-25 — "Fill multiple days" on the website

The owner's wording for `tallyist.co`, changed in `semmes/Tallyist#5`. None of it
ships in the app.

- **Home page:** one of the eight "Everything else." items is headed "Fill
  multiple days" in place of "Fill a stretch", which the review of the website's
  own pages above kept as the design wrote it. Its line, "Press and drag across
  the calendar to fill several days at once.", is unchanged.

The heading says what its line says, in plainer words, and claims nothing the build
does not do: a press and drag across the calendar gives the days it covers one
answer, and never touches a day that already has a record (ADR-0011). It appears
nowhere else on the site.

**Not changed here:** the same phrase inside three other sentences, each worded on
its own: the support page's "fill a stretch at once" (`docs/support.md`, mirrored to
the site), the calendar's tip in the app ("Tip: press and hold, then drag across
days to fill a stretch at once") and the App Store description's "fill a stretch of
days at once" (`docs/app-store-listing.md`).

A plain label, like its line: no celebration, no judgment, no exclamation mark and
no em dash. Pass.

## 2026-09-25 — "multiple days" on the support page

The owner's wording, following "Fill multiple days" on the home page. The support
page is generated from `docs/support.md` and reaches `tallyist.co/support/` through
the mirror on merge.

- **"Can I add a drink to an earlier day?"** ends "On the Calendar, press and drag
  to fill multiple days at once." in place of "On the Calendar, press and drag
  across days to fill a stretch at once." "Across days" goes with "a stretch", so
  the sentence does not say days twice.
- **"What does press and drag on the Calendar do?"** opens "Touch and hold a day,
  then drag across multiple days" in place of "Touch and hold a day, then drag
  across a stretch of days". The rest of the answer is unchanged.

Neither sentence claims anything new: the gesture and what it does are ADR-0011's,
and the rest of each answer stands as the review of the website's support page
above passed it.

**Still not changed:** the calendar's tip in the app ("Tip: press and hold, then
drag across days to fill a stretch at once") and the App Store description's "fill
a stretch of days at once" (`docs/app-store-listing.md`).

A plain description: no celebration, no judgment, no exclamation mark and no em
dash. Pass.

## 2026-09-26 — Trends names the days its total covers

The total's card under the Trends chart (`TrendsView.sumLabel`) now names the
window it counts in the chart title's own words, lowercased to read under the
figure:

| Range | Was | Now |
|---|---|---|
| Week | "this week" | "last 7 days" |
| Month | "this month" | "last 30 days" |
| Quarter | "last 13 weeks" | unchanged |
| Year | "last 12 months" | unchanged |

Week and Month are the trailing 7 and 30 days, not the calendar's week or month,
so the old labels named different days from the ones the figure counts. The
2026-09-26 screenshot audit found "18 this month" under a chart titled "Last 30
days", while the calendar's card for September, the 1st to the 23rd, held 13; the
other five were in the last week of August. The new labels are the Quarter and
Year form the review above passed in
the 2026-08 addendum, whose row described them as "matching 'this week' / 'this
month'". That pairing is gone, and all four labels now match the title over the
chart instead.

A value and a noun, as before: no verdict, no comparison between windows, no
exclamation mark and no em dash. Pass.

## 2026-09-26 — "several days" in the app and the App Store description

The owner's wording, after seeing the calendar's tip in its new secondary ink
(design-system §2): "fill a stretch" gives way to "several days" wherever it was
left.

- **The calendar's tip** (`CalendarView.selectionHint`) reads "Tip: Press and drag
  across the calendar to fill several days at once." in place of "Tip: press and
  hold, then drag across days to fill a stretch at once". After "Tip: " it is the
  sentence the website's home page already carries under "Fill multiple days".
- **The App Store description** (`docs/app-store-listing.md`, the description and
  its 1.4 version A) says "Press and drag across the calendar to fill several days
  at once" in place of "fill a stretch of days at once". Version B never had the
  line.

Nothing new is claimed: the gesture and what it does are ADR-0011's. One detail
the new tip leaves to the reader is that a press has to rest for a quarter of a
second before the drag (`dragSelectGesture`, `LongPressGesture(minimumDuration:
0.25)`), or the finger scrolls the calendar instead; the old tip's "hold" said
so. The support page and the description already call the gesture "press and
drag", and the support page's answer begins "Touch and hold a day", so the tip
now matches what is already published. It also differs from Trends' tip in
form, "Tip: Press" with a capital and a full stop where Trends has "Tip: drag"
and none; the owner's wording ships as written.

With these, the two items the website's entries above left as "Still not
changed" are changed. "Stretch" no longer appears in the app's strings, the
description, the support page or the live site (its five pages read on
2026-09-26).

A plain instruction, like the one it replaces: no celebration, no judgment, no
exclamation mark and no em dash. Pass.

## 2026-09-26 — "See how it works" on the website

New copy for `tallyist.co`, in `semmes/Tallyist#6`, merged and live on 2026-09-26.
Nothing ships in the app.

- **Home page, the hero:** a link under the App Store badge reads "See how it
  works", followed by a down arrow drawn like the feature icons (decorative, hidden
  from assistive technology), and points at the heading of the section below,
  "From what's on tap, to one tap." It takes the place of the hero's three-line
  platform list (iPhone · Available now, Apple Watch · Coming soon, Android ·
  Coming soon), which the closing section keeps.

It reports what the link does, in the reader's terms: the sections below show the
app working. It sets no goal, praises nothing and asks nothing about the reader's
drinking. "See" is an imperative only in the grammatical sense, like "Read the
privacy policy" on the same page, which the review of the website's own pages
passed: it names where a link goes, not what the reader should do about their log.
No exclamation mark, no em dash. Pass.

**Why it exists:** visitors were stopping at the first screen, which on common
laptop and desktop windows ended inside the hero's own bottom padding with nothing
below it in view. The link is the one cue on the first screen that says so in words;
the rest of that change is layout, in the stylesheet.

**Not changed:** the closing section's "Available on the App Store" and its
platform list, and the Apple Watch section's "About Tallyist on Apple Watch".

## 2026-09-26 — The recurring tips go on sale (ADR-0012 amended)

The owner decided the monthly and yearly tips go on sale with 1.4, and the tip jar's
renewal reminder was fixed so it keeps its promise. New copy, in the app and the listing:

- **Tip jar, a cancelled recurring tip:** "Ends <date> and won't renew." It replaces
  "Renews <date>. Tallyist will remind you a week before…", which was untrue once a tip
  had been cancelled.
- **Tip jar, inside the last week before a renewal:** "Renews <date>." The reminder
  sentence is dropped there because its time has passed.
- **Tip jar, notifications off:** "Renews <date>. Notifications are off for Tallyist, so
  it can't remind you a week before. You can turn them on in the Settings app." It keeps
  the Decision's line that "the screen says the promise then can't be kept". "The
  Settings app", because the tip jar sits under the app's own Settings tab and "in
  Settings" there names the wrong place.
- **Tip jar, before subscribing, notifications off:** "A week before any renewal,
  Tallyist sends a reminder so you can cancel before being charged. Notifications are off
  for Tallyist, so it can't send one. You can turn them on in the Settings app." The
  existing caption otherwise says permission is "asked for when you subscribe", which is
  not true once it has been denied.
- **Tip jar, a purchase the device could not verify (either kind of tip):** "The App
  Store couldn't confirm that purchase. If you were charged, it shows in your App Store
  purchase history." It replaces "That didn't go through. Nothing was charged." for
  this one case, where nothing-was-charged may be false.
- **Tip jar, moving between the monthly and yearly tip:** "Switches to <name> on <date>.
  Nothing is charged until then." The two share a level, so the change takes effect at
  the next renewal, and "Received — thank you" would thank someone for a charge that has
  not happened.
- **The renewal reminder (a local notification):** title "Recurring tip reminder", body
  "Unless it's been cancelled, your recurring tip renews in about a week. You can cancel
  any time in the App Store, and the app stays the same either way." It replaces 1.0's
  "Tallyist support renews in a week" and "Your recurring tip renews on <date>. Cancel any
  time in the App Store — the app stays the same either way." The reminders are now
  scheduled a year ahead, so the text has to hold if the tip was cancelled after they
  were scheduled, and a date counted ahead may differ from the App Store's by a day.
- **Privacy policy, Tips:** "Apple tells the app only that a purchase completed" becomes
  "…only that a purchase completed and, for a recurring tip, when it renews or ends,
  which stays on your device." A fact about what the app learns, stated plainly.
- **Tip jar, a recurring purchase:** reuses the one-time tip's reviewed "Received —
  thank you. That keeps Tallyist free.", "Purchase pending approval — nothing charged
  yet." and "That didn't go through. Nothing was charged." No new string.
- **What's New (1.4), last paragraph:** "The tip jar in Settings now offers a recurring
  tip too, monthly or yearly. Tips unlock nothing."
- **App Store Connect, the subscription group's display name (suggested):** "Recurring
  tip". People see it when they manage subscriptions.
- **App Store Connect, each subscription's Review Notes (a draft, for App Review
  only):** "A voluntary recurring tip to the developer of a free app. It unlocks
  nothing; every feature is free for everyone. Guideline 3.1.1 allows tips to the
  developer. If the subscriber allows notifications, the app reminds them a week before
  each renewal, and Manage or cancel is on the same screen. Where: Settings > About > Buy
  me a drink."
- **Reviewer notes (1.4), item 5:** "Settings > About > Buy me a drink: a monthly and a
  yearly auto-renewable tip beside the one-time one. They unlock nothing. After
  subscribing, the app asks for notification permission, for a reminder a week before
  each renewal." The closing line also gains "and two recurring tips".

Each states a fact about money, a date or a setting in the reader's terms. None praises,
urges or judges, and none mentions the reader's drinking; the tips stay as unrelated to
the log as ADR-0012 made them. No exclamation mark. The new strings have no em dash; the
reused purchase messages keep theirs, since they were reviewed and ship unchanged. Pass.

## 2026-09-26 — The reminder promise says it needs notifications

The owner chose to qualify the recurring tips' reminder wherever it was promised without
a condition, since the tip jar fix (ADR-0012 amended) sends it only where notifications
are allowed:

- **App Store descriptions, the base text and 1.4's (A):** "…at least 24 hours before
  the period ends; Tallyist itself reminds you a week before each renewal so you can
  cancel first if you want." becomes "…at least 24 hours before the period ends. If you
  allow notifications, Tallyist reminds you a week before each renewal so you can
  cancel first if you want."
- **1.4's (B):** "…before the period ends, and Tallyist reminds you a week before each
  renewal." becomes "…before the period ends. If you allow notifications, Tallyist
  reminds you a week before each renewal."
- **Support page (tallyist.co/support/, mirrored from `docs/support.md`):** "Tallyist
  reminds you a week before each renewal so you can cancel before being charged."
  becomes "If you allow notifications, Tallyist reminds you a week before each renewal
  so you can cancel before being charged."
- **README:** the same condition, in the README's own sentence.

The condition is a fact about the reader's own setting, stated first so the promise
that follows is true as written. Nothing praises, urges or judges, and no exclamation
mark or em dash is added. The in-app captions already say what happens with
notifications off, and the privacy policy's "the app offers a local reminder" already
fits, so neither changes. Pass.

## 2026-09-26 — The yearly tip's price

The owner set the yearly tip to $99.99 in App Store Connect (ADR-0012, amended again
the same day). The three App Store descriptions (the base text and 1.4's (A) and (B))
change one figure: "A Drink Every Year ($4.99/year, auto-renews yearly)" becomes "A
Drink Every Year ($99.99/year, auto-renews yearly)". A price stated as a price, where
guideline 3.1.2(c) asks for it. No other word changes. Pass.

**Flagged, the owner's:** the name. Everywhere else in the app "a drink" is the $4.99
tip, so "A Drink Every Year" at $99.99 names an amount its price contradicts, and a
reader could take it for a mistake. That is a question of accuracy, not tone; nothing
in it praises, urges or judges. A new name comes back here before it ships.


## 2026-09-27 — The home page's film, and "This website" names its script

New copy for `tallyist.co`, in `semmes/Tallyist#7`, merged and live on 2026-09-27
(0458a45). Nothing ships in the app.

- **Home page, the film's band, for assistive technology only:** a heading that is
  read but not shown, "Tallyist in 30 seconds"; the film's label, "Tallyist, a
  30-second film. It plays muted; the controls pause it and turn the sound on."; the
  reduced-motion player's, "Tallyist, a 30-second film with sound. It plays when you
  press play."; and a description of what the film shows, which ends with its words
  on screen.
- **The film's own words, on screen:** "Tap once.", "Count what you drink.", "One tap
  per drink, from the app or the widget.", "A calendar you can read at a glance.",
  "See your own pattern.", "Yours, and only yours.", "No account required", "No
  servers", "No analytics", then the end card: "Tallyist", "Count what you drink. See
  your own pattern.", "Free on iPhone. Available on the App Store." and Apple's
  trademark line.
- **"This website" (privacy page):** "There are no scripts on any page." becomes
  "The home page has one short script of its own, which starts the film when it
  scrolls into view and sends nothing anywhere."

Every line on screen is one the site or the listing already carries, or says what
the film shows. "Count what you drink." and "See your own pattern." are the hero's
own headline, which the review of the website's own pages passed, and "Tap once."
captions the tap the film shows, an imperative only in the grammatical sense, as
"See how it works" is. "No servers" is the home page's own claim and the listing's
"no server", and the privacy policy says it precisely: "no server other than
Apple's is involved". The labels say what the film is and what its controls do.
The note says what the script does and what it does not; the build allows exactly
that script, by the hash of its text. Nothing praises, urges or judges, and no
exclamation mark or em dash is added. Pass.

## 2026-09-28 — The product film on the press page

New copy for `tallyist.co`, in `semmes/Tallyist#8`, merged and live on 2026-09-28
(ca1e823). Nothing ships in the app.

- **Press page, the Film section:** the heading "Film"; under the player, "30
  seconds, with sound. It plays here at 1080p; the 4K file downloads from GitHub.";
  and the download link, "MP4, 4K, 176 MB", which goes to the film's GitHub release.
- **For assistive technology only:** the player's label, "Tallyist, a 30-second film
  with sound.", and a caption that describes what the film shows and ends with its
  words on screen.
- **The film's own words, on screen** (the product film, not the home page's):
  "ONE TAP.", "AT A GLANCE.", "NO ACCOUNT REQUIRED.", then the end card: "Tallyist",
  "COUNT WHAT YOU DRINK.", "tallyist.co", "Available now on iPhone · Android coming
  soon" and "iPhone is a trademark of Apple Inc., registered in the U.S. and other
  countries."

The four headlines are lines the site or the listing already carries, set in
capitals: the App Store description's "Log a drink in one tap" and the support
page's "one tap, one drink"; the home page's "A calendar you can read at a glance.";
its "No account required", with the support page's "No account is required on either
platform."; and "Count what you drink.", the hero's headline, which the review of the
website's own pages passed. The availability line is the site's platform list in one
line, and like the site's `platform_state` it has to change when Android ships; the
end card is in `Claude outputs/sizzle-reel/source/Edits.swift`, and changing it means
a re-render and a new release. The press page's lines say what the film is, how long
it runs, that it has sound, where each copy plays or downloads from, and the file's
format and size. Nothing praises, urges or judges, and no exclamation mark or em dash
is added. Pass.

**Found, not fixed:** the end card's trademark line ends "and other countries."
Apple's credit notice for international distribution, in its guidelines for using
its trademarks, ends "registered in the U.S. and other countries and regions.", as
the website's footer does (ADR-0056). The film's script called the line verbatim
from the website, and it is not. It names only iPhone, the one mark the film shows,
which is right; the ending is what differs. Correcting it is one line in `Edits.swift`,
a re-render of each cut that carries the end card, and a new release for the press
page.

## 1.5 — Trends compares the range the reader chose (ADR-0058, 2026-10-01)

Every comparison on Trends now covers the days the chart covers, the range the picker
chose, or the days since the first record while the log is younger than the range; the
three comparisons appear from 28 days of record at every range, Week included; and at
Quarter the dashed line is the range's weekly figure. Seventeen new app-catalog
strings, two retired, and existing strings read over new spans.

| String | Where | Review |
|---|---|---|
| "You logged %@ standard drinks in the last 7 days." · "You logged %@ standard drink in the last 7 days." · "You logged %@ units in the last 7 days." · "You logged %@ unit in the last 7 days." | The weekly-average segment at Week: the sentence the folded sizes show and VoiceOver reads | Seven days are not averaged, so "Your average is about…" would be untrue of them; this is the week's total, stated as what was logged, in the shape of the reviewed "You logged drinks on 9 of the last 28 days." "Logged" describes the record, not the reader. The noun follows the displayed digits per region, as the average sentence's keys do. No "only", no "just", no "this week you…". |
| "Since %@" | Every comparison segment's span, while the log is younger than the range ("Since Aug 12") | Names the first day the figures count, the way "Last 30 days" names the range's. The date is the first record's day; the label does not say "since you started", which would be about the reader. |
| "since %@" | The total card's label under the chart, in the same case | The lowercased form "last 13 weeks" takes, for the same reason: it reads under a figure. |
| "No drinks in the last 7 days." · "No drinks in the last 30 days." · "No drinks in the last 13 weeks." · "No drinks since %@." | The weekly-average segment when its window holds no drinks | The reviewed "No drinks in the last 4 weeks." over each range's own span. An absence stated, not praised: no "great", no "keep it up", no streak. |
| "This figure covers your last 7 days. The survey asked about a year." | The weekly-average note at Week | Says which days the figure counts and that the survey's column is a twelve-month average, so a week set beside it is not read as like for like. "This figure", because seven days' total is not an average. No judgment of either span. |
| "Your average covers your last 30 days. The survey asked about a year." · "Your average covers your last 13 weeks. The survey asked about a year." | The note at Month and Quarter | The same, over each range. Year keeps the reviewed "…your last 12 months, the span the survey asked about." |
| "Your average covers the days since %@." | The note while the window is clipped | Which days, and nothing more. |
| "This figure is compared on this device with a published population statistic, never with data from other Tallyist users. Percentages come from …" (US adults, US men, US women) | The weekly-average note's first paragraph at Week | The reviewed note with its subject changed from "Your average" to "This figure", because at Week the figure is a week's total, as the Week sentence and the window note already say; the derivation sentence ADR-0018 quotes is word for word. Added after the build's code review found the opened note still calling the week's total an average; decision 1's "worded as the week's own facts" covers it. |

Retired: "No drinks in the last 4 weeks." and "Your average covers your last 4 weeks."

**Existing strings, read over new spans.** The drinking-days sentences ("You logged
drinks on 3 of the last 7 days." / "US adults who drink average about 2 in 7.") and
their row figures are the reviewed keys with new numbers. "The last 51 days" stays
true while clipped, because the window is the first record's day through today. The
survey sentence ("That's lower than roughly 50% of US men who drink.") is unchanged in
words; at Week it places one week among other people's yearly averages, so it moves
with the week, which the owner accepted on the plan's mockups (ADR-0058). It is still
"lower than", never "better than", and nothing on the card names a direction to move
in. The span labels "Last 7 days" through "Last 12 months" are the chart card's own.

**The Quarter line.** "Your weekly average · 12.6" in the legend now prints the same
number as the comparison below it. One weekly average on the screen, named as an
average and never a limit, as the 2026-08 review passed it.

**What's New (1.5) and reviewer notes (1.5)** (`docs/app-store-listing.md`). What's
New: "Trends now compares the range you pick." and three short sentences about what
the comparisons cover, Week's three comparisons, and "If your log is newer than the
range, the figures that count days start from your first record, and Trends shows
that date." Function described, nothing promised, no imperative, no em dash, no
exclamation mark. The reviewer notes restate the 1.0 claims, say plainly that the
window 1.3's notes described is replaced by the range, name the three sources with
their years, and close with "No new permissions…", true of 1.5. Pass.

**Second pass — as it renders** (a throwaway iPhone 17 Pro on iOS 27, 1 October 2026;
ADR-0058's verification has every figure):

- *A steady weekend drinker, Quarter:* "Your weekly average · 5.1" over the chart and
  "5.1 standard drinks a week" in the card, then "That's lower than roughly 30% of US
  adults who drink." One weekly average, nothing set against it.
- *Week, a quiet week and a heavy one:* "1 standard drink a week … lower than roughly
  60%" and "20 standard drinks a week … lower than roughly 10%". The sentence moves; its
  words do not, and nothing calls either week good or bad. At accessibility sizes the
  first sentence reads "You logged 5 standard drinks in the last 7 days.", a record of
  the week, not a verdict on it.
- *A log of 40 days:* "since Aug 23" under the total and "Since Aug 23" on every segment,
  15 of 40 beside "average about 10 in 40". The label reads as a date, not as a
  milestone: it does not count the days for the reader or name a start.
- *A log of 40 days with no drinks:* "No drinks since Aug 23." over empty tracks. Not
  praised, not counted as a run.
- *The opened notes:* at Week "This figure is compared on this device…" and "This figure
  covers your last 7 days. The survey asked about a year."; clipped "Your average covers
  the days since Aug 23."

No exclamation marks, no em dashes and no imperatives in any new string. House voice
intact. Pass.

## 1.5 — Quarter and Year by day, week or month (ADR-0059, 2026-10-01)

**The control.** "Daily", "Weekly", "Monthly": the items of the menu a circular filter
button opens beside the legend at Quarter and Year, with a check on the current one,
and "Average" (an existing key) as the button's VoiceOver label with the grain as its
value. (Built first as the segments of a second picker under the range picker, and
moved into the card on the owner's review; the words did not change.) Adjectives naming
a scale, nothing more; no item is called better, normal or recommended, and the default
is simply where the range opens. The glyph carries no words. Pass.

**The legend.** "Your daily average" for a daily line at every range, beside the
reviewed "Your weekly average" and "Your monthly average". Named as the reader's own
average, never a limit or a target, as the 2026-08 review passed the others. Week and
Month said "Your average" until the owner asked for the same wording as Quarter and
Year, "for better clarity and matching with more descriptive text"; the line was
always a daily one there, so the new words say what it already was, and "Your average"
leaves the catalog. Pass.

**What's New (1.5), its third paragraph** (`docs/app-store-listing.md`): "At Quarter
and Year, you can now choose how the chart is divided: by day or week at Quarter, and by
day, week or month at Year. The dashed line shows your daily, weekly or monthly average
to match." A first draft said Quarter could show months, which it cannot; this names
each range's choices. Function described, nothing promised, no imperative, no em dash,
no exclamation mark; it names no control, so it held when the control moved into the
card. **Reviewer notes (1.5)** gain one bullet saying the same, that the choice is made
from a filter button beside the chart's legend and that it is not stored. Pass.

**As it renders** (a throwaway iPhone 17 Pro on iOS 27, 1 October 2026): "Your daily
average · 0.7" over 89 daily bars at Quarter, the per-day card beside it printing the
same 0.7; "Your weekly average · 5.2" over Year's weekly bars, the number the weekly
comparison prints for that year; the first weekly bar selected reading "Nov 1, 2025",
"1 day". Nothing set against anything. Pass.

## 2026-10-03 — Android is live on the website, the support page and the press film

Tallyist went live on Google Play before the watch app. The website's own pages
changed in `semmes/Tallyist#9` (5958d91, merged), on a new switch, `android_live`;
the support page is generated from `docs/support.md` and changes here; the press
film's end card is re-rendered. Nothing ships in the app.

- **Home page, the tip line** (`semmes/Tallyist#9`): "On iPhone, there's a tip jar
  in Settings, where you can buy me a drink." It was "There's a tip jar…", and the
  owner asked for it to be checked, because the Android app has no tip jar. Checked:
  it is true, it names where the tip jar is, and by naming iPhone it no longer
  implies Android has one, without saying so in a sentence of its own under the
  heading "Free. All of it." "Buy me a drink" is the tip jar's own Settings label.
  "On iPhone" stands for the Apple app, iPad included, as the storage line beside it
  ("On iPhone, your log lives on your device…") already uses it; "On iPhone and iPad"
  would be more literal, and would then be wanted in that line too. Kept as written.
  No exclamation mark, no em dash, no imperative. Pass.
- **The rest of #9, logged with it:** the Android section's heading "On Android."
  (was "Android is coming."); the platform row "Android · Available now"; the closing
  link "Available on Google Play"; the footer's "Tallyist is available for iPhone,
  iPad, and Android." and "Google Play and the Google Play logo are trademarks of
  Google LLC."; the press page's "a free app for iPhone and Android"; and the storage
  line's Android sentence, already reviewed for state 3. Statements of availability,
  in the forms already written for this day. Pass.
- **Support page** (`docs/support.md`): its Android answers now follow `android_live`
  as well as `platform_state` 3, so "Is there an Android app?" answers "Yes, on Google
  Play. Same app, same rules.", and the account and storage answers carry their
  Android sentences, all reviewed with the state-3 page. One sentence is new, at the
  end of "What does the tip jar unlock?": "The Android app has no tip jar." A fact,
  where the answer otherwise describes a Settings section an Android reader will not
  find. Pass.
- **The press film's end card:** "Available now on iPhone and Android", in place of
  "Available now on iPhone · Android coming soon"; and the trademark line, "iPhone is
  a trademark of Apple Inc., registered in the U.S. and other countries and regions.
  Android is a trademark of Google LLC." That closes the finding recorded with the
  film on 2026-09-28 (Apple's notice ends "and regions") and adds Google's attribution
  for the word Android, which the film now uses as a platform name. Checked at full
  size in all three aspects: the line stays on one row inside the frame. The press
  page's description of the film for assistive technology quotes the new line. Pass.
- **Support page, the bug-report paragraph** (`docs/support.md`, the owner's request
  the same day): with Android live it adds "For the Android app, give your phone model
  and Android version instead." after the watch sentence. The paragraph asked only for
  an iPhone or watch model, which an Android reader cannot give. It follows the watch
  sentence's form ("For the watch app, add your watch model and watchOS version."), a
  request for the facts a report needs, not advice; "instead" says the iPhone's model
  and iOS version do not apply. No exclamation mark, no em dash. Pass.

## 2026-10-03 — The home page's film names Android

The film under the website's hero (`semmes/Tallyist#7`, reviewed on 2026-09-27) still
ended on "Free on iPhone. Available on the App Store." after Android went live. Its end
card is re-rendered in `semmes/Tallyist#11`. Nothing ships in the app.

- **The availability line:** "Free on iPhone and Android.", the owner's choice of three
  put to them; the others were "Free on iPhone and Android. Available on the App Store
  and Google Play." and leaving the film as it was. One line where there were two, in
  the form of the press film's "Available now on iPhone and Android" and the footer's
  "Tallyist is available for iPhone, iPad, and Android." "Free" was already the film's
  claim, and it is true of both apps. "Available on the App Store." goes with the old
  line, so the film no longer names one store and not the other. No exclamation mark,
  no em dash. Pass.
- **The trademark line:** the press film's, word for word: "iPhone is a trademark of
  Apple Inc., registered in the U.S. and other countries and regions. Android is a
  trademark of Google LLC." It replaces "Apple, iPhone and App Store are trademarks of
  Apple Inc., registered in the U.S. and other countries.", which named a store the
  card no longer mentions, had no attribution for Android, and ended without Apple's
  "and regions". At full size it stays on one row, clear of the edges the page cut
  blends into the page. Pass.
- **The film's description for assistive technology** (`_includes/film.html`) quotes
  the new line. Pass.

## 2026-10-03 — The website's footer credits Android

Once Android went live, the footer on every page of the website credited Google Play
and its logo, but not Android, which the site and both films use as a platform name.
Changed in `semmes/Tallyist#12`, at the owner's request. Nothing ships in the app.

- **The footer's legal line** adds "Android is a trademark of Google LLC." after
  "Google Play and the Google Play logo are trademarks of Google LLC.", the films'
  sentence word for word, on the same `android_live` switch. A trademark notice, not a
  claim. No exclamation mark, no em dash. Pass.

## 2026-10-04 — The 1.4 rejection: the reviewer notes and the reply to App Review

App Review rejected 1.4 (1) under guidelines 2.3.2 (a promotional image with small text)
and 3.1.2(c) (no Terms of Use link in the metadata), and asked for the subscription
details to be in the reviewer notes. Both texts are for App Review only; nothing ships in
the app (`docs/app-store-listing.md`, "The rejection of 1.4 (1), 2026-10-04").

- **Reviewer notes (1.4), item 4 (was 5):** gains "Each row shows the tip's title and its
  price per month or per year. Privacy Policy and Terms of Use (Apple's standard EULA)
  links are at the bottom of that screen, and the App Store description ends with both
  links." The notification sentence becomes its own bullet. Each clause says where
  something is, and each was checked against `SupportView.swift` at 98e494b, the commit
  1.4 (1) was archived from. The "Other changes" item is dropped to stay under the
  field's 4,000 bytes (3,938 now); What's New carries it. Pass.
- **The reply to App Review:** a greeting and thanks, then one paragraph per guideline
  saying what changed and where to see it, with both URLs written out. "Apple's standard
  EULA" follows App Review's own "the standard Apple Terms of Use (EULA)". The 2.3.2
  paragraph says what was done and
  promises nothing. No exclamation mark, no em dash. Pass.
- **The description's last two lines,** "Terms of Use: …" and "Privacy Policy: …", are
  unchanged: both already close descriptions (A) and (B), reviewed on 2026-09-24.

## 2026-10-04 — 1.4 ships as 1.5: What's New, the reviewer notes and the support page

1.4 (1) was resubmitted as 1.5 (ADR-0054's amendment), so its What's New and reviewer
notes were merged with 1.5's drafts of 2026-10-01 (`docs/app-store-listing.md`). Nothing
ships in the app.

- **What's New (1.5):** 1.4's paragraphs and the 1.5 draft's, the watch first. One
  sentence changed. 1.4's "Trends' three comparisons now share one card, and the drinking
  days and weekend figures, yours and the published ones, are drawn as bars." becomes "The
  comparisons share one card, and …", the last sentence of the paragraph that opens
  "Trends now compares the range you pick.", where "Trends'", "three" and "now" would
  repeat that paragraph. 1.4's iOS 27 sentence becomes its own paragraph. Every other
  sentence is word for word from the two reviewed texts. Pass.
- **Reviewer notes (1.5), for App Review only:** opens "What's new since 1.3 (1.4 was not
  released)", a fact about the release. The Trends item restates the 1.5 draft in fewer
  words: "The comparisons now cover the range the user picks, once the log holds four
  weeks; a log newer than the range counts from its first record and says "Since" that
  date. Still bundled, dated statistics named with their sources and computed on the
  device; none is a guideline or risk figure." and "A filter button by the legend at
  Quarter and Year divides the bars by day, week or month; the choice is not stored." The
  Diagnostics bullet becomes "Review builds show Settings > Diagnostics, whose "Last
  Health read" rows list the metric, days, duration, process and time; never a value."
  Each states a fact about the app. Nothing praises, urges or judges; no exclamation mark,
  no em dash. Pass.
- **Support page:** "From version 1.4, …" becomes "From version 1.5, …" in the two answers
  that name a version, the watch app and Apple Health on Trends. A fact about which
  release carries them. Pass.

## 2026-10-08 — The App Store creative assets: header and search results

New artwork for the product page header and search results placements of iOS 27
(ADR-0060, `docs/app-store-listing.md`, "Creative assets: header and search results").
Nothing ships in the app. The text in the images, in all six (three placements, dark and
light):

- **"See your own pattern."** The website's hero line and the film's words on screen,
  both passed: kept as the design wrote it in the review of the website's own pages
  (2026-09-24), and among the film's words on screen (the home page's film, 2026-09-27).
  In a new place it says the same thing, about the counter and the calendar drawn with it. Its "See" is
  a grammatical imperative, the kind those reviews let pass in "See how it works"
  (2026-09-26) and "Tap once." (2026-09-27). Whether the house rule against imperatives
  covers a headline is still the owner's question, open since 2026-09-23 (CLAUDE.md, the
  bullet "The marketing site lives in `semmes/Tallyist`…"); this line has been the
  website's headline since 2026-09-24. No exclamation mark, no em dash. Pass.
- **Left out on purpose: "Count what you drink."**, the website's first line. Apple
  requires creative assets to meet a 4+ rating whatever the app's own rating is, and
  guideline 2.3.8 asks the same of screenshots. Whether "drink" in an alcohol tracker's
  artwork is an alcohol reference is a judgment, and ADR-0060 makes it on the cautious
  side: with no drink words and no drink glyphs the art needs no argument at review, and
  the subtitle beside it, "Alcoholic Drink Tracker", says what the app is for.
- **The counter's "2"** is the app's interface drawn as it is, not copy. The 2 sits in the
  3–5 band, as two drinks of about 2.7 standard drinks do in the app. It is held to 3:1,
  the bar for graphics: 5.77:1 in dark, and 4.42:1 in light, the app's own white on 450,
  which the app's 68pt numeral carries as large text but which falls short of the 4.5:1
  text wants at the 12 to 15 points the art's numeral shows at on an iPhone.
- **No other words.** The month is drawn as its pattern, with no day numbers and no
  weekday letters: at App Store sizes they would be text of three to six points, and
  1.4 (1) was rejected under guideline 2.3.2 for text that is "small or otherwise hard to
  read".
- **Legibility,** after 2.3.2: the headline measures at least 8.55:1 (dark) and 14.37:1
  (light) against every pixel behind it, and the tinted word at least 5.00:1 (dark) and
  4.64:1 (light). The dedicated search asset's headline renders at about 16 points on an
  iPhone search result, the universal's at about 11 if the result shows its full-height
  3:2 crop. `scripts/app-store-creative/render.js` re-checks the contrast, the safe areas
  and the fonts' coverage of the headline on every render.

Nothing praises, urges or judges, and nothing is promised. Pass.

## 2026-10-11 — The 1.5 rejection: the reply to App Review

App Review rejected 1.5 (1) twice under guideline 2.3.2, for a promotional image with
small text and for a price in Buy the creator a drink's image. The reply is for App Review
only; nothing ships in the app (`docs/app-store-listing.md`, "The rejection of 1.5 (1),
2026-10-11").

- **The reply to App Review:** a greeting and thanks, the build it resubmits, then one
  paragraph for the guideline saying what was done. "Buy the creator a drink" is the
  product's name as App Store Connect and the rejection give it. Its last sentence, that
  no display name or description mentions a price, is a claim about App Store Connect,
  so the listing says to send the reply only after that is checked. It promises nothing
  about later promotions. No exclamation mark, no em dash. Pass.

## 2026-12-07 — The Lock Screen widget, Phase 1 (ADR-0061)

One new string, and the complication's reviewed strings brought into the iOS widget
extension unchanged.

- **"Recorded as no alcohol"**, the Lock Screen's inline line on a day recorded as no
  alcohol, beside the drop's no-alcohol check. The reviewed sentence, "Recorded as no
  alcohol today", less its last word: the inline line sits beside the system's date
  ("Mon 7"), which already says the day, and in the 216pt it has there the whole sentence
  truncated to "Recorded as no alcohol…" (Phase 0). Rendered whole beside the date on the
  iPhone 17 Pro, the SE and the iPad mini. A record of what the reader did, in the app's
  own past participle; no judgment, no exclamation mark, no em dash. The watch's inline
  keeps the whole sentence. Pass.
- **Reused verbatim:** "Recorded as no alcohol today" (the rectangle's sentence and the
  spoken label), new to the iOS widget's catalog, which already held the rest: "drinks
  today", "drink today", the two counted forms, "Log one drink", "Tallyist", and the
  gallery description "See today's count and log a drink in one tap." The description is
  shown in the Lock Screen's widget gallery, reached on an unlocked phone, where the
  rectangle's ＋ does log a drink in one tap; as on the watch face, which has used the same
  description since 1.5, the circle and the inline line show the count and do not log. On
  a locked phone the platform runs no widget button, which the privacy policy and the
  reviewer notes will say in Phase 4. Pass.
- **No copy changed for size.** On the narrowest boxes the rectangle's sentence is drawn
  smaller rather than reworded, so that "Recorded" is never broken mid-word (ADR-0061).

## 2026-12-08 — The −, on the Lock Screen and the Home Screen widget (ADR-0062)

Two new strings, neither of them visible text.

- **"Remove one drink"**, the spoken label of the − on the Lock Screen rectangle and on
  the Home Screen widget's medium family. It mirrors "Log one drink", the ＋'s label beside
  it, so VoiceOver reads the pair as one control's two halves. "One" is the truth of every
  tap: the − removes today's newest drink and nothing more, never a count. The disc is
  dimmed, and disabled, when there is nothing it may remove: on both surfaces a newest
  drink Health owns, and on the medium widget also an empty or marked day. The label
  stays the same, because the system reads a disabled button as dimmed. The app's own counter is one
  adjustable element with no separate − label, so there is no phone string to match. A
  plain verb phrase with no judgment, no celebration, no exclamation mark and no em dash.
  Pass.
- **"Remove One Drink"**, the title of `RemoveOneDrinkIntent` and
  `LockScreenRemoveOneDrinkIntent`, in title case like "Log One Drink". Neither intent is
  discoverable, so the title never appears in Shortcuts, Siri or Spotlight. App Intents
  requires a title, and it reaches the app's and the widget's catalogs. Pass.
- **Reused verbatim:** "Log One Drink" as the title of `LockScreenLogOneDrinkIntent`, and
  every word the Lock Screen's row and the medium widget already drew ("drinks today",
  "drink today", the counts, "Log one drink").
- **Nothing new on screen.** The row's line of words under − · tile · ＋ is the face's own
  "drinks today" or "drink today". The medium widget's − is a glyph.

## 2026-12-09 — The small Home Screen widget's − (ADR-0062's amendment)

No new string. The small family's − takes the medium's spoken label, "Remove one drink",
beside the ＋'s "Log one drink", and its words are the same "drinks today" or "drink
today", now on one line above the − and the ＋. The entry above holds for it: the label
mirrors the ＋'s, and the disc is dimmed and disabled on an empty or marked day and for a
newest drink Health owns, as on the medium. Pass.

## 2026-12-10 — The "Log a drink" control (ADR-0063)

One new string, used three times, and one reused.

- **"Log a drink"**: the control's name in the Lock Screen's, Control Center's and the
  Action button's galleries (seen in all three), its title wherever Control Center draws
  one (the HIG says at larger sizes; not seen), and its Action button hint. The name is
  the owner's from decision 4 and Phase 0. It is a verb phrase in sentence case. It says
  what a press does and nothing about how much, so the control carries no figure and needs
  no `privacySensitive`. "A drink" is the App Shortcut's own wording for the same write,
  "Log a drink in Tallyist" (`DrinkTrackerShortcuts.swift`), where the ＋'s spoken "Log one
  drink" describes one tap of a counter. As the Action
  button's hint it follows the HIG ("Use verbs to construct the hint text"); whether the
  system shows it as written or wraps it in words of its own ("Hold to…") is the owner's
  device check, because the simulator has no Action button. No judgment, no celebration,
  no exclamation mark, no em dash. Pass.
- **Reused verbatim:** "Logs one drink, the same way the app's counter does.", the
  description `LogOneDrinkIntent` has carried in Shortcuts since 1.2, as the control's
  gallery description. It is true of a press on a locked phone too: the control runs the
  same seed rule as Today's ＋. The simulator's galleries showed the name alone, so where
  the system shows the description is unverified. "Log One Drink" is the title of
  `ControlLogOneDrinkIntent`, which is not discoverable, so it is never shown.
- **Nothing says the control works on a locked phone.** That is a fact for the reviewer
  notes and the privacy policy in Phase 4, not for a gallery label.

## 2026-12-10 — The control's count (ADR-0063's amendment)

No new string. The "Log a drink" control now draws today's count in a badge at the drop's
top right: the figures 1 to 9, and "9+" above nine. Figures and a plus sign are not copy,
but they are a new thing on the Lock Screen, so they are reviewed here.

- **Today's count and nothing else**, the figure the Lock Screen widget and the app's
  counter already print, reset at midnight (the control is asked to read again then
  when a widget is placed; without one it can show yesterday's figure until the next
  write or press, ADR-0063's amendment). No band, no colour, no total, no ≈ figure, no
  word beside it. It rises with each press and falls with each removal, and says nothing
  about whether the number is high. Pass.
- **"9+"** says "more than nine" and no more. It is not a limit and not a warning: each
  count is a symbol of its own, so the set ends where the figure still fits the round
  badge. The exact count is one look away, on the widget or in the app. Pass.
- **Nothing at 0.** An empty day, a day recorded as no alcohol and a store that could not
  be read all draw the plain drop, never a 0. A zero badge would read as a score of
  nothing. Pass.
- **Spoken:** unchanged. VoiceOver reads the control's title, "Log a drink", and not the
  count. A spoken count would be a new string and its own review.

## 2026-12-10 — The calendar's Month | Year switch and its Share control (ADR-0064)

One new string, three reused, five retired.

- **"Share %@"**: the Share control under each page's card, with the period's name,
  "Share December 2026" on Month and "Share 2026" on Year (the owner's concept B, on the
  concepts canvas). A verb phrase naming exactly what is sent, which the toolbar's bare
  glyph never did. It promises nothing about where the image goes or who sees it, and the
  share sheet's own preview shows the image before anything leaves. The visible words are
  the accessible name. Sentence case, no judgment, no celebration, no exclamation mark, no
  em dash. Pass.
- **Reused verbatim:** "Month" and "Year", the switch's two segments, Trends' own range
  names; "Period", the switch's VoiceOver label, already a catalog key (Trends' chart
  axis). "Share as a calendar", "Share as a year in review" and "%@ in review" keep their
  ADR-0029 wording on an ended year's menu, and "Blank days are days without a record, not
  days without alcohol." keeps its place under the twelve months.
- **Retired with their controls:** "Days the summary covers", "Last 30 days" as the picker's
  segment (the key stays, Trends' Month range title), "Month shown", "Last %lld days" (the
  card's rolling title), and the two spoken labels "Share this month as an image" and
  "Share this year as an image", which the visible words replace.
- **What the switch does not say:** nothing explains the switch or names the change; the
  two words are the control. The card's heading already names its period ("December 2026,
  through today", "2025"), so nothing on the page can read one period while the card reads
  another.

## 2026-12-10 — The Lock Screen card's no-alcohol sentence (ADR-0061's amendment)

One new string, the owner's own words after their device pass, shipped as written.

- **"No alcohol today"** replaces "Recorded as no alcohol today" on the Lock Screen's
  rectangular card, drawn beside the check tile on a day the reader recorded as no
  alcohol, and is what the card and the circle speak to VoiceOver then. The owner asked for
  it because the card's column is 40 to 62pt wide and the old sentence filled it with four
  small lines. It states the record's content in three words, with no verdict and no
  exclamation mark. It does not drop the distinction the old wording carried: it appears only
  on a recorded day, and a day with nothing logged shows its 0 and "drinks today", so the
  reader is never told "no alcohol" about a day they did not record. Pass.
- **Unchanged, by scope:** the inline line keeps "Recorded as no alcohol" beside the
  system's date, and the watch's card keeps "Recorded as no alcohol today". Bringing them in
  line is a one-line change each, and the owner's call.

## 2026-12-10 — 1.6's release text (the Lock Screen plan's Phase 4)

New or changed text for the 1.6 release. Every sentence says what the build does, and
each claim is in the 1.6 spec's claims table with where it is true. An adversarial review
before merging checked each claim against the code; its corrections are folded in below.

- **Privacy policy, "Widgets, the control and complications"** (both in-repo copies and
  the app's): the bullet now names the Home Screen and Lock Screen widgets and the "Log a
  drink" control, and adds "The control can add a drink while your device is locked, so
  anyone holding your device can add one to your log; removing a drink needs it
  unlocked." That is the one consequence of the control for who can change the log, said
  plainly and without alarm. It promises nothing the platform has not documented: the
  control's intent is allowed to run when locked, and the widgets' − and the app need the
  device unlocked. Whether a locked phone shows the count is a device check before
  submitting; if it does, a sentence is added. Pass.
- **Support page** (two answers, each "From version 1.6" until 1.6 is live): "so do the
  Lock Screen widget and the Log a drink control, which you can put on the Lock Screen,
  in Control Center, or on the Action button. The control works even while your iPhone
  is locked, so anyone holding it can add a drink. The widgets' buttons work once it is
  unlocked." and "the minus on the Home Screen and Lock Screen widgets removes today's
  newest drink too, unless that drink is in Apple Health. A drink Tallyist saved there is
  removed in the app, and a drink from another app is deleted in that app or in the
  Health app." The second first said "remove those in the app", which is wrong for a
  drink another app recorded: the app cannot remove one, and Today's minus skips it and
  removes the newest Tallyist drink instead. The new words follow the page's own answer
  on deleting data. Instructions, not verdicts; no em dash, no exclamation mark. Pass.
- **What's New (1.6)**, four short paragraphs in the owner's register: the Lock Screen
  widget, the control, the Home Screen widget's minus, the calendar. "It logs a drink
  even while your phone is locked" is what the build declares and Apple documents; the
  owner checks it on a locked phone before submitting. The review tightened four
  sentences: the minus comes "once you've logged one" (it is drawn only on a day with a
  drink); the badge shows today's count "up to 9+"; the small widget's minus and plus
  "sit under the count" (the plus moved, and a tap where it was now opens the app); and
  the calendar's card "covers the month or year shown", with "The last 30 days are on
  Trends." for readers whose default card that was (ADR-0064 retired it). Pass.
- **Base description**, one line: "Log a drink in one tap, from the app, a Home Screen or
  Lock Screen widget, or Control Center". Pass.
- **Reviewer notes (1.6)**: for App Review, not readers, and held to the same rule: every
  claim checkable against the build. They say the Lock Screen widget's buttons follow
  the platform's lock rule, what the minus will and will not remove, and that the
  control's intent runs on a locked phone. The first draft said the control "removes
  nothing"; it removes no drink, but on a day recorded as no alcohol its drink replaces
  that record, as every plus does, and the notes now say so. Pass.

## 2026-12-10 — The Lock Screen's inline line takes the card's words (ADR-0061's amendment)

No new string: the inline line now uses words this review passed earlier the same day.

- **"No alcohol today"** replaces "Recorded as no alcohol" on the Lock Screen's inline
  line, beside the no-alcohol glyph, on a day the reader recorded as no alcohol, and is
  what the line speaks then. The owner asked for the line and the card to match. The line
  sits beside the system's date, so "today" repeats the day; Phase 0 dropped the word only
  because the longer sentence ran out of room there. These three words are shorter than
  the ones they replace and are drawn whole ("Thu 10 · No alcohol today"). A day with
  nothing logged still shows its count and "drinks today", so the line never says "no
  alcohol" about a day the reader did not record. No exclamation mark, no em dash. Pass.
- **Retired:** "Recorded as no alcohol" from the widget catalog. The app's day sheet and
  Trends keep their own key with the same words.
- **Unchanged, by scope:** the watch's inline line, corner and card keep "Recorded as no
  alcohol today".

## 2026-12-13 — "Add specific" becomes "Add drink type" (ADR-0034's amendment)

- **"Add drink type"** replaces "Add specific" as Today's typed-drink link, in the
  Logged-today heading and under "Record no alcohol today" on an empty day. The owner's
  words, shipped as written. "Add specific" said neither what was added nor what was
  specific; the new words name what the sheet asks first, the drink's type, and they
  cannot be confused with "Add spending", the spending feature's planned link beside
  it. Same font, colour and touch target, so only the words change. A plain label, no
  verb aimed at the reader's habits, no exclamation mark, no em dash. Pass.
- **Retired:** "Add specific" from the app catalog.
- **Not changed here:** the support page, which keeps "Add specific" until 1.7 is live,
  because it describes the version in people's hands (the listing's "For 1.7
  specifically"). No VoiceOver hint is added; the link speaks its words, as before.

## 2026-12-13 — What's New (1.7) and the reviewer notes (1.7)

- **What's New (1.7)**, two lines for the owner to paste or rewrite: "When iPhone Duo is open, and on iPad in landscape, Today, the calendar and Trends now sit side by side." and
  "On Today, the plus and minus sit lower, within easier reach of your thumb." Each says what the app now does, in the
  reader's terms, with no claim about the reader. The first names both kinds of wide
  window and none of the conditions (iOS or iPadOS 27.1); the reviewer notes carry those.
  It says nothing about 1.6, by the owner's decision of 2026-12-13. "Within easier reach
  of your thumb" describes the layout, not the reader's habits. No exclamation mark, no em
  dash. Pass.
- **Reviewer notes (1.7)**: a description for App Review, never shown in the app. Factual,
  with the conditions and what is unchanged named. Pass.
- **Not written:** a line for the in-app privacy policy's new text or the Lock Screen
  inline line's words, which need none ("For 1.7 specifically"), and anything about
  spending, which has no screen in 1.7.

## 2026-12-14 — Spending's Phase 3, after its review

- **"Today's spending couldn't be read."** Today's line in place of "Spent today" when
  today's spending cannot be read. Before, nothing was drawn, which read as nothing spent.
  Worded as Today's drinks' "Today's drinks couldn't be read." and the day sheet's "This
  day's spending couldn't be read.". Factual, no apology. Pass.
- **"Spent"**, the bars' value name in the spending chart, missing from the entry below.
  The chart's own accessibility may speak it. One word, no judgment. Pass.

## 2026-12-14 — Spending after the owner's phone test

The owner's four asks from using the spending build: the amount at the top types, the add
says when the day already has spending, "Not tagged" opens its entries, and the chart reads
a bar under the finger.

- **"Add more spending"** in place of "Add spending" on Today and in the day sheet once
  the day has an entry, the owner's words ("so it's recognizable that you've already
  logged something"). "More" counts entries, never money: it sits beside "Spent today:
  $24" or the day's list, which say what was recorded, and nothing anywhere suggests
  spending more or less. Pass.
- **"Opens the amount field"**, the VoiceOver hint on the amount at the top of the sheet,
  which a tap now opens for typing. Pass.
- **"Nothing recorded"**, the chart's readout for a period with no entries, beside the
  period's name. Never "$0": the rule that a period with nothing recorded is not a zero.
  Pass.
- **The "Not tagged" list:** the title reuses "Not tagged"; "Tap an entry to choose Out
  or Home." under the entries; "All of these now have a place." once none is left; the
  line's hint "Shows these entries, to choose Out or Home" and each entry's "Opens this
  entry to edit it". The place stays the reader's choice, offered and never made for them
  (ADR-0068). Pass. The empty sentence was first "Every entry in this range has a place.",
  which the review the same day found false when a second currency still had untagged
  entries: the list is one currency's, so the sentence now speaks of the list.

## 2026-12-14 — Spending's currency list (ADR-0067's amendment)

The owner's answer to Phase 3's two currency questions: a list per entry, and the quick
amounts only where they are the right money.

- **"Currency"**, the list's title, and the VoiceOver name of the code under the sheet's
  amount, whose value is the currency's name ("Currency, US Dollar"). Pass.
- **"New entries start in this currency."** under the device's currency. It says what the
  next entry does, so a pick made abroad is not taken for a setting. No instruction. Pass.
- **"Used before"** and **"All currencies"**, the list's two headings. "Used before" says
  where the currencies come from, the reader's own log, and nothing about how much. Pass.
- **Not ours:** "Search" and "No Results for …" are the system's search field and its
  empty state, and the currency names are Foundation's, in the reader's language.
- **Where there are no chips** the sheet shows the field reviewed on 2026-12-13, "Amount",
  and no new words.

## 2026-12-14 — Settings, after an /impeccable critique and polish

The owner had the Settings page critiqued (28/40, 11 findings) and chose the layout and
accessibility fixes, a reorder, and tighter wording for the counter's footnotes:

- **What the counter logs**, the owner's own footnotes, tightened at the owner's word with
  the same meaning: "One tap records a standard drink. You can add its type later, or
  leave it as is. Once you describe a drink, one tap repeats it for the rest of the day."
  and "One tap records the type you log most often, at the size and strength you last
  logged it." Pass.
- **Standard drink size**, each region's caption ends with its unit: "One standard drink =
  14g · a 16 oz 5% beer is 1.3 standard drinks" ("2.3 units" in the UK), where it ended on
  a bare "1.3"; "16 oz" takes the space every size in the app has. Pass.
- **Comparisons**, the footnote's off form says "…doesn't appear on Trends or the
  calendar's Year page." where it said "the year view", the calendar's name before
  ADR-0064. Pass.
- No other words changed: the reorder, the readable column, the headings and the rows at
  accessibility sizes move or reshape what was there.

## 2026-12-14 — The calendar month, both at once

The owner's pick from the design canvas: while Track spending is on, the month grid shows a
day's drinks as its shade and its spending as a figure under the date.

- **The figure** is the day's sum, written as everywhere else ("$24", "$12.50"), on a
  neutral plate: one currency's sum, the reader's own first, with "+" after it on a day
  with spending in another currency, never added in. A figure too wide for its cell is
  drawn smaller, and past half size shortened and marked: from a thousand up abbreviated
  with its letter ("$1.2K", "₩154K"), below it in whole units after "≈" ("≈ KWD 16"), the
  mark the app already puts on an approximate figure, which the owner kept over tiny exact
  text (*"Keep ≈"*). A number and nothing else: no colour, no arrow, no comparison. Pass.
- **"Under a date: the spending recorded that day. No figure: nothing recorded."** under
  the legend while the switch is on. The second sentence keeps an empty cell from reading
  as no money spent. Pass.
- **"A + means spending in another currency too."** beneath it, only in a month with such
  a day. Pass.
- **VoiceOver:** a cell with spending adds "spent" and every currency's sum: "December 11,
  7 standard drinks, spent $24 and £10"; "Today, December 14, 2 standard drinks, spent
  $24". On a day with spending and no drink record, the package's "nothing logged" would
  be untrue, so the cell says "no drinks logged": "December 6, no drinks logged, spent
  $20". States what was recorded. Pass.
- **No new words** in the month and year cards' "Spending recorded" line, which at
  accessibility sizes now puts the words above the sums.

## 2026-12-13 — Spending's surfaces (the plan's Phase 3; ADR-0066 to ADR-0068)

Every string the spending surfaces put on screen or in VoiceOver, all behind "Track
spending", which starts off. The design's words where it drew them (the canvas of
2026-12-13), checked here; the rest new. A figure is a sum of what was recorded, never a
judgment: no "over", "too much", "saved" or "less", no arrow, no colour, no comparison
with another period or another person, no exclamation mark and no em dash in a sentence.

- **Settings:** the section "Spending", the switch "Track spending" over "What you spend on
  drinks, by day", and the footnote "The switch is for this device only. Off hides
  spending everywhere, Today's Add spending included. What you recorded is kept, syncs
  with the rest of your log and is in the export." It says what off does and does not do,
  so turning it off never reads as deleting, and the export does carry spending (its
  second file, below). Pass.
- **Export:** while any spending exists, Export's footnote adds "Spending you recorded
  comes as a second file." after its three sentences, so a reader who has recorded none
  never reads about a file they will not get. The file's header is machine-readable and
  never localized, like the log's. Pass.
- **Today:** "Add drink type" and "Add spending" under the counter's glyphs (option B),
  and "Spent today:" over the day's sum, one figure per currency ("$24, £10"), never
  added together. VoiceOver: "Spent today, $24", with the hint "Opens today's drinks and
  spending". States what was recorded. Pass.
- **The sheet:** titles "Add spending" and "Edit spending"; "Cancel", "Save", "Save
  changes", "Remove this entry"; "Other"; the field's placeholder "Amount"; "Where",
  "Optional", "Out", "Home", "Tap again to clear."; "Day", "Today", "Yesterday"; and
  "Not saved", the drink sheet's words for a failed save. The amount shows a dash, never
  "$0", until one is chosen, and VoiceOver says "No amount chosen" or "Amount, $20".
  The place stays a choice the reader makes, with nothing chosen. Pass.
- **Rows:** the amount, and "Out" or "Home" under it when there is one. VoiceOver: "Spent
  $24, out" or "Spent $18, at home", with the hint "Opens this entry to edit or remove
  it". The Undo bar: "Removed $24" and "Undo", the drinks' "Removed beer" pattern. Pass.
- **The day sheet:** the section "Spending", "$42 recorded" beside it, "Add spending",
  and, when the day's spending could not be read, "This day's spending couldn't be
  read.", the app's unreadable pattern. Pass.
- **History:** ＋ becomes a menu, "Add a drink" and "Add spending", and its VoiceOver name
  is "Add" while it is a menu. A day with spending and no drinks prints no drink figure
  in its heading, so no 0 appears for a day nothing was logged on. Pass.
- **Trends:** the section "Spending", the card "Spending recorded" with the span every
  card uses ("Last 12 months", or "Since Mar 3"), each currency's sum with "1 entry" or
  "N entries", the lines "Out", "Home" and "Not tagged", "No bar: nothing recorded that
  day.", "…that week." and "…that month.", "Each currency has its own total. Amounts are
  never converted.", and for an empty range "No spending recorded in the last 7 days."
  (with the other three spans), "No spending recorded since Mar 3." and "No spending
  recorded yet." The chart's VoiceOver name is "Spending by day", "…by week" or "…by
  month", with each bar's period and sum as its value. "Recorded" is in every label, so
  no line claims more than was written down. Pass.
- **The calendar:** the Month and Year cards' "Spending recorded" line, one per currency,
  and "Spending couldn't be read." when that read fails. Never on a share image. Pass.

## 2026-12-13 — Spending's release text (the plan's Phase 4), a draft for the owner

- **The privacy policy**, both in-repo copies dated December 14, 2026 (the mirror publishes
  the third on merge): "What Tallyist stores" gains "Spending you record, if you turn on
  Track spending: each amount, its currency, the day it belongs to, Out or Home if you
  choose one, and when you entered it." Every stored fact is named, `recordedAt` included,
  so the claim can be checked against the model. "Export and sharing" now says the export
  is CSV files, one for drinks and no-alcohol days and a second for spending. No em dash
  in the new sentences; the older ones around them keep theirs. Pass.
- **The support page:** "How do I record what I spend on drinks?", answered "From version
  1.8, …" until 1.8 is live, with "The Android app does not record spending." behind the
  website's Android switch. It names where each add is, says currencies are never added
  or converted, and that off keeps what was recorded. No advice about spending less. Pass.
  *(2026-12-14, after the currency list: "An amount is in your phone's currency unless
  you pick another for it." replaces "in your phone's currency" in the answer, and the
  reviewer notes say the same. Factual, and true of the build: a pick is the entry's
  alone. Pass.)*
- **What's New (1.8)**, two lines for the owner to paste or rewrite: "Track what you
  spend on drinks, if you want to: turn it on in Settings, then add an amount from Today,
  History or the calendar." and "Trends and the calendar show what you recorded, month by
  month and year by year." "If you want to" says it is optional; nothing promises to help
  anyone spend less. Pass.
- **Reviewer notes (1.8)**: for App Review, never shown in the app. Says what spending is
  not (a budget, money saved, a cost per drink) and that currencies are never converted,
  so no network is needed. Pass.
- *(2026-12-14, after the calendar's month gained a figure under each date, the owner's
  pick of "The calendar month, both at once":)* the support page's answer says "On the
  calendar, each day's amount is under its date, and the month and year cards show their
  totals."; What's New's second line becomes "Trends and the calendar show what you
  recorded, day by day, month by month and year by year." (221 characters); and the
  reviewer notes add "The calendar's month also shows each day's amount under its date."
  (1,312 bytes). Each says where the figure is and nothing about what it should be. Pass.
- *(2026-12-14, after an /impeccable critique of the page, the fixes the owner chose:)*
  the spending answer is two paragraphs of the same facts, how to record first, ending
  with the Android sentence, then where spending shows and what turning it off does.
  "Add spending on Today, in History's plus, or on a day in the Calendar records an
  amount…", which read as an instruction until its verb, became "Then tap Add spending on
  Today, in the plus menu in History, or on a day you open in the Calendar. Each entry
  holds an amount, the day it belongs to, and, if you want, where: Out or Home."; "From
  version 1.8," became "In version 1.8 and later,", since an instruction behind a version
  read as something to do now while 1.7 is live; "your phone's currency … for it" became
  "your device's currency … for that entry"; "On the calendar, each day's amount is under
  its date" became "In the calendar's month, a day's spending is under its date", since a
  day with none shows no figure; and the last sentence split in two, "Export log puts your
  spending in a second file. Turning the switch off hides spending and keeps what you
  recorded." "Can I get my log out?" gains "with spending in a second file if you recorded
  any", so the page tells the export one way. The policy says "the label Out or Home if
  you choose one", and its export bullet "a CSV file of your drinks and no-alcohol days,
  and a second file of spending if you recorded any", since the second file is made only
  when there is spending. The same facts, no new claim. Pass.
- *(The same evening, an /impeccable polish of that text against the page's own
  conventions:)* "on Today" is "on the Today screen", as "How do I log a drink?" names it;
  "In the calendar's month" is "In the Calendar's month view", since the page capitalizes
  the Calendar where it means the tab; "Export log puts" is "Settings → Export log puts",
  the page's path style; "Turning the switch off" is "Turning Track spending off", since
  the switch is now a paragraph away; and "Can I get my log out?" ends "Each file is
  created on your device and sent only where you send it.", where "created … it" followed
  two files. The three paths in this text take a no-break space before each arrow, so on a
  phone a line never starts with "→" (rendered at 375pt and 320pt); the page's five older
  paths are as they were. No fact changed. Pass.

## 2026-12-15 — Settings: Apple Health can be set up in place

From the Settings critique of 2026-12-14 (finding F6), at the owner's word to go on with the
items it left: Health's "Not set up" was a dead end, and its footnote told the reader to
"turn on access in the Health app under Sharing", which cannot be done before the first
request, since Tallyist is not in that list until it has asked.

- **"Set up Apple Health"**, the action under the status while Health has never been
  asked: sentence case like the app's other actions, and the status's own words ("Not set
  up") answered. No promise of what Health does. Pass.
- **The footnote while never asked**: "Your log is kept in the app either way. Set up Apple
  Health to save drinks there and see what other apps record." It keeps the denied form's
  first sentence and its last clause, and names the button in place of the Health app's
  Sharing list. The denied form is unchanged. Pass.

## 2026-12-16 — The calendar month stops explaining its figure (#216)

The owner's call: the figure under a date reads on its own, so the line under the legend that
explained it goes.

- **"Under a date: the spending recorded that day. No figure: nothing recorded."** Removed.
  Every figure carries its currency's mark ("$24", "$1.2K", "≈ KWD 16") and VoiceOver says
  "spent", so the first sentence repeated what the figure already shows. The entry of
  2026-12-14 passed the second sentence because it "keeps an empty cell from reading as no
  money spent"; that now rests on the empty cell, which claims nothing, and on the app never
  drawing $0 for spending. Trends keeps "No bar: nothing recorded that month.", since in a
  bar chart a missing bar reads as zero, which a blank under a date does not.
- **"A + means spending in another currency too."** Unchanged, and now the only line under
  the legend, in a month with a day spent in two currencies. Pass.

No new words. Rendered before and after on an iOS 27.2 simulator, in a month with dollars only
and one with a day in dollars and pounds: everything above the line is pixel-identical, and the
tip and the month's card move up into its place.

## 2026-12-16 — Settings: the owner's copy edits (#218)

The owner's wording for most of the page's microcopy. Four places where it changed what a
line says were put to the owner with each option's exact text, and their choices are noted
below. The owner's text had curly apostrophes; these are straight, as everywhere else in the
app. "it's own" is "its own".

- **What the counter logs, Standard drink:** "Logs one standard drink. You can add details
  later. Once a drink has details, each tap repeats it for the rest of the day." Under the
  section's title, each footnote now starts with its verb. The third sentence keeps the day
  rule (ADR-0023's revision), without which the first is untrue on a day ＋ repeats a
  described drink, and "details" is the word the app's "Add details" already uses. Pass.
- **My usual drink:** "Logs your most frequent drink type at the size and strength you last
  logged it." "It" kept at the owner's word: the size and strength are the last ones logged
  for that type (ADR-0009), not for the last drink of any type. "Most frequent" says how
  often a type is logged. Pass.
- **"Country"**, the section's title, was "Standard drink size": every choice is a country,
  and each row's caption names its standard drink. Pass.
- **The Country footnote:** "Totals are shown by your country's standard drink size.
  Changing the country also changes how past drinks are measured. What you drank doesn't
  change though." ADR-0002's lens: every past day is recounted and nothing stored changes.
  "Though" is the owner's. The skipped-setup form is unchanged. Pass.
- **Session pace:** "How many drinks you've logged in the current sitting." The owner wrote
  "had"; "logged" at their word, since the count is what was logged, as the rest of Settings
  says. A description, not an invitation (ADR-0017). Pass.
- **Comparisons, with the weekly average on:** "Your figures are compared on this device
  with published US statistics built into the app, never with data from other Tallyist
  users. The other two sources publish figures for all adults only." The owner removed
  "Compare with picks which of the survey's columns your weekly average sits beside." and,
  asked, "It's a choice of reference, not a question about you, and it stays on this
  device." too, whose "It" would otherwise have pointed at nothing. The picker's label,
  "Compare with", still frames the choice as a reference; ADR-0039's note has the cost. The
  off form is unchanged. Pass.
- **Spending:** "Turn spending on or off for this device. What you record is kept, syncs
  with the rest of your log and is exported separately in its own file." "For this device"
  at the owner's word: the switch is per device while the entries sync (ADR-0066). It is now
  the one place Settings says spending is exported in a file of its own. Pass.
- **"Export log as CSV"**, the row, was "Export log", and the section has no footnote. The
  file's header names its columns, `unit` among them, so "Totals use your current unit" is
  in the file. The privacy policy and the support page say "Settings → Export log", the
  row's first words, and keep them. Pass.

Rendered before and after on a throwaway iPhone 18 Pro on iOS 27.2, in light, dark and the
largest accessibility size: every changed line on screen, and at that size "Export log as
CSV" wraps to two lines inside its row.

## 2026-12-16 — The Lock Screen widget's gallery text

- **"See how many drinks you've logged today."**, the Lock Screen widget's description in
  its gallery, was the Home Screen widget's "See today's count and log a drink in one
  tap.", which that widget keeps. One description serves the Lock Screen's three shapes,
  and only the rectangle has ＋ and −: the circle shows the count, and the inline line the
  count's words. The new text is true of every shape and promises nothing one lacks; the
  rectangle's buttons show in its own preview. "Drinks you've logged" is the counter's own
  count, of drinks and not standard drinks, in the reader's terms. The owner's pick of
  three, 2026-12-16. No judgment, no exclamation mark, no em dash. Pass.
- **Not changed:** the watch complication's gallery uses the Home Screen widget's text too,
  and its circle, corner and inline families have no ＋ either. Whether it follows is the
  owner's call.

## 2026-12-16 — Trends with spending on: two tiles, the bar in progress, spending's average (ADR-0069)

- **"Standard drinks" and "Units"**, the drinks tile's title by region, the unit the chart
  counts, as the column heads name it; **"Spending"** is the section's existing word. Nouns,
  no verdict. Pass.
- **"Couldn't be read"**, the spending tile's caption when its query fails, beside a dash;
  VoiceOver says the existing "Spending couldn't be read." The words of every other
  unreadable state. Pass.
- **"Shows this on the chart"**, the unpicked tile's VoiceOver hint: what a tap does. Pass.
- **"Today is still in progress.", "This week is still in progress." and "%@ is still in
  progress."** (a month's name), the key under the outlined bar. A fact about the period,
  with no instruction and nothing about the reader; "still" because the total can still
  change, the owner's reason for the outline. Pass.
- **"Average %@ a day, from %lld days with spending."**, and the week's and month's forms:
  the figure and what it is the mean of, so a reader can check it against the bars. "With
  spending" names which bars count, the ones with something recorded, which is why an empty
  month does not pull the figure down. Always two or more, so the plural only. No
  comparison to anything, no direction word, never a target (ADR-0066). Pass.
- **Reused verbatim:** "Nothing recorded" and the dash for a period with no spending (the
  corrected board's words, never "None" or $0); "Not logged" and "Recorded as no alcohol"
  for the drinks tile's empty and marked days, the readout's words (ADR-0028); "Since %@"
  and the four "Last…" spans, the comparisons' headers; "%@, through today"; "Today"; the
  three "No bar: nothing recorded that…" lines, "No spending recorded…" sentences and the
  scrub tip, moved, not reworded.

## 2026-12-17 — What's New (1.8) and the reviewer notes (1.8), corrected before pasting

- **What's New, second paragraph:** "On Trends, tap Standard drinks or Spending to chart
  either one." becomes **"On Trends, tap a tile above the chart to switch between drinks
  and spending."** The drinks tile is titled by region, "Units" in the UK, so the old
  sentence named a control a UK reader does not see. The new one names the tiles by where
  they are and what they do. An instruction to the reader about a control, as What's New
  (1.8)'s first paragraph is; no judgment, no exclamation mark, no em dash. Pass.
- **What's New, third paragraph,** added on 2026-12-16 with ADR-0069 and not reviewed
  then: "On Trends, the bar still in progress is outlined until its day, week or month is
  over." A fact about the chart, true for everyone (ADR-0028's sixth amendment). Pass.
- **Reviewer notes, the cards:** the notes said the calendar's Month and Year cards show
  "a total per currency, entry counts, and a split by Out, Home and not tagged". They show
  "Spending recorded" and the total per currency only (`RecentSummaryCard`); the counts
  and the split are the Trends card's (`SpendingTrendsSection`). Now: "A card under the
  chart shows what was recorded: a total per currency, entry counts, and a split by Out,
  Home and not tagged. The calendar's Month and Year cards show the total per currency,
  and the month shows each day's amount under its date." For App Review, never shown in
  the app. Pass.
- **Reviewer notes, the export:** "Export log adds them" becomes "Settings > Export log as
  CSV adds them", the row's label since #218. Pass.

## 2026-12-21 — The storage warning, on Today as well (ADR-0004's amendment of the day)

- **"Not saving — storage unavailable"**, above Today's counter while the store could not be
  opened. Verbatim from Settings' iCloud row and the watch's strip, where it was reviewed as
  the one deliberately alarming line; no new string. It moves to where the logging happens,
  because Today drew an ordinary empty day in that state. Its em dash is the status label's
  separator, left as the other two places have it. Pass.
- **Not changed:** Settings' footnote, "Restarting the app usually fixes this." Still true.
  Leaving the app and coming back now tries again too, and keeps what was logged; saying so
  would be new copy for the owner to decide.

## 2026-12-22 — A name for the watch's type picker in VoiceOver (item 18 of the repository review)

- **"Add drink type"**, an action VoiceOver offers on the watch's counter. A touch opens the
  type picker by holding ＋; VoiceOver meets the counter as one element and could not open it at
  all. Verbatim from Today's link to the same question on the phone (2026-12-13), now a key in
  the watch's catalog too. Spoken, never drawn. The owner approved the words on 2026-12-22. Pass.

## 2026-12-22 — A drink deleted in Health leaves Tallyist (ADR-0071)

1.9 follows a deletion in Health, and nothing a reader could read said so.

- **Settings, Apple Health,** while saving is allowed: "Your drinks are saved to Health as
  alcoholic beverages, **and deleting one there removes it from your log**." The clause is new and
  the rest of the footnote is as it was. It tells whoever goes to delete one there what else goes.
  Pass.
- **Privacy policy, "Deleting your data":** "A drink you delete there leaves your Tallyist log too,
  the next time you open the app. Deleting many days of drinks there at once, as Health's Delete All
  does, leaves the drinks you logged in Tallyist alone." "Many days" is more than 14, or more than 3
  when nothing of Tallyist's is left there (`HealthDeletions.isClearing`). It says "the drinks you
  logged" because one that only counts another app's record goes with that record, as it always has.
  Pass. *(It should not have passed. A reader can't know what "many" is, and Delete All does take a log of
  three days or fewer out of Tallyist. Corrected on 2026-12-31, in the last entry here.)*
- **Privacy policy, "What Tallyist stores":** "The random identifiers of each drink you change or
  remove, and when you did, kept until Apple Health has the change and, after a removal, for about a
  month. They say nothing else about the drink." The list reads as a complete one, and the app keeps
  this (`HealthKitService.owed`): the entry's own identifier and its sample's. Pass.
- **Support page, "How do I delete my data?":** the policy's two sentences, after "From version
  1.9, ". That comes out when 1.9 is live. Pass.

## 2026-12-29 — Settings, while the app can't open its storage (ADR-0004's note of the day)

1.9 writes nothing to Health in that state, and Settings still showed a tick and "Saving to
Health". The owner settled each of these. The note with Health allowed is their own sentence, written
in place of the three they were offered; the iCloud note is one of the options.

- **"Not saving to Health"**, Settings, Apple Health, with Health allowed. Verbatim from the line
  for a refused permission, dashed circle and all; no new string. Pass.
- **"Nothing is saved to Health until the app can store it."**, the note under it, verbatim from the
  owner. It says when this ends, and the iCloud note just below gives the cause. The refused
  permission's note sends the reader to the Health app, where there would be nothing to change.
  Pass.
- **"The app couldn't open its storage, so drinks you log aren't saved yet. Leave the app and
  come back to try again. If you quit it instead, they're lost."**, the iCloud note, in place of
  "…so drinks you log won't be kept. Restarting the app usually fixes this." That was the choice the
  2026-12-21 entry left to the owner: restarting loses what was logged meanwhile, and coming back
  keeps it. The instruction is about the app, not about drinking, and "lost" is the plain fact.
  Pass.
- **"Turn on access in the Health app under Sharing to save drinks there and see what other apps
  record."** and **"Set up Apple Health to save drinks there and see what other apps record."**, the
  notes for Health refused and never asked, in that state only. Each is the note as it was without
  its first sentence, "Your log is kept in the app either way.", which is not so then. With Health not
  on the device the note said nothing else, so there is none. The owner: "Leave it out". Pass.
- **Not changed:** the lines for Health refused, never asked and not on the device, iCloud's line,
  "Not saving — storage unavailable", and everything in both sections while the storage is open.

## 2026-12-31 — Settings in cards, with a button for each thing wrong (ADR-0072)

Drawn on the design canvas on 2026-12-29, where the owner chose the groups, edited them by hand and
approved each state. What is not listed is 1.9's own wording, moved and not reworded.

- **"Enjoying Tallyist"**, the first heading, over "Buy me a drink". It says who the row is for and
  asks for nothing; the row says what it is, and the page it opens says that tips unlock nothing. The
  owner's heading and the owner's place for it (ADR-0012's note of 2026-12-29). Pass.
- **"Logging"**, **"Apple Health and your log"** and **"Apple Watch features"**, two headings and a
  card's title. Names for what is under them. The last says where the four figures come from, and the
  note beneath still says that they are shown on Trends. Pass.
- **"Grant Health access"** and **"Sign in to iCloud"**, buttons under "Not saving to Health" and "Not
  syncing — no iCloud account". The owner asked for both by those names. Each names what is missing,
  which is a permission or an account and nothing about drinking. Pass.
- **"Open the Settings app"**, the button where iCloud is restricted, unavailable for now, has not
  synced yet or has not been checked. Signing in is not what those lack, so the button says what the
  press does and promises no more. Pass.
- **"Try again"**, the button under "Not saving — storage unavailable". Pass.
- **"Turn on access in the Settings app, under Privacy & Security and then Health, to save drinks
  there and see what other apps record."**, the note for Health refused, after "Your log is kept in the
  app either way." except while the storage cannot open. It said "in the Health app under Sharing".
  That is right too, and the note while Health is saving keeps it, but it is not where the button
  goes. Pass.
- **"The app still couldn't open its storage, so drinks you log aren't saved yet. …"**, the iCloud note
  after a "Try again" that did not help: the note the owner chose on 2026-12-29 with "still" in it, so
  that a press which changes nothing says so. It was not on the canvas. Pass.
- **"System"**, **"Light"** and **"Dark"** are as they were on screen, and are keys in the catalog for
  the first time. Pass.
- **Gone, on the owner's canvas:** the headings "Session pace", "Apple Health on Trends", "Apple
  Health", "iCloud" and "Export", and the sentence under Track spending, "Turn spending on or off for
  this device. What you record is kept, syncs with the rest of your log and is exported separately in
  its own file." The support page says that turning it off keeps what was recorded and that spending is
  a file of its own. That the switch is this device's alone is now said nowhere.
- **Privacy policy, "Where your data can go":** "Each has its own switch in Settings, and all four are
  off until you turn them on there or from a card on Trends that asks once." It named the heading
  "Apple Health on Trends". Both copies, dated December 31, 2026. Pass.
- **Support page,** three sentences that named a heading: "In Settings, under Country: …"; "Turn on
  Track spending in Settings. Then tap Add spending …", which also loses "In version 1.8 and later"
  now that 1.8 is live; and "They are off until you turn them on in Settings, or from a card on Trends
  that asks once." Pass.
- **Said twice, as drawn:** the storage note's "Leave the app and come back to try again." stands over
  a button that does the same. The note was chosen before there was a button, and cutting it is the
  owner's call.

## 2026-12-31 — Heart rate around a first drink, on the card with the overnight figures (ADR-0073)

The owner approved the card's words on a drawing the same day. What wasn't on the drawing is marked.
The risk is the one ADR-0050 names: two figures side by side can read as a verdict.

- **"From Apple Watch or wearable device"**, the heading over the card and over the one-time offer, in
  place of "From Apple Health". The owner's words. It says what recorded the figures, and the note says
  that they are read from Apple Health. Nothing typed into Health is on the card. A reading that another
  app wrote can be, because Health doesn't say that a device was worn. Pass.
- **"Heart rate around your first drink"**, the label over the two rows and the switch's name. "Around"
  gives the hours and no cause, where "after your first drink" alone would say what the drink did. Pass.
- **"Two hours before"** and **"Three hours after"**, the rows. They name hours. No figure, sentence or
  spoken label sets one against the other. Pass.
- **"16 and 37 days"**, under each row, where the overnight rows say nights. Pass.
- **"On days you logged drinks, 76 beats per minute, over 16 days. In the same hours on days recorded as
  no alcohol, 76 beats per minute, over 37 days."**, at the large text sizes. VoiceOver reads the same at
  every size after "Heart rate in the two hours before your first drink." or "…the three hours after your
  first drink." The overnight rows' sentence, with no word that compares. "In the same hours" wasn't on
  the drawing: at these sizes nothing else says which hours of a day without a first drink these are.
  Pass.
- **"From Apple Watch or wearable device, last 13 weeks"** and the three other ranges, the line under the
  card. Pass.
- **"From Apple Watch or wearable device, since Dec 1"**, where the reader shares nothing on the card
  from any earlier. It says how far back the figures go and doesn't ask for more. Not on the drawing.
  Pass.
- **The note**, two paragraphs with both groups of rows on the card and one with either alone. "Days
  differ in other ways too, such as food, company and moving around." is why the two averages can't say
  what a drink did. It is about the comparison and not about the reader. "While you were still" is
  Health's own mark on a reading. It doesn't name two other things that are left out: a first drink
  stamped noon, and the late hours of a night the watch was worn to bed. The one-paragraph forms weren't
  on the drawing, and are its own sentences. Pass.
- **"Some rows go back only as far as you share those readings with Tallyist."**, added to the note when
  they do. It explains the card and suggests nothing. Not on the drawing. Pass.
- **"Shown at Month, Quarter and Year"**, the switch's caption, after heart rate variability's "Shown at
  Quarter and Year". Trends opens on Week, where these rows never show. Not on the drawing. Pass.
- **"Each switch puts figures from Apple Health beside your log on Trends."**, the first sentence of the
  note under the switches. It said "one figure", and the new switch shows two rows. Not on the drawing.
  Pass.
- **Privacy policy, "Where your data can go":** five kinds of Health data where it named four, "your
  heart rate hour by hour" the fifth, and what they are used for, in a sentence of its own: "The averages
  cover nights you logged drinks and nights you recorded as no alcohol and, for your heart rate, the hours
  around each day's first drink and the same hours on days you recorded as no alcohol." Under "Apple
  Health", "Where you share only recent data, it also reads the day that sharing starts.", which the app
  asks iOS for these figures and already asked for drinks. Both copies. Pass.
- **Apple's permission text:** "heart rate" at the head of what it reads if turned on. Pass.
- **Not changed:** the offer's rows, sentences and buttons, the wrist temperature sentence, and the four
  other switches with their captions.

## 2026-12-31 — 1.9's release text

Written once the owner had tried the card on their phone and put it in 1.9 beside the new Settings page.
The risk is the entry's above, in the two places read by people who haven't seen the card: What's New can
sound like an offer to find out what drinking does to a heart. So it says which hours are shown and what
they stand next to, and nothing about what anybody will find.

- **What's New (1.9)**, 746 characters:
  - **"Trends can show your heart rate around your first drink: the two hours before it and the three hours
    after, next to the same hours on days you recorded as no alcohol."** The policy's description in fewer
    words. Pass.
  - **"You don't need to wear your watch to bed."** The reason for the rows, and a fact about the app. It
    is about the watch and not about drinking. Pass.
  - **"It shows at Month, Quarter and Year once there are enough days of each kind with readings from your
    watch."** Without it somebody would turn the switch on, look at Week and see nothing. "Your watch"
    promises nothing for a ring or another brand. Pass.
  - **"Settings is now in six groups. If Health access is off or you're signed out of iCloud, a button there
    takes you to iOS Settings."** and **"A drink you delete in the Health app now leaves Tallyist too. Days
    you recorded as no alcohol stay on their dates when you travel."** What changed, with no praise for it.
    Pass.
  - **"On Trends, resting heart rate, sleep and heart rate variability no longer count readings typed into
    Health by hand."** Somebody who types them in loses rows, so it is said and not left to be found. It
    names the rows, because a drink typed into Health still joins the log. Pass.
- **Support page, "What is Apple Health on Trends?":** three paragraphs where there was one. The second is
  new: which hours, where the switch is, how many days it takes, that only readings marked as taken while
  still count, and which days don't: "A day isn't counted if its first drink came from another app and you
  haven't added its details, or if you added it from the Calendar and left its time at noon." Somebody who
  fills in past days would otherwise find them missing with no reason given. "Apple Watch adds that mark,
  and another wearable's app may not." says why somebody's own wearable may bring nothing up. In the third,
  "An Apple Watch or another wearable records these figures", after the card's heading, and what typing a
  reading in does. What 1.8 doesn't do follows "From version 1.9, ". Pass.
- **The App Store description:** "If you turn it on, Trends can also show your resting heart rate, sleep,
  heart rate variability, wrist temperature, and heart rate around your first drink from Apple Health
  beside your log, as your own averages. They are read on your device and never stored." It is suggested
  for the owner's live text and is in both of 1.4's. It says what is read, as guideline 2.5.1 asks, and
  promises no finding. Pass.
- **Reviewer notes (1.9)**, 3,099 bytes: for App Review and nobody else. "Nothing about drinking is
  inferred from heart rate" is 1.4's sentence, narrowed to what is new. Pass.
- **The privacy policy and the support page, on deleting drinks in Health:** "A drink you delete there leaves
  your Tallyist log too, the next time you open the app, as long as Tallyist can still save to Health. The
  drinks you logged in Tallyist stay in the log if you delete more than 14 days of them there at once, or if
  you use Health's Delete All and they are on more than three days." It was "Deleting many days of drinks
  there at once, as Health's Delete All does, leaves the drinks you logged in Tallyist alone.", which is
  untrue of a log of three days or fewer and of ten days deleted from a longer one, and nothing here can
  undo it. A reader about to press Delete All now has the numbers. The support page says it in the same
  words. Pass.

Before the merge, each sentence was read against the code by a second reader who hadn't written any of it.
The deletion sentence and the Settings button's were wrong, and the rest above said too much or too little.

## 2027-01-01 — Saving a picture to Photos

The owner asked, for 1.9, to save a year's two pictures to Photos. iOS's own Save Image does it, so there
is no new button or label. The new words are the reason iOS shows in its question, and what the policy, the
support page and the release texts say about it. The risk is a line that reads as a suggestion
to keep or show a picture of somebody's drinking. So each line says what Save Image does and how to find
it, and none suggests using it (ADR-0027, ADR-0074).

- **iOS's question:** "Tallyist adds a picture of your month or year when you choose to save one. It can't
  see any of your photos." When it happens, what is added, and what the access doesn't reach. Pass.
- **Privacy policy, "Export and sharing":** "The first time you choose Save Image there, iOS asks whether
  Tallyist may add to your photo library, and you can change your answer in the Settings app under Privacy &
  Security. Tallyist can only add to it, and can't see any of your photos. A saved image is then one of your
  photos, and syncs with them if you use iCloud Photos." The last sentence is there because the section is
  about where a reader's data goes, and a saved picture can go further than the phone. Both copies, dated
  January 1, 2027. Pass.
- **Privacy policy and support page, on deleting data:** "Pictures and files you saved to Photos or Files
  stay there until you delete them." Both list what deleting the app doesn't reach, and a saved picture is
  one more. Pass.
- **Support page, "Can I save a month or a year to Photos on my iPhone or iPad?":** how to, what the access
  is, and the way back after Don't Allow, since the app says nothing when Save Image is missing. The
  question names the devices because Android's readers use the same page. "From version 1.9, " until 1.9 is
  live. Pass.
- **What's New (1.9)**, now 844 characters: "You can save a picture of a month or a year to Photos. Share in
  the Calendar now has Save Image." What is possible now and where it is. Pass.
- **Reviewer notes (1.9)**, now 3,609 bytes: a fifth item, and the closing line names both permissions.
  Pass.
- **Not changed:** the Share button and its two choices for a year that has ended.

A second reader checked each sentence against the app. The first drafts put Share "under the month", which
it isn't on an iPad on its side, said that every past year offers two pictures, and left a saved picture out
of what deleting the app leaves behind.

## 2027-01-01 — The year in review's legend (ADR-0029)

The owner asked for the caption over the chart to go, and for a legend at the bottom in its place:
*"Something like -- Average drinks per month, 47."*

- **Legend, US and Australia:** "Average standard drinks per month, 47", after a short piece of the chart's
  dashed line. **UK:** "Average units per month, 82.3". Each says what the line is and what it counts. No
  target, nothing compared, and it reads the same to somebody the picture was sent to. "standard" is added
  to the owner's words, because the number counts standard drinks and nothing else beside the chart says so.
  Absent at an average of 0, when no line is drawn. Pass.
- **Gone:** "Standard drinks by month", "Units by month" and "the dashed line is your average, 47".
