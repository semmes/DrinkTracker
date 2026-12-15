# Spending's two glyphs

Source art for `scripts/make-drink-symbols.py`, which builds them into the app's
own catalog, `DrinkTracker/Assets.xcassets`, the one target that draws them.
Both come from the spending design canvas of 2026-12-13 (the untracked
`Claude outputs/spending-design/gen.py`, `TYPES_PATH` and `SPENDING_PATH`),
on the drink glyphs' 24-unit grid and shared baseline.

- `types.svg` → `tally.types`: the app's wine glass at 0.78 beside its mug at
  0.68, a drink with its type. The drop already means an untyped drink.
- `spending.svg` → `tally.spending`: a filled receipt with a toothed foot and
  no currency sign, so it is right in any currency.

Today's two adds draw them at 28pt over their captions, the design's option B
(approved by the owner, 2026-12-13); the receipt also marks spending rows.
