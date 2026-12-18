# 0013 — The day sheet's counter is the day's log

**Status:** accepted · **Date:** 2026-08 · **Relates to:** ADR-0009 (count-first
logging), ADR-0003 (separate entries), ADR-0011 (bulk fill untouched)

## Context

ADR-0009's revision made Today's counter *the* log: ± acts on the data directly,
no confirm step, undo bar on minus. The calendar's day sheet still ran the older
batch model — a counter meaning "how many to add", floored at one on a day with
entries, applied by an "Add N more" button. The asymmetry had a user-visible
consequence, reported as a feature request before the App Review resubmission: a
drink logged in error on a past day could not be subtracted where it was seen.
Removal meant finding the row and swiping, a different gesture than the one that
created the mistake.

The request was explicit: plus and minus should work the same on every day,
current or past.

## Decision

**The day sheet's counter shows the day's actual count, and ± acts on the log
directly** — the same contract as Today, one surface later:

- **Plus** logs one seeded drink dated that day the moment it is tapped. Seeding
  is unchanged: `DrinkDraft.quickCount`, the shared rule. The timestamp is
  `TrendSummary.backfillTimestamp` — `now` when the day is today (Today's own
  contract, and a noon stamp on today could sit in the future, which HealthKit
  rejects); otherwise noon or one second after the day's latest entry, whichever
  is later, clamped to the day. Landing *after* the day's existing entries is
  load-bearing: it makes the just-added drink the day's most recent, so a plus
  followed by a minus removes the drink the plus created — never a real evening
  entry — and repeated taps get strictly increasing stamps (ADR-0003's
  determinism, preserved one tap at a time). The counter keeps one tap of
  headroom past the count (`max(12, count + 1)`), so twelve is a soft floor
  rather than a cap that strands the thirteenth drink.
- **Minus** removes the day's most recent entry through the same path as a
  swipe-delete: HealthKit sample retired, undo bar shown. The pick is
  `TrendSummary.mostRecentDrink(on:in:calendar:)` — domain code, tested — and
  matches the top row of the sheet's own newest-first list, so the tap removes
  what the user sees.
- **The "Log N / Add N more" button is gone.** With a live counter there is no
  batch to confirm. "Done" closes the sheet; nothing else needs saying.
- **Zero stays an explicit statement.** An empty day shows "Record no alcohol"
  below the counter; minus-to-zero does not auto-mark, the same deliberate rule
  as Today (ADR-0009). Recording or clearing the marker no longer dismisses the
  sheet — the sheet reflects the state it changed.
- **Undo outlives the sheet.** The `DeletionCoordinator` is owned by the
  calendar and passed in, so the bar renders inside the sheet while it is up
  (gated to the sheet's own day, so another day's removal never reads as a
  failed undo here) and on the calendar after it closes. The window ends early
  if the user pops back to Today — the coordinator is calendar-scoped, and
  Today's own coordinator knows nothing of it; a cross-surface undo is a
  deliberate non-goal for now.
- **± operations are serialized.** Each counter mutation queues behind the
  previous one and resolves its target from the repository at execution time,
  not from the tap-time query snapshot. Store writes await HealthKit round
  trips before committing, so tap-time resolution would let two quick minus
  taps pick the same victim (one removal for two taps) or let a minus race a
  pending plus onto the wrong drink. Serialized, two minus taps remove two
  drinks, and a minus behind a plus removes the drink that plus created.

## Consequences

- One counter contract everywhere a count is said. The user-facing asymmetry —
  add-anywhere, subtract-only-today — is gone.
- `DayLogSheet` lost its only local state; the count is always the query's
  truth, so the sheet cannot drift from the list it sits over.
- The bulk-fill path is untouched: it still writes only to blank days
  (ADR-0011), and its sheet keeps the batch counter, where a batch is the point.
- History's swipe actions are unchanged — this adds a path, it doesn't move one.
- The queued-ops pattern has since been carried back to `TodayView`, the
  follow-up this note originally recorded as queued: Today's ± now serializes
  through the same chained task, minus resolves its victim from the repository
  inside the op rather than from the tap-time query snapshot, and Today's
  stepper keeps the same one-tap headroom (`max(12, count + 1)`) instead of
  capping at the count — which had disabled plus for good once a day reached
  twelve entries.

## How to reopen

If backfill turns out to need the batch confirm (someone reconstructing a heavy
week may want to state "8" once rather than tap eight times), the counter can
regain a staged mode without touching the domain — `quickCount` still accepts
any count. The evidence to watch is calendar sessions with many consecutive
plus taps on one day.

---

## Amendment (2026-09-06, ADR-0034) — Today's list order, and its reversal

Home v2 shipped Today's list **ascending**, following the design bundle, on the
argument that a screen read while the evening is still happening should read
forward like a tab.

**The owner reversed it the same day, and they were right.** Reviewing it in
use: *"I logged a drink at 6:25PM it should appear at the top, and older drinks
logged at 6:05pm would appear at the bottom."*

The argument for ascending was about the list as a *record* of an evening. But
Today's list is not read that way. The row that matters is the one just
written — it is what the user looks for after tapping ＋, what − takes back,
and the one most likely to need correcting. Ascending puts it at the far end of
a list that grows all evening, and pushes it further away with every tap. That
is the wrong end.

So Today matches History and the day sheet after all, and this record's
original reasoning — "so the tap removes what the user sees" — turns out to
cover all three surfaces rather than needing an exception. The recency tint
still marks the row ＋ just wrote; on a newest-first list that is the top one.

**The lesson worth keeping:** the design bundle drew ascending, and building it
faithfully was the right call, but "faithful to the drawing" is not the same as
"right in the hand" — and a list's direction is exactly the kind of thing that
only declares itself once you are tapping ＋ repeatedly on a real screen.

## Amendment (2026-12-17) — the sheet's rows swipe

This record made the day sheet Today for another day, but its rows were never
Today's: a drink there could be removed only by minus, which takes the newest, or
through its own sheet. The owner asked first for the sheet's spending rows to
swipe, since an entry opened from Today's "Spent today" could be removed only
through its own sheet (#221). Then, asked whether its drink rows should follow,
they answered *"Yes, add it"* (#222).

**The app's own drinks in the day sheet now take Today's swipes, in Today's
words:**
- Trailing "Remove" (destructive, the trash, a full swipe removes).
- Leading "Edit" (the pencil), or "Add details" for a drink with no type
  (ADR-0016, ADR-0023). It opens what the row's tap opens.

The removal is the presenter's: Today and the calendar each pass `removeDrink`,
which removes that drink through `DeletionCoordinator` behind their counter's
chain, as the sheet's minus is. So the Undo is the bar this record gave the sheet,
then the presenter's once it closes. A removal that writes nothing rebuilds the
rows (`failedRemovals`) and says why on the timeline.

**A Health import never swipes,** for the reason it has no tap here: removing one
would reach `health.deleteSample` on another app's sample (ADR-0014). The sheet
offers no adoption, which Today does; that is unchanged.

**Platform limits.** The rows swipe because the sheet's scroll view is marked as
their container, iOS 27's `swipeActionsContainer()` (`RowSwipes`). On iOS 26, or
in a build made without the Xcode 27 SDK, they do not swipe; the rows then offer
VoiceOver the same actions themselves, and on iOS 27 the swipes provide them, so
VoiceOver never lists one twice.

**Verified on throwaway iPhone 17 Pro simulators** (iOS 27.2 and 26.5), over a day
holding a beer, an untyped standard drink and an adoptable Health import:
- From Today's "Spent today": the beer removed by a swipe and a tap, and by a full
  swipe. "Removed beer · Undo" appeared in the sheet, and on Today after it closed;
  each Undo put the beer back.
- "Add details" on the standard drink opened its sheet, and "Edit" showed on the
  beer.
- The calendar's sheet removed the standard drink and undid it the same way.
- The import did not swipe.
- With the store zeroed in place, a swipe kept the beer, offered no Undo and wrote
  "app removal not written: … Code=259".
- VoiceOver's actions were read off a probe copy:
  - iOS 27.2 gave "Edit, Remove" and "Add details, Remove" from the swipes, as
    Today's rows have.
  - iOS 26.5 gave the same from the row itself.
  - Invoking "Remove" removed the drink and offered Undo on both.
- At rest:
  - Today is pixel-identical to #221's build.
  - So is the sheet, but for its glass controls and the beer's glyph, which is drawn
    one device pixel higher with the row's swipes, the same on every launch.

**How to reopen:** adoption from the day sheet (a leading "Add details" on an
adoptable import, as Today offers) would need the presenters to show the adoption
sheet. A swipe on iOS 26 would need the sheet to become a `List`, which would change
its drinks' layout.
