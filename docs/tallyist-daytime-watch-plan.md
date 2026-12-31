# Heart rate around a drink: decision plan

Companion to `docs/tallyist-health-pairing-plan.md` (the rules for any body data in this
app: read "The risk", "The four rules" and "Stop conditions" there before any session
here), `docs/tallyist-watch-plan.md` (what the watch app does and leaves out), ADR-0048 to
ADR-0053 (the four Apple Health rows on Trends), and `docs/tallyist-spending-plan.md`,
whose method this copies: decisions first, a look at real data before any product code,
one phase per session. Read "The short answer", "Decisions this plan needs" and "Rules
that survive" in every session, then take one phase.

Written 2026-12-29 against `main` at b4c44de (PR #238), in a local session with no build
run and no simulator or device touched. The code and the records were read here. Apple's
pages and papers and the studies were read on the web the same day and are linked where
they are used. The comparison under "Why before and after alone misleads" was worked out
from published figures with a short script. **Nothing in this plan was measured from a
person.** What Phase 0 counted since is in `docs/daytime-watch-phase-0-findings.md`.

**Status (2026-12-31):** built, and in 1.9. Phase 0's look and its drawing are done, and the owner said
*"Build it"* the same day. They then tried the card on their phone and put it in 1.9 beside the new
Settings page, against decision 11 (ADR-0073). Phase 4's text is drafted. Submitting 1.9 is the owner's.
"Answered on 2026-12-31" under the decisions says where each one stands.

**The ask (owner, 2026-12-29):** *"For the Apple Watch, some users don't sleep with it but
wear it during the day and while drinking. Can you explore and plan out some potential
feature updates we could make for the apple watch which would provide more robust data for
when a drink is recorded and the user is wearing a watch? Could we compare hours before
and after the drink was logged rather than relying on overnight data?"*

---

## The short answer

**Yes, with one change to the comparison.** The watch already saves heart rate to Apple
Health through the evening, and the iPhone can read it. So someone who takes the watch off
at bedtime still has data for the hours around a drink, and nothing new has to run on the
watch. How much data depends on the watch: a Series 12 or Ultra 4 measures all evening, and
earlier ones mostly while the wearer is still.

**The change is what the hours after a drink are set beside.** Beside the hours before it,
they often give the wrong answer, because an evening moves with no drink in it: heart rate
drifts down as it gets late, and dinner pushes it up. I worked through typical evenings
that are alike in everything but the drink. A real rise of 5 beats a minute showed as
anything from 5.1 down to 6.2 up, depending on when the drink came and when it was logged.
Beside the **same hours on days recorded as no alcohol**, it showed as 3.7 to 4.6 up.

**No comparison can separate the drink from the rest of the evening.** Being out, on your
feet and talking raises heart rate too, and the same hours on a quiet evening don't allow
for that. On a livelier evening, the same real rise of 5 showed as 8.8. So the app would
say what was recorded on which days, and never that the drink caused it, as its Apple
Health rows do now.

**What I recommend:**

1. **A look at the owner's own evenings first** (Phase 0), on their phone, with no product
   code. Real evenings may hold too few readings, or a weekend may differ from a weekday by
   as much as a drink does.
2. **If they hold up, a card on Trends for the hours around the first drink:** two hours
   before and three after, each beside the same hours on no-alcohol days.
3. **"Log a drink" as a control on the watch**, so drinks are logged when they happen.
   Apple says an iPhone app's control can be added to a paired watch, so the one that
   shipped in 1.6 may already work there. The owner can try that today.
4. **One sentence in the Apple Health offer** saying which rows need the watch at night.
   Two of the four do, and the offer doesn't say so.

**Three answers are enough for now** (decisions 1 to 3): whether to look, the watch control,
and the sentence. *(The look is done, 2026-12-31. The other two are still open.)*

---

## What someone who takes the watch off at night sees today

| Row on Trends | Needs the watch at night? | For this reader |
|---|---|---|
| Resting heart rate | No. Apple works it out from the quietest waking parts of the day | Shows |
| Heart rate variability | No. Any reading from the day after counts | Shows, at Quarter and Year, with 28 nights in each column |
| Sleep | Yes | Stays hidden, unless another device or app records their sleep |
| Wrist temperature | Yes, on a Series 8 or later, an SE 3 or an Ultra | Stays hidden |

Two things follow. The one-time offer on Trends names all four under "Apple Watch already
records these", which for this reader is true of two. And nothing on Trends shows the
evening itself, because all four rows come from the night or the day after.

Apple's own Vitals app doesn't fill the gap either. Its daytime view needs a Series 12 or
Ultra 4, it shows resting heart rate and heart rate variability, and the app asks for seven
nights of sleep to set a typical range ([support 120142](https://support.apple.com/en-us/120142)).

**One record to correct.** ADR-0048 pairs resting heart rate with the day after partly
because the night's sleeping heart rate is said to be inside it. Apple's 2024 paper, linked
below, says sleep is left out. The pairing still stands, because the day after follows the
evening, but the ADR needs a note. *(It has one since 2026-12-31.)*

How many people this covers isn't recorded, and neither is anyone asking for a card. Phase 0
starts by asking the people the owner has in mind.

---

## What the watch records in the evening

| | Watches before Series 12 | Series 12 and Ultra 4 |
|---|---|---|
| Heart rate, in the background | At most one reading every five minutes, and only while the wearer is still, plus a short check now and then while walking | Measured as often as every five seconds, moving or not, and saved to Health every 30 seconds |
| Heart rate variability | About every four hours by default, while still | As often as every five minutes |

From Apple's [November 2024 paper](https://www.apple.com/health/pdf/Heart_Rate_Calorimetry_Activity_on_Apple_Watch_November_2024.pdf),
its [September 2026 accuracy study](https://www.apple.com/health/pdf/Heart_Rate_Accuracy_Study_2026.pdf),
[support 120277](https://support.apple.com/en-us/120277), and its pages for the
[Series 12](https://www.apple.com/apple-watch-series-12/) and
[Ultra 4](https://www.apple.com/apple-watch-ultra-4/).

**What leaves gaps.** Wrist Detection, Heart Rate or Continuous Measurements switched off, a
poor fit, cold skin, some tattoos and irregular arm movement
([105002](https://support.apple.com/en-us/105002)). Low Power Mode stops background heart
rate and Double Tap, and the watch offers it at 10% battery, which is likeliest at the end
of a long day ([108320](https://support.apple.com/en-us/108320)).

**A reading can say whether the wearer was still**
([Apple's reference](https://developer.apple.com/documentation/healthkit/hkheartratemotioncontext)).
Apple marks it still after at least five minutes without moving, marks it moving when they
are in motion, and leaves some unmarked. The mark matters because standing up from lying
down is worth about 30 beats a minute, against the 5 or so in the drinking studies below. It
doesn't settle everything: lying on a sofa and sitting at a bar are both still, and about 10
apart.

**I found no way for an app to ask for a reading.** Apple's documented way to get more of them
is to start a workout, and the watch runs one workout at a time, so starting ours would end
the wearer's own ([HKWorkoutSession](https://developer.apple.com/documentation/healthkit/hkworkoutsession)).

So on an older watch this rests on the wearer sitting still for some of the evening. If they
are still for a given share of five-minute spells, the chance of having readings is:

| Still for | 5% | 10% | 20% | 30% | 50% |
|---|---|---|---|---|---|
| In all five hours | 2% | 19% | 70% | 93% | 100% |
| In one of the two hours before and two of the three after | 31% | 74% | 98% | 100% | 100% |

The second line is the rule this plan suggests. This is arithmetic, and hopeful: it treats
every spell as a separate chance, where real stillness comes in stretches. I found no figure
from Apple for how still people are in an evening. Phase 0 counts real ones.

---

## What the studies say

| Study | Who | What it found, in beats a minute |
|---|---|---|
| [Cochrane review, 2020](https://pubmed.ncbi.nlm.nih.gov/32609894/) | 32 trials, 767 people, mostly healthy men | Within six hours of drinking, against placebo: up 4.6 after 14 to 28 g of alcohol, one to two US standard drinks (10 trials, 149 people), and up 5.8 after more than 30 g (16 trials, 418 people). Seven to twelve hours on: still up 6.2 after more than 30 g, and no change after 14 to 28 g |
| [Munich-BREW II follow-up, 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC13346303/) | 193 young adults, on heavy evenings supervised by the study team, typically about 10 US standard drinks | Median 99 in the hour of highest breath alcohol, and 71 in the same hour a day later |
| [Strüven, 2025](https://pubmed.ncbi.nlm.nih.gov/40362779/) | 40 healthy adults with smartwatches, 40 to 60 g an evening | Resting heart rate overnight 63.6 before and 66.6 on drinking nights |
| [Grosicki, 2026](https://pmc.ncbi.nlm.nih.gov/articles/PMC12970902/) | 20,968 WHOOP wearers; several authors work for WHOOP | Overnight, one drink above a person's own average against one below: up 2.8 for women, 2.4 for men |
| [Goldstein, 1996](https://pubmed.ncbi.nlm.nih.gov/8792198/) | 53 people aged 65 to 83, at home | Up 4, from 31 to 90 minutes after starting to eat |
| [Chikwetu, 2024](https://pubmed.ncbi.nlm.nih.gov/39255485/) | A review of eating studies in healthy people, 19 of which measured heart rate | Up 6% to 21% after eating, in all 19 |
| [Bowman, 2021](https://pmc.ncbi.nlm.nih.gov/articles/PMC8462795/) | 927 medical interns wearing a Fitbit, awake, with activity allowed for | A daily rhythm averaging 4 either side of the middle |
| [Hnatkova, 2019](https://pubmed.ncbi.nlm.nih.gov/31611089/) | 351 healthy adults changing position | Lying to sitting up about 10, lying to standing about 30 |

Three things to take from them:

- **The evening is worth looking at.** The rise in the first hours after a drink, about 5 in
  placebo trials, is at least as large as the overnight ones, about 3. These are different
  studies with different doses, so that is a reason to look and not a result.
- **Other things move an evening just as much.** A meal and the time of day are each about as
  large as the drink or larger, and standing up is much larger. That is why the comparison
  matters more than the sensor.
- **Nobody seems to have published the figure this card would show.** I found no study that
  followed people with a smartwatch in daily life and reported heart rate at set hours after
  a drink. That is why Phase 0 comes before any code.

Two precedents help. The Munich study took its control readings 24 hours after the drinking
ones, which is this plan's "same hours on another day". And one of Bowman's data sets came
from an author's own Apple Watch, charged overnight, so a record with no nights in it has
been worked with before.

---

## Why before and after alone misleads

I worked through nine evenings, each with a known answer, and asked what three ways of
comparing would show. The letters are the ones under "The options". These are planning
figures: the app would never print a gap (rule 1 under "Rules that survive").

| The evening | A: the hours before the drink | B: the same hours on no-alcohol days | C: 6 to 10 PM on both |
|---|---|---|---|
| *Alike in everything but the drink:* | | | |
| Nothing changes; first drink with dinner | +0.1 | 0.0 | 0.0 |
| Nothing changes; first drink after dinner | **−3.5** | 0.0 | 0.0 |
| A real rise of 5; first drink with dinner | +4.5 | +4.5 | +3.6 |
| A real rise of 5; first drink after dinner | **+0.8** | +4.4 | +1.9 |
| A real rise of 5; logged an hour late | **−1.3** | +4.6 | +2.8 |
| A real rise of 5; all logged at 10 PM | **−5.1** | +3.7 | +2.8 |
| A real rise of 5; weekend lunch | +6.2 | +4.4 | **+1.0** |
| *Different in more than the drink:* | | | |
| No rise, but out and livelier | −0.1 | **+4.4** | **+3.4** |
| A real rise of 5, and out and livelier | +4.3 | **+8.8** | +5.6 |

- **A goes wrong even when nothing else differs.** It finds a fall of 3.5 on an evening where
  nothing happened, and a fall of 5.1 on one with a real rise.
- **B stays within 1.3 of the real rise while the evenings are otherwise alike**, at lunch or
  after dinner, and even when the drink was logged an hour late. That is partly built in: the
  evenings were made alike, so B gives back whatever the drinking evening adds.
- **The last two rows are B's limit.** It counts everything a drinking evening adds, the
  company as well as the drink. In the last row A lands nearer to 5, but by luck: the
  evening's drift down happens to cancel the livelier hours. This is why the copy can't say
  "because".
- **Weekends are the likeliest way for that to happen.** Someone who drinks on Fridays and
  Saturdays is mostly compared with weekday evenings. If their Fridays run higher than their
  Mondays anyway, the card shows it with no drink involved. The four rows have the same
  weakness. Phase 0 measures it on the owner's own no-alcohol evenings, and decision 4 says
  what to do about it.

**The hours before still earn a place, though not as a check.** They answer the question as it
was asked. A large gap there, like the 4.8 when everything was logged at 10 PM, says the hours
don't fit the drink. A small one says nothing: with 16 and 40 days, and evenings typically 6
beats from the usual, chance alone makes a gap of 1.5 or more four times in ten.

**Someone who does wear the watch to bed needs one more rule.** People fall asleep at
different times on drinking days, and a sleeping heart rate is lower. With no rise at all,
that alone shows as 1.3 for a first drink at 8 PM and 3.3 at 9 PM. Leaving out the hours from
10 PM on removes it.

**How many days it takes.** The chance that a real rise of 5 comes out the wrong way round,
by how far one evening's average typically sits from that person's usual (one standard
deviation):

| Days in each column | 4 beats | 6 beats | 8 beats |
|---|---|---|---|
| 2 | 11% | 20% | 27% |
| 7 | 1% | 6% | 12% |
| 14 | 0% | 1% | 5% |
| 28 | 0% | 0% | 1% |

**What went in, so it can be redone.** Everything here without a study's name is assumed.

- **The evening:** a heart rate of 72 (Bowman's usual range is 65 to 85), and a daily rhythm of
  3.96 either side (Bowman), lowest at 4:30 AM.
- **Dinner:** 4 more from half an hour to an hour and a half in (Goldstein), climbing over the
  first half hour and gone an hour later. It starts about 6:45 PM, give or take 30 minutes.
- **The drink:** a rise of 5 (Cochrane), reached half an hour after the first drink, held until
  an hour after the last and gone five hours after that. The last drink comes 45 minutes to 2¾
  hours after the first.
- **The first drink:** 6:45 PM with dinner, 8:15 PM after it, 8 PM on the livelier evenings,
  7:30 PM on the two logged late, and 1 PM at lunch, each give or take 24 minutes.
- **A livelier evening:** 6 more, from half an hour before the first drink to half an hour after
  the last.
- **Asleep:** 8 lower, from 10:15 PM on no-alcohol days and 11:30 PM on drinking days.
- **The hours:** whole clock hours, two before and three after the hour mark nearest the first
  drink.

The script is `Claude outputs/daytime-watch/evening.py` in the owner's main checkout, untracked.

---

## The options

| | Option | What it gives | Recommendation |
|---|---|---|---|
| A | The hours before a drink against the hours after, with nothing else | The idea as asked | No, for the reasons above |
| B | The same hours on no-alcohol days | The evening, for anyone who wears the watch out | **Yes, after Phase 0** |
| C | 6 to 10 PM on every day, whatever time the drink came | A simpler version that needs no drink times | The fallback |
| D | Evenings with more drinks beside evenings with fewer | Something for people who don't record no-alcohol days | No |
| E | "Log a drink" as a control on the watch | Drinks logged when they happen | **Yes: try it, then decide** |
| F | A way to say "earlier" on the watch after logging | Better drink times | Hold |
| G | Saving when a drink was logged, beside when it was had | Certainty about which times are real | Hold |
| H | A sentence saying which rows need the watch at night | An honest offer for this reader | **Yes** |
| I | Heart rate variability in the evening | A second figure for the same hours | Later, if B works |

**A, B and C** are compared above, and the next section has B's rules. C finds 1.0 to 3.6 of a
real 5. Its 1.0 at lunch rests on how soon the rise is assumed to fade: held for eight hours, as
the trials of larger amounts suggest, C would show 4.9.

**D, more beside fewer.** Grosicki compared nights this way. But in the trials the rise in the
first six hours was much the same after one or two drinks as after more, so the two columns
would barely differ, and "more" and "fewer" would read as a score.

**E, the control.** Since watchOS 26 a control can sit in Control Center (the side button), in
the Smart Stack, and on the Action button of an Apple Watch Ultra
([WWDC25 session 334](https://developer.apple.com/videos/play/wwdc2025/334/)). There are two
ways to have one:

| | The iPhone's control, added to the watch | A control of the watch app's own |
|---|---|---|
| Work | None: it shipped in 1.6 | A small one, in the watch's widget extension |
| Without the phone nearby | It runs on the iPhone, so it needs the phone. Apple doesn't say what a tap does out of reach | Works |
| The count on the watch | Not before Tallyist next runs on the phone; no limit is known | Changes at once |
| Reaching the phone | At once | Not before Tallyist next runs on the watch; no limit is known (ADR-0055, on the watch card's ＋) |

To try the first: press the side button, scroll to the bottom, tap Edit, and look for "Log a
drink" among the controls to add ([Apple's steps](https://support.apple.com/guide/watch/use-control-center-apd06bc15da1/watchos)).
The watch already logs three other ways: ＋ or Double Tap in the app, ＋ on the watch card,
and Siri, which goes through the phone (the watch plan).

**F, "earlier".** After a log, the Digital Crown could move the drink back in steps. The
watch's rule is that details are added on the phone, after (ADR-0042), and its target is a
log in under two seconds (the watch plan). An hour's lateness costs B almost nothing, so this
would slow the one fast thing for little.

**G, the logging time.** Today a drink holds one time, when it was had. The app can't tell a
drink logged in the moment from one entered next morning with last night's time. Saving both
would settle it, at the cost of a change to the stored log: a migration, and a CloudKit
deploy before any build that writes it. It only helps drinks logged after it ships, so if
Phase 0 finds many times that nobody gave, it should come early.

**H, the sentence.** Decision 3 has the draft. It reaches people who haven't answered the
offer yet. Everyone else has the footnote in Settings, which already says it.

**I, heart rate variability.** A Series 12 or Ultra 4 takes enough readings. An older watch
takes one about every four hours, too few for a five-hour window. So this would serve only the
newest watches, as a second row once B has proved itself.

---

## The card, if it goes ahead

**As the owner approved it on 2026-12-31**, one card with the overnight rows:

```
FROM APPLE WATCH OR WEARABLE DEVICE

  Your averages                    DRINKS      NO DRINKS
  -------------------------------------------------------
  Resting heart rate               62 bpm         60 bpm
  25 and 44 nights
  =======================================================
  Heart rate around your first drink
  -------------------------------------------------------
  Two hours before                 76 bpm         76 bpm
  16 and 37 days
  -------------------------------------------------------
  Three hours after                81 bpm         76 bpm
  16 and 41 days
  -------------------------------------------------------
  From Apple Watch or wearable device,
  last 13 weeks                                       (v)
```

The figures are made up: the last two rows are the evening with dinner and a real rise of 5, from
the table above. There is no gap, sign, arrow, colour or chart, and no word like "higher". The
approved words and sizes are in `docs/daytime-watch-phase-0-findings.md`, item 4.

**One card changes two things for the rows that already ship.** Their heading, "From Apple
Health", becomes this one, and the one-time offer sits under it too. And the wrist temperature
sentence moves up from the end of the card to its own row.

**Which days and hours count.** These are the rules I would start from, and Phase 0 tests them.

1. **The day runs from 6 AM to 6 AM**, as the four rows count it. A drink at 12:30 AM on
   Saturday belongs to Friday.
2. **The day's first drink sets the hours**, rounded to the nearest hour mark. At 8:20 PM,
   before is 6 to 8 PM and after is 8 to 11 PM. At 8:40 PM, both move an hour later.
3. **Readings while still, averaged within each clock hour**, so a watch that measures more
   often doesn't count for more.
4. **Each hour is set beside the same clock hour on no-alcohol days**, and NO DRINKS mixes its
   hours in the same proportions as DRINKS. If ten first drinks came at 7 PM and four at 1 PM,
   ten parts of the no-drinks figure come from evenings and four from lunchtimes.
5. **Each hour needs enough no-alcohol days behind it**, the same number the column needs
   (decision 7). An hour that falls short is left out of both columns. The count under NO
   DRINKS is the smallest behind any hour used.
6. **A day counts with a reading in one of the two hours before and two of the three after.**
   An hour without one is left out of both columns, so they always cover the same hours. Hours
   that rules 5 and 7 take out don't count towards it.
7. **No sleeping hours.** A reading between 4 and 5 AM says the watch was worn to bed, and that
   night's hours from 10 PM on are left out. A night out until 2 AM keeps its hours. For
   someone who wears it to bed, this drops first drinks after about 8:30 PM.
8. **Only a first drink whose time somebody gave.** Left out: a first drink that another app sent
   through Health, and a time in the minute from noon. The calendar's ＋ and filling several days
   stamp noon on an empty past day, and any more drinks there a second apart. Two kinds can't be
   told from real ones. History's ＋ opens at the current time, so last night's drink added this
   morning, with only the date changed, is filed at this morning's time. And a noon stamp read in
   another time zone lands on another hour.
9. **Only days recorded as no alcohol in NO DRINKS.** A day with nothing logged is in neither
   column, as now (ADR-0048).
10. **Never last night.** A day counts once the day after it has ended, as now.

**What it asks of the reader.** The watch on in the evening, drinks logged near the time on any
device, and no-alcohol days recorded. Someone with two drinking evenings a week has about 26 in
a quarter, and 14 have to count. With one a week, the card waits for Year.

**What it can't correct for:**

- A drinking evening that differs in other ways: company, food, moving around, the day of the
  week.
- Workouts. One before the first drink raises the drinks column. Regular ones on no-alcohol
  evenings raise the other, and make drinking look calmer than it is.
- How much was drunk. One drink and six count the same, as they do in the four rows.
- A drink at lunch before a bigger evening. Only the hours around lunch are seen.
- A new watch partway through, or a trip across time zones.

**If the reader shares only recent data.** iOS 27 lets them share the past 30 days and
everything after. The app can tell, as it already does for drinks, so the line under the card
should give the days it covers and not "last 13 weeks". The four rows printed the whole
range (ADR-0049 had deferred this). In one card one line serves them all, and a reader can limit each
kind of reading by itself. *(Settled in Phase 3: ADR-0073, "The card".)*

**The note** is on the findings page as drawn, and has been through the 1.4.3 review.

---

## Why it might fit, and why it might not

**For it.**

- It serves people the four rows leave out, with readings they already have.
- It asks nothing new of the watch: no permission, no battery, no extra tap.
- It uses the time of each drink. The log keeps it, and Trends uses it only to choose the day.

**Against it, or where it goes wrong.**

- It can't tell the drink from the evening, and a reader may take it that way whatever the note
  says. On a livelier evening the columns can sit nearly twice as far apart as the drink alone
  would put them.
- It is the closest this app has come to the line the health plan drew at live heart rate. The
  rule that last night never shows is what holds that line.
- It reads heart rate through the day, which is more personal than one resting figure. The
  privacy policy, Apple's permission text and the App Store description all change.
- It needs recorded no-alcohol days and drinks logged near the time. Someone who does neither
  sees nothing.
- One observation is not demand.

---

## Decisions this plan needs

Each is the owner's, and each has a recommendation.

### Answered on 2026-12-31

The owner answered 1, 5 and 8. The look settled 4, 6, 7 and 10 the way this section says it
would. Then they said *"Build it"* to a message that gave the defaults for 9 and 11, off until
switched on and a release of its own after 1.9, and asked them to say if they'd rather not. Once they
had the card on their phone, they changed 11.

| Decision | Answer |
|---|---|
| 1. Whether to look first | Looked: `docs/daytime-watch-phase-0-findings.md` |
| 4. What the hours are set beside | B, with all no-alcohol days together, as recommended |
| 5. The hours before | Shown, as recommended |
| 6. Which days and hours count | The ten rules, as recommended |
| 7. How many days | 7 at Month, 14 at Quarter and Year, nothing at Week, as recommended |
| 8. Its place on Trends | **One card with the overnight rows, against the recommendation** |
| 9. How it is switched on | Off for everyone, with a switch of its own, as recommended |
| 10. Drink times | Left as they are, as recommended |
| 11. Which release | **1.9, against the recommendation** |

For 5 and 8, in their words: *"Before and after but can you move it into one card vs. two cards
and have it all be "From Apple Watch" instead of "From Apple Health"."* And on that drawing:
*"Approved with one minor update to the text "From Apple Watch or wearable device"".*

For 11: *"Merge the card, I tried it out and it looks great. Let's put this in as part of 1.9 and
include it with the Settings update."*

**Still open, both the owner's:** 2 (the control on the watch) and 3 (the sentence about nights).

### Now

1. **Whether to look first, build now, or leave it.** *Recommended: look first.* Phase 0 writes
   no product code, and what it finds can stop this. It needs the owner to ask a few people a
   few questions, and to run a test build on their phone.

2. **"Log a drink" on the watch.** Try the iPhone's control there, and stop if it is good
   enough; build the watch app one of its own; or neither. *Recommended: try it now, and build
   the watch its own if the phone is often out of reach or the watch's count lagging is
   annoying.*

3. **The sentence about nights.** *Recommended: add it to the offer, in 1.9, which is open.*
   Draft: "Sleep and wrist temperature need nights you wear your watch to bed. The other two
   don't." It reopens the design's rule that the Settings footnote is "the one place the app
   mentions wearing the watch to bed. Nothing else may." The rule is there to stop the app
   nagging. This is one fact, on a card shown once, about what the reader is being offered.

### After Phase 0

These are what I would build if the look goes well. None needs an answer today.

4. **What the hours are set beside: A, B or C.** *Recommended: B*, with all no-alcohol days
   together, as the four rows do. Its weakness is that it counts everything else that differs on
   a drinking evening. If Phase 0 finds the owner's no-alcohol weekend evenings 3 or more beats
   from their weekday ones at the same hours, set weekends beside weekends and weekdays beside
   weekdays. That is fairer and leaves fewer days, so more people would wait for Year.

5. **Whether the card shows the hours before as well.** *Recommended: yes*, as its own row, also
   beside no-alcohol days, because it is the question as asked. It has two costs. It makes a long
   page longer. And on 19 September the owner replaced the card title "The night after" because
   it implied a sequence, one step from "the effect of". "Before" and "after" bring a sequence
   back, and I see no way to show these hours without those words. Phase 0 draws it both ways.

6. **Which days and hours count.** *Recommended: the ten rules above.* The ones worth a second
   look are 6, how many hours a day needs, and 8, which drink times are believed.

7. **How many days, and at which ranges.** *Recommended: 7 in each column at Month, 14 at
   Quarter and Year, and nothing at Week.* The owner ruled in September that the rows show at
   every range (ADR-0048's amendment). This would be the second exception, after heart rate
   variability: with two evenings in each column, a real rise of 5 comes out backwards about one
   time in five, for someone whose evenings typically sit 6 beats from the usual. The switch's
   caption would say where the card shows, as that row's does. If Phase 0 finds 8 beats or more,
   use 28 at Quarter and Year, as heart rate variability does, and nothing at Month.

8. **Its place on Trends.** A card of its own under "From Apple Health", after the four rows; or
   two more rows in that card. *Recommended: its own card.* Those rows are one figure a night,
   these are hours around a drink, and ADR-0050 already calls four rows a tall card.

9. **How it is switched on.** Off for everyone, with its own switch in Settings and a line in
   What's New; or on for anyone with an Apple Health switch already on, with Apple's permission
   sheet when Trends could first show it, as the last three rows arrived (ADR-0051).
   *Recommended: off for everyone.* That departs from the owner's ruling of 19 September, that a
   later metric arrives switched on for anyone who accepted the offer. The reason: this asks for
   heart rate through the day, which is more than those people agreed to. The cost is that fewer
   will find it, since the offer card shows once per device and wouldn't come back.

10. **Drink times.** Leave them; save the logging time too (G); or "earlier" on the watch (F).
    *Recommended: leave them*, and do G first if Phase 0 finds that most first drinks have a time
    nobody gave.

11. **Which release.** *Recommended: one of its own, after 1.9*, because of the policy and
    permission changes, and not beside another change to the stored log.

---

## Rules that survive

From the health plan, the watch plan and the ADRs. Each holds in every phase.

1. **Both columns, never the gap.** No difference, sign, percentage, arrow, colour or bold
   (health plan, rule 1; ADR-0050).
2. **Recorded together, never cause.** "On days you logged drinks", never "because you drank" or
   "the effect of" (rule 2).
3. **Enough days in both columns, or nothing at all.** No caveat in its place (rule 3).
4. **Never backwards.** Heart rate is never used to guess, predict, question or prompt a drink
   (rule 4).
5. **Read, average, show, forget.** No reading is stored, synced, exported, put on a share
   image or sent (ADR-0049). Apple bars personal health information from iCloud, where the log
   lives (guideline 5.1.3).
6. **Nothing live, and no notifications.** "Retrospective only, next day at the earliest."
7. **No Health access on the watch** (watch plan, "HealthKit: none on the watch").
8. **Logging stays as fast as it is.** One tap, no question first (PRD invariants 1 and 2), and
   under two seconds on the watch (the watch plan's target).
9. **The word "monitoring" stays out of every string**, because of the regulated medical
   device declaration (`docs/health-pairing-phase-0-findings.md`).

---

## What stays out, and why

- **Heart rate during the evening**, on the wrist or the phone. The health plan: "That is
  impairment monitoring on a wrist, in a bar."
- **A workout started to get more readings.** It would end one the wearer had started and keep
  the sensor busy all evening.
- **Blood alcohol, sobering up or fitness to drive.** Heart rate can't give any of them.
- **"Did you forget to log a drink?"** Rule 4. It would also be a poor guess: in a [2026
  study](https://pubmed.ncbi.nlm.nih.gov/41610630/) of 300 adults with depression, 90 days of
  wearable and phone data predicted drinking about as well as the day of the week alone.
- **One evening's heart rate with the drinks marked on it.** It is the obvious picture to draw,
  it is a sample of one, and it reads as cause. Rule 3 would have to change first, in an ADR of
  its own.
- **The next day's steps or exercise.** This has the card's weekend problem in a worse form,
  because work and weekends decide how much people move. It isn't about the evening either.
- **Readings kept beside each drink.** The health plan: "Storing health values anywhere."

---

## Where the code would go

The card is one new kind of Health reading, one file of arithmetic, one card and one switch.
The stored log doesn't change, so there is nothing to deploy in CloudKit.

- **The arithmetic**, `DrinkTrackerCore`, beside `HealthPairing.swift`: the day's first drink and
  whether its time is believed, the hours either side, the same hours on no-alcohol days, and the
  number of days needed. `DrinkingNight` already gives the 6 AM day and `NightBuckets` the two
  kinds of day, and `PairedFigures` can hold each row's two averages. Rule 4 is the part to get
  right: average each clock hour over the no-alcohol days, then weight the hours as the drinking
  days do. Averaging each day first and then the days is simpler, and it brings back the time of
  day that the matching takes out.
- **The read**, `DrinkTracker/Services/HealthKitService.swift`: hourly averages of
  `heartRate`, still readings only, asked for by itself when the switch goes on, with one
  Diagnostics line giving its days and its duration and no value. `readLimit()` already asks how
  far back the reader lets the app read drinks, and would ask the same for this.
- **The card**, `DrinkTracker/Features/Trends/HealthPairingSection.swift`: the new rows go into
  the card the four rows are on, drawn by `FirstDrinkRows.swift` and read by the card's one model, so
  that everything on it lands together. Not two more cases of `PairedMetric`, because the offer
  lists every case and accepting it turns every one on. The card stands with either kind of row
  alone.
- **Typed-in readings** are out of every row on the card, so the heading holds. Health marks them
  (`HKMetadataKeyWasUserEntered`). The four rows didn't leave them out before (ADR-0049's amendment).
- **The switch**, with the four others in Settings, under "Apple Health and your log" (ADR-0072).
- **A watch control of our own, if decision 2 gets that far:** a second widget in
  `DrinkTrackerWatchWidget`, with `ControlLogOneDrinkIntent` opened to watchOS (it is iPhone-only
  today). It can draw the plain drop, or today's count at the cost of a second copy of the
  numbered drops (about 264 KB). Any count is hidden the way the watch card's is (ADR-0045).
- **The contract:** one line in `domain/aggregation.md` beside the Apple Health rows. No rules
  or cases, because Android doesn't read Health (`platform/divergences.md`, D1).

---

## Phases

One per session. Each ends with its tests, its records and a merged pull request.

### Phase 0: real evenings, and the drawing

*(Items 3 and 4 ran on 2026-12-31: `docs/daytime-watch-phase-0-findings.md`. Items 1 and 2 are the
owner's and not reported yet. By item 5's table the answer is to build the card, and the owner
said so the same day.)*

No product code. It ends in `docs/daytime-watch-phase-0-findings.md` and the owner's decision.

1. **Ask the people this is for** (the owner). Do they log as they drink, or later? Do they
   record no-alcohol days? Which watch do they wear?
2. **Try the iPhone's control on the watch** (the owner). Whether it is offered, what a tap
   does with the phone nearby and away, and how long the watch's count takes to catch up.
3. **Look at the owner's own evenings, on their phone.** A test build, never committed, that
   opens the log with saving and iCloud switched off, reads Health, and writes to neither. It
   shows counts on screen and keeps nothing. It answers:
   - **what share of drinking days count** under the rules above, on the Series 7 worn until
     September 2026 and the Series 12 since, and which rule drops the most;
   - **how far apart the owner's no-alcohol evenings are at weekends and on weekdays**, at the
     same hours;
   - how far one evening typically sits from the usual, on both kinds of day;
   - how many first drinks have a time somebody gave. A late entry looks like any other in the
     log, but the store's own change history dates every write it still holds (ADR-0047 was
     settled from it). A drink logged on the watch is dated when it reached the phone;
   - whether a Series 12 marks its readings still or moving, and how many come unmarked;
   - how long a year's read takes.

   No readings can mean the watch was off or its wearer was moving, and heart rate alone can't
   say which. So the look counts the days that count and doesn't explain the rest.

   Only what the owner agrees to goes into the findings, as counts and ranges. This repository
   is public.
4. **Draw it** on a design canvas: with and without the hours before, light and dark, and at the
   largest text size.
5. **Decide**, on the share of drinking days that count:

| Share that count | Then |
|---|---|
| Six in ten or more | Build the card. Someone with two drinking evenings a week reaches 14 in a quarter |
| Three to six in ten | It would mostly show at Year. The owner decides whether that is worth a card |
| Under three in ten | Stop, and keep the control and the sentence. The few evenings with readings may not be like the rest |

Three other findings change the card, and then the share is counted again: weekends that differ
from weekdays (decision 4), evenings that vary by 8 beats or more (decision 7), and times that
nobody gave (decision 10).

One person's evenings are not everyone's. If the people asked in item 1 mostly wear older
watches, the owner's Series 12 evenings count for less than their earlier ones.

### Phase 1: the arithmetic

`DrinkTrackerCore` only, with the ADR (0073, or the next free number). Tier 1 tests cover a
clock-change day, a first drink after midnight, a noon stamp, a Health import, missing hours,
a watch worn to bed, a night out until 2 AM, lunches among evenings, an hour with too few
no-alcohol days, and a column one day short on either side.

*Done 2026-12-31: `HeartRateAroundFirstDrink.swift` and ADR-0073, which also records what these
rules left to the code. A second version written from this page, in Python, agrees on every row of
120 made-up years at the three ranges, and so does an independent reviewer's over 24 time zones. The
tests notice each of 42 faults put in on purpose.*

### Phase 2: the read

The hourly read and its permission, with nothing on screen. No test tier reaches HealthKit, so
its proof is Phase 3's render. An app may write heart rate samples, so a throwaway simulator
can be seeded with evenings whose answer is known. Wrist temperature didn't allow that: its
samples are read-only ([Apple's reference](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/applesleepingwristtemperature)).

*Done 2026-12-31: `HealthKitService.hourlyHeartRate` and ADR-0049's amendment. The proof didn't wait
for Phase 3: a scratch copy of the app read a year of made-up readings on iOS 26.5 and 27.2, and
every hour and every figure matched answers worked out separately. A test fails the first time a
screen calls the read while the privacy policy and Apple's sheet don't name heart rate.*

### Phase 3: the card, the switch and the copy

The 1.4.3 review, the string catalog, light and dark, the largest text size, VoiceOver's
sentences, a 375pt phone. Two states that Phase 0 didn't draw go to the owner first: the new rows
with every overnight row off, and the offer under the new heading. Then the owner's own phone,
against the hourly heart rate in the Health app.

*Built 2026-12-31 and merged the same day, once the owner had tried it on their phone: ADR-0073's
section on the card, and amendments to ADR-0049, 0050 and 0051. The privacy policy's two copies here and Apple's permission
text came with it and not in Phase 4, because a test won't let a screen read heart rate until they
name it. The card matches the approved drawing pixel for pixel on both phones, and its figures match
answers worked out separately from a year of made-up readings. The contract's line is
semmes/tallyist-product#29, which merges after this at the owner's word.*

### Phase 4: the release

The App Store description and reviewer notes, the claims table and App Privacy answers, the support
page and What's New. The policy and the permission text are in the card's own pull request, and
merging it publishes the policy on tallyist.co, which then describes the card before anybody has it
(ADR-0024). Guideline 2.5.1 wants the description to indicate what the app does with Health, and the
live one names nothing that is read from it.

Four things to get right:

- **A reviewer can't see the card by typing sleep into Health**, which the reviewer notes suggested for
  1.4, because typed-in readings are in no row now. They need a watch, or a screenshot or recording from
  a simulator with made-up readings.
- **Somebody who types readings into Health loses rows they have.** What's New or the support page
  says so.
- **The support page** says four figures, and "An Apple Watch records them". The card's heading covers
  other wearables.
- **The claims table and the App Privacy answers** name five kinds of Health data.

*Drafted 2026-12-31 for 1.9 as a whole, in the pull request that brought the card. What's New, the
reviewer notes, a sentence for the description and what to do before submitting are in
`docs/app-store-listing.md`. The claims table is in `docs/tallyist-1.9-spec.md`, with why App Privacy's
answer stays as it is. The support page explains the new rows, and it and What's New both say that
typed-in readings no longer count. A picture of the switch and the card for App Review is with the
other untracked work, in `Claude outputs/daytime-watch/for-app-review/`. Left to the owner: pasting the
text, attaching the picture and submitting.*

### Any time: the sentence, the control, and the note

Each is its own small pull request. The sentence needs the copy review and a note on ADR-0051
and the design's README. A control needs its own ADR and the owner's watch to check it on.
ADR-0048 needs the one-line note about resting heart rate and sleep. *(Written with the card.)*

---

## What I could not verify

- **Anything about real evenings.** How many readings an evening holds, how far evenings differ
  and how promptly people log are all unknown until Phase 0. The tables here are arithmetic on
  published figures and stated assumptions. *(Counted for one person on 2026-12-31: the findings
  page.)*
- **Whether the newest watches mark readings still or moving.** Apple describes the mark for
  heart rate in general. If a Series 12 leaves its background readings unmarked, "while still"
  has to be judged another way. *(Answered on 2026-12-31: most are marked, and the findings page
  says what leaving the rest out changed.)*
- **The control on a watch.** Apple says an iPhone app's controls can be added. Nobody has tried
  Tallyist's, and I don't know what watchOS does when the watch has the app too, or whether a
  control of the watch's own would then appear twice.
- **That no app can request a reading.** I found no such call in Apple's documentation. That is
  absence of evidence.
- **How far back the log's change history goes.** Nothing in the app clears it. I didn't check
  whether the system does.
- **App Review's view of the card.** It adds heart rate to an app about alcohol. The four rows
  passed in 1.5 with a purpose string, a policy and reviewer notes that said exactly what is
  read, and this would follow them.
- **The studies in full.** Bowman, the Munich follow-up and Grosicki were read in full. The
  Cochrane review, Strüven, Goldstein, Chikwetu, Hnatkova and the 2026 prediction study were
  read as abstracts.
