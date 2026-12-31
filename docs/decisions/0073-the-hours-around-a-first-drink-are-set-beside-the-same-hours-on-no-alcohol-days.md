# 0073 — The hours around a first drink are set beside the same hours on no-alcohol days

**Status:** accepted; the arithmetic and the read are built, and nothing is on screen yet · **Date:** 2026-12-31 ·
**Relates to:** ADR-0048 (the 6 AM day, the two columns and the floor), ADR-0050 (the app pairs, it
does not conclude), ADR-0051 (how the other Health rows arrive), ADR-0052 (the other row that
doesn't show at every range), ADR-0014, ADR-0016 and ADR-0022 (drinks other apps sent)

## Context

The four Apple Health rows on Trends come from the night or the day after. Someone who wears a
watch through the evening and takes it off for bed sees two of them at most. The owner asked on
2026-12-29: *"Could we compare hours before and after the drink was logged rather than relying on
overnight data?"*

The readings are there. The comparison is the hard part, because heart rate moves through an evening
with no drink in it: it drifts down as it gets late, and dinner pushes it up. Worked examples put a
real rise of 5 beats into evenings alike in everything else. Set against the hours before it, it
came out as anything from 5.1 lower to 6.2 higher. Set against the same hours on days recorded as no
alcohol, it came out as 3.7 to 4.6 higher. On a livelier evening it came out as 8.8, which nothing
here can take apart. `docs/tallyist-daytime-watch-plan.md` has the examples, the ten rules cited
below and what went into them.

The case for the plain before and after is that it needs no no-alcohol days, and that both halves
come from one evening, so a warm room or a bad week is in both.

The owner ran a count on their own phone before anything was built, approved a drawing of the card,
and said *"Build it"* on 2026-12-31 (`docs/daytime-watch-phase-0-findings.md`).

## Decision

**Two rows, for the two clock hours before the day's first drink and the three after it. Each is
set beside the same clock hours on days recorded as no alcohol.** The hours before are shown because
that is the question as it was asked. They are never set against the hours after.

**The plan's ten rules say which days and hours count**, and `HeartRateAroundFirstDrink.swift`
names each one where it applies. The tenth, never last night, is the caller's: it holds while the
days are cut with `HealthPairing.nights(completeBy:)`. What the plan left to the code:

- **Each day with drinks has one vote.** A day gives each row two numbers: the mean of its own
  hours, and the mean of those same clock hours on no-alcohol days. Each column is the mean of its
  numbers. That is how rule 4's proportions come out, and a day with a reading missing weighs the
  same as a full one.
- **Each clock hour is averaged over the no-alcohol days first.** Averaging each of those days first
  is simpler and is wrong: it would set somebody's seven o'clock beside a whole evening.
- **Any reading between 4 and 5 AM means the night was slept in**, whatever recorded it and whatever
  its mark. A ring worn to bed measures the hours before midnight asleep too.
- **Rule 6 counts the hours the other rules leave.** One that rule 5 or rule 7 has taken out isn't
  one of the two or three a day needs, or a single hour could stand for an evening.
- **Noon is the whole minute.** The calendar stamps a past day's second and third drinks a second
  apart, so once the drink at noon is given its real time, the next stamp is the day's first. The
  cost is a real drink logged in that minute, whose day is left out.
- **When two first drinks share a moment, one of them having a time is enough.** An import somebody
  has given details in Tallyist counts as Tallyist's own: they saw its time when they did.
- **On the night the clocks change** a drink keeps five real hours. A no-alcohol night lends an hour
  that comes round twice once, its first time, and one that its clocks skip not at all.

**Seven days in each column at Month, fourteen at Quarter and Year, nothing at Week.** A week has
five days that can count, so one column never holds more than two. At two, a real rise of 5 comes
out backwards about one time in five.

**It is off until somebody turns it on, by a switch of its own.** A later row has arrived switched
on for anyone who took up the offer (ADR-0051). This one reads heart rate through the day, which is
more than they agreed to. **It has a release of its own, after 1.9.** Both were the defaults put to
the owner in the message they answered with *"Build it"*.

**ADR-0050 holds as it stands.** Two figures and two counts to a row, in a type with nowhere to put
a gap, and a test that pins it.

**Health does the averaging of each hour**, and the app never sees a single reading. ADR-0049's
amendment of the same day has the read.

## Consequences

- Somebody who takes the watch off at night has something to look at, if they record days without
  alcohol. Without those there is nothing to set the hours beside, and nothing shows.
- With one drinking evening a week the rows wait for Year.
- For somebody who does wear the watch to bed, first drinks after about 8:30 PM are left out.
- It counts everything a drinking evening brings, the company and the walk home as well as the
  drink. The words have to say what was recorded, and never why.
- The number of no-alcohol days differs between the two rows, because each prints the fewest behind
  any hour it used. The other rows have one number each.
- The card waits until 1.9 is out before it joins `main`. The privacy policy names every kind of
  Health data the app reads and says there is no other, so the two have to change together.

## How to reopen

- **People ask for the hours before and after set against each other.** Then the answer has to deal
  with the evenings in the plan's table where nothing happened and it found a fall.
- **No-alcohol weekends turn out to sit 3 beats or more from weekdays** for enough people. Then the
  comparison is by kind of day, and needs more of them.
- **Evenings vary by 8 beats or more from one to the next.** Then the floor is 28, as it is for
  heart rate variability, and Month goes.
- **Many first drinks carry a time nobody gave.** Then the log saves when a drink was recorded
  beside when it was drunk, which is a schema version of its own.
