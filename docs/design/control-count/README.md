# The control's count figures

The eleven outlines the "Log a drink" control's numbered drops are drawn with
(ADR-0063's amendment): `0.svg` to `9.svg` and `plus.svg`, one filled path
each in a 24-unit frame, on a baseline at y 20, each one's ink starting at
x 0. They are scaled so the 0, its overshoot included, is 10 units tall:
flat figures such as 1 and 4 stand 9.69 units, and round ones dip 0.16
below the baseline, as type does.

They are Inter Display Bold's own outlines, lifted by
`scripts/export-count-glyphs.swift` from the font the App Store art already
uses (`scripts/app-store-creative/fonts/`). Inter is under the SIL Open Font
License 1.1, copied here as `OFL.txt`; its copyright line names The Inter
Project Authors. SF Pro is not used, because its licence, as Apple's Fonts
page shows it, covers mock-ups of user interfaces and not artwork (ADR-0060).

`scripts/make-drink-symbols.py` scales the figures into a badge at the drop's
top right and writes `DrinkTrackerWidget/Assets.xcassets/tally.control.<n>.symbolset`
(the widget extension's own catalog, the one target that draws them),
one per count from 1 to `ControlCount.maximumShown` plus `<cap>plus`. The
badge's size and place are constants in that script, not here; the script
also refuses a badge that comes closer to the drop than its minimum gap.

| file | used in |
|---|---|
| 1 … 9 | `tally.control.1` … `tally.control.9` |
| 9, plus | `tally.control.9plus` |
| 0 | no symbol yet; kept so a higher cap needs no new export |

Re-export only if the font changes; the generator runs without it.
