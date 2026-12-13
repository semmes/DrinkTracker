# Recording what drinking costs — Phase 0 findings

Companion to `docs/tallyist-spending-plan.md`. Research only: no product code was
written to produce any of this.

**Item 1 is answered (2026-12-13). Items 2 to 6 have not run.** Each answer says what is
true, how it is known, and what it forces. Where a thing could not be verified it says
**unverified**, in those words, as `docs/health-pairing-phase-0-findings.md` does.

---

## Item 1: the requester and the evidence

### The requester's answers

The owner sent the plan's six questions and passed the reply on, as written, on
2026-12-13. It is recorded here without the requester's name: summarized, with their own
words quoted where the wording matters. They answered in two paragraphs, not question by
question.

| The plan's question | Their answer |
|---|---|
| What would you do with the number? | See "the actual number month to month, year to year", "in hopes of obviously watching that number decline". Not a limit: "I don't think a budget feature is necessary". |
| At a bar, each drink's price or only the tab? | Not answered as asked. An approximate amount is enough: not "down to the dollars and cents, but factors of $5 or something". |
| At home, the bottle or the glass? | Not answered. |
| Adding it later rather than when logging a drink? | They would put the amount in "when I go to enter the number of drinks taken", which they called "cool and easy". Adding it later was not ruled out or asked about further. |
| More than one currency? | Not answered. |
| How do you keep track today? | Not answered. |

Offered unprompted:

- "a graphic that shows each month's amount spent";
- bar against home, "if you really wanted to get into it", which the owner had raised with
  them ("like you were saying");
- moving "that money saved" into an investing app, which they called "way more invasive"
  and at odds with the app's privacy.

### Other evidence

- **The owner's look** through support email, App Store reviews and Android feedback: not
  reported.
- **Tallyist's US product page shows no written reviews** (read 2026-12-13).
- **Market context, not demand.** The same product page's "You Might Also Like" shelf
  (2026-12-13) lists two apps for drinkers that already handle money: "Modraly: Drink
  Counter", subtitled "Units, Spend & Calories", and "GoSober", whose description offers a
  figure for "how much money you're saving by not drinking" and "savings goals". So money
  is common in the category, and its most visible framing there is the savings figure and
  the goal, both refused by this plan.

### What the answers force, decision by decision

- **0, whether to build it: the plan stays open.** Its one stop was a budget, and the
  requester does not want one. It is still one request, answered by one person. The owner
  asked the same day to pick spending up for 1.7 and passed the answers on as context for
  product decisions, not as requirements.
- **1, entries separate from the drinks: borne out.** What they describe is one
  approximate amount for the occasion, not a price on each drink, which is model (a)'s
  spending entry.
- **2, no budget: agreed**, in their first sentence.
- **3, where it is entered: the owner's Today link is borne out.** "When I go to enter the
  number of drinks" is what the "Add spending" link beside "Add specific" gives, and the
  day sheet's section gives the same for a past day, with nothing added to ＋. The owner
  chose the link on 2026-12-10, against this plan's recommendation.
- **4, where it shows: a chart of the months, for the design.** The plan's Trends card
  gives the range's totals. They ask for each month's amount as a graphic, which at Year
  is twelve monthly bars. Two rules meet that chart and must survive it:
  - **Unknown is not zero.** A month with no entries draws no bar and must not read as $0,
    or a month the reader stopped recording would look like the decline they hope to see
    (ADR-0033's lesson: stopping logging must never look like progress).
  - **Figures, not verdicts.** "Watching that number decline" is the reader's own reading,
    and the chart lets them do it. It draws no arrow, no change from last month and no
    colour for less (ADR-0026's "never a delta between windows", ADR-0006).
- **5, the tag: no new evidence.** The requester raised bar against home only after the
  owner did, and only "if you really wanted to get into it". It stays in the first version
  by the owner's decision of 2026-12-10; this plan had recommended a later version.
- **6, currency: unanswered, unchanged.**
- **New, for item 6: quick amounts.** An approximate amount in steps of $5 argues for a
  spending sheet that offers a few amounts to tap as well as one to type, with the stored
  amount exact either way (a typed 12.50 stays 12.50). What a step is in pounds, euros or
  yen is item 4's to find out.
- **Refused: money saved, and investing it.** "Money saved" is refused by name in the
  plan's "Rules that survive". Sending money to a brokerage needs a network connection and a
  third party, and the app has neither (`docs/privacy-policy.md`, "No third-party
  services"). The requester expected as much.

### What item 1 leaves open

The bottle against the glass at home, currencies, and what they use today. The design
should not wait on them: model (a) records money that left the reader's pocket, which
covers a bottle bought for the week whether or not it is drunk that day.

---

## Items 2 to 6: not run

Who each needs, for the session that runs them:

| Item | Needs |
|---|---|
| 2, what a build already in users' hands does with the new records | Two devices on one iCloud account, 1.6 on one and a scratch V3 build on the other: the owner's devices, or simulators signed in to an iCloud account, which only the owner can sign in |
| 3, how money is stored | A local session: SwiftData's mapping of an `Int64` minor-unit amount and a `Decimal`, exact round trips, JPY and KWD. The CloudKit record field types need an iCloud account, as item 2 does |
| 4, entering and showing amounts | A local session and throwaway simulators in five locales; now also what a quick-amount step is in each currency |
| 5, the migration | A local session, the V1 and V2 fixtures and a scratch V3 schema |
| 6, the design | The owner's route (a bundle in `docs/design/spending/`) or drawn in Phase 0; now with quick amounts and a chart of the months |
