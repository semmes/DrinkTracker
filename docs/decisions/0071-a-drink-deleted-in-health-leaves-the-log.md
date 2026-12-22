# 0071 — A drink deleted in Health leaves the log

**Status:** accepted · **Date:** 2026-12-22 · **Amends:** ADR-0014 (a sample of Tallyist's
own deleted in Health) and ADR-0016 (an adopted drink whose sample is deleted) · **Relates
to:** ADR-0004 (Health follows the log), ADR-0025 (zeros), ADR-0043, PRD invariant 6

## Context

ADR-0014 made the log the source of truth for the app's own records: "A Tallyist-written
sample deleted in the Health app does *not* delete the log entry". ADR-0016 kept the same rule
for a drink the reader had described. Told on 2026-12-22 what fixing item 11 of the review
would mean for such a drink, the owner asked for the other thing: "can you remove it from the
app if you delete it form the Health App that way there's a round trip sync? I want to make
sure Tallyist is always reflecting my health app."

**Health says that a sample is gone. It does not say who deleted it.** The app's own edit was
reported in the same way, since it deleted the old sample and wrote another. So was one device's
sample replaced by another's. And a drink wrongly taken out of the log is lost on every device,
because iCloud carries the removal.

## Decision

**A drink somebody deletes in Health leaves the log the next time Tallyist comes to the front.**
All of these have to hold (`HealthDeletions`, `DrinkStore.followDeletions`):

1. Health reports deleted the sample the drink's row names.
2. Asked, Health holds the drink under no other: not under the drink's id, and not as one
   drink's worth at the same moment that nothing else in the log names, which is what another
   app that writes its record again leaves, or a device on 1.8.
3. Two seconds later it says the same. Another device's edit can arrive as a deletion first.
4. Health has every change the log has made to the drink. If it is still behind with one, the
   drink stays and Health is given it as it now is, even where the deletion came after the change.
5. No device still on 1.8 has written a sample that the log has not heard of. It says nothing of
   which drink it is for, and may be one of these with its time corrected. They wait six seconds
   for iCloud, and then stay.
6. Tallyist may write to Health, and its store is open.
7. Health has not been cleared (below).

It covers the reader's own drinks and those they described from an import. A drink that only
counts another app's sample, and a day that app recorded as zero, already followed (ADR-0014,
ADR-0025).

**A drink that Health holds under another sample stays, and its row may be told which.** It is,
when two devices had each mirrored it or another app wrote its record again. Otherwise the
deletion of that one would pass the log by. It is not, when the other sample was written for an
edit: iCloud is bringing the row that the edit made, and one written here first would go out as
the newer word and take the drink back to what it was, on every device. The sample says which by
its version (`HealthSampleVersion`): even where it only mirrors a drink as the log had it, odd
where somebody had changed the drink or put it back. One from 1.8 says nothing, and counts as an
edit's if it came since the last look.

**What nobody asked for lets iCloud go first** (`CloudArrival`, `ForegroundWait`). A row goes to
iCloud whole, so one written on a device that has not heard of an edit takes the edit back. An iPad
opened after a drink was edited on the iPhone did that by giving its own old row a sample, and 1.8
does it too. So what a foreground writes by itself waits until an import from iCloud has ended well
since the app came to the front: a sample for a drink from the watch or a widget, a change Health is
still owed, and the name of another sample. It waits fifteen seconds at most, and not at all where
there is known to be no iCloud account. A tap never waits. Nor does a drink on its way out of the
log, which is a removal wherever it is written.

When Core Data asks iCloud is the system's to decide. It does at launch, when a push says that there
is something, and by itself one second after the app comes to the front. So a few seconds do as a
rule, and the fifteen are for a slow connection.

Leaving the app does not end the wait, since iCloud has said no more by then: the app asks iOS for
the time to finish, about half a minute (`BackgroundTime`). Once that is up and iOS is about to
suspend it, nothing is written until the app is in front again. A sweep that was under way goes on
when the app next runs. That can be hours later, before the app is told that it is in front, or with
only a push to run it, and those hours were no wait for iCloud. What it leaves, the next sweep does.
So it does where the app comes back to the front before the wait is over.

**Each foreground hears first what Health has to tell**, and then gives Health what the log has for
it (`DrinkStore.sweep`). So a drink deleted there, or logged in another app, does not stand behind
one from the watch that waits for its sample.

**On iOS 27 the reader can let Tallyist read only from a day on** (Limited Access). Health then
reports that another app's older record went, and not that it was written again. So a drink from
before that day goes only if the sample was Tallyist's own, which Health remembers of a deleted one.

**An edit now writes its new sample before the old one goes.** Before, there was a moment, and
for an app stopped in it for good, when Health was without a drink it had held. Now there is none,
so "gone" can only be somebody's doing. A sample with an identifier is replaced by Health itself.
One from 1.8 has none and is deleted after. If Health will not take the new one, the old one stands.

**What Health has not taken is written down, and done later** (`HealthKitService.owed`,
`DrinkStore.settleWithHealth`). Health can refuse, with its access off or the phone locked, and the
app can be stopped before it asks. A removal then left the drink in Health for good, and an edit
left it as it was. Each change is noted when the log makes it and struck out once Health has it.
Otherwise it is done at the next foreground, by what the log says then. A new drink needs no note:
its row names no sample, and the backfill gives it one. Nor has a drink without a sample one when it
is changed while Tallyist may not write to Health, where there is nothing yet to change. The sample
it gets later says that it only mirrors the drink.

A removal is looked at again for 30 days, and a drink that left because it was deleted in Health
for 23. Another device can have written a sample for it before iCloud told it. One that only mirrors
the drink goes whenever it came, since nobody puts a drink back with one. An edit's or an Undo's,
written since the removal, is left alone for a week: the drink may have been put back on the device
that wrote it, and iCloud has that long to bring the row. An edit of a drink that Health does not
show is kept for the 30 days too: on a new device, the sample it is to replace may be on its way.

**Clearing Tallyist out of Health does not empty the log, beyond three days of it.** Drinks from
more than 14 days gone at once are taken for a clearing, and so are drinks from more than 3 when
Health then holds nothing of Tallyist's but what was written since. The log stays as it is. Health
has a "Delete All" for this, and somebody who takes their drinks out of Health has not said that
they want them out of Tallyist, where it could not be undone. It counts days because the Health
app lists days, and one swipe there deletes all of a day's drinks. The numbers are a judgment:
nobody swipes away more than two weeks one day at a time, and a log of three days may have had
each deleted.

## Consequences

- PRD invariant 6 holds. Logging waits for nothing in Health, and the log is still written first.
- The drink goes about two seconds after the app opens or comes back. Where the same look also has
  something to write, the name of another device's sample for one of the drinks or a change that
  Health had not taken, it waits for iCloud with that, and so does what other apps logged since the
  last look. There is no Undo: it was not deleted here.
- A drink from the watch or a widget reaches Health up to fifteen seconds after the app is opened,
  where before it did so at once. As a rule an import ends sooner. The app may be left meanwhile.
- **Not followed**, and in each case the log has a drink that Health does not:
  - what was deleted before 1.9 first looks, except on a phone set up from a backup of one that
    had looked. It starts again from the beginning, and is told of old deletions too;
  - what was already deleted when Tallyist looks with its writing off, unless it may read nothing
    either, when Health holds the report back;
  - with reading off, another app's own deletions, which Health does not report. With reading
    limited, what another app deletes from before the limit, and samples that old from 1.8, which
    do not say whose they were;
  - a sample of two that two devices wrote for one drink, deleted before the two had each heard of
    the other's. The row can name the one that this Health never held;
  - an edit's sample, deleted on another device before iCloud brought it the edit. The drink goes
    when the device it was edited on is opened;
  - a sample deleted within the milliseconds between Health's taking it and the log's noting it,
    where Tallyist looked at Health just then;
  - what Health has forgotten. It keeps these reports only for a time (Apple: "Deleted objects are
    temporary; the system may remove them from the HealthKit store at any time to free up space.").
- **A drink can go that should not have**, where:
  - a device still on 1.8 edits it, and its deletion and its new sample reach this Health more
    than a look apart;
  - one device edits it at the moment another removes it and undoes that;
  - one device looks between a removal and its Undo on another, is not opened again for more than a
    week, and iCloud is then later than the wait;
  - another app writes its record again at another time or as another count, or after the reader
    had corrected the time here. The drink comes back as a plain import, without what the reader
    had said about it. An app that takes its data out of Health takes the drinks described from
    it, up to the 14 days;
  - Health is cleared a part at a time, and Tallyist opened between the parts.
- **An edit can still be taken back** by another device that has something to write for the same
  drink, most often the sample that a drink from the watch is waiting for, and is opened before
  iCloud has told it of the edit. That now takes iCloud longer than the fifteen seconds, or no
  connection. Before, being opened was enough.
- **One device's Health can still lack another's changes.** Where Tallyist may not write to Health
  on an iPad, what the reader removes or edits there leaves the iPhone's Health as it was. Nothing
  on the iPhone looks for it. That is as it was before.
- A drink described from an import that the limit hides keeps naming the record that is gone. A
  device set up later takes the new record in beside it.
- What the app keeps for this is in the App Group's defaults: a drink's random identifier and its
  sample's, when it was changed or removed, and which of the two. Nothing else about the drink. It
  goes once Health has the change, and after a removal with the month. With access off it does
  neither, and stays until access is back.
- An import nobody has described still goes when its app writes it again out of Tallyist's sight, as
  it did in 1.8.

## Verification

- Tier 1 (`HealthDeletionsTests`, `HealthSampleVersionTests`, `HealthSampleRetirementTests`,
  `ForegroundWaitTests`, `TurnsTests`) and tier 2 (`HealthDeletionTests`, `WritesMadeAgainTests`).
  `DrinkStore` and the service are held by source scans (`HealthMirrorSourceTests`), since no test
  compiles them.
- The app's own `DrinkStore` over a stand-in Health and a stand-in iCloud, with edits, removals,
  Undo, deletions in Health and foregrounds landing inside one another:
  - **One device,** 24,000 random runs, among them drinks from 1.8, the app stopped partway, Health
    refusing one call in six, and access turned off and on. In half of them the wait lasted, and
    taps, deletions and further sweeps landed in it. No drink was lost, and Health and the log
    agreed at the end of each, but for what was first looked at with access off, and for one drink
    whose sample was deleted in the instant between Health's taking it and the log's noting it.
  - **Two devices on 1.9 that take turns,** with iCloud reaching the one that is opened before its
    wait is over: 12,000 runs with drinks waiting for their sample on both, Health slower than
    iCloud, or Health refusing an edit in four. None lost a drink or an edit, and Health agreed with
    both logs. With iCloud always later than the wait, 516 of 12,000 ended with an edit taken back,
    or with Health as it was before the edit. None lost a drink. In 8,000 more, where no drink was
    waiting on the device that was opened, nothing went wrong however late iCloud was.
  - **Two that act at the same moment,** 12,000 runs of four drinks: two drinks were lost, each
    removed and put back on one device while the other edited it. Two edits of one drink at the same
    moment can leave Health with one and the log with the other, as before this change: about 1,330
    drinks of 24,000 with iCloud late, and about 340 with it in time. In 22 the two logs themselves
    did not agree at the end.
  - **With a device on 1.8,** a drink stood twice in Health in 250 of 4,000 runs (ADR-0004's costs).
  - **A device that is opened, left, suspended anywhere and run by a push,** with the app's own wait
    on a clock that skips the hours: 800 random runs of up to four visits each, while another edits,
    removes and mirrors. With iCloud answering within fourteen seconds of the app coming to the
    front, none lost a drink or an edit, and nothing was left undone after a longer visit.
- More than ninety set orders of events, many of them found by independent reviews of the first four
  versions. The first had not recognised a clearing once Tallyist had written anything since, undid
  an edit when the other device was opened before iCloud reached it, and lost a drink whose Undo
  reached the other device halfway. The second still let a device that was only opened take back the
  edit of a drink waiting for its sample there. The third stopped waiting for iCloud when the app
  was left, and when an import failed; it took a sample that came while it waited for an old one;
  and it lost the note of the second of two quick edits. The fourth took the time that the app was
  suspended for a wait. Taking out each part of the decision in turn made one of the runs or orders
  end wrong, or end later.
- HealthKit itself, on iOS 26.5 and 27.2 simulators: drinks saved, edited, removed and undone
  stayed; deleted ones left, those from 1.8 included; one edited between the two looks stayed. So
  did what another device would have sent, written here under the app's own name: a second sample
  for a drink, an edit's, one that came after a removal, and 1.8's corrected time. Another app's
  drink that the reader had described left when that app deleted it and stayed when it was written
  again. An edit and a removal made with access off reached Health once it was on. Clearings left
  the log alone, one with a drink logged after it included. Asking about a hundred drinks took
  about 20 ms with 4,000 samples in Health.
- With Limited Access chosen in Settings on 27.2: Tallyist's own samples showed whatever their age.
  Another app's older ones did not, and choosing it reported none of them deleted. When that app
  wrote its records again, two drinks described from them stayed, where they had left before the
  rule for it. The reader's own from before the limit left when deleted, and so did a described one
  from after it.
- In the Health app on 27.2, by hand, under Browse → Other Data → Alcohol Consumption → Show All
  Data, with 3,000 drinks in the log: a day swiped away took its two drinks out of Tallyist when it
  opened, and so did "Delete All" on one day's page. "Delete All" on the whole list left the other
  2,996 in the log.
- The wait, on both simulators, with the app told that it had an iCloud account and iCloud never
  coming: a drink waiting for its sample got it about fifteen seconds after the app came to the
  front, whether the app was kept there or left after two or three. Had the app not asked iOS for
  the time, it was suspended first, and wrote when it was next opened. Its process stopped for
  twenty seconds in the middle of the wait, as iOS stops one it suspends, it wrote nothing until it
  was next opened, and then waited again. The same went for one left for longer than iOS gives, with
  the wait made forty seconds for that: iOS said so after 28 seconds on 26.5 and 30 on 27.2, and
  nothing was written after. One drink logged in the app meanwhile got its sample at
  once. Another, deleted in Health while the app was away and still waiting, left the log about
  three seconds after the app came back. A row that another context, or another connection to the
  store, had just changed was read as it then was, so what is written after the wait is written over
  what iCloud brought.
- A place in Health's history from another device's backup, on both systems: Health recognised it as
  not its own and started from the beginning, old deletions included.
- **Not verified:** two real devices on one iCloud account, and a phone. How iCloud settles a row
  that two devices changed, and in what pieces and order Health brings another device's changes,
  were assumed: the later row stands whole, a removal over any change, and Health's in the order
  made. That Core Data acts one second after the app comes to the front was timed in iOS 26.5's and
  27.2's own, and that what it does then is to ask iCloud was read there, since the simulators had
  no account. Apple's TN3163 and TN3164 name the launch and the push.

## How to reopen

- A reader loses a drink they did not delete. The Diagnostics timeline says when ("removed 1
  deleted in Health"). The first change to weigh is a longer wait between the looks, and then
  asking the reader before anything goes.
- A reader clears Health and expects Tallyist to follow. The change is to ask, not to follow
  unasked.
- An edit made on one device is taken back by another. The first things to read are how long iCloud
  took there ("Last synced" in Settings, Diagnostics) and `ForegroundWait.limit`. Asking Health
  first, and writing nothing over a newer sample that stands for an edit, would cover iCloud being
  late where Health is not.
- Readers expect it at once, with both apps open. HealthKit can wake the app for changes
  (`HKObserverQuery`), and the same rule would run then.
