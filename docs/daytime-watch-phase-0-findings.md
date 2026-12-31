# Heart rate around a drink: Phase 0 findings

Companion to `docs/tallyist-daytime-watch-plan.md`. No product code was written for any of
this.

**In short (2026-12-31):** real evenings hold enough readings, and the card is drawn and
approved. The owner said to build it the same day (ADR-0073).

---

## Item 1: the people this is for

Not reported yet.

## Item 2: the iPhone's control on the watch

Not reported yet.

## Item 3: the owner's evenings

A separate iPhone app, never committed, read Tallyist's log with saving and iCloud switched
off, and heart rate from Apple Health. It kept nothing and showed only counts. The owner ran
it on 2026-12-31 and agreed to these six lines. The rest of the counts stay private.

1. **Enough evenings count.** At Quarter, 85% of drinking days had enough to compare, and the
   plan asked for 60%. Month was 63%. Year was 28%, because the rules leave out first drinks
   that another app sent.
2. **Weekends don't need a comparison of their own.** No-alcohol Fridays and Saturdays sat
   within 1 beat of other no-alcohol days at the same hours. The plan's limit is 3.
3. **Evenings don't swing too much.** One evening sat 6 to 7 beats from the usual, and the
   plan's limit is 8. So 7 days are enough at Month, and 14 at Quarter and Year.
4. **Drink times can stay as they are.** Nine in ten first drinks logged in Tallyist carry
   the time they were logged. That doesn't show whether they were logged as they were poured.
5. **An older watch looks good enough.** A Series 7 did nearly as well as a Series 12, though
   on far fewer days. Over a third of the Series 12's evening readings don't say whether the
   wearer was still, and leaving those out changed almost nothing.
6. **It's quick.** Reading a year of heart rate took 1.3 seconds.

**What the plan does with it.** Its table says to build the card at six in ten or more. None of
the three findings that would have changed the card turned up: weekends far from weekdays,
evenings that vary by 8 beats or more, and times that nobody gave.

**What this can't say.** These are one person's evenings. They show that the card can work, not
how often it will. A gap in the readings can mean the watch was off or its wearer was moving.
And the app never said which kind of evening was higher, on purpose.

## Item 4: the drawing

Drawn from the shipped card's own parts in a throwaway copy of the app, then matched on a
[design canvas](https://claude.ai/artifact/Joqoz4LrTLKXaKXWg41nsV) that only the owner can
open. Every figure on it is made up.

- **First as a card of its own**, with and without the two hours before the drink.
- **The owner chose before and after, in one card with the overnight rows**, and approved that
  version the same day with the heading "From Apple Watch or wearable device".
- "Drinks" and "No drinks" stand once at the top. The overnight rows come first, then a full
  line, a label, and the two new rows. One bottom line and one note serve both.
- The wrist temperature sentence moves up under its own row. As the last line of the card it
  would now follow the wrong rows.
- **Size on a 402pt phone:** 308pt with resting heart rate and the new rows, 510pt with every
  row on. The two separate cards took 384pt. On a 375pt phone, 310.5 and 514.5, and no row
  wraps.
- The heading fits on one line on both phones. The bottom line takes two, and breaks after the
  comma because "last 13 weeks" is held together. At the accessibility text sizes it isn't,
  since those three words can be wider than the line.

**The words on it.** They have been through the 1.4.3 review since (`docs/copy-review-1.4.3.md`).

| Where | Words |
|---|---|
| Heading | From Apple Watch or wearable device |
| Label over the new rows | Heart rate around your first drink |
| The rows | Two hours before, Three hours after |
| Under each row | 16 and 37 days |
| At large text sizes | On days you logged drinks, 76 beats per minute, over 16 days. On days recorded as no alcohol, 76 beats per minute, over 37 days. |
| Bottom line | From Apple Watch or wearable device, last 13 weeks |

The build begins the last sentence at large text sizes "In the same hours on days recorded as no
alcohol", which the drawing left out.

The note, whose first sentence was changed to match the heading after the approval:

> Each row is two averages of what your Apple Watch or wearable recorded, read from Apple
> Health on this device. Drinks means nights you logged drinks. No drinks means nights you
> recorded as no alcohol. A night with nothing logged, or without a reading, is not counted.
>
> Around your first drink, the averages are your heart rate while you were still, and No drinks
> means the same hours on days you recorded as no alcohol. A day with too few readings, or a
> first drink from another app, is not counted. Days differ in other ways too, such as food,
> company and moving around. Tallyist keeps none of the readings.

**What the heading promises.** The app's reads take whatever Apple Health holds. Health marks a
reading that was typed in by hand and can name a device, but nothing in it says the device was
worn. A ring or another brand's watch fits the heading. A typed-in number, a sleep app on the
phone or a bed sensor doesn't. Recommended: leave typed-in readings out of the whole card, and
accept the rest. *(Done: ADR-0049's amendment.)*

**Not drawn:** the new rows with every overnight row off, and the one-time offer, which sits
under the same heading.

**Not checked:** VoiceOver, Increase Contrast, the largest text in dark, a real phone.
