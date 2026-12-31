# 0004 — The CloudKit fallback keeps the App Group; a totally failed store degrades to memory

**Status:** accepted · **Date:** 2026-08 · **Relates to:** PRD invariants 4 and 5

## Context

`DrinkTrackerApp.init()` used to carry its own fallback: if
`SharedModelContainer.make()` threw, it opened a `ModelContainer` with
`cloudKitDatabase: .none` **and no `groupContainer`**.

Two things were wrong with that.

1. **It dropped the App Group.** The fallback wrote to the app's private container,
   so the widget — which reads the group store — could never see anything the app
   logged. Silent, and indistinguishable from the widget being broken.
2. **Only the app had it.** `QuickLogProvider.currentEntry()` and `LogDrinkIntent`
   call `make()` too, and on failure the widget just shows zero. So one iCloud
   failure put the app on a private store and the widget on no store — the exact
   divergence `SharedModelContainer` exists to prevent.

Separately, the fallback used `try!`, so if it also threw the app crashed at launch
with nothing recorded.

## Decision

**The CloudKit fallback moves inside `SharedModelContainer.make()`,** so both
targets take the same ladder. It keeps the App Group container and gives up only
the mirroring:

> Losing sync is a degradation. Losing the widget is a broken feature.

**A total failure — both configurations throwing — degrades to an in-memory store
rather than crashing.** The app launches, and nothing logged in that session
persists.

**Every rung is recorded.** `Diagnostics.recordStoreMode` writes which
configuration actually opened, and Settings → Diagnostics shows it.

## Consequences

- Both degraded states are now *observable* instead of silent. That was the real
  defect: losing CloudKit looks exactly like "nothing has synced yet", and losing
  the store looks like an empty log.
- In-memory over `fatalError` is a genuine trade, and it is the weaker half of this
  decision. A crash tells the user something is wrong immediately; in-memory lets
  them log drinks that quietly evaporate — in a *tracking* app, which is the sharp
  edge. It wins on the grounds that a launch crash is unrecoverable from the user's
  side and offers them no route to their existing log, while this state is at least
  visible and leaves the app usable. Reaching it at all means both a mirrored and a
  local open failed, which is a deeply broken device rather than an ordinary
  no-iCloud case.
- **Residual gap:** the Diagnostics section is `#if DEBUG`, so in a release build
  the in-memory state is still invisible to the user. A release-visible indicator
  needs a copy decision — Settings' factual "Apple Health" status row is the
  obvious model — and is deliberately not made here. Tracked in PRD §8.
- **Unverified (Tier 4):** whether a store that was previously CloudKit-mirrored
  reopens cleanly with `cloudKitDatabase: .none`. Both processes now run the same
  ladder so they agree at any given moment, but two processes opening while iCloud
  availability changes could still land on different rungs. Needs a device.

## Amendment, 2026-08 — the fallback fires less often than this assumed

**A simulator run showed the central assumption here was wrong.** This ADR was
written as though `SharedModelContainer.make()` would *throw* when iCloud is
unavailable, and the whole ladder was designed around catching that.

It doesn't. With no iCloud account signed in, `ModelContainer(…)` with
`cloudKitDatabase: .automatic` **succeeds**. The container is returned, the store
opens, and `NSCloudKitMirroringDelegate` fails afterwards, asynchronously, on its
own schedule:

```
Failed to set up CloudKit integration for store: …
Error Domain=NSCocoaErrorDomain Code=134400
  "Unable to initialize without an iCloud account (CKAccountStatusNoAccount)."
```

That error never reaches the `catch`. Consequences:

- **The no-CloudKit rung effectively never fires** for the ordinary "not signed
  into iCloud" case — the one it was written for. It remains correct for a genuine
  container-creation failure, which is rarer than assumed.
- **`Diagnostics.storeMode` was reporting a wish, not a fact.** It said
  `shared + CloudKit` while nothing synced, because it is written at open time and
  the answer doesn't exist yet. Reworded to `shared, CloudKit requested`.
- Everything looked healthy while sync was dead — the exact class of silent failure
  the diagnostics exist to surface, hiding inside the diagnostics themselves.

The fix is not more fallback logic. It is asking the question directly:
`CloudKitStatusProbe` calls `CKContainer.accountStatus()` on launch and on each
foreground, and Settings shows it as **iCloud sync** next to **Store mode**. The two
are separate facts and are now displayed as such.

The decision itself stands — keep the App Group, give up only mirroring, record
every rung. Only the claim about *when* the ladder runs was wrong, and it was wrong
because it was reasoned about rather than observed. It sat in the repository as
settled for several commits before a five-minute run disproved it, which is the
argument for Tier 3 and Tier 4 in PRD §4 stated better than the PRD states it.

## Amendment, 2026-09-15 — an account is not a transfer

The 2026-08 amendment above split one question into two: what the store was
opened with (`Diagnostics.storeMode`) and whether an iCloud account exists
(`CloudKitStatusProbe`). **It stopped one question short.** Neither of those
says whether a byte has moved, and Settings printed the strongest sentence it
has — "Syncing with iCloud", with a tick, under "Your log follows your iCloud
account across your devices" — on the strength of the second alone.

The owner's evening of 2026-09-15 is what that gap looks like from outside: a
phone and a watch drifted apart for hours on cellular, converging only back on
Wi-Fi, while both said they were in step. Nothing was lost and no bug was found
in the sync path — the causes are all outside the app, and the investigation is
recorded in the handoff — but the app asserted a health it had never verified,
which is the same failure this ADR's first amendment found hiding inside the
diagnostics themselves, one level up. *("The causes are all outside the app" is
corrected by the 2026-09-24 amendment below: one candidate lived inside it, and
ADR-0055 removes it without its ever having been shown to be the
cause.)*

**So the third question is asked directly.** `CloudKitSyncMonitor` observes
`NSPersistentCloudKitContainer.eventChangedNotification` — a plain
`NotificationCenter` observation, no container handle, no new entitlement,
nothing to poll — and records through `Diagnostics` the last import or export
that completed and the last one that failed. Settings says **"Syncing with
iCloud"** with the tick only once something has actually moved, and **"Signed
in to iCloud"** with a plain cloud otherwise; the footnote under it says the
log is on this device and that iCloud will keep trying on its own. Diagnostics
gains **Last synced** and **Last sync failure**, and the watch's debug line
carries the same.

Three rules the shape depends on:

- **It records and never acts.** Nothing here retries, forces or schedules a
  transfer. The transfers are the system's to schedule and this project sets no
  networking policy at all — no `NSPersistentCloudKitContainerOptions`, no
  `CKOperation.Configuration`, no `allowsCellularAccess` — so a monitor that
  intervened would be making the same unearned claim it exists to retire.
- **A successful *setup* is not a byte moved.** Setup means the mirroring
  delegate started, which `storeMode` already claims; only `.import` and
  `.export` count as having synced.
- **Only the two apps start it.** The widget extension and the complication
  open containers of their own and would write the same breadcrumb from a
  different process — the store-mode key already has that problem, which is why
  the watch counter takes `isStoreInMemory` by init rather than reading it back.
  *(No longer true of the store-mode key since the 2026-09-16 amendment below:
  only the apps' launches write it. The rule for this monitor is unchanged.)*

What follows from it:

- The strong sentence is true for the first time, and a stall is now legible:
  it reads as an old date beside a healthy account, which is exactly the shape
  of the owner's evening and was unreadable before.
- **This fixes nothing about the stall itself**, and nothing in the app can.
  It makes the next one visible and stops the app claiming otherwise meanwhile.
  *(Qualified by the 2026-09-24 amendment below: one in-app candidate was found,
  and is removed rather than fixed, since it was never shown to cause a stall.)*
- The monitor only hears events while a process is alive, so a device that sat
  closed all day reports its last transfer, not its last opportunity. That is
  the honest reading of what it knows, and the reason the row says "Last
  synced" rather than anything about now.
- A healthy device that has genuinely never synced reads "Signed in to iCloud"
  until its first transfer completes. On a fresh install that is seconds; on a
  device that cannot reach CloudKit it is the point.
- The failure string is a `localizedDescription` from Core Data and is not
  copy this project controls. It is confined to Diagnostics, which is
  test-build only.

## Amendment, 2026-09-16 — the widget's silent zero, and a retraction

**The defect this record named is closed on the two surfaces that read the store
themselves** — the iPhone's home-screen widget and the watch complication — and it
is **not** closed everywhere. The 2026-08 fix covered a failed *open* in the app (the
in-memory fallback), and watch Phase 6 covered a failed open in the complication; a
failed *fetch* was never covered, and on the app's own `@Query` screens — Today's
hero and the watch counter — it still draws a confident zero, because neither reads
`fetchError`. ADR-0047 lists that as found and not fixed. *(Closed by the later
2026-09-16 amendment below, which also moves the no-alcohol marker's refusal onto
the throwing read.)* The iPhone's
home-screen widget drew `drinkCount: 0` when `SharedModelContainer.make()`
threw, when a fetch failed (`DrinkRepository.drinks(on:)` turns one into an empty
day), and when its App Group did not resolve (`make()` then opens a private empty
store without throwing). It now draws an unavailable state — the drop glyph and
"drinks today", no figure, no ＋ — for all three, and the complication's failed
fetch reaches its unavailable entry too. `DrinkRepository.drinksOrThrow(on:)` and
`isMarkedAlcoholFreeOrThrow(_:)` are the reads that can say they failed; every
other caller keeps the forgiving reads it already depends on. ADR-0047 has the
field report that surfaced it.

**Only the two apps' launches write `storeMode`.** It is the key `isStoreInMemory`
reads — the one release-visible degraded state this record created — and it is
last-writer-wins across every process in the App Group, so it must mean how *this
launch* opened the store. When every open wrote it, an extension opening the store a
second after the app fell back to memory would have erased the warning, and so would
a Siri or Shortcuts intent running in the app's own process. `open()` now records
nothing and returns the mode; `DrinkTrackerApp.init` and `DrinkTrackerWatchApp.init`
write it. The widget reports the rung it opened on in its own diagnostic line.
*(Since the 2026-12-21 amendment below, `StoreSession` writes it for both apps: at
launch, and once more if a launch on memory opens the store later.)*

**Retracted: "a CloudKit-mirrored store opened without CloudKit will still read,
but writes fail silently."** It stood in `make()`'s doc comment, in PRD invariant
5's failure mode and in the README from 6f759f6 (2026-07-31), and it was never
observed. It was written while the widget's one-tap log was failing, and 17853f3
found the real cause four days later: a non-optional `@Parameter` with no default,
which abandoned the tap during resolution, before `perform()` was entered. On
2026-09-16 the simulator's widget extension — which holds no iCloud container and
so opens the store without mirroring — wrote three `DrinkEntry` rows whose
persistent-history transactions name `com.shawnsemmes.DrinkTracker.Widget`, and
the app displayed them. Invariant 5 stands; its failure mode is rewritten to the
risks that are real — two processes disagreeing about the schema, or both managing
sync (TN3164).

## Amendment, 2026-09-16 (later) — the app's own screens stop drawing a read they did not make

The amendment above left the defect open on Today's hero and the watch counter,
which read the store through `@Query` and never asked whether the read worked.
**This closes it there**, after first establishing what the framework offers, since
none of it is documented beyond a declaration.

**What `@Query` exposes: `fetchError`, and nothing else.** `Query.fetchError:
(any Error)?` is declared in `_SwiftData_SwiftUI` (SwiftData's SwiftUI overlay),
available since iOS 17 and watchOS 10, and present in the iOS 26.5 and watchOS
26.5 SDKs on this Mac. There is no status, no retry and no notification. What it
does was measured — on macOS 26 in a hosted SwiftUI view, then in the app itself on
the iOS 26.5 and watchOS 26.5 simulators — with the one failure that can be made on
demand: the store file overwritten under its open connection, which SQLite reports
as "file is not a database" and Core Data as Cocoa error 259.

- **A failed fetch sets it**, on both platforms.
- **It must be read after the query's value.** A query fetches when its value is
  read, and `fetchError` read first answers for the fetch before — nil, on the first
  render over a store that cannot be read. Both orders were measured in one body.
- **A first fetch that fails returns no rows; a later one that fails keeps the rows
  it had.** The confident zero is the first case. The second draws a count from
  before whatever store change asked for the new fetch.
- **It clears when a later fetch succeeds**, and a query fetches again when the
  store changes — a save in this process, including one that fails, or a write from
  another process on the same file — or when the app is relaunched. On macOS and on
  the iOS simulator nothing else re-ran it: not a state change that re-rendered the
  view, and not backgrounding and foregrounding the app over a store whose bytes had
  been put back. On the watchOS simulator a re-render did — a tap on the tile, which
  touches no store, turned the counter unavailable. That is recorded as observed,
  not explained.
- **Some damage never reaches it.** A store file truncated or deleted under its
  connection made Core Data log a disk I/O error and fetch as *empty*, with no throw
  and `fetchError` nil. No read API can tell that from an empty log, and this
  amendment does not claim to catch it.

**Decision.** Today and the watch counter read the `fetchError` of both their
queries — the drinks and the no-alcohol markers — after the values, and while
either is set they draw the unavailable state the widget and the complication
already draw (ADR-0047): the drop glyph where the figure goes and "drinks today",
with no band. They draw nothing that acts on the day or states a fact about it: no
＋ or − (so no Double Tap on the wrist), no plus-mode pill, no "Record no alcohol
today", no "Add specific", no legend, no hint, no session row or switch — and on the
phone no rows beneath, no session card and no Undo bar. A sheet, or the watch's
type picker, already open when the read fails keeps its own save, which fails as
any save on that store does. The reasons are ADR-0047's for the
widget's ＋, plus one of its own: the no-alcohol button is offered on a day that
*looks* empty, which is the one thing a failed read cannot say. **One sentence is
added over the widget's drawing, on both: "Today's drinks couldn't be read."** A
widget is glanced at; these are screens someone opened to act on, and a glyph with
the controls gone and no word reads as a broken app. The same key in the app and
watch catalogs, reviewed under 1.4.3.

Consequences:

- **Recovery is a store change or a relaunch.** Nothing here forces a new read.
  Re-creating the queries on foregrounding would, and is the reopen path below; it is
  not built because nothing observed heals without a write or a relaunch, and a
  forced read of a store that is still failing changes nothing on screen.
- **What the tier-3 pass showed**, on the iPhone 17 Pro simulator over its own
  store: with the store damaged, ＋ left the count at 2 and the timeline read
  `Today ＋ not saved — history unreadable: … Code=259` (ADR-0042's amendment); a
  drink logged through "Add specific" failed to save, the query fetched again, and
  Today drew the unavailable state — rendered in light, dark and
  `accessibility-extra-large`; with the bytes put back, it stayed unavailable
  through a background and a foreground, and a relaunch read the two drinks again
  with nothing added. On the Series 11 (46mm) simulator: ＋ played "Not saved" (the
  breadcrumb names Cocoa 259) and the counter turned unavailable — outlined tile,
  drop glyph, no discs, the sentence — and a relaunch over the restored store read
  and logged normally. Both stores were put back from copies taken before the test.
- **Found and not fixed — the write paths, which want their own change** *(all
  three closed by the third 2026-09-16 amendment below)*:
  - `DrinkRepository.saveOrThrow` inserts the drink *before* its two reads (the
    existing entry by id, and the day's markers), and both read through `try?`. On a
    failing store the markers read as none, nothing is deleted, the save fails, and
    the insert stays pending — so the next save that works writes a drink onto a day
    still marked no alcohol, the contradiction ADR-0011 forbids. An edit whose id read
    fails inserts a second row with the same id. The fix is this change's rule applied
    to writes: read first, throw on a failed read, insert only after.
  - `DrinkStore.save` swallows a failed save: the Health sample is already written,
    the log has no row, and the pending insert lands on the next save that works —
    the reader's intent arriving late, or a duplicate of the retry they made meanwhile.
  - The other `@Query` screens — Calendar, History, Trends — do not read `fetchError`.
    On the calendar that includes bulk fill: a failed first fetch shows recorded days
    as blank and offers them, and bulk fill seeds from the same empty query, so under
    the usual-drink seed it would queue a beer at beer's defaults.
- **Not verified:** any of this on hardware; a real I/O failure rather than a
  damaged file; VoiceOver over either state (the simulator tool's accessibility read
  was unavailable in this session); the watch counter on a 40/41/42mm case.

## Amendment, 2026-09-16 (third) — a write answers for its reads, and Health follows the log

The amendment above set the rule for reads — a failed read throws, and nothing is
inserted until the reads have answered — and listed the writes it did not reach.
**This applies the rule to them, and adds the half a read cannot give: a save that
fails leaves nothing behind.**

**What was measured first.** SwiftData posts `ModelContext.willSave` synchronously,
before any SQL runs, so a store overwritten from an observer of it fails the save
*after* the write's reads have answered — the one failure a damaged file could not
otherwise produce (a held SQLite write lock was tried first: Core Data's save waited
on it for minutes). Probed on macOS 26: the failed save left its insert in the
context, `ModelContext.rollback()` cleared it, and with the bytes put back the same
context saved and a fresh one read nothing extra. `DamageableStore.damageOnNextSave`
is that probe, for tier 2.

**Decision, in the repository.**

- **Every write reads first, through reads that throw, and changes nothing until they
  have answered.** `saveOrThrow` reads the entry by id and the day's markers before it
  inserts, applies or deletes — so a failing store no longer writes a drink onto a day
  still marked no alcohol, and an edit whose id read fails no longer inserts a second
  row with the same id. Removal (`deleteOrThrow`) and `unmarkAlcoholFreeOrThrow` read
  the same way.
- **Every write saves through one `commit()`, which rolls the context back when the
  save fails.** A thrown error now means nothing changed, rather than "not yet".
  Rollback discards every pending change in the context, not only the failed write's;
  that is safe because nothing leaves a change unsaved — the one place that did,
  `backfillHealthKit` holding sample ids across awaits, now saves each as Health answers.

**Decision, in `DrinkStore` — the question the amendment above left open.**

- **A save surfaces failure.** `save`, `adopt` and `delete` throw, having written
  nothing to the log or to Health, and record the failure on the Diagnostics timeline
  (`app save not written: …`).
- **Health waits for the store.** The order is now: read the entry; write the row,
  still pointing at whatever sample it already mirrors (none, for a new drink); then
  retire and write in Health; then record the new sample id on the row. Removal is the
  mirror image: the row goes, then its sample.

The argument is an asymmetry. A row with no sample is a state the app already
finishes on its own — every drink the widget and the watch log arrives that way, and
`backfillHealthKit` mirrors it. A sample with no row is not: Tallyist never imports its
own samples, so nothing in the app can see one, and Health's count is simply wrong for
good. Writing Health first made the second state reachable from any save that then
failed; writing the log first confines the failure to the first. **This is not
hypothetical:** the iPhone 17 Pro simulator's Health database holds a Tallyist sample at
20:19:23 on 2026-09-16 with no drink in the log — the time of the amendment above's own
damaged-store pass, whose "Add specific" save failed after its sample had been written.

- **The sample id is recorded by comparison** (`recordHealthSample(_:for:replacing:)`):
  only if the row still names the sample the writer last saw, and still holds the facts
  the sample was written from. `save` and `backfillHealthKit` both write a sample before
  stamping it, across an await, and a row the one wrote can be picked up by the other in
  that window; unguarded, the second stamp overwrote the first and left a sample
  mirroring nothing. A row edited in that window is the same failure with the facts
  instead of the id — and review found backfill held exactly that stale copy across its
  whole sweep, writing each sample from the drink as it was when the sweep began; it now
  reads each row at its turn. The comparison and the save run with no suspension between
  them, on the main actor. A writer whose comparison misses, or whose stamp fails to
  save, deletes the sample it just wrote.

**What the screens do with it.**

- **Today's ＋, "Record a standard drink", the repeat segment, and the day sheet's ＋:**
  the count does not move and the timeline says why — as for a failed read already.
  **−** on Today and the day sheet reads the day through `drinksOrThrow`: a day that
  cannot be read removes nothing, rather than reading as a day with nothing to remove.
- **The drink sheet** stays open over the reader's draft and shows **"Not saved"** —
  the watch's reviewed words for the same event — above the button, and posts the same
  words as a VoiceOver announcement (through `String(localized:)`: the announcement has
  no localized initializer, so a bare literal would never have been translated). A batch that failed partway closes and reports what
  landed, since pressing again would write the landed drinks twice (the rule
  `LogDrinkIntent.write` already states for Siri).
- **Undo** that fails offers the drink again for a fresh window, rather than dropping
  the one thing the reader asked back.
- **A removal that fails rebuilds the list it came from.** A destructive swipe action
  animates its row out before the removal runs; when the removal then writes nothing the
  data never changes, and nothing told the list to put the row back — rendered, History
  drew one of a day's two drinks under a header still counting two, and a later render
  hid the other one instead. `DeletionCoordinator.failedRemovals` counts those, and
  History's and Today's lists take it as their identity.
- **The watch's −** reads and removes through the throwing forms and says "Not saved",
  like every other write on the wrist; it used to acknowledge a removal whose save had
  failed.
- **Calendar, the year view, History and Trends read `fetchError`**, values first, and
  while either query has failed draw `UnreadableLogView` — the drop glyph and **"Your
  log couldn't be read."** — in place of their content, with nothing that writes or
  shares: no grid (so no drag and no bulk fill), no selection or Undo bar, no share
  button, no ＋ on History — and on the calendar an open day sheet or bulk sheet closes,
  since each shows the record the failed read no longer vouches for (an edit sheet
  stays: it shows the reader's own draft). Trends' Comparisons section and Today's session card read
  their own queries' errors and draw nothing. Recovery is Today's: the next fetch that
  works, on a store change or a relaunch.
- **The day sheet's timestamp** reads the day through `backfillTimestampOrThrow`: a
  failed read used to stamp a past day's drink at noon, before drinks the day already
  had, so − then removed one of those instead of the drink just logged.
- **Bulk fill** is ADR-0011's 2026-09-16 amendment (the second of that date); **the
  Health sweep** is ADR-0025's.

Consequences:

- **Two saves where there was one**, whenever a Health sample is written: the row, then
  its sample id. That is a second store transaction, and a second CloudKit export when
  the two do not coalesce. With Health not authorized nothing changes — no sample is
  written and there is no second save.
- **A phone-logged drink is unsampled for as long as Health takes to answer**, tens of
  milliseconds. Two things can see it in that window, and both need CloudKit to export
  the first save without the second: a second iPhone on the account, whose backfill
  would mirror it too (the watch and the widget already expose their drinks to that for
  longer), and the watch's −, which ADR-0043 allows on an unsampled row and which would
  leave the sample in Health.
- **An edit whose sample-id save fails** keeps the drink's new facts in the log, retracts
  the fresh sample, and leaves the row naming the retired one — Health lacks that drink
  until its next edit, and backfill does not see it because its id is not nil. The same
  holds if the app stops between the two saves of an undo. The failure needs the store to
  save and then fail within one Health round trip.
- **Rollback is context-wide.** A future change that holds a model mutation unsaved
  across an await brings back the loss `backfillHealthKit` had, and the `commit()` comment
  says so.
- **What tier 2 pins** (`FailedWriteTests`, on a real store file): a drink refused on a
  marked day it could not read; an edit that does not duplicate; a failed drink save and a
  failed marker save leaving nothing for a later save; a removal, a sample-id record, bulk
  fill and the day sheet's timestamp refusing a failing store; the comparison in
  `recordHealthSample`, over the id and over an edit; and the sweep's replay. The tests in the first suite go through
  calls the repository already had and were run against the old repository, where each
  failed on the expectation it exists for except the control, which passes on both.
  `DrinkStore` is app-target code no test tier reaches, so the Health order is
  argued here and exercised at tier 3, not pinned.
- **What the tier-3 pass showed**, on the iPhone 17 Pro and Series 11 (46mm) simulators
  over their own stores, damaged in place and restored from copies (and put back to the
  copies taken before the pass): "Add specific" pressed over the damaged store showed
  "Not saved" and kept the sheet, Today's ＋ left the count at 2, and neither reached
  Health — the timeline read `app save not written — entry unreadable: … Code=259` and
  `Today ＋ not saved — history unreadable`; Calendar, the year view, Trends and History,
  each opened for the first time over the damaged store, drew "Your log couldn't be
  read." with no grid, share button or ＋; with the bytes put back, one ＋ saved, History
  recovered on that store change, and the store held exactly the one new drink, whose
  row names the single Health sample written for it. Adoption over the damaged store
  showed "Not saved". A removal whose read failed and a removal whose *save* failed —
  the damage landed between them — each left the drink in the store and offered no
  Undo, and the second's Health sample was still there after; the second is what showed
  the swipe's stale list, and after the fix both rows stayed drawn. A removal on a healthy store followed by damage and Undo
  refused the save and offered the drink again. On the watch, − over the damaged store
  showed "Not saved" (frame-grabbed), the counter turned unavailable on the re-render,
  and the drink was still in the store after. Health's own database agreed throughout:
  a sample retired only after its row was removed, and none written for a save that
  failed.
- **Two harness notes.** A removal's Health write takes long enough that a tool driving
  the simulator cannot reliably land inside the 10-second Undo window; a background
  watcher that damaged the store on the removal's WAL write is what got there. And
  bytes put back under a live connection do not always make writes work again — reads
  did, but two saves failed with Cocoa 256 until the app was relaunched — so a restore
  is a relaunch, not a guarantee.
- **Verified on hardware (the owner, 2026-09-16):** the healthy path, which is the only
  one a working device can show, and the check the handoff asked for — logging, editing,
  removing, undoing and adopting an Apple Health drink with Health authorized, then the
  Health app read against the log: each drink held exactly one sample and a removed
  drink none. Phone and watch behaved as expected. That is this amendment's order — the
  row, then Health, then the sample id — holding on a real iPhone and watch across the
  five writes the pass made.
- **Not verified:** the Health sweep's withheld anchor and bulk fill at tier 3 (the first
  needs another app's samples, the second a drag the simulator tool did not attempt);
  the compare-and-set race between a save and a backfill, which needs both to straddle
  one Health round trip; any of the failure states on hardware, which only a real I/O
  failure produces; "Your log couldn't be read." in dark mode or at accessibility sizes
  (a system `ContentUnavailableView`); VoiceOver hearing "Not saved".

## Amendment, 2026-09-24 — the complication opens without mirroring (ADR-0055)

**This amendment is tied to ADR-0055, which the owner accepted on 2026-09-24** after
a test on their devices (its section "Measured on the owner's devices"). ADR-0055
takes the iCloud container, CloudKit and `aps-environment` off the watch
complication, so on each device the app is the one process that mirrors the store.
Three things in this record change with it.

**A correction to the 2026-09-15 amendment.** It said no bug was found in the sync path
and that "the causes are all outside the app". The first half stands. The second did not
survive the same day: the Phase 7 investigation (ADR-0041's 2026-09-15 amendment) found
one candidate inside the app — the complication opening a second
`NSPersistentCloudKitContainer` on the shared store on every timeline build, beside the
watch app's, the collision TN3164 describes. ADR-0055 removes it. It was never shown to
be the cause of the owner's evening and is not shown now: a simulator with no iCloud
account cannot produce the collision, and the owner's devices, on Xcode builds, recorded
no error 134410 in either store's CloudKit events during the test (ADR-0055's section
"Measured on the owner's devices"). If the out-of-step symptom recurs with ADR-0055 in
place, the in-app hypothesis is refuted and the outside causes are what remain.
`CloudKitSyncMonitor` still records and never acts.

**The complication now opens the store the way the widget does.** In a process with
no iCloud container, `make()`'s `.automatic` opens on the first rung without
mirroring — the first 2026-09-16 amendment's evidence, from the phone's widget. On a
throwaway Series 12 simulator with no iCloud account, on 2026-09-23, after the
change: the complication's process started no mirroring delegate (its log has no line
mentioning CloudKit), and a card ＋ write landed, with a history transaction naming
the complication's bundle, in a store carrying the mirroring container's metadata
tables. `storeMode` is unaffected, since only the apps' launches write it. The rule
that only the two apps start `CloudKitSyncMonitor` is unchanged, and on the watch the
app is now the only exporter, so its monitor sees every export the watch makes.

**The tier-4 item now covers the complication too.** The Consequences' unverified item —
a store once mirrored, opened without CloudKit — and the first paragraph of How to
reopen were written about the fallback rung. The same unknown now holds on both devices
in normal use: a process that does not mirror writing into a store its app actively
mirrors. On the phone the widget has done it since 1.0; on the watch the complication
does it from ADR-0055 on. TN3163 names a context save, or a remote-change notification
the running app observes, as what schedules an export; that the app exports such a write
is expected, but its timing is undocumented. On the watch it has now been seen: on the
owner's devices, on an Xcode build of ADR-0055 (CloudKit Development), the watch app
sent the complication's writes only once it was opened, one after 21 minutes 46 seconds
(ADR-0055's section "Measured on the owner's devices"). On the phone it is still unread.
ADR-0055's device check, on a TestFlight build, is the gate before 1.4 ships.

## Amendment, 2026-12-21 — a launch on memory asks for the store again, and leaves Health alone

A review of the whole repository found three faults in the session this record created,
the one that runs on memory because neither rung would open.

1. **It wrote to Health.** Each drink logged on memory got its sample. The row ended
   with the process and the sample did not: a drink in Health that no log holds, which is
   the state the third 2026-09-16 amendment put the log first to avoid. Backfill had the
   same reach.
2. **It moved the import anchor.** The Health sweep applied other apps' changes to memory
   and then committed the anchor (ADR-0014), so every drink, zero and deletion it took in
   was passed over for good, on a device whose store may have opened a minute later.
3. **It never asked again, and Today did not say.** The open ran once, in the app's
   `init`. A process that started while the store was out of reach (before the first unlock
   after a restart, or with the disk full) stayed on memory for the rest of its life. Today
   drew an ordinary empty day over it; only Settings, and the watch's strip, said that
   nothing was being saved.

**Decision.**

- **`StoreSession` holds the store a launch runs on, for the phone and the watch.** It
  opens the ladder at launch, falls back to memory, and records which. When the app next
  becomes active and is still on memory, it opens the ladder again.
- **What was logged on memory goes into the store before the app moves to it**, by the rules a
  tap's write keeps (`DrinkRepository.takeIn`). So a drink logged on memory clears a stored
  marker on its day, and a day marked on memory is refused if the store has drinks on it. It
  is one save. A store that opens and will not take it leaves the app on memory, where the
  rows still are, and holds none of them. Taken row by row, as this was first written, a
  drink could land, be removed on a screen that was still showing memory, and come back with
  the next try.
- **Memory is not mirrored to iCloud.** Its configuration named no CloudKit database, and that
  does not mean none: it means the app's own, for a store in memory as for one in a file. While
  memory ended with the process, that did no harm. Carried into the store, a drink logged on
  memory would have gone to iCloud from both, as two records with one entry's id, and so would
  one that memory had fetched and the store had not: counted twice on every device, for good.
  The configuration now says `.none`. A drink logged on memory reaches iCloud from the store once
  that opens, and otherwise ends with the process, as the warning on Today says.
- **While on memory the phone writes nothing to Health and takes nothing from it.**
  `DrinkStore` asks the container (`DrinkRepository.isInMemory`), not the breadcrumb, which
  any process in the App Group can write. Rows carried in arrive unsampled and backfill
  mirrors them, as it does a widget's.
- **The phone reads its settings again when the store opens.** They are read once, at launch, and
  before the first unlock they can be as unreadable as the store. Read as never set, they show
  onboarding to a reader with a log, and ＋ logs what it would for a new one.
- **Today says it**, above the counter: the watch's strip, in Settings' words, "Not saving —
  storage unavailable". ＋ stays, because what it logs is kept if the store opens while the
  app is still running.

Consequences:

- When the store opens, every screen is rebuilt on it, so an open sheet closes with its
  draft and the app is back on Today. It happens only on the activation that ends a launch on
  memory; on any other launch nothing changes identity.
- Settings' footnote still says "Restarting the app usually fixes this." That is true, and
  leaving the app and coming back now tries too, without losing what memory holds, which
  quitting it still does. Saying so would be new copy, and is the owner's call. *(Settled on
  2026-12-29: the note of that date below.)*
- A store that never opens is asked for on every activation. Each attempt costs one failed
  open and one line on the Diagnostics timeline.
- The memory the app has moved on from is kept until it quits. A `ModelContext` does not keep
  its container alive, and asking one whose container has gone for anything ends the process.
  A foreground sweep that was waiting its turn when the store opened holds nothing else.

**Verified.** Tier 2, ten tests: the launch, a retry that fails, the carry over (read back
from the file, spending's `recordedAt` included), drinks against markers across the two
stores, a store that opens and refuses the rows and then takes each once, the one save, the
memory kept, and three source scans: both apps ask again when they are opened, Today shows
the warning, and `DrinkStore`'s ways to Health ask first. Each of the last five fails with
its part taken out of a scratch copy. Tier 3 on throwaway simulators (iPhone 17 Pro
on iOS 27.2, Series 12 46mm on watchOS 27.2), the store file overwritten with noise and then
put back, in one process each time: on memory the strip shows and ＋ logs two; the phone came
back to a store still broken and stayed; with the file restored, the next activation held
three drinks, one stored and two carried, and the strip was gone. In light, dark and at the
largest text size.

A review of the change before it merged found the mirroring and the settings. That SwiftData
mirrors a store in memory was seen on macOS 27.3: the configuration as it was written resolves to
the iCloud container, CloudKit's rules for a model are applied, and mirroring sets itself up. Two
more source scans hold the two.

**Not verified:** a drink on memory reaching iCloud, which takes a signed app and an account; a
real failure to open on a device, before first unlock above all, and with it unreadable settings;
Health itself, which needs its permission sheet answered, so the guards rest on the source scan;
and the sweep and backfill that follow a recovery with Health allowed. *(Both Health items were
checked on a simulator the next day; the second 2026-12-22 amendment below.)*

## Amendment, 2026-12-22 — a rollback is finished by the store's next answer

The third 2026-09-16 amendment rolls a context back when its save fails, so that a thrown error
means nothing changed. On iOS 26 that is not true at once. Until the store has answered the
context something, a read goes on answering as if the write had landed: a drink that was not
saved is there, an edit reads as made, a removed row as gone. Measured on iOS 26.5 with the store
damaged from inside the save and then put back; on 27.2 the rollback is complete when it returns.

So a write that failed and was made again straight away met its own ghost. Eight kinds of write
did not land on 26.5: a removal, the counter's − (which said the day had no drinks), taking back a
no-alcohol day, a Health sample's id, a removed spending entry, and a drink, a zero and a deletion
from Health. A reader can tap again. The Health sweep loses something for good: offered its delta
again, it took the sample it had failed to save for one it had, and the anchor then passed it.
Tallyist 1.5 to 1.8 have this on iOS 26, for a delta whose first sample is the one that failed.

Nothing done to the context alone settles it: rolling back twice, `processPendingChanges`,
deleting the inserts first, reading the models again. Any answer from the store does, a count
included, and an answer that fails does not. So `DrinkRepository` has the store count a small
table after a failed save, for whatever reads the context next, and again before each of its own
reads, for a store that was not answering then either. It costs 0.015 ms on a log of 3,000 drinks.

`WritesMadeAgainTests` fails each write in the repository once and makes it again. They pass on 27
either way, so it is CI, on iOS 26, that holds this. It was found by running the integration suite on
26.5 as well as 27.2, which a change to a write now needs.

**What it does not reach:** a screen's own query, if the first thing the store answers once it is
back is that query. It can draw the ghost until its next read.

## Amendment, 2026-12-22 (later) — one Health sample for each drink, whoever writes it

Two devices on one account could each mirror the same drink. One logged on the watch reaches
the iPhone and the iPad with no sample; each app backfills it on its next foreground; and each
wrote a sample of its own, because the row that would have told it otherwise was still on its
way through iCloud. Health then held the drink twice, and nothing in Tallyist could see it.

**Every sample now carries its entry's id as Health's sync identifier, and the time it was
written as its version.** Apple's documentation: "If the new object has a greater sync version,
the system replaces the old object with the new one." Its 2020 talk on synchronizing Health data
says the identifier lets HealthKit "recognize a sample anywhere in the health ecosystem across
any of the user's devices", and that a version that has not increased is ignored. The version is
a time so that an edit always raises it with nothing new to store. *(Since ADR-0071 it also says
whether the sample only mirrors the drink or stands for a change to it: `HealthSampleVersion`.)*

**What HealthKit does with the pair**, asked of it directly on an iOS 27.2 simulator:

| Saved after a sample at version 2000 | What Health then holds |
|---|---|
| 3000, or any higher version | The new one alone; the old one can no longer be found under its own id |
| 1500 | Still the old one. **The save reports success all the same** |
| 2000 again | The new one, where the talk says it is ignored, so nothing here relies on it |
| 1999, once the old one has been deleted | The new one: a deleted version is not held against it |

So the sample id on a row can name a sample Health does not hold, and every lookup goes by the
entry's identifier as well as by that id. Three things follow in `DrinkStore`:

- An edit or a removal retires whatever stands for the entry (`HealthKitService.retireSample`),
  whether or not the row names a sample. *(Since ADR-0071 an edit writes its sample first, and
  what stood for the entry goes after.)*
- A sample can find its row naming another by the time Health answers, one that iCloud has brought
  from another device. If Health has that device's sample as well, the two share no identifier, so
  the other was written by 1.8 or earlier, and ours is taken back. If not, ours stays: it has
  replaced the other, or the other has yet to arrive.
- An edit whose sample id could not be saved leaves its sample in Health, where the next edit or
  removal finds it. The third 2026-09-16 amendment had Health lack that drink until its next
  edit. A new drink's sample still goes, since its row names none and backfill writes another.

This is not the reopen path the third 2026-09-16 amendment named for a drink doubled beside a
second iPhone, which was to write the row already naming its sample. That closes the window on
one device. This is for a second writer, once both run 1.9.

**What the app does in Health for one drink, it finishes before it starts on the next.** An edit
deletes the old sample, writes a new one and records its id, and other work can run at each step.
Two edits of one drink that overlapped undid each other: the first had deleted the old sample, so
the second found none of ours and wrote none (ADR-0016's amendment of this date), and the first
then took its own back, because the log had moved on. Health was left without the drink, and no
later edit put it back, as in 1.8 one would have. With HealthKit itself, on the simulator, 6 of 30
pairs of edits a few milliseconds apart ended so. A drink logged while the backfill ran could also
leave its row naming the sample Health had just replaced, which 1.8 on another device takes for one
that is gone, and writes another.

So a save, a removal and each backfilled drink take turns (`Turns`, `HealthKitService.turns`). The
log does not wait for them: each is in the store before Health is asked anything. At its turn each
goes by what the row says then, and leaves a drink that has been edited again or removed to the
turn that change has asked for. *(Since ADR-0071 it mirrors one edited meanwhile again at once.
The edit can be another device's, for which no turn is coming, and Health was left without the
drink.)* Samples Health has deleted are remembered while the app runs,
because an edit written to the log meanwhile still names the old one, and deleting it again finds
nothing.

**Costs.**

- A sample written by 1.8 or earlier has no identifier. It is still found by the id its row
  names, and the first edit replaces it with one that has. Two that an earlier version already
  left for one drink stay two.
- Neither Apple page names iCloud, and two devices sharing Health were not available to test. If
  Health did not match identifiers across devices, two samples would stand, as before.
- A device still on 1.8 writes no identifier. It and this one can each mirror a drink and leave
  two, as two devices always could.
- If the app dies between retiring an edit's old sample and writing its new one, Health lacks
  that drink from then on: the next edit finds no sample of ours and writes none (ADR-0016's
  amendment of this date). Before, the next edit wrote one. *(No longer, since ADR-0071: the new
  one is in first.)*
- A call Health never answered would hold up every later one until the app is started again. The
  backfill then mirrors the new drinks; an edit that was waiting leaves Health with the drink as it
  was *(until the next foreground, since ADR-0071)*. No drink waits to reach the log, though ＋ and − on one screen wait for one another, as they
  did.

**One sweep at a time, whatever becomes of the views.** The recovery above rebuilds every screen,
and for a moment there were two Todays, each with its own chain of foreground sweeps, so both
backfilled the drinks just carried in. The identifiers made that harmless, which is how it was
noticed: the rows named the samples Health had replaced. The chain now belongs to
`HealthKitService`, of which there is one.

**Verified** on a throwaway iPhone 17 Pro (iOS 27.2) with the app's own code against HealthKit,
Health's permission answered in the simulator's database. One sample stood at each step of: a
drink saved, edited, removed and undone; one written by 1.8, edited and removed; and a drink that
another device had already mirrored, with its clock behind this one's and ahead of it. The launch
on memory was run with Health allowed, on this code and on 1.8's. On memory 1.8 left two samples
no log holds and passed over a drink another app had recorded, for good. This code wrote none,
and once the store was back it mirrored both drinks and took the other app's in.

The turns were tried two ways. `DrinkStore` over a stand-in Health that keeps to the table above:
every pair and every triple of a save, an edit, a removal, a removal and its Undo, and the backfill
of one drink, 480 combinations and 48,000 random orderings, ended with one sample saying what the
log says and the row naming it. Before the turns, 160 of the combinations could end otherwise. And
on HealthKit itself, on that simulator: 120 overlaps of four kinds, none wrong, where before 6 of
the 30 double edits lost the drink and 15 of the 60 with the backfill left the row naming a
replaced sample. A 1.8 device's sample id arriving while ours was on its way left one sample, where
it had left two.

`Turns` is tier 1. The metadata, the lookup and the turns are held by source scans
(`HealthMirrorSourceTests`), since no test compiles the service or `DrinkStore`. **Not verified:**
two real devices, and a phone.

## Note, 2026-12-29 — Settings says that Health gets nothing, and how to keep the drinks

The 2026-12-21 amendment stopped the phone writing to Health while it runs on memory. Settings went
on building its Apple Health line from the permission alone, so with Health allowed it still showed
a tick, "Saving to Health" and "Your drinks are saved to Health as alcoholic beverages…", beside an
iCloud line that said nothing was being saved. In that state it now says "Not saving to Health",
with a refused permission's dashed circle, over "Nothing is saved to Health until the app can store
it." It asks the container (`DrinkRepository.isInMemory`), as Today does.

With any other answer from Health, its note told the reader that the log is kept in the app, which
is not so on memory either. There that sentence is left out: refused and never asked keep the rest
of their notes, and with Health not on the device there is no note.

The owner settled the words, the note with Health allowed in a sentence of their own, and with them
what that amendment left open. The iCloud note reads "The app couldn't open its storage, so drinks
you log aren't saved yet. Leave the app and come back to try again. If you quit it instead, they're
lost."

**Verified.** Tier 2, two source scans in `StoreSessionTests`, since no test reaches the view: they
fail on the code as it was and on nine faults planted in a scratch copy, a case for memory standing
after the plain one among them. The whole suite passes on iOS 26.5 and 27.2. Tier 3 on throwaway
iPhone 17 Pro simulators on both, the store file overwritten with noise: the lines above for every
answer from Health, "not on the device" through a scratch copy that says so, since every iPhone has
it. The rest is 27.2's. For the other three answers the old lines were seen first, and with the store
fine nothing changed. With Health allowed or refused the new lines were seen in dark mode and at the
largest text too. The iCloud note's two promises hold: a drink logged on memory was in the store once
the file was put right and the app left and opened again, in one process, and Settings said "Saving
to Health"; with the app quit instead, it was gone. The Health note's "until" holds too: Health had
nothing of such a drink while the app was on memory, and had it two seconds after the app came back.

**Not verified:** a real failure to open on a device, and VoiceOver over the new lines.

**Left as it was:** the iCloud line still asks `Diagnostics.storeMode`, not the container.

## Note, 2026-12-31 — Settings asks the log, and can ask for the store

**"Try again".** The redesigned Settings (ADR-0072) has this button under "Not saving — storage
unavailable". It does what coming back to the app does (the 2026-12-21 amendment): it asks for the
store and, where that opens, carries in what was logged meanwhile, reads the settings again and
rebuilds every screen on it, which leaves the reader on Today. The store and the settings read
beside it moved out of the app's own body into `AppSession`. The button and coming back to the app
both call its `reopenStoreIfNeeded`, which answers whether the app is on the store. When a press
does not help, nothing on the page would move, so the note under the status says "still", the phone
gives its error haptic, and VoiceOver hears the status again.

It is not the retry the 2026-09-15 amendment refused. That one would have hurried iCloud's
transfers, which are the system's to schedule. This asks for the app's own file, and is drawn only
while there is none.

**The iCloud line asks the log too**, which the note above had left. The card that holds both
statuses asks the container once (`DrinkRepository.isInMemory`) and tells each. With that
`Diagnostics.isStoreInMemory` and `Diagnostics.hasEverSynced`, which only the old line read, are
gone. This record, the watch's plan and its design still name the first, but the watch's counter
has long been told by its app instead. `storeMode` is still recorded, for Settings' Diagnostics.

**And it keeps up.** The old line said what the account check and the last sync had recorded when it
was drawn, and nothing drew it again when either changed. It follows both now, and the account is
asked about when the page comes up and when the app comes back to it, not only by Today's sweep.

**Verified.** Tier 2, source scans in `SettingsPageTests` and `StoreSessionTests`, which fail on
the faults planted in a scratch copy. Tier 3 on throwaway iPhone 17 Pro simulators on iOS 26.5 and
27.2, the store file overwritten with noise: a press that fails changes the note and keeps the
button; with the file put right, a press lands on Today, and the drink logged on memory is in the
store.

**Not verified:** a real failure to open on a device, and the haptic and the announcement.

## How to reopen

If Tier 4 testing shows the no-CloudKit rung corrupts or silently drops writes on a
previously-mirrored store, the fallback should fail closed instead — surface the
failure and keep the app read-only — rather than write into a store it cannot write
to. That would be a stronger reason to revisit than any argument from first
principles here.

On the 2026-09-15 amendment: if a TestFlight build — which mirrors to CloudKit
Production over real APNs, rather than the Development database and the sandbox
an Xcode install gets — shows stalls that a device setting does not explain,
the record this amendment adds is the evidence to reopen with, and the first
thing to weigh is whether the app should say anything more specific than that
nothing has moved. It should not gain a retry: that was refused above and the
refusal does not depend on what the record shows.

On the second 2026-09-16 amendment: if a reader reports Today or the watch counter
stuck on "Today's drinks couldn't be read." after the store has recovered — the log
reads fine after a relaunch — the fix is a new read on foregrounding, by re-creating
the screen's queries, not a write made to provoke one. And if a store ever reads as
empty with no error on a device that had a log, the truncated-file case above is the
first thing to check; no screen can distinguish it, so the evidence is the file.

On the third 2026-09-16 amendment: if the window in which a phone-logged drink is
unsampled shows up in the field — a drink doubled in Health beside a second iPhone on the
account, or a Tallyist sample left behind by a watch − — the change to weigh is to name
the sample before saving it: an `HKQuantitySample` carries its UUID from creation, so the
row can be written already pointing at it, the sample saved after, and the id cleared if
Health refuses. That is one store save in the common case, at the price of a row that
briefly names a sample Health does not yet hold. Writing Health before the log again is
not the answer; the asymmetry above is why.

On the 2026-09-24 amendment: if ADR-0055's device check shows a drink the complication
wrote that none of its three triggers exports promptly, the choices are in ADR-0055's
How to reopen, each its own decision. `CloudKitSyncMonitor` stays a recorder under any
of them; its rule that it never retries, forces or schedules a transfer is not what they
change.
