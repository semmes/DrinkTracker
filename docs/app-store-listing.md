# App Store listing — paste-ready metadata

**Status:** 1.0 (2026-08-25), 1.1 (2026-09-01), 1.2 (2026-09-05) and 1.3
(2026-09-20) live — the dates are the store's own (its version history, and
for 1.0 the app's release date), read on 2026-09-23, when the owner reported
1.3's approval; 1.4 submitted for review on 2026-09-26 (the owner; build
1.4 (1)), carrying the Apple Watch app and Apple Health on Trends together
(ADR-0054), and rejected on 2026-10-04 on two metadata items, a promotional
image (2.3.2) and the Terms of Use link (3.1.2(c)). **1.4 was never
released:** the same day the owner renamed that version 1.5 in App Store
Connect, attached a 1.5 build from `main` and resubmitted it with the
subscription group and both recurring tips, so 1.5 carries 1.4's features and
the Trends work of ADR-0058 and ADR-0059 ("The rejection of 1.4 (1),
2026-10-04" says what happened). 1.5's What's New and reviewer notes below
are the combined ones handed over for that submission. 1.5 (1) was rejected
on 2026-10-11 on the promotional images alone (2.3.2, twice), so the same
build can go back ("The rejection of 1.5 (1), 2026-10-11"). **1.5 is live**
since 2026-10-19 (01:10 UTC on the 20th, the store's version history, read on
2026-10-20 when the owner reported the approval), the first release with the
watch app, Apple Health on Trends and the recurring tips. Its What's New is
the owner's own, recorded under "What's New (1.5)". **1.6 is live** since
2026-12-11 (16:49 UTC, the store's version history, read on 2026-12-13 when the
owner reported the approval): the Lock Screen widget, the "Log a drink" control,
the Home Screen widget's minus and the calendar's Month | Year switch. Its
What's New is the owner's own, recorded under "What's New (1.6)". **Its build,
1.6 (1), was archived from a checkout at af05924**, so it lacks three changes
merged after that: iPhone Duo's side-by-side layout (ADR-0065), the in-app
privacy policy's December 10 text and the Lock Screen inline line's words
("For 1.6 specifically", "Which build went out"). They ship with 1.7, by the
owner's decision of 2026-12-13 ("For 1.7 specifically"). **1.7 is live** since
2026-12-14 (14:43 UTC, the store's version history, read the same day when the
owner reported the approval): build 1.7 (1), archived from 92ba3e4, with those
three changes and Today's lower counter. Its What's New is the owner's own,
recorded under "What's New (1.7)". **1.8 is live** since 2026-12-25 (01:08 UTC
on the 26th, the iTunes lookup API, read on 2026-12-31): spending, Trends' tiles
and the day sheet's swipes. The build submitted was 1.8 (2), archived from
878d32c; App Store Connect also holds a 1.8 (1) built from an old worktree
("For 1.8 specifically"). Its What's New is the owner's own, recorded under
"What's New (1.8)" ·
**Owner:** Shawn · App Store Connect → App Information / the version page.
Everything here has been through the same 1.4.3 tone review as the app's own
copy: factual, no celebration, no verdicts — except 1.3's as-shipped What's
New, which is recorded as a fact, not offered for pasting.

**Where the live listing differs from this file** (read 2026-09-23; the owner
edited App Store Connect directly): the subtitle reads **"Alcoholic Drink
Tracker"**, not the one in the table below, and the What's New that shipped for
1.1 and for 1.3 is the owner's own shorter text rather than the draft here —
1.3's is recorded under its heading. 1.2's went out as drafted, its dashes
turned to commas and colons. The Privacy Policy and Support URLs on the listing
are still the `semmes.github.io/Tallyist/` ones, which redirect to `tallyist.co`
since 2026-09-24; the table below gives the addresses to set with 1.4
(ADR-0024, amended 2026-09-24).

**Read again on 2026-10-20, with 1.5 live:** the Privacy Policy, Support and
Developer Website links are `tallyist.co`'s, as in the table below. The subtitle
is still "Alcoholic Drink Tracker". The promotional text is the owner's, "Apple
Watch and iOS 27 support is here!", which the product page shows above the
description and the lookup API leaves out. The in-app purchases are "Buy a
drink every year" at $99.99, "A drink every month" at $4.99 and "Buy the
creator a drink" at $4.99. The yearly tip's name is not "A drink every year",
which the descriptions below give, so match it before pasting either.

**The description differs too** (read 2026-09-23 through the iTunes lookup API,
which the read above did not check). The live one is 581 characters, the owner's
own, and not the text under "Description" below. Three things in it disagree with
the record: it says "Log a drink in two taps", where the app and this file say one;
it says "Everything lives in Apple Health on your device", where the privacy policy
says the log lives in the app's own database and Health is optional; and it has no
subscription paragraph, which the note under "Description" says must stay while
recurring tips exist (guideline 3.1.2(c) and Apple's subscriptions page: each
recurring tip's title, period and price, and the Terms of Use and privacy links).
On 2026-10-20, with 1.5 live, it is 707 characters: the same text, with the
Terms of Use and Privacy Policy lines now at its end and still no subscription
paragraph. App Review approved 1.5 with it, with both recurring tips on sale.

**Read again on 2026-12-13, with 1.6 live** (the product page and the lookup
API): the description is the same 707 characters, App Review approved 1.6 with
it too, and the subtitle, the three in-app purchases and their prices, and the
Privacy Policy, Support and Developer Website links are as on 2026-10-20. **The
promotional text is new**, the owner's, 96 characters: "The best free alcoholic
drink tracker. One tap to log, a calendar of your days, month, and year." It
has not been through the 1.4.3 review, and its "One tap to log" sits above the
description's "Log a drink in two taps".

## App Information

| Field | Value |
|---|---|
| Name | **Tallyist** |
| Subtitle (30 chars max) | `Your drinks, tallied.` |
| Primary category | Health & Fitness |
| Privacy Policy URL (App privacy page) | `https://tallyist.co/privacy/` (from 1.4) |
| Support URL (version page) | `https://tallyist.co/support/` (from 1.4) |
| Marketing URL (version page) | `https://tallyist.co/` (from 1.4, optional) |
| License Agreement | Apple's standard EULA (leave the custom EULA field empty) |

## Description

```
Tallyist keeps an honest count of what you drink, so you can see your own
pattern. One tap per drink, like tick marks on a napkin — except this napkin
does charts.

No goals, no streaks, no lectures, no judgement. Tallyist reports; it never
grades.

— Log a drink in one tap, from the app, a Home Screen or Lock Screen widget,
  or Control Center
— A counter you can turn up or down, not a form to fill in
— Calendar of your days, shaded by amount — including days with none, which
  count as a fact of their own
— Press and drag across the calendar to fill several days at once
— Weekly, monthly, quarterly, and yearly totals with your own average — never
  a target
— Export your whole log as a CSV any time; it's your record
— Log by voice with Siri, or from Shortcuts and the Action button
— Standard-drink math for the US, UK, and Australia, switchable any time
— Saves to Apple Health if you allow it, so a doctor can see the full picture
  if you choose to share it

Private by design: no account, no server, no ads, no analytics. Your log lives
on your device, syncs through your own private iCloud, and the developer
cannot read any of it.

Tallyist is free, and everything in it is free. If it earns a place on your
home screen, there's an optional tip jar ("Buy me a drink") — a one-time
$4.99 tip, or recurring support at A Drink Every Month ($4.99/month,
auto-renews monthly) or A Drink Every Year ($99.99/year, auto-renews yearly).
Tips unlock nothing. Recurring tips renew automatically until cancelled in
your App Store account settings, at least 24 hours before the period ends.
If you allow notifications, Tallyist reminds you a week before each renewal
so you can cancel first if you want.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://semmes.github.io/Tallyist/privacy/
```

Notes on the description, so edits keep it compliant:
- **Guideline 3.1.2(c) and Apple's subscriptions page**
  (developer.apple.com/app-store/subscriptions/) are why the tip paragraph
  names each subscription's title, duration, and price per period, and why
  both links appear verbatim: "your app and App Store metadata must include
  links to your Terms of Use and Privacy Policy". (This line credited
  3.1.2(a) until 2026-09-26; that section is about permissible uses.)
  Keep all of that if you rewrite the rest. If ASC prices ever change, change
  them here in the same breath.
- **Guideline 1.4.3** is why there are no health claims, no "drink less"
  framing, and no promises — the description only says what the app does.

### Description for 1.4

*Also the description for 1.5, since 1.4 was never released. On 2026-10-04
the owner added the two link lines that close (A) and (B) to the text in App
Store Connect, after App Review found no Terms of Use link (guideline
3.1.2(c)); which text was there before is visible only in App Store Connect.
On 2026-12-31 both gained heart rate around a first drink, which 1.9 adds. The
live text is neither of them, and "For 1.9 specifically" has the one sentence
it lacks.*

**Paste one of these before 1.4 is submitted.** The live description (the
owner's own, read 2026-09-23 and described in the status block above) has no
subscription paragraph, which guideline 3.1.2(c) and Apple's subscriptions
page require while recurring tips are sold, and it says nothing about the two
things 1.4 adds. Guideline 2.5.1 asks
that an app's HealthKit use be indicated in its description, and 1.4 is the
first version that reads anything from Health beyond alcohol. Either text below
fixes both. They differ only in voice.

**(A) The reviewed description, updated for 1.4.** One bullet changed (the
first) and one added:

```
Tallyist keeps an honest count of what you drink, so you can see your own
pattern. One tap per drink, like tick marks on a napkin — except this napkin
does charts.

No goals, no streaks, no lectures, no judgement. Tallyist reports; it never
grades.

— Log a drink in one tap, from the app, the home-screen widget, or your
  Apple Watch
— A counter you can turn up or down, not a form to fill in
— Calendar of your days, shaded by amount — including days with none, which
  count as a fact of their own
— Press and drag across the calendar to fill several days at once
— Weekly, monthly, quarterly, and yearly totals with your own average — never
  a target
— Export your whole log as a CSV any time; it's your record
— Log by voice with Siri, or from Shortcuts and the Action button
— Standard-drink math for the US, UK, and Australia, switchable any time
— Saves to Apple Health if you allow it, so a doctor can see the full picture
  if you choose to share it
— If you turn it on, Trends can show your resting heart rate, sleep, heart
  rate variability, and wrist temperature from Apple Health beside your log,
  as your own averages on nights you logged drinks and on nights you recorded
  as no alcohol, and your heart rate around your first drink, beside the same
  hours on days you recorded as no alcohol. They are read on your device and
  never stored

Private by design: no account, no server, no ads, no analytics. Your log lives
on your device, syncs through your own private iCloud, and the developer
cannot read any of it.

Tallyist is free, and everything in it is free. If it earns a place on your
home screen, there's an optional tip jar ("Buy me a drink") — a one-time
$4.99 tip, or recurring support at A Drink Every Month ($4.99/month,
auto-renews monthly) or A Drink Every Year ($99.99/year, auto-renews yearly).
Tips unlock nothing. Recurring tips renew automatically until cancelled in
your App Store account settings, at least 24 hours before the period ends.
If you allow notifications, Tallyist reminds you a week before each renewal
so you can cancel first if you want.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://tallyist.co/privacy/
```

**(B) The owner's live description, corrected.** The owner's own words, with
four changes: "two taps" is "one tap", which is what the app does; the Apple
Watch and the Health figures on Trends are named, with the size choice
said to be the iPhone's, since the watch logs a type at its default size; "Everything lives in Apple
Health on your device" is replaced, because the log lives in the app's own
storage and Health is optional; and the subscription paragraph and the two
links are restored.

```
How much do you actually drink in a week? Most people can't say, the count slips away between Tuesday and Saturday.
Tallyist gives you an honest picture, without the lecture. Log a drink in one tap, on your iPhone or your Apple Watch. Beer, wine, spirits, or anything else. On iPhone, pick a size, and Tallyist does the math for you. Adjust the details after if you want to, nothing blocks you from logging fast.

See your day, your week, your month. Just the numbers, no streaks, no scores, no judgment either direction. If you turn it on, Trends can also show your resting heart rate, sleep, heart rate variability, wrist temperature, and heart rate around your first drink from Apple Health beside your log, as your own averages. They are read on your device and never stored.
Your log lives on your device and syncs through your own private iCloud. Saving to Apple Health is optional. No account to create, no signup, nothing sold or shared.

Tallyist is free, and everything in it is free. There's an optional tip jar: a one-time $4.99 tip, or recurring support at A Drink Every Month ($4.99/month, auto-renews monthly) or A Drink Every Year ($99.99/year, auto-renews yearly). Tips unlock nothing. Recurring tips renew automatically until cancelled in your App Store account settings, at least 24 hours before the period ends. If you allow notifications, Tallyist reminds you a week before each renewal.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://tallyist.co/privacy/
```

Both went through the 1.4.3 review with 1.4's other copy
(`docs/copy-review-1.4.3.md`, "1.4 release"). The prices are ASC's as recorded
here; check them against ASC before pasting.

## Keywords (100 chars max)

```
drink,tracker,alcohol,tally,counter,log,standard drinks,units,sober,health,habit,diary
```

## Promotional text (170 chars, changeable without review)

```
An honest tally of what you drink. One tap to log, a calendar of your days,
no judgement anywhere. Free, private, no account.
```

## Creative assets: header and search results (iOS 27)

Drawn on 2026-10-08 (ADR-0060, proposed; the copy review the same day). iOS 27 and
iPadOS 27 show an optional **product page header**, which Apple calls "the first thing
they'll notice" on the product page, and an optional **search results** asset in place of
the screenshots in a search result.
Devices on earlier versions keep the screenshots. Apple's sources: App Store Connect
Help, "Creative assets specifications", "Manage your App Store assets" and "Submit
assets from Asset Library"; the "App Store asset best practices and resources" page;
WWDC26 session 205.

**The files** come from `scripts/app-store-creative/` (`node render.js`, about 40
seconds); they are not in git. Each is 8-bit RGB with no alpha, which App Store
Connect requires.

| Upload | File | Size |
|---|---|---|
| Header (recommended) | `tallyist-header-3840x1646.png` | 3840 × 1646, 21:9 |
| Search Results (recommended) | `tallyist-search-results-3840x2560.png` | 3840 × 2560, 3:2 |
| Or both, as one asset | `tallyist-universal-5244x2950.png`, in Header, with "Use header asset in search results" | 5244 × 2950, 16:9, PNG only |
| A product page optimization test | `tallyist-header-light-3840x1646.png`, and the other two `-light` files if the test takes them | as above |

The dedicated pair is recommended because its headline is larger where it counts:
about 16 points on an iPhone search result, against about 11 for the universal
asset if the result shows its full-height 3:2 crop, since the universal's safe area
is the narrowest of the three for its frame. Used as the header, the universal's month
is also cut through a row by any crop between its safe area and its full frame. The
light set is the other side of a test, not a second set to publish: Apple suggests
product page optimization for header visuals, and documents no test of a search
results asset.

**When.** Not into a version submission already in review. An asset assigned to a
version is reviewed with it, and a new metadata item is one more thing App Review
can hold the release on (1.4 (1) was rejected for a promotional image). Upload to
the Asset Library now, where an asset waits in Prepare for Submission at no cost,
and submit it once the version in review is approved. The app has approved
versions, so the assets can go to App Review on their own, with no new version
("Standalone assets are reviewed against your app's latest version"); once approved,
setting them live needs no submission at all.

**In App Store Connect** (Apple's help, step by step):
1. **Upload.** Apps → Tallyist → **Asset Library** → add (+) → **Upload Creative
   Assets** → choose the files → Upload.
2. **Preview, before anything is submitted.** Apple's help documents Preview only on
   a version page; its flow for the live version (step 5) has none. On a version page
   that is not in an active submission (the next version's, once it exists; not
   1.4's, which goes back to App Review with only the fixes for its rejection):
   Product Page Information → **Header and Search Results** tab → Header → **Browse
   Assets** → the header asset → Save; the same for Search Results, or for the
   universal asset **Use header asset in search results** → **Preview**, on iPhone and
   iPad in each orientation. The safe areas the art was laid out for are Apple's
   template layers; Preview is the only place the real crops show.
3. **Keep or remove.** An asset assigned to a version is reviewed with that version,
   and can't be submitted on its own while that version is in an active submission.
   To send the assets on their own, click **Delete** on each placement before that
   version is submitted (they stay in the Asset Library); to ship them with the
   version, leave them.
4. **Submit on their own,** when the version in review is approved: Asset Library →
   **Edit** → select the assets → **Add for Review** → a new submission → platform
   iOS → **Submit for Review**.
5. **Publish,** once approved, on the live version's page: Product Page Information →
   **Header and Search Results** tab → Header → **Browse Assets** → the header asset →
   Next → **Publish**. The same for Search Results.

**Keeping them compliant** when they change: the 4+ rule applies to the art whatever
the app's own rating, and by ADR-0060's judgment that means no drink, glass, bottle
or drink glyph and no drink words, which is why the website's "Count what you
drink." is not used; no prices, URLs, copyright symbols, other platforms (Android
included) or Apple recognitions; the headline and counter 4% inside each template's
safe area; the headline at 4.5:1 or better against every pixel behind it, and no
other words in the art (the counter's 2 is part of the drawn counter, held to 3:1 like
the ＋). A new headline goes through the copy review.

## What's New (first version)

```
First release: one-tap logging, the home-screen widget, calendar with
drag-to-fill, trends, Apple Health, and iCloud sync.
```

## What's New (1.1)

```
Your history from other apps, automatically: drinks recorded in Apple
Health by any app now appear in Tallyist — counter, calendar, and
trends — clearly labeled and counted as logged. Grant Health access
and your past shows up on the next launch.

Also: the calendar day sheet's counter now works exactly like Today's —
plus logs, minus removes, undo included.
```

## What's New (1.2)

```
One tap now records one standard drink, with no type — add the type,
size, and strength afterwards, or skip them; it counts either way. Once
you describe a drink, the next taps record another of it for the rest
of the day, and "Record a standard drink instead" is the way back; each
day starts back at a standard drink. If you'd rather one tap always
repeated the drink you log most, that's in Settings: What the counter
logs.

Appearance: choose Light, Dark, or System in Settings.

Trends now reach further — Quarter and Year views — and can show a
published population reference: your weekly average beside a 2020
national survey of US adults who drink, computed on your device from a
bundled statistic. Nothing about your log leaves your phone. Tap a bar
— or drag across the bars — to see what it holds: the day, week, or
month, its total, what was logged by type, and for a week or month, days
with drinks, days recorded as no alcohol, and days with nothing logged.

Session pace, off by default: while you're logging, Today can show how
many drinks this sitting, when it started, and how long since the last.
Turn it on in Settings.

Export your whole log as a CSV from Settings, and share any month or
year as an image from the calendar — the grid and the same four figures
the calendar shows: days with drinks, days with none, the total, and the
average on days with drinks. The calendar's summary can cover the last 30
days or the month shown, and the year view carries the same four figures
for the year.

Siri and Shortcuts: "Log a beer in Tallyist", "Log drinks in Tallyist"
(Siri asks which and how many), or "Record no alcohol in Tallyist" —
logging without touching the screen.

Also: a drink imported from Apple Health can take details — tap it and
add the type, size, and strength. And a day another app recorded in
Apple Health as zero drinks now appears as a no-alcohol day, labeled
"From Apple Health".

Fixed: with drinks imported from Apple Health in the log, one-tap logging
could copy one of them — an entry that records a count and a time, but no
size or strength — and add it as an empty drink.
```

## Reviewer notes (1.2) — paste into App Review notes

These restate the claims made in the 1.0 Resolution Center response, which
every 1.2 feature was shaped to keep true (see docs/tallyist-1.2-spec.md,
"App Review consistency").

```
Notes on what's new in 1.2:

- The appearance setting is a display preference only.
- The session pace view is optional and OFF by default. It shows counts
  and elapsed time within a 4-hour window. It is not a goal, a streak,
  or a timer to beat, and it sends no notifications.
- The population reference on Trends uses a bundled, published statistic
  (Alcohol Research Group, 2020 National Alcohol Survey), named and dated
  in the app. It is not data from other users, and no network request is
  made — the app still contains no networking code.
- The CSV export and the month and year share images are user-initiated,
  one-way exports of the user's own data through the system share sheet,
  with no identifiers in the files. Each image carries only the user's own
  calendar and the four figures the app already shows for that period, with
  unlogged days stated — no comparison to anyone, no goal, no score.
- The calendar summary reports the user's own counts and totals over a
  chosen span — the last 30 days, the month shown, or the year shown. It
  compares nothing to any other period or person, sets no target, and is
  not shared or sent anywhere.
- Tapping a bar on Trends shows the facts behind it — the period's dates,
  its total, and what was logged by type, from the user's own log; for a
  week or month, the same four figures the calendar's summary card shows,
  computed over the bar's own days by the same code. Nothing is compared
  to a target, to the average line, or to other people; nothing about the
  selection is stored; nothing leaves the device.
- Siri/Shortcuts support uses App Intents only. Every phrase is
  user-initiated; the app never speaks first, sends no notifications, and
  makes no suggestions. Spoken replies state only what was written to the
  user's own log.
- The HealthKit contract is tighter, not looser: drinks imported from
  Health are read-only mirrors, and no screen offers to edit or delete
  one. The one thing a user can do with a single-drink import is add the
  type, size, and strength on Tallyist's side ("Add details"); that
  annotates the app's own row and never writes to, edits, or deletes the
  other app's Health sample. Deleting a logged drink still retracts only
  samples this app wrote. A zero-count sample another app wrote is shown
  as a no-alcohol day on the same terms — read-only, labeled, and removed
  when the sample is; nothing is written to Health for it. No new Health
  data type is read: it is the same alcoholic-beverages category, with a
  value of zero.
- Logging a drink without stating its type is a recording preference, not
  a new kind of data. The entry stores the standard-drink definition the
  app already uses for its totals, and the user can add the type, size,
  and strength later or leave them out. Nothing is inferred about the
  user and nothing is sent anywhere.
- No new permissions, no new privacy label categories, no new third-party
  code. There are still no accounts and no servers of any kind.
```

## What's New (1.3)

**As shipped** — the owner's own text, written in App Store Connect, the store's
What's New from 2026-09-20 until 1.4's replaces it (its version history keeps
it); word for word, wrapped here.
It has not been through the 1.4.3 review, and its "streak" is a word the
description above disclaims ("No goals, no streaks").

```
Re-designed the Today screen around the counter with a shared color scale.
Added a Cocktail drink type and custom icons throughout, and lets you share a
year in review as an image. Trends now compares your habits to published US
averages over your last 12 months, breaks out weekday vs. weekend drinking,
and tracks your longest alcohol free streak.
```

**The reviewed draft**, which did not ship:

```
Share a year in review: from the year view, a year that has ended can be
shared as an image of its twelve months — the same four figures the year
view shows (days with drinks, days with none, the total, and the average
on days with drinks), then standard drinks by month as a bar chart with
your monthly average drawn across it. The calendar image of the year is
still there; the share button offers both.

Trends' population reference now covers your last 12 months once your
record is a year old — the span the survey it cites asked about — and says
which span it covers. It also shows how many days you logged drinks on,
beside a published average for US adults who drink. A year that has ended
gets the same comparison on the year view. And a new By weekday card lists
what you logged on each day of the week, with your Friday-to-Sunday and
Monday-to-Thursday days counted, beside a published rate for US adults.

Settings gains a Comparisons section. Each of the three published
comparisons on Trends can be turned off, and the weekly-average comparison
can be placed against the survey's men's or women's column instead of all
adults — the same published table, a different column, with the sentence
saying which. The weekend comparison now appears for ranges of a month or
more.
Trends also gains a card for the longest run of days recorded as no alcohol
in the range shown; it counts only days marked that way, so a day with
nothing logged does not extend it.

The Today screen is rebuilt around the counter. The number now sits on the
same colour scale the calendar uses, so a day reads the same on both, and a
legend names the bands. The calendar's scale gains a step: the top band
splits into 6–9 and 10+ instead of one open-ended 6+. Under the counter, a
control shows which drink plus is repeating and logs a plain standard drink
instead in one tap. Add specific opens the full drink sheet whenever you
want it.

The drink sheet gains a fifth type, Cocktail, measured as the whole drink:
it opens at 4 oz at 15%, one standard drink, with 3 oz and 6 oz sizes a tap
away and a Custom field that asks for the ounces in the glass. Beer gains a
40 oz bottle size. Every drink type now has its own icon, shown
beside its name on the sheet's type control, on today's list, in History
and in Trends; the standard drink, Apple Health entries and days recorded
as no alcohol have theirs too. Siri understands "Log a cocktail in
Tallyist".

The app's five screens are now tabs — Today, Calendar, Trends, History and
Settings, each with its name — so any screen is one tap from any other, and
Settings is a page of its own rather than a sheet. The calendar's year
button now says Year.
```

## Reviewer notes (1.3) — paste into App Review notes

These restate the claims made in the 1.0 Resolution Center response and
kept through 1.2 (see docs/tallyist-1.3-spec.md, "App Review consistency").

```
Notes on what's new in 1.3:

- The year-in-review image is a user-initiated, one-way export of the
  user's own data through the system share sheet, like the month and year
  images in 1.2. It carries the same four figures the year view already
  shows for that year, a bar per calendar month of the user's own totals,
  and a "your average" line computed by the same rule as the Trends
  screen's, all on the device by the same code. No comparison to other people
  or to any guideline, no goal, no score, no identifier in the file, and
  nothing recorded about whether or where it was shared. It is offered
  only for a year that has ended; the app never prompts anyone to share.
- The population reference is unchanged in kind: a bundled, published
  statistic, computed on the device, with no network request. Its window
  now follows the length of the user's record (four weeks, then twelve
  months, matching the survey's own twelve-month measure), and the same
  comparison appears for a calendar year that has ended. Two further
  bundled, published, dated statistics sit beside the user's own counts —
  a mean number of drinking days (NESARC-III, 2012–13) and a weekend rate
  of days with a drink (NHANES 2005–10) — each a descriptive figure, each
  named with its source and year in the app. None is a guideline, a
  limit, a risk figure, or a category; the app never classifies the user
  and never compares to a threshold. The new By weekday card lists the
  user's own log by day of the week, with no ranking, and beside the user's
  Friday-to-Sunday and Monday-to-Thursday counts prints the weekend rate
  named above (Liang and Chikritzhs, 2015) — the same bundled figure, a
  rate and never a threshold.
- On the Trends screen, dragging across the bars reads one bar at a time in
  the chart card's header — the period's dates, its total, and for a week or
  month bar two of the four figures the calendar's summary card already shows
  (days with drinks, and the average on those days) and the longest run of
  days recorded as no alcohol inside that bar, all computed over the bar's
  own days by the same code. The selection lasts the touch and clears when
  the finger lifts. A selection reached with VoiceOver holds between steps
  and shows a fuller block below the chart with what was logged by type.
  Nothing is compared to a target, to the average line, or to other people;
  nothing about the selection is stored, and nothing leaves the device. (This
  corrects one line in the 1.2 notes: a *tap* does not open the type
  breakdown on iOS 26 — a held, accessibility-stepped selection does.)
- Trends adds one figure: the longest run of days recorded as no alcohol,
  as a card for the range shown and as the third fact in the bar readout.
  It counts only days the user explicitly recorded as alcohol-free (in the
  app, or as another app's Health zero), as a maximum over the chosen
  range, recomputed from the log each time: never a current count, never
  stored, no target, no reaction when it changes, "None recorded" at zero.
  It cannot grow by not logging — a day with nothing recorded ends a
  run, so only recording more lengthens it. It is not a streak but a count
  of the days the user has or has not had drinks, so their pattern can be
  read; the app keeps no streak and sets no goal.
- The Today screen's redesign is a display change: the counter takes the
  calendar's colour scale (the same bands, from the same code), that scale
  gains a step at the top (6–9 and 10+ where 6+ was), and one preference
  was removed. The optional, off-by-default session pace figure carries the
  same calendar colour from 6 standard drinks up — an amount on the app's
  one scale, not a warning; nothing red, no icon, no notification. No new
  data is recorded, nothing is inferred, and nothing leaves the device.
- A fifth drink type, Cocktail, is a label on the user's own entry, stored as
  the same two facts as every other type — the drink's volume and its
  strength, defaulting to one standard drink. A 40 oz
  size for beer is one more preset over the same facts. The drink icons are
  the app's own bundled artwork, replacing system symbols on the same
  surfaces. No new kind of data, no new permission, no network.
- The three published comparisons on Trends are each a setting the user can
  turn off (all on by default), and the weekly-average comparison can be
  placed against the survey's men's or women's column instead of its total.
  The columns are the same published table's own (Alcohol Research Group,
  2020), bundled with the app and renormalised the same way; the sentence
  names the column it read. The choice is a display preference stored on
  the device, like the region setting: the app records nothing about the
  person, asks no gender, and offers no option the survey does not publish.
  No comparison to a threshold, no ranking, no network.
- The screens moved into a standard tab bar (Today, Calendar, Trends,
  History, Settings) and Settings became a page instead of a sheet. A
  navigation change only: the same screens, the same controls on them, and
  nothing new recorded or read.
- No new permissions, no new privacy label categories, no new third-party
  code. There are still no accounts and no servers of any kind.
```

## What's New (1.4)

*Never published: 1.4 was resubmitted as 1.5 on 2026-10-04, and this text is
folded into What's New (1.5) below.*

Reviewed under 1.4.3 (`docs/copy-review-1.4.3.md`, "1.4 release"). The store
shows the first lines and hides the rest behind "more", so the watch and the
Health figures come first. No sync timing is promised: the watch's sync has
not yet run on a TestFlight build (the reviewer notes say the same). It is
wrapped here for reading, and the store keeps line breaks (1.2's shipped notes
break mid-sentence), so join each paragraph onto one line before pasting and
keep the blank lines between paragraphs.

```
Tallyist is now on Apple Watch. Tap plus to log a drink, hold it to say what
it was, or record today as no alcohol. Today's count can sit on your watch
face or in the Smart Stack, and the watch syncs with your iPhone through
iCloud.

Trends can now show figures from Apple Health beside your log: resting heart
rate, sleep, heart rate variability, and wrist temperature, each as your
average on nights you logged drinks and on nights you recorded as no alcohol.
Each is off until you turn it on, and none of these figures is stored.

Trends' three comparisons now share one card, and the drinking days and
weekend figures, yours and the published ones, are drawn as bars. On iOS 27,
text on cards is easier to read and the range and settings pickers switch on
a single tap.

The tip jar in Settings now offers a recurring tip too, monthly or yearly.
Tips unlock nothing.
```

The last paragraph was added on 2026-09-26, when the owner decided the
recurring tips go on sale with 1.4 (guideline 2.3.12 asks What's New to
describe product changes, and 1.4 is the first version that sells them). It
went through the same review. If App Review rejects the subscriptions and they
are removed from the submission, remove this paragraph too.

## Reviewer notes (1.4) — paste into App Review notes

*Superseded on 2026-10-04 by the reviewer notes (1.5) below, which carry this
block's claims for the combined release. The block here is the revision
written after the rejection; 1.4 (1) was submitted while this file held the
2026-09-26 text, which still had the "Other changes" item (3,958 bytes).*

These restate the claims made in the 1.0 Resolution Center response and kept
through 1.3, and add what 1.4 introduces: a watchOS app, a HealthKit read
permission for four types, and the remote-notification background mode. The
closing line of the 1.2 and 1.3 notes ("No new permissions…") is **not**
repeated, because 1.4 does add a permission; what replaces it says exactly what
is new. The claims table behind every sentence is in
`docs/tallyist-1.4-spec.md`, "App Review consistency". Two plans asked for these
notes to be written as though the 1.0 conversation were being reopened; they
are. Neither the word "monitoring" nor any watch model appears in them, on
purpose (`docs/health-pairing-phase-0-findings.md`, ADR-0053).

**Attach** the Trends screenshot of the Apple Health card
(`Claude outputs/1.4-screenshots/app-store-upload/iphone-6.9-1320x2868/iphone-06b-health-quarter-light.png`,
the copy without an alpha channel) in App Review Information, because a review device usually has no Health data
for these types and the section is designed to show nothing then.

**Length:** App Store Connect's Notes field holds 4,000 bytes ("The Notes
field can contain up to 4000 bytes", Platform version information), and a
character outside ASCII counts as more than one. The block below is 3,938
bytes, all ASCII. The recurring tips' item was added on 2026-09-26 (3,958
bytes then). On 2026-10-04, after the rejection, it gained where each
subscription's title, period and price and the two links are, as App Review
asked, and the "Other changes" item (Trends' comparisons in one card, the iOS
27 fixes, the unreadable-log message) was dropped to make room: What's New
says the same and nothing in it is a claim App Review checks. A first draft
ran to 5,236 and was cut; any addition has to fit the same limit, so count
before pasting (`wc -c`).

```
What's new in 1.4. The four claims of our 1.0 response hold: no goals,
streaks, scores or advice; no user-generated content shared between users;
no accounts; no external services.

1. Apple Watch app (new)
- A companion app for logging on the wrist. Plus logs a drink (Double Tap
  too, while the app is on screen), a hold of plus logs a chosen type, minus
  removes today's newest drink, and a button records today as no alcohol. It
  requires the iPhone app.
- No account and no network requests of its own. Its log syncs through the
  user's own private iCloud database, the iPhone app's container. The iPhone
  sends the watch two settings over WatchConnectivity (region and what plus
  logs); no drink travels that way.
- No HealthKit entitlement. The iPhone app saves a watch drink to Health,
  with the user's permission, the next time it opens after the drink syncs.
- Complications show today's count; the rectangular one has a plus. Counts
  are marked privacy-sensitive, so watchOS redacts them on a locked watch.
  No notifications, streaks or scores.

2. Background mode: remote-notification (iPhone and watch)
- Lets the silent notifications CloudKit sends for the user's private
  database update the store while the app is closed. No visible
  notification, no push server of ours. Set in the iPhone project since
  1.0, it first reaches the built Info.plist in 1.4.

3. Apple Health on Trends (new, optional read permission)
- If turned on, Trends shows resting heart rate, sleep, heart rate
  variability and sleeping wrist temperature, each as the user's average on
  nights with drinks logged and on nights recorded as no alcohol, side by
  side with night counts.
- Off by default: one switch per metric in Settings, or a one-time card on
  Trends. Permission is requested only then, separately from the alcohol
  permission; never at onboarding, and never again after "Not now".
- Read on the device for one render: nothing these reads return is saved,
  synced, written to Health or sent anywhere. App Privacy stays Data Not
  Collected. The purpose string and the privacy policy
  (https://tallyist.co/privacy/) name the four types.
- No difference is computed; neither figure is coloured, bolded, signed or
  ranked. No diagnosis, advice, threshold, goal, score, notification, or
  inference about drinking from physiology. Today is never included.
- Below a minimum number of nights on both sides, or with no readings,
  nothing is shown.
- To see it: when, among the five days from six days ago through two days
  ago, the log has drinks on two days and two other days recorded as no
  alcohol (the calendar can enter both), Trends at Week shows the
  card with dashes, and accepting it shows the permission sheet. Figures
  need Health readings for those nights, normally from an Apple Watch; sleep
  can be added by hand (Health, Browse, Sleep, Add Data). The attached
  simulator screenshot uses sample Health data and shows three rows, as no
  app can write wrist temperature to Health.
- Review builds show a Diagnostics section in Settings. Its "Last Health
  read" rows hold a metric, a day count, a duration, the process that read
  it and a time; never a value.

4. Recurring tips (new in-app purchases)
- Settings > About > Buy me a drink: a monthly and a yearly auto-renewable
  tip beside the one-time one. They unlock nothing. Each row shows the
  tip's title and its price per month or per year. Privacy Policy and Terms
  of Use (Apple's standard EULA) links are at the bottom of that screen, and
  the App Store description ends with both links.
- After subscribing, the app asks for notification permission, for a
  reminder a week before each renewal.

New in 1.4: the watch app, a HealthKit read for four types behind switches
that start off, the remote-notification background mode, and two recurring
tips. No new privacy label categories, no new third-party code, no accounts,
no servers.
```

## The rejection of 1.4 (1), 2026-10-04

App Review rejected 1.4 (1) on two items (submission
9737e7ce-75ea-4311-9e53-54eb8657faa3, reviewed on an iPad Air 11-inch (M3)).
Both are metadata. Apple's help ("Reply to App Review messages"): "If your app
was rejected for a metadata issue, you can resubmit the same build after
resolving the issue." So no build is needed, and nothing is cut from `main`,
which is the 1.5 train. The tip jar (`SupportView.swift`, `TipJar.swift`) and
the Settings route to it are the same at 98e494b, the commit 1.4 (1) was
archived from, as on `main` at 7971151. Only the StoreKit test file's yearly
price differs ($99.99 on `main`), and the store build does not carry that file.

**Guideline 2.3.2, the promotional image.** Apple's words: "Your promotional
image includes text that is small or otherwise hard to read." This is an in-app
purchase's Image section (App Store promotion). It is not the version's
Promotional Text and not the App Review Screenshot. No record here made or
asked for one, so which item carries it shows only in App Store Connect (the
rejected item under Resolve). Three things from Apple's help:
- "An image is required if you want to promote your In-App Purchase on your
  App Store product page or set up win-back offers."
- "Your app must support the PurchaseIntent API in order for the App Store to
  display your promoted product pages." For a promotion shown to all users:
  "If you select this option, but haven't implemented the PurchaseIntent API,
  your In-App Purchase won't be visible on the App Store."
- Images "should not be screenshots, and should not be confused with your app
  icon", are "usually seen at small sizes", and are 1024 × 1024, JPG or PNG,
  "72 dpi, RGB, flattened and no rounded corners".

Tallyist has no `PurchaseIntent` handling (nor StoreKit 1's
`shouldAddStorePayment`) and no offer-code sheet, and no record here sets up a
win-back offer, so an image does nothing for 1.4. **Recommended: remove it**
rather than redraw it. In the item's
Image section, "move your pointer over it and click the remove icon (—)", and
leave the item unpromoted. Promoting a tip later needs the `PurchaseIntent`
handling first, in a build, and then a text-free image for each promoted item.

**Guideline 3.1.2(c), the Terms of Use.** Apple's words: "The following
information needs to be included in the App Store metadata: a functional link to
the Terms of Use (EULA) (if you are using the standard Apple Terms of Use
(EULA), include a link in the App Description, and if you are using a custom
EULA, add it in App Store Connect)." Descriptions (A) and (B) end with that
link, but what 1.4's Description field held when it was submitted shows only in
App Store Connect. Make it end with these two lines, keep App Information's
License Agreement on Apple's standard EULA, and check that the Privacy Policy
URL reads `https://tallyist.co/privacy/`:

```
Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://tallyist.co/privacy/
```

The app's half already holds in 1.4 (1). Each recurring row shows the product's
`displayName` over "<price> per month · cancel any time" (or "per year"), and
the screen's footer links Privacy Policy (the in-app policy) and Terms of Use
(Apple's standard EULA). Apple asks for two more things: a screen recording with
the reply, and "this information in the Notes field of the App Review
Information section in App Store Connect for future submissions". The reviewer
notes (1.4) above now carry it, in item 4.

**In App Store Connect** (Apple's help, "Manage a submission with unresolved
issues"): App Review, Resolve next to the submission, then Edit next to each
rejected item, make the change, and Add for Review. Once every rejected item is
edited, Resubmit to App Review. "You can edit items in a submission once before
resubmission", so make all of an item's changes in one edit. And "you can't add
back removed items to the same submission", so remove a subscription only for
the contingency under "For 1.4 specifically". Paste the reviewer notes (1.4)
above into the version's App Review Information before resubmitting.

**The screen recording.** On a phone with 1.4 (1) from TestFlight, start a
screen recording and open Settings → About → Buy me a drink. Hold on the
Recurring rows so both names and prices can be read, scroll to the bottom, tap
Terms of Use (Apple's page opens in Safari), come back, and tap Privacy Policy.
If that build shows no Recurring section, the sandbox is not serving the
subscriptions to it (on 2026-09-26 it served only the one-time tip). Record an
Xcode Run of the DrinkTracker scheme on an iPhone simulator instead (in the
Simulator, File → Record Screen), where the scheme's StoreKit configuration
supplies both rows at App Store Connect's prices. That screen and the route to
it are the same code as in 1.4 (1), and neither shows a version number.

**The reply** (Reply to App Review, with the recording attached; copy review,
2026-10-04):

```
Hello,

Thank you for the review. We have addressed both items and are resubmitting the same build, 1.4 (1).

Guideline 3.1.2(c): The description now ends with a link to the Terms of Use, Apple's standard EULA (https://www.apple.com/legal/internet-services/itunes/dev/stdeula/), followed by our privacy policy (https://tallyist.co/privacy/), which is also the Privacy Policy URL. In the app, Settings > About > Buy me a drink shows each auto-renewable subscription's title and its price per month or per year, with Privacy Policy and Terms of Use links at the bottom of the screen. The attached screen recording shows that screen and both links. The Notes field in App Review Information now says where to find them.

Guideline 2.3.2: We removed the promotional image. These in-app purchases are not promoted on the App Store.
```

If more than one item had an image, say "images". If the image is replaced
rather than removed, the last paragraph becomes "Guideline 2.3.2: We replaced
the promotional image for <name> with one that has no text."

**What happened (2026-10-04).** The reply above was not sent: the release went
back as 1.5 instead, in the steps below. They are as the owner reported them.

- **Where the image was.** On *A drink every month*
  (`com.shawnsemmes.DrinkTracker.support.monthly`), the only item with one:
  `image.png`, 122,540 bytes. Its promotion was set to "Display this promotion
  to all App Store users", with Displayed checked, until the owner unchecked
  it. No record here says who uploaded it, and the owner did not remember
  doing so. On the promotion page App Store Connect itself warned: "These
  in-app purchases or subscriptions can't be promoted on the App Store because
  your latest approved binary doesn't include the required StoreKit APIs."
- **Why the website would not remove it.** Apple's API keeps a subscription's
  image on a subscription version, and only a version in
  `PREPARE_FOR_SUBMISSION` can change ("Working with subscription versions",
  App Store Connect API 4.4.1). This image's version was `READY_FOR_REVIEW`,
  attached to the submission. A script the owner ran with their own API key
  (`Claude outputs/1.4-rejection/delete_promo_image.py`, untracked) read that
  state, and Apple refused both changes it tried: removing the promotion
  ("Promoted purchase has an image. Please delete the image first.",
  `ENTITY_ERROR.ATTRIBUTE.INVALID.UNMODIFIABLE`) and deleting the image
  ("Version is not in modifiable state.",
  `STATE_ERROR.SUBSCRIPTION_VERSION_UNMODIFIABLE`).
- **Why Resolve could not fix it either.** App Review had filed both issues
  against the app version, so on the Resolve page only the version had Edit;
  the subscription could only be removed. The owner removed *A drink every
  month* from the submission (it then read Developer Rejected), deleted the
  image on the website, and Add for Review failed with "Unable to Add for
  Review. Something went wrong. Try again.", since Apple does not let a
  removed item back into the same submission.
- **What was submitted.** The owner changed the version number on the version
  page from 1.4 to 1.5 (the API's `versionString`), replaced build 1.4 (1) with
  a 1.5 build that Xcode Cloud archived from `main`, added the two link lines
  to the description, re-added the subscriptions for review and submitted. The
  app code on `main` is the same from 525f208 (ADR-0059's merge) through
  36ec5e6, the head that day, so any 1.5 build from that range is the same
  app. **Not reported:** the build number, whether the old submission was
  cancelled, whether the combined What's New and notes below were pasted as
  they are, and whether a screen recording was attached.
- **For next time.** An in-app purchase's Image is optional and promotes
  nothing in this app, which has no `PurchaseIntent` handling (ADR-0012's
  amendment of 2026-10-04): leave it empty. If App Review files an in-app
  purchase's problem against the app version, that item stays locked in the
  submission. Removing it keeps it out of that submission for good ("you
  can't add back removed items to the same submission"). Cancelling the
  whole submission is the other route Apple's help documents (the version
  becomes Developer Rejected and review starts over); whether that unlocks a
  subscription's image was not tried here.

## The rejection of 1.5 (1), 2026-10-11

App Review rejected 1.5 (1) on two items, both under guideline 2.3.2 and both
about promotional images (submission c7d10c01-21c6-48f3-bd7c-de00fea40a30,
reviewed on an iPad Air 11-inch (M3) and an iPhone 17 Pro Max). The Terms of
Use item from 1.4's rejection is not raised again. Both items are metadata, so
the same build goes back ("If your app was rejected for a metadata issue, you
can resubmit the same build after resolving the issue."), and nothing in the
app changes.

The record does not say how 1.5 came to be the version in review. What is
known: the App Store still shows 1.3 (the lookup API, 2026-10-11), so 1.4
never went live, and 1.5 will be the first released version with the watch
app, Apple Health on Trends and the recurring tips. *(It did say, in
semmes/DrinkTracker#169, which was still a draft when this was written and
merged on 2026-10-20: "What happened (2026-10-04)", under 1.4's rejection
above.)*

**The two items, in Apple's words:**
- "We still noticed that your promotional image to be displayed on the App
  Store does not sufficiently represent the associated promoted In-App
  Purchase and/or win back offer. … Your promotional image includes text that
  is small or otherwise hard to read." "Still": the image 1.4's rejection
  named is in place, or the one that replaced it has the same fault.
- "the Image for your promoted In-App Purchase product and/or win back offer,
  Buy the creator a drink, includes references to the price of your In-App
  Purchase, which is not an appropriate part of this metadata item." Apple's
  reason: "Pricing for promoted In-App Purchases and win back offers is
  already shown on your product page, and references within the display name
  or description may not be accurate in all countries or territories." Its
  next step: "remove any references to price from your In-App Purchase
  product's metadata", or "If you have no future plans on promoting this
  In-App Purchase product, you can delete the associated promotional image in
  App Store Connect."

**Recommended, as for 1.4: remove the images.** Nothing has changed since
1.4's rejection: the app has no `PurchaseIntent` handling, so a promotion
shown to all users "won't be visible on the App Store", and an image does
nothing for this build. Removing every image answers both items at once. In
one edit per item:
1. **Buy the creator a drink** (the one-time tip): in its Image section
   (App Store promotion), remove the image.
2. **Both subscriptions** (Monetization → Subscriptions → the group → each
   subscription): remove any image there too. The first item does not name
   the product it saw, so check all three.
3. **Win-back offers:** each subscription has none. An offer needs an image,
   and both items name "win back offer" beside the promoted purchase.
4. **Display names and descriptions** (30 and 45 characters), in every
   localization of all three: no price, no currency sign, no "4.99" or
   "99.99". Apple asks for "any references to price" to go from the product's
   metadata, not only from the image. The record has only the live display
   name, "Buy the creator a drink"; the descriptions are visible only in App
   Store Connect. `DrinkTracker.storekit` holds the simulator's names and
   descriptions, not App Store Connect's.

To keep a promotion instead, a build with `PurchaseIntent` handling comes
first, and then a 1024 × 1024 image for each promoted item with no price and
no small text. The simplest image that passes both items has no text at all.

**In App Store Connect:** the steps under 1.4's rejection hold (App Review,
Resolve next to the submission, Edit next to each rejected item, Add for
Review, then Resubmit to App Review). An item can be edited once before
resubmission, so make all of an item's changes in that one edit. App Review
asked for no screen recording this time.

**The reply** (Reply to App Review; copy review, 2026-10-11). Send it once
steps 1 to 4 are done, since its last sentence is true only after step 4:

```
Hello,

Thank you for the review. We are resubmitting the same build, 1.5 (1).

Guideline 2.3.2: We removed the promotional images from Buy the creator a drink and from our other in-app purchases. None of them is promoted on the App Store, and their display names and descriptions do not mention a price.
```

If only Buy the creator a drink had an image, the second paragraph begins "We
removed the promotional image from Buy the creator a drink." and its next
sentence speaks of all three in-app purchases.

**What 1.5's metadata has to carry, because 1.4 was never released.** The
What's New (1.5) and reviewer notes (1.5) below were drafted for a 1.5 that
followed a live 1.4. Someone updating from 1.3 reads only 1.5's What's New:
if the field holds only the three Trends paragraphs, it never mentions the
watch app, Apple Health on Trends or the recurring tips, and if it still holds
1.4's text, it leaves out Trends. The reviewer notes cannot simply be joined
either: 1.4's are 3,938 bytes and 1.5's 1,746, and the field holds 4,000.
App Review raised neither, and what the two fields held at submission is
visible only in App Store Connect, so no combined text is drafted here yet.
*(The combined texts below were drafted on 2026-10-04 and handed over for
that submission, in the same draft PR. What the fields held at submission is
still visible only in App Store Connect.)*

## What's New (1.5)

**As shipped**, the store's What's New since 2026-10-19: the owner's own text,
written in App Store Connect, word for word from the lookup API (2026-10-20),
one paragraph per line; 1,176 characters. Its first paragraph is the
owner's. The rest shortens the combined text below: Health's last sentence
reads "Defaulted off until you grant access, and none of these figures are
stored."; the Trends paragraph keeps its first three sentences, and the
paragraph on dividing the chart takes the place of its sentence on the shared
card; the paragraph on a log newer than the range and the iOS 27 paragraph are
left out, the first paragraph naming iOS 27; and the tip jar's last sentence
reads "Tips unlock nothing but help me keep the app running." It has not been
through the 1.4.3 review.

```
Support for iOS 27 and additional support for Apple Watch. Optionally for Apple Watch users, you can grant read only access to Apple Health to see trends against other data points captured while wearing your watch from days you drank vs. alcohol free days.

Trends can now show figures from Apple Health beside your log: resting heart rate, sleep, heart rate variability, and wrist temperature, each as your average on nights you logged drinks and on nights you recorded as no alcohol. Defaulted off until you grant access, and none of these figures are stored.

Trends now compares the range you pick. At Week, Month, Quarter and Year, the weekly average, the drinking days and the weekend days cover the same days as the chart above them, and the Quarter line is the same weekly average the comparison shows. Week now shows all three comparisons. At Quarter and Year, you can now choose how the chart is divided: by day or week at Quarter, and by day, week or month at Year. The dashed line shows your daily, weekly or monthly average to match.

The tip jar in Settings now offers a recurring tip too, monthly or yearly. Tips unlock nothing but help me keep the app running.
```

**The combined draft** it shortens, combined on 2026-10-04, when 1.4 was
resubmitted as 1.5: 1.4's paragraphs and the 1.5 draft of 2026-10-01, the
watch first because the store shows only the first lines. One sentence changed in the merge: 1.4's "Trends' three
comparisons now share one card, …" became "The comparisons share one card, …"
at the end of the Trends paragraph, and its iOS 27 sentence became a paragraph
of its own. Every other sentence is word for word from the two reviewed texts
(`docs/copy-review-1.4.3.md`, 2026-10-04). One paragraph per line, as handed
over for pasting; 1,467 characters.

```
Tallyist is now on Apple Watch. Tap plus to log a drink, hold it to say what it was, or record today as no alcohol. Today's count can sit on your watch face or in the Smart Stack, and the watch syncs with your iPhone through iCloud.

Trends can now show figures from Apple Health beside your log: resting heart rate, sleep, heart rate variability, and wrist temperature, each as your average on nights you logged drinks and on nights you recorded as no alcohol. Each is off until you turn it on, and none of these figures is stored.

Trends now compares the range you pick. At Week, Month, Quarter and Year, the weekly average, the drinking days and the weekend days cover the same days as the chart above them, and the Quarter line is the same weekly average the comparison shows. Week now shows all three comparisons. The comparisons share one card, and the drinking days and weekend figures, yours and the published ones, are drawn as bars.

If your log is newer than the range, the figures that count days start from your first record, and Trends shows that date.

At Quarter and Year, you can now choose how the chart is divided: by day or week at Quarter, and by day, week or month at Year. The dashed line shows your daily, weekly or monthly average to match.

On iOS 27, text on cards is easier to read and the range and settings pickers switch on a single tap.

The tip jar in Settings now offers a recurring tip too, monthly or yearly. Tips unlock nothing.
```

## Reviewer notes (1.5) — paste into App Review notes

Combined on 2026-10-04 for the 1.5 submission: 1.4's notes as revised after
the rejection, with a Trends item from the 1.5 draft of 2026-10-01, cut to fit
the field. 3,953 bytes, all ASCII, 67 lines (the field holds 4,000 bytes, and
1.4's 3,958-byte notes fitted it; count with `wc -c` after any change). What the
merge cut is either said elsewhere or not a claim App Review checks:
- From the watch item, "No notifications, streaks or scores." (the opening
  line already says no streaks or scores); from the background mode, its
  history ("Set in the iPhone project since 1.0, it first reaches the built
  Info.plist in 1.4.").
- From the Health item, "Below a minimum number of nights on both sides, or
  with no readings, nothing is shown.", the hint that sleep can be added by
  hand in Health, and why the attached screenshot shows three rows. The
  Diagnostics bullet is shorter.
- From the 1.5 draft, the Quarter line's sentence and the names of the three
  surveys. Item 5 keeps that the comparisons follow the range picked from
  four weeks of record, the "Since" date, that they are bundled, dated,
  sourced and computed on the device, and the filter button.

The 1.5-only notes of 2026-10-01 (1,746 bytes) are superseded by this block.

```
What's new since 1.3 (1.4 was not released). The four claims of our 1.0
response hold: no goals, streaks, scores or advice; no user-generated
content shared between users; no accounts; no external services.

1. Apple Watch app (new)
- A companion app for logging on the wrist. Plus logs a drink (Double Tap
  too, while the app is on screen), a hold of plus logs a chosen type, minus
  removes today's newest drink, and a button records today as no alcohol. It
  requires the iPhone app.
- No account or network requests of its own. Its log syncs through the
  user's private iCloud database (the iPhone app's container). The iPhone
  sends it two settings over WatchConnectivity; no drink travels that way.
- No HealthKit entitlement. The iPhone app saves a watch drink to Health,
  with the user's permission, the next time it opens after the drink syncs.
- Complications show today's count; the rectangular one has a plus. Counts
  are marked privacy-sensitive, so watchOS redacts them on a locked watch.

2. Background mode: remote-notification (iPhone and watch)
- Lets CloudKit's silent notifications for the user's private database
  update the store while the app is closed. No visible notification, no
  push server of ours.

3. Apple Health on Trends (new, optional read permission)
- If turned on, Trends shows resting heart rate, sleep, heart rate
  variability and sleeping wrist temperature, each as the user's average on
  nights with drinks logged and on nights recorded as no alcohol, side by
  side with night counts.
- Off by default: one switch per metric in Settings, or a one-time card on
  Trends. Permission is requested only then, separately from the alcohol
  permission; never at onboarding, and never again after "Not now".
- Read on the device for one render: nothing these reads return is saved,
  synced, written to Health or sent anywhere. App Privacy stays Data Not
  Collected. The purpose string and the privacy policy
  (https://tallyist.co/privacy/) name the four types.
- No difference is computed; neither figure is coloured, bolded, signed or
  ranked. No diagnosis, advice, threshold, goal, score, notification, or
  inference about drinking from physiology. Today is never included.
- To see it: when, among the five days from six days ago through two days
  ago, the log has drinks on two days and two other days recorded as no
  alcohol (the calendar can enter both), Trends at Week shows the card with
  dashes, and accepting it shows the permission sheet. Figures need Health
  readings for those nights, normally from an Apple Watch. The attached
  simulator screenshot uses sample Health data.
- Review builds show Settings > Diagnostics, whose "Last Health read" rows
  list the metric, days, duration, process and time; never a value.

4. Recurring tips (new in-app purchases)
- Settings > About > Buy me a drink: a monthly and a yearly auto-renewable
  tip beside the one-time one. They unlock nothing. Each row shows the
  tip's title and its price per month or per year. Privacy Policy and Terms
  of Use (Apple's standard EULA) links are at the bottom of that screen, and
  the App Store description ends with both links.
- After subscribing, the app asks for notification permission, for a
  reminder a week before each renewal.

5. Trends (changed)
- The comparisons now cover the range the user picks, once the log holds
  four weeks; a log newer than the range counts from its first record and
  says "Since" that date. Still bundled, dated statistics named with their
  sources and computed on the device; none is a guideline or risk figure.
- A filter button by the legend at Quarter and Year divides the bars by
  day, week or month; the choice is not stored.

New since 1.3: the watch app, a HealthKit read for four types behind
switches that start off, the remote-notification background mode, and two
recurring tips. No new privacy label categories, third-party code,
accounts or servers.
```

## What's New (1.6)

**As shipped**, the store's What's New since 2026-12-11: the owner's own text,
written in App Store Connect, word for word from the lookup API (2026-12-13);
96 characters. It names iPhone Duo, which the draft below does not. The build
that shipped has none of ADR-0065's side-by-side layout, though made with Xcode
27.2 it uses the Duo's whole screen (ADR-0065; "For 1.6 specifically", "Which
build went out"). It has not been through the 1.4.3 review.

```
Added support for iPhone Duo. Lock screen widgets and an update to the calendar and yearly view.
```

**The draft** handed over for pasting:

Drafted 2026-12-10 in the owner's shorter register (the 1.3 and 1.5 notes): the
Lock Screen first, because the store shows only the first lines. Reviewed under
1.4.3 the same day (`docs/copy-review-1.4.3.md`). One paragraph per line, as
handed over for pasting; 686 characters.

```
Tallyist is now on your Lock Screen, with today's count in any of the three widget sizes. The largest has a plus to log a drink and, once you've logged one, a minus to remove it.

Put the Log a drink control on your Lock Screen, in Control Center or on the Action button. It logs a drink even while your phone is locked, and its badge shows today's count, up to 9+.

The Home Screen widget now has a minus too, to remove today's newest drink. On the small widget, the minus and plus sit under the count.

The calendar now switches between the month and the whole year at the top. Its summary card covers the month or year shown, with Share just below it. The last 30 days are on Trends.
```

## Reviewer notes (1.6) — paste into App Review notes

Drafted 2026-12-10 (the Lock Screen plan's Phase 4). 2,371 bytes, all ASCII, 45
lines; count with `wc -c` after any change, since the field holds 4,000 bytes. Every claim is in the 1.6 spec's claims table with where it is
true.

```
What's new since 1.5. The four claims of our 1.0 response hold: no goals,
streaks, scores or advice; no user-generated content shared between users;
no accounts; no external services.

1. Lock Screen widget (new)
- Today's drink count in the three Lock Screen widget sizes, the same count
  the app and the Home Screen widget show. The rectangular widget has a plus
  that logs one drink and, on a day with a drink, a minus that removes
  today's newest one.
- Its buttons follow the platform's rule for a locked device: they act only
  after the phone is unlocked. The count is marked privacy-sensitive.
- The minus only ever removes today's newest drink, and not even that one if
  it was saved to Apple Health or read from it. A drink saved to Health is
  removed in the app; one read from Health is deleted where it was recorded.

2. "Log a drink" control (new)
- A control for the Lock Screen, Control Center and the Action button. It
  logs one drink, chosen by the same rule as the app's plus button, and its
  symbol shows today's count (1 to 9, then 9+).
- Its intent declares authenticationPolicy .alwaysAllowed, so a drink can be
  logged without unlocking. It only adds one drink to the user's own log; on
  a day recorded as no alcohol, that drink replaces the record, as the app's
  plus does. It removes no drink, opens nothing and shows nothing but
  today's count, which is marked privacy-sensitive. There is no remove
  control.

3. Home Screen widget (changed)
- Both sizes gain a minus with the Lock Screen widget's rule, drawn dimmed
  when there is nothing it may remove. On the small size, the minus and the
  plus sit under the count.

4. Calendar (changed)
- A Month | Year switch heads the calendar, and a Share button sits under
  the summary card, which covers the month or year shown. Share still
  renders that month or year as an image, sent only through the system
  share sheet.

No new permissions, entitlements, background modes, data types, third-party
code, accounts or servers. The widget extension holds the App Group only:
no iCloud container, no HealthKit. App Privacy stays Data Not Collected.
The privacy policy (https://tallyist.co/privacy/) names the Lock Screen
widget and the control.

To try the control: customize the Lock Screen and replace a bottom control,
or open Control Center and add a control; search for Tallyist.
```

## What's New (1.7)

Drafted 2026-12-13, in the owner's shorter register, for the owner to paste or
rewrite. Reviewed under 1.4.3 the same day (`docs/copy-review-1.4.3.md`). One
paragraph per line, as handed over for pasting; 179 characters. It
names the side-by-side layout as 1.7's own and says nothing about 1.6 ("For 1.7
specifically"). The layout needs iOS or iPadOS 27.1 or later, which every iPhone
Duo has; an iPad on iPadOS 26 keeps one column in landscape, a gap the line does
not spell out (the reviewer notes do).

```
When iPhone Duo is open, and on iPad in landscape, Today, the calendar and Trends now sit side by side.

On Today, the plus and minus sit lower, within easier reach of your thumb.
```

**As shipped** (the product page and the lookup API, 2026-12-14), the owner's own
text, recorded as a fact and not through the 1.4.3 review, like 1.6's:

```
Layout fix for iPhone Duo so that Calendar and Trends now sit side by side. On iPhone the Today screen button height is lower for easier logging with one hand.
```

It names the Duo layout as 1.7's change, as the draft did, and says nothing about
1.6. It leaves out Today on the open Duo and iPad in landscape, both of which split
too.

## Reviewer notes (1.7) — paste into App Review notes

Drafted 2026-12-13. 791 bytes, all ASCII; count with `wc -c` after
any change, since the field holds 4,000 bytes. Nothing here changes a claim in
the 1.6 spec's table: no permission, entitlement, data type or network access
is added.

```
What's new since 1.6. The four claims of our 1.0 response hold: no goals,
streaks, scores or advice; no user-generated content shared between users;
no accounts; no external services.

1. Wide windows (changed)
- On iOS and iPadOS 27.1 and later, when a window is wider than it is tall
  (an open iPhone Duo, or an iPad in landscape), Today, the calendar and
  Trends show their two halves side by side. On iPhone Duo they meet at the
  fold. History and Settings are unchanged.

2. Today (changed)
- The plus and minus sit lower on the page, within easier reach of a thumb.
  The link that logs a drink with its type is now named "Add drink type".

No new permissions, entitlements, background modes, data types, third-party
code, accounts or servers. App Privacy stays Data Not Collected.
```

## What's New (1.8)

Drafted 2026-12-13, overnight, for the owner to paste or rewrite, in the owner's shorter
register. Reviewed under 1.4.3 (`docs/copy-review-1.4.3.md`). One paragraph per line; 221
characters. The Japanese era fix needs no line: nothing a reader can see changes before
the next era (the 1.8 spec).

```
Track what you spend on drinks, if you want to: turn it on in Settings, then add an amount from Today, History or the calendar.

Trends and the calendar show what you recorded, day by day, month by month and year by year. On Trends, tap a tile above the chart to switch between drinks and spending.

On Trends, the bar still in progress is outlined until its day, week or month is over.
```

*(2026-12-16: the second paragraph's last sentence and the third paragraph added with
Trends' tiles and the outlined bar, ADR-0069 and ADR-0028's sixth amendment, which ship in
1.8, merged on 2026-12-17 as #220; 373 characters. 2026-12-17: "tap Standard drinks or
Spending" became "tap a tile above the chart to switch between drinks and spending", since
the drinks tile reads "Units" in the UK; 386 characters.)*

**As shipped** (the lookup API, 2026-12-31), the owner's own text, recorded as a fact and not
through the 1.4.3 review, like 1.7's; 357 characters:

```
You can now track your Spending. You can enable or disable it in your Settings. Your spending stays private and you can log if your Out or at Home. When you have Spending turned on, it shows up in your Calendar and Trends. If you Share your Calendar, spending is not included. When you export as a CSV, it splits drinks and spending into two separate files.
```

What it says of sharing and of the export is true of the build: no share image carries
spending, and the export is two files when there is any.

## Reviewer notes (1.8) — paste into App Review notes

Drafted 2026-12-13, overnight; the currency sentence and the calendar's line 2026-12-14; Trends' tiles, the average and the outlined bar 2026-12-16 (ADR-0069), which ship in 1.8 (#220); two corrections 2026-12-17: the
calendar's Month and Year cards show only the total per currency (the entry counts and the
Out/Home split are the Trends card's), and the export row is "Export log as CSV" since #218.
1,732 bytes, all ASCII; count with `wc -c` after any
change, since the field holds 4,000 bytes. It names the one new kind of record and says
what it is not, since an alcohol app recording money is the change a reviewer will ask
about.

```
What's new since 1.7. The four claims of our 1.0 response hold: no goals,
streaks, scores or advice; no user-generated content shared between users;
no accounts; no external services.

1. Spending (new, off by default)
- Settings > Spending > Track spending turns it on. Off, the app is exactly
  as before.
- With it on, Today, History and the calendar's day sheet offer "Add
  spending": an amount, in the device's currency or another picked for that
  entry, the day it belongs to, and optionally Out or Home. No note field, no
  location, no receipt photo.
- Trends shows standard drinks or spending on one chart, picked by two
  tiles over it. Spending's average is a sentence under the chart: the mean
  of the finished months (or weeks, or days) with something recorded.
- A card under the chart shows what was recorded: a total per currency,
  entry counts, and a split by Out, Home and not tagged. The calendar's
  Month and Year cards show the total per currency, and the month shows
  each day's amount under its date.
- It is a record, never a budget: no limits, no targets, no "money saved",
  no cost per drink, and no colour or comparison on any amount. Currencies
  are never converted or added together, so the app needs no network.
- Entries are stored like the drink log: on the device and in the user's
  own private iCloud. Settings > Export log as CSV adds them as a second
  CSV file.

2. Trends, for everyone: the bar still in progress (today's, this week's or
this month's) is outlined until its period ends; finished bars are filled.

No new permissions, entitlements, background modes, third-party code,
accounts or servers. App Privacy stays Data Not Collected: the developer
receives nothing, as before.
```

## What's New (1.9)

Drafted 2026-12-31 for the owner to paste or rewrite, and the line on Photos added 2027-01-01. Reviewed
under 1.4.3 (`docs/copy-review-1.4.3.md`). One paragraph per line; 844 characters. It leaves out most of the
review's fixes, which the 1.9 spec lists.

```
Trends can show your heart rate around your first drink: the two hours before it and the three hours after, next to the same hours on days you recorded as no alcohol. You don't need to wear your watch to bed. Turn it on in Settings, under Apple Watch features. It shows at Month, Quarter and Year once there are enough days of each kind with readings from your watch.

You can save a picture of a month or a year to Photos. Share in the Calendar now has Save Image.

Settings is now in six groups. If Health access is off or you're signed out of iCloud, a button there takes you to iOS Settings.

A drink you delete in the Health app now leaves Tallyist too. Days you recorded as no alcohol stay on their dates when you travel.

On Trends, resting heart rate, sleep and heart rate variability no longer count readings typed into Health by hand.
```

## Reviewer notes (1.9) — paste into App Review notes

Drafted 2026-12-31, with Photos added 2027-01-01. 3,609 bytes, all ASCII; count with `wc -c` after any change, since the field holds
4,000 bytes. A new kind of Health data in an app about alcohol is what a reviewer will ask about, so
the notes say what the figures are, what they aren't, and why a review device shows none. The claims
table behind every sentence is in `docs/tallyist-1.9-spec.md`, "App Review consistency".

**Attach a picture**, since typing readings into Health won't bring the rows up ("For 1.9
specifically" says which).

```
What's new since 1.8. The four claims of our 1.0 response hold: no goals,
streaks, scores or advice; no user-generated content shared between users;
no accounts; no external services.

1. Heart rate around a first drink, on Trends (new, optional permission)
- If turned on, Trends shows the user's average heart rate while still in
  the two hours before a day's first drink and in the three hours after it,
  in whole clock hours. Each is beside the same clock hours on days the user
  recorded as no alcohol, with the number of days under each row. The rows
  join the card of Apple Health averages that has shipped since 1.5.
- Off by default for everyone. One switch turns it on: Settings > Apple
  Health and your log > Apple Watch features > Heart rate around your first
  drink. That switch asks for heart rate and nothing else.
- Read on the device for one render: nothing it reads is saved, synced,
  exported, written to Health or sent anywhere. The permission text and the
  privacy policy (https://tallyist.co/privacy/) name heart rate.
- No difference is computed, and the hours before are never compared with
  the hours after. No figure is coloured, signed or ranked. No diagnosis,
  advice, threshold, goal, score or notification, and nothing about
  drinking is inferred from heart rate. Today and last night are never
  included. The watch app still reads nothing from Health.
- To see it: it needs heart rate marked in Health as taken while still, as
  Apple Watch marks it, on at least 7 days with drinks and 7 recorded as no
  alcohol at Month, or 14 and 14 at Quarter and Year. It never shows at
  Week. Readings typed into Health by hand are not counted, so a review
  device normally shows nothing. The attached simulator picture has made-up
  readings.
- Review builds show a Diagnostics section at the end of Settings. Its "Last
  Health read" rows hold a name, a day count, a duration, the process that
  read it, and a date and a time, never a value.

2. The same card, for anyone who had it on
- It is headed "From Apple Watch or wearable device" where it said "From
  Apple Health". Resting heart rate, sleep and heart rate variability no
  longer count anything typed into Health by hand.

3. Settings, regrouped
- Six groups of cards. Buy me a drink, the tip jar, is now the first row; it
  was under About, where Privacy Policy and Terms of Use still are. When
  Health access was refused, or iCloud is signed out, restricted or has not
  synced yet, a button under the words opens iOS Settings. When Health was
  never set up, the button shows Apple's permission sheet.

4. Alcohol in Apple Health
- A drink the user deletes in the Health app now leaves Tallyist too, the
  next time the app opens, as long as the app may write to Health. Deleting
  more than 14 days of drinks at once leaves the log alone.

5. Saving a picture to Photos (new, optional permission)
- Calendar > Share makes a picture of a month or a year, as it has since
  1.2. The system share sheet now offers Save Image for it. To see it:
  Calendar > Share, under the summary card > Save Image.
- iOS asks for access the first time Save Image is used, and not before. The
  access is add-only. The app can't read the photo library, has no photo
  picker and makes no Photos calls of its own: iOS saves the picture.

New in 1.9: read access to heart rate, behind a switch that starts off, and
add-only access to Photos. No other new permission, and no new entitlement,
background mode, third-party code, account or server. App Privacy stays Data
Not Collected: the developer receives nothing, as before.
```

## Reminders for the version page

- Age rating: answer the alcohol question honestly. This line used to say
  "Infrequent/Mild" lands the app at 17+, which was never right. The live
  product page shows **18+**, with "Frequent" for Alcohol, Tobacco, Drug Use
  or References (read 2026-09-26). The lookup API's 17+ is the same answer on
  Apple's scale for devices before OS 26, where frequent is 17+; infrequent
  would be 12+ there and 13+ on OS 26
  (`docs/health-pairing-phase-0-findings.md`, "Seen in passing"). What App
  Store Connect holds is visible only there.
- App Privacy: **Data Not Collected** (matches the privacy manifests; see
  docs/privacy-policy.md for the reasoning App Review can follow).
- Screenshots: Today (counter), Calendar (with a drag selection), Trends,
  the widget. Nothing staged with high counts — the numbers in screenshots
  are part of the tone. For 1.3, retake Today (the counter now carries the
  day's colour, with the legend and the plus pill), Calendar (the four-band
  legend) and Trends (the chart card's header readout and the By weekday
  card) — both the iPhone and the iPad sets — keeping the counts low per the
  note above; the widget shot is unchanged. Any shot showing drink rows or
  the drink sheet is stale as well: the drink glyphs are new (ADR-0036) and
  the sheet's type control shows five glyph-and-name segments. And every
  in-app shot is stale in one more way since ADR-0040: the tab bar is now on
  every screen (along the bottom on iPhone, the top on iPad), Today has no
  toolbar, and the calendar's toolbar reads "Year" — retake the whole in-app
  set, not only the three named above.
- The tip-jar IAPs must be submitted for review with the first version that
  contains them. Apple's rule, then and now, is per type: the first in-app
  purchase of each type is submitted with a new app version. The 1.4 bullet
  on in-app purchases below applies it to the two recurring tips.

**For 1.4 specifically** (added 2026-09-24):

*1.4 became 1.5 on 2026-10-04 ("The rejection of 1.4 (1), 2026-10-04"), so
what follows applies to the 1.5 submission, and "1.4" in it means that
version. 1.5 went live on 2026-10-19, so this is now the record of that
submission.*

- **Description:** paste (A) or (B) from "Description for 1.4". The live one
  lacks the 3.1.2(c) subscription paragraph and says nothing about the Health
  reads, and 1.4 is the version a reviewer will read it beside. The recurring
  tips go on sale with 1.4, so keep the subscription paragraph, and make its
  names and prices match what App Store Connect holds for the two
  subscriptions (the next bullet). (A) is wrapped for reading here and the
  store keeps line breaks, so join each paragraph of (A) onto one line before
  pasting; (B) is already unwrapped.
- **App Privacy stays Data Not Collected**, and no answer changes. The
  reasoning, checked against the build rather than assumed, is in
  `docs/tallyist-1.4-spec.md` ("App Privacy"). The regulated medical device
  declaration (App Information → App Store Regulations & Permits) stays "No".
- **Age rating:** no question's answer changes. The Health figures give no
  diagnosis, guidance or recommendation, so "Medical or Treatment Information"
  and "Health or Wellness Topics" are unaffected
  (`docs/health-pairing-phase-0-findings.md`). The product page shows 18+ with
  "Frequent" alcohol references (2026-09-26), not the 17+ this file used to
  give.
- **The recurring tips go on sale with 1.4** (the owner, 2026-09-26). The
  live product page lists one in-app purchase, "Buy the creator a drink" at
  $4.99, and neither subscription. On 2026-09-26 the App Store's sandbox also
  returned only that product to a simulator build of 1.4, so the two
  subscriptions are not yet in a state it serves; missing metadata is the
  usual reason. Apple's help says a first auto-renewable subscription "must be
  submitted with a new app version", "together with its subscription group",
  in "the same draft submission". In App Store Connect (Account Holder, Admin
  or App Manager), Monetization → Subscriptions:
  1. **The group** ("Support" in the StoreKit file). Add an English (U.S.)
     display name, which people "will see … when they manage subscriptions on
     their devices". Suggested: "Recurring tip" (copy review, 2026-09-26). Set
     App Name Display Options.
  2. **Each subscription**, both at the same level, as the StoreKit file has
     them:
     - Product ID exactly `com.shawnsemmes.DrinkTracker.support.monthly` or
       `…support.yearly`, as `TipJar.swift` has them. "The product ID isn't
       editable after you save the In-App Purchase."
     - Duration 1 month or 1 year ("can't be changed after you submit for
       review"), price $4.99 for the monthly tip and $99.99 for the yearly
       one (ADR-0012, amended 2026-09-26), the app's storefronts, Family
       Sharing off as in the StoreKit file.
     - Localization: a Display Name (2 to 30 characters) and a Description
       (45 at most). The StoreKit file has "A drink every month" and "A drink
       every month. Cancel any time." and the yearly equivalents; the
       descriptions (A) and (B) say A Drink Every Month and A Drink Every Year.
       Whatever goes in here, use the same names in the description.
     - App Review Screenshot (required): Settings → About → Buy me a drink
       with both rows showing. Take it from an Xcode Run of the DrinkTracker
       scheme on a simulator, where the scheme's StoreKit configuration
       supplies the rows. A TestFlight build shows them only once the sandbox
       serves the subscriptions, which it may not do while their metadata,
       this screenshot included, is incomplete. Keep the StoreKit file's
       names and prices the same as App Store Connect's, so the screenshot
       matches what the reviewer's build shows.
     - Review Notes ("should not exceed 4000 characters"). A draft, the
       owner's to change: "A
       voluntary recurring tip to the developer of a free app. It unlocks
       nothing; every feature is free for everyone. Guideline 3.1.1 allows
       tips to the developer. If the subscriber allows notifications, the app
       reminds them a week before each renewal, and Manage or cancel is on the
       same screen. Where: Settings > About > Buy me a drink."
     - Image (App Store promotion): leave it empty (added 2026-10-04). App
       Review rejected 1.4 (1) over one under guideline 2.3.2, and promoting
       a tip does nothing for this build, which has no `PurchaseIntent`
       handling. "The rejection of 1.4 (1), 2026-10-04" has the details.
  3. **Add for Review:** each subscription in Prepare for Submission with no
     missing metadata, platform iOS and version 1.4, with the group added too
     ("If you're submitting a subscription and the subscription group hasn't
     been approved yet, add the subscription group to the submission as
     well"), all in the same draft submission as the 1.4 version. The group
     alone is not enough: a draft holding the version and the group but
     neither subscription showed "Unable to Submit for Review. New
     subscription groups must be submitted with an auto-renewable
     subscription from within that group." (2026-09-26). Each subscription is
     added from its own page, with its own Add for Review.
  - **If App Review rejects the tips.** Guideline 3.1.2(a) says "If you offer
    an auto-renewable subscription, you must provide ongoing value to the
    customer", and these unlock nothing, so a rejection is a real possibility
    (ADR-0012's amendment of 2026-09-26). The version waits on them: "All
    items submitted together must be Accepted to complete the submission."
    Remove them from the submission, click Resubmit, and edit three texts
    first. In the description, (A) or (B), cut the tip paragraph to the
    one-time tip: end its tip-jar sentence at "a one-time $4.99 tip." and
    delete the whole "Recurring tips renew automatically…" sentence. Paste
    What's New without its last paragraph. In the reviewer notes, delete item
    4 (numbered 5 until 2026-10-04) and change the closing line's list back to "…a HealthKit read for four
    types behind switches that start off, and the remote-notification
    background mode." The 1.4 build handles that case: with no subscription on
    sale the tip jar shows no Recurring section, which was checked on a
    simulator against the sandbox's real reply.
  - **The reminder promise (decided 2026-09-26).** The descriptions (A) and
    (B), the base description, the support page and the README now say "If
    you allow notifications, Tallyist reminds you a week before each renewal",
    the owner's choice once the fix made the reminder depend on it (a device
    that has never been asked schedules none until the tip jar is opened
    there). The app keeps it for a year of renewals past its last launch or
    foreground (ADR-0012's amendment, Costs). The privacy policy's "the app
    offers a local reminder" already fitted and is unchanged.
  - **Apple Watch.** The same help page says "In-App Purchases and
    subscriptions aren't supported on Apple Watch. To submit an Apple Watch
    app version, remove all in-app purchases and subscriptions from the
    submission." Tallyist has no Apple Watch app version in that sense:
    "Watch-only apps are considered part of the iOS platform in App Store
    Connect", and "To offer your app on iPhone and Apple Watch, create an iOS
    app in Xcode that includes a watchOS counterpart." 1.4 is an iOS version
    and the watch targets import no StoreKit, so the sentence does not
    describe it. If the Add for Review dialog does not offer iOS 1.4, record
    its message and use the contingency above.
- **Screenshots:** the watch needs its own set (Apple Watch, one size is
  enough; 416 × 496 from a 46mm simulator is an accepted size), and every
  in-app iPhone and iPad shot is still stale since the tab bar. Candidate sets
  from a seeded scratch simulator are in `Claude outputs/1.4-screenshots/` in
  the main checkout, with a README saying what each shows and how it was
  made. Nothing there is uploaded.
  - **Upload from `app-store-upload/`, not the folders beside it.** Apple's
    specification says "Images can't include alpha channels or
    transparencies". The simulator screenshots taken for 1.4 (`simctl io …
    screenshot`) were all RGBA PNGs, although every pixel was opaque. The
    files in `app-store-upload/` are RGB copies with the same pixels, except
    a 4 × 4 simulator speck painted out of the top-left corner of the nine
    `-light` iPhone files, and its README gives a recommended order.
  - **The iPhone set.** Up to 10 files per size. After uploading the 6.9"
    set, delete 1.3's 6.5" set (8 files at 1284 × 2778). Apple uses the 6.5"
    set for the 6.3" and 6.1" iPhones, so if it stays, every iPhone smaller
    than 6.9" goes on showing 1.3's screens. The 1320 × 2868 files cannot be
    scaled to 1284 × 2778 without cropping, because the aspect ratios differ.
  - **The iPad set.** The 13" set is "Required if app runs on iPad". The four
    live iPad shots carry over and meet it, though they are out of date.
  - **The description.** Apple's help for watchOS apps says "Ensure your
    description includes the app's functionality on Apple Watch." Descriptions
    (A) and (B) each name the watch in one clause. A line saying what the watch
    does would need the 1.4.3 review before it is pasted.
- **App Review Information:** paste "Reviewer notes (1.4)" (3,958 bytes,
  under the field's 4,000) and attach the Health card screenshot it names.
  Their closing line said "no third-party code" until 2026-09-26, which was
  false: the app has linked ComponentsKit and AutoLayout through Swift Package
  Manager since 1.0. It now says "no new third-party code", as the 1.2 and 1.3
  notes did. "Sign-in required" stays unchecked, since the app has no
  accounts; check that the contact details carried over from 1.3 are current.
- **The website's addresses.** For 1.4, set the Privacy Policy URL to
  `https://tallyist.co/privacy/`. Apple's help puts that field in the sidebar
  under App privacy (Privacy Policy, Edit), and says "Any changes to the URLs
  releases with your next app version". Then set the Support URL and Marketing
  URL on the version page to `https://tallyist.co/support/` and
  `https://tallyist.co/`. The Marketing URL is not new: the live listing's is
  `https://semmes.github.io/Tallyist/`. Until 1.4 the listing's
  `semmes.github.io` addresses redirect to the same pages, and they go on
  redirecting afterwards. Enforce HTTPS is already on: the owner ticked it on
  2026-09-24 (CLAUDE.md, the bullet "The website's own pages are built…"), and
  `http://tallyist.co/` answers 301 to https.
- **The TestFlight build** (added 2026-09-26):
  - **Which build.** The last code change on the 1.4 train is the tip jar's
    renewal fix (ADR-0012's amendment of 2026-09-26), which the recurring
    tips need now that they go on sale. Submit a build from its merge or
    later; one from earlier (the previous last change was PR #150, merged as
    15a4f9f) lacks it. A manual archive has to come from a checkout pulled to
    it.
  - **Xcode Cloud already archives main.** Its "Archive - iOS" action
    succeeded on 146d92d, 15a4f9f, 9891976 and b8eb04b (2026-09-26: 0 errors,
    32 deprecation warnings), so the private `contract/` submodule does not
    stop it; nothing in the build uses `contract/`.
  - **Xcode version.** The hardware passes from 2026-09-22 on (the four
    Health rows, the watch-to-phone check, ADR-0055's test) ran on Xcode 27.0
    builds, the watch passes of 2026-09-14 to 16 on 26.6, and 1.3 was archived
    with 26.6 against the iOS 26.5 SDK. A manual archive on this Mac uses
    27.0. Xcode Cloud uses the version set in its workflow's Environment,
    which only App Store Connect shows.
  - **Testing.** Internal testing is enough for the pass.
    `ITSAppUsesNonExemptEncryption` is `NO` on the iOS app. Whether that also
    covers the embedded watch app will show at the first upload.
  - **The recurring tips.** TestFlight buys through the sandbox, so once the
    sandbox serves the subscriptions (their metadata complete in App Store
    Connect), Settings → About → Buy me a drink shows both rows with their
    names and prices; subscribe to one to see "Renews" and "Manage or
    cancel". The App Review Screenshot comes from an Xcode Run instead (the
    checklist above). Settings → Diagnostics (test builds) has a "Recurring
    tip" line: which tip, whether it renews or ends, how many reminders the
    system holds and when the next is due, and whether notifications are on.
    TestFlight renews on an accelerated schedule, so there the first reminder
    is already past and the rest are counted a month apart from an expiration
    much nearer than a month; the line shows what the system holds, not what a
    production subscriber would get. The reminder itself can be seen from Xcode instead: Run the
    DrinkTracker scheme on a simulator (the scheme's StoreKit configuration
    applies), subscribe to the monthly tip, and the line shows a reminder a
    week before the renewal at the configuration's default time rate; cancel
    it in Debug → StoreKit → Manage Transactions, then leave the tip jar and
    open it again (a cancellation there makes no transaction, and the app
    re-reads it when the tip jar opens or the app returns to the foreground),
    and it reads "Ends …" with no reminders pending. Cancelling through the tip
    jar's own "Manage or cancel" sheet is re-read when the sheet closes.
  - **Which drinks to judge.** The phone and the watch run Xcode builds, which
    sync to CloudKit Development. The TestFlight build syncs to Production,
    which is a separate database. Judge the pass only on drinks logged after
    the TestFlight build is installed. The TestFlight build opens the same
    local store on each device, so the rows the Xcode builds wrote stay in
    it, including the six test drinks from 2026-09-24. Whether it then
    exports them to Production was not checked. Removing the test drinks
    before the install keeps the readings clean.
- **When 1.5 is live** (this said 1.4 until 2026-10-04), set
  `platform_state: 2` in `semmes/Tallyist`'s `_config.yml` (the site's own
  file, not a mirrored one). The support page then answers the watch question
  with "Yes" and drops "From version 1.5",
  and the home and Apple Watch pages stop saying "Coming soon", which names no
  release and would otherwise stay up. *(Done on 2026-10-20, the day after 1.5
  went live: semmes/Tallyist#13.)*
- **Before submitting,** run one TestFlight build across a phone and a watch
  on one iCloud account: log on each, with each app closed in turn, and on
  the watch from the Smart Stack card's plus. The watch's sync has never run
  on a TestFlight build (Production CloudKit and production push). The What's
  New and the notes promise no timing for this reason. ADR-0055 is merged, so
  that build is also its device check: force-quit the watch app and confirm it
  is not running, tap the card's plus, leave that drink alone for twenty
  minutes, then follow the rest of ADR-0055's "Verification" and note when the
  drink reaches the phone. *(1.4 was submitted on 2026-09-26, and whether this
  pass ran first was not reported. The build in review, 1.4 (1), is the one
  TestFlight has, so the pass can still run on it.)* *(1.5 went live on
  2026-10-19 with no result of this pass recorded. It now runs on the App
  Store build, which syncs to Production too, and it is still ADR-0055's
  device check.)*

**For 1.6 specifically** (added 2026-12-10, the Lock Screen plan's Phase 4):

- **What's New:** paste "What's New (1.6)", or the owner's own shorter text, as
  for 1.3 and 1.5. If it is rewritten, keep it to what the build does: the
  control logs while locked, and the minus removes only today's newest drink.
- **App Review Information:** paste "Reviewer notes (1.6)". Nothing needs
  attaching; the notes say where the control is added.
- **App Privacy stays Data Not Collected**, and no answer changes. No
  entitlement, privacy manifest or Info.plist has changed since 1.5's code
  (36ec5e6), and the project file's changes are two `Shared/` memberships and
  `MARKETING_VERSION` (the 1.6 spec's claims table).
- **Age rating:** no question's answer changes.
- **Description:** the live one is the owner's (approved with 1.5) and names
  no widget. It can stay. The base "Description" above now says "from the app,
  a Home Screen or Lock Screen widget, or Control Center" if it is wanted.
- **Screenshots:** the calendar shots are stale since ADR-0064 (the Month |
  Year switch, Share under the card, titles in the navigation bar). A Lock
  Screen shot is optional and, like every shot, low counts only.
- **Before submitting, on a passcode-locked phone** (ADR-0063's open tier-4
  items; What's New and the notes say the control works locked):
  - press and hold the control on the Lock Screen, and check that one drink
    is logged;
  - with the control on the Action button, press it locked and unlocked;
  - open Control Center from the locked phone and tap the control: does it
    log, and does it show the count?
  - note what the control and the Lock Screen widget show while locked.

  If a locked phone shows today's count anywhere, the privacy policy and the
  support page need a sentence saying so before 1.6 is submitted. If the
  control does not log while locked, What's New, the notes, the policy and
  the support page all change. *(Done before submitting, reported on
  2026-12-13: the owner ran them and chose the answer "the control logged
  while locked, and no count showed on a locked phone (Lock Screen, Control
  Center, Action button)". So neither the policy nor the support page needed
  a sentence. ADR-0063's note.)*
- **The policy and the support page are already published.** They went out
  when this text merged, before 1.6 and before the check above. Until 1.6
  ships, the policy describes a control and a Lock Screen widget that 1.5
  lacks: ADR-0024's publish-ahead cost, as with 1.4's (ADR-0054). The
  support page's two answers say "From version 1.6". *(1.6 shipped on
  2026-12-11 with the in-app copy of September 26: "Which build went out"
  below.)*
- **When 1.6 is live:** take "From version 1.6, " out of the support page's
  two answers ("How do I log a drink?" and "How do I fix a mistake?") and
  capitalize the word after it; the mirror publishes the change. *(Done
  2026-12-13.)*
- **Which build went out** (found 2026-12-13, after 1.6 was live). The only
  1.6 archive on the owner's Mac is 1.6 (1), made at 23:28 EST on 2026-12-10
  with Xcode 27.2 and uploaded to App Store Connect at 23:31 (the archive's
  own record of its validation and upload); 1.6 went live twelve hours later.
  Its debug symbols name the main checkout's sources, and that checkout's
  HEAD had been af05924 since 16:21 that day. The binaries agree: the app has
  no `SideBySidePage` or `SideBySideLayout`, its privacy policy reads "Last
  updated September 26, 2026", and the widget extension still holds
  "Recorded as no alcohol". So 1.6 shipped without three changes that merged
  after af05924:
  - **iPhone Duo's side-by-side layout** and its kept title (ADR-0065, #188
    and #189). The live What's New says "Added support for iPhone Duo"; built
    with Xcode 27.2, 1.6 does use the Duo's whole screen, but open, each page
    stretches across the inner display, and half open the fold runs through
    Today's count, as ADR-0065's Context found before the split was built.
  - **The in-app privacy policy's December 10 text** (#185), which names the
    Lock Screen widget and the control and says the control can add a drink
    while the device is locked. The shipped copy, dated September 26, is
    incomplete rather than false: its widget paragraph names the Home Screen
    widget alone. The website has had the December 10 text since the 10th,
    and the app's "Read this policy online" opens it.
  - **The Lock Screen inline line's "No alcohol today"** (#187, ADR-0061's
    second amendment); 1.6's inline line reads "Recorded as no alcohol". The
    rectangle's "No alcohol today" (#183) is in the build.

  Everything else in What's New (1.6) and the reviewer notes merged before
  af05924 and is in the build. Which build the 1.6 version page names was not
  reported; an Xcode Cloud build would carry its own, larger build number. The
  three ship with 1.7, by the owner's decision of 2026-12-13 ("For 1.7
  specifically", below).

**For 1.9 specifically** (added 2026-12-31):

- **The tip jar has moved** (ADR-0072). It is Settings → Buy me a drink, the first row on the page,
  under "Enjoying Tallyist". The checklist and the TestFlight steps for 1.4 above say Settings →
  About, which is right up to 1.8. If the subscriptions' Review Notes in App Store Connect carry that
  path, change it when 1.9 is submitted.
- **Note the day 1.9 goes live**, since the tip jar's new place is a test that can only be read from
  the tips sold before and after it (ADR-0012's note of 2026-12-29).
- **What's New (1.9) and the reviewer notes (1.9)** are above, drafted 2026-12-31. They cover the Settings
  page, heart rate around a first drink, which the owner put in 1.9 that day, two of the review's fixes,
  and saving a picture to Photos, added on 2027-01-01 (ADR-0074).
- **Attach a picture of the card** in App Review Information. The rows need a watch's readings, and
  since 1.9 leaves out what is typed into Health, a reviewer can't bring up any of the card by typing
  sleep in, as 1.4's notes suggested. `Claude outputs/daytime-watch/for-app-review/` has one picture of
  the switch beside the card, with made-up readings and no alpha channel.
- **The description names none of what is read from Health.** Guideline 2.5.1 wants an app to indicate its
  use of HealthKit there, and the live text says only "Everything lives in Apple Health on your device."
  App Review approved 1.5 to 1.8 with it. 1.9 reads one kind more, so this is a good time to add a
  sentence, after "no judgment either direction.": "If you turn it on, Trends can also show your resting
  heart rate, sleep, heart rate variability, wrist temperature, and heart rate around your first drink
  from Apple Health beside your log, as your own averages. They are read on your device and never
  stored."
- **App Privacy stays Data Not Collected** and no answer changes (the 1.9 spec). The age rating's
  answers don't change either, and the regulated medical device declaration stays "No": the rows give
  no diagnosis, guidance or recommendation.
- **Three store pictures show the card's old heading,** "From Apple Health": the eighth iPhone one, and
  the seventh and eighth for iPad (read 2026-12-31). The first three for iPad are from 1.0, and the third
  is Today before the tab bar. Retaking them is the owner's choice.
- **No CloudKit step.** 1.9 changes nothing in the schema.
- **Archive from the main checkout**, at 1f672ff or later and up to date with `origin/main`, with Xcode
  27.1 or later, and read the archive's source paths before uploading ("For 1.8 specifically" says why).
  Not from `Claude outputs/daytime-watch/card-to-try/` or `.claude/worktrees/save-to-photos/`, two copies
  opened to try a change on a phone, which Xcode may still have open.
- **The policy and the support page are already published.** They went out when the card merged, so until
  1.9 ships the policy names a fifth kind of Health data that 1.8 doesn't read. It has also said since
  2026-12-22 that a drink deleted in Health leaves the log, which 1.8 doesn't do. With ADR-0074's
  merge it also tells of saving a picture to Photos, which 1.8 doesn't offer. That is ADR-0024's
  publish-ahead cost, as with 1.4's (ADR-0054).
- **When 1.9 is live:** take "From version 1.9, " out of the support page, once under "Can I save a month
  or a year to Photos on my iPhone or iPad?", once under "How do I delete my data?" and twice under "What is Apple Health on
  Trends?", and capitalize the word after each. The mirror publishes the change.

**For 1.8 specifically** (added 2026-12-13; 1.8 opened with spending's Phase 2):

- **Submitted 2026-12-17** as **1.8 (2)**, the owner's report and their reading of the
  version page's Build section. It was archived at 22:08 EST from the main checkout at
  878d32c (#223's merge, `main` at the time; #223 changed only records, so the code is
  cfa08e1's) with Xcode 27.2, and uploaded at 22:11. The archive's version is 1.8 (1);
  Xcode's upload renumbered it to 2 because a build 1 was already there.
- **App Store Connect also holds 1.8 (1), which is not the submitted build.** It was
  archived at 21:52 from an old worktree (`.claude/worktrees/trends-d`, 3cb9c08, #220's
  branch tip) that Xcode still had open, and uploaded at 21:55. It lacks the day sheet's
  swipes (#221, #222) and nothing else. Expire it in TestFlight so no tester installs it.
  Before uploading an archive, read its dSYM's source paths: one root, the main checkout,
  is the pass (CLAUDE.md, the bullet "1.8 is submitted for review…").
- **Not reported:** whether What's New (1.8) and the reviewer notes went in as corrected by
  #223, whether the new screenshots were uploaded, and the TestFlight pass on Production.
- **1.8 is live** (2026-12-25): the date, What's New and the two support page edits are
  recorded here on 2026-12-31. The description is the same 707 characters. The product page
  was not read, so whether the promotional text changed is not known. A fix 1.8 needs is a
  1.8.1 cut from 878d32c, not from `main`.

- **Deploy the CloudKit schema first.** Before the first TestFlight build that can save a
  spending entry, and before the App Store build: in the CloudKit Console's Development
  environment, check `CD_SpendingEntry` (Schema → Record Types). Phase 0's probe created
  it; the first debug build that saves an entry adds `CD_date`. Delete the probe's unused
  `CD_spentOn` there if the console offers it, then deploy the schema to Production
  (CLAUDE.md, "A schema change is also a CloudKit step"; the spending plan's Phase 2
  note).
- **The TestFlight pass on Production** is the only check of that deploy: save an entry
  on one device and see it on another (the plan's Phase 4).
- **Going back from 1.8 is not clean**: a 1.7 build cannot open a store a 1.8 build has
  migrated (`docs/tallyist-1.8-spec.md`). Test a 1.7 fix on a device that never ran 1.8.
- **The support page's two edits for 1.8 are made** (2026-12-31, with the Settings redesign):
  the spending answer no longer begins "In version 1.8 and later", and the answer to "How do I
  change the standard drink size?" says "In Settings, under Country:". The mirror publishes
  them when that merges.
- **The description:** if spending goes in the feature list, one line such as "— Keep a
  record of what you spend on drinks, if you want to, totalled by month and year" (a
  suggestion, for the 1.4.3 review when the owner decides); it is off by default, so the
  description need not name it.

**For 1.7 specifically** (added 2026-12-13; 1.7 opens with the first change
that bumps `MARKETING_VERSION`):

- **Three changes from before 1.7 ship in it** without a word about 1.6, by
  the owner's decision: iPhone Duo's side-by-side layout (ADR-0065), the
  in-app privacy policy's December 10 text and the Lock Screen inline line's
  "No alcohol today". Apple approved 1.6 as submitted, and nothing needs
  saying to App Review about it.
- **What's New lists the Duo layout as a change of 1.7's own.** Guideline
  2.3.12: "Apps must clearly describe new features and product changes in
  their 'What's New' text. Simple bug fixes, security updates, and
  performance improvements may rely on a generic description, but more
  significant changes must be listed in the notes." (read 2026-12-13). One
  line saying what 1.7 does on the Duo, such as "On iPhone Duo, Today, the
  calendar and Trends sit side by side when it is open." (a suggestion, for
  the 1.4.3 review when 1.7's What's New is drafted), says nothing about 1.6.
  The policy text and the inline line's words need no line of their own.
- **Today's counter sits lower** (ADR-0040's 2026-12-13 amendment), at 52pt,
  the height the owner kept after trying four on their phone (ADR-0040's note
  of the same day); the Debug-only trial menu is removed. What's New (1.7)
  says so in one line.
- **Seen on an iPad before submitting** (2026-12-13): a Release build of the
  tree after the trial's removal, on a throwaway iPad Air 11-inch (M3) with
  iOS 27.2, the model App Review used for 1.4 and 1.5. In portrait Today is one
  column, as before. In landscape Today, the calendar and Trends split as on
  the open Duo, and every figure matched the seeded log. History and Settings
  were not opened. The frames are in the untracked `Claude outputs/release-1-7-ipad-check/`.
- **Spending's Phase 1 is in the build and does nothing**: code in the core
  package that no screen calls, with no store and no string. Nothing about it
  goes in What's New or the notes. Spending ships in 1.8 (the owner,
  2026-12-13), and its Phase 2 schema change merges only after 1.7 is
  archived.
- **"Add specific" is "Add drink type"** (the owner's words, 2026-12-13, so it
  is not confused with "Add spending"). A renamed link needs no line in
  What's New. **When 1.7 is live,** change the support page's "Add specific,
  beside Logged today" to "Add drink type, beside Logged today" in
  `docs/support.md`: it describes the app in people's hands, so it keeps 1.6's
  name until then. *(Done 2026-12-14, with 1.7 live.)*
- **Submitted 2026-12-13** as 1.7 (1), archived at 21:22 EST from the main checkout
  at 92ba3e4 (#198's merge, `main` at the time) with Xcode 27.2, and uploaded the
  same minute. Whether What's New and the reviewer notes went in as drafted was not
  reported; the live product page will show What's New once 1.7 is approved.
  *(Approved and live 2026-12-14, 14:43 UTC. What's New went in as the owner's own
  text, under "What's New (1.7)". The description, its 707 characters, the
  promotional text and the subtitle are as on 2026-12-13.)*
- **Archive from an up-to-date tree.** Before archiving in Xcode, fetch and
  check that `~/DrinkTracker` says it is up to date with `origin/main`, and
  that `MARKETING_VERSION` reads 1.7; or submit the Xcode Cloud build of
  `main`, which builds what was pushed, once its workflow is on Xcode 27.1 or
  later (ADR-0065). 1.6 (1) was archived from a checkout six merges behind
  (CLAUDE.md, the bullet "1.6 is live, and three changes go to 1.7…").
