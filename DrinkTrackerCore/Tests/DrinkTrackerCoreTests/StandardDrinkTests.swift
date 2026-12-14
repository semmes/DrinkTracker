import Foundation
import Testing
@testable import DrinkTrackerCore

@Suite("Standard drink math")
struct StandardDrinkTests {

  @Test("US formula matches the brief exactly")
  func usFormula() {
    // volume_oz × (ABV / 100) ÷ 0.6
    #expect(abs(StandardDrink.count(volumeOunces: 12, abvPercent: 5) - 1.0) < 0.0001)
    #expect(abs(StandardDrink.count(volumeOunces: 5, abvPercent: 12) - 1.0) < 0.0001)
    #expect(abs(StandardDrink.count(volumeOunces: 1.5, abvPercent: 40) - 1.0) < 0.0001)
  }

  @Test("Zero and negative inputs produce zero, not NaN")
  func degenerateInputs() {
    #expect(StandardDrink.count(volumeOunces: 0, abvPercent: 5) == 0)
    #expect(StandardDrink.count(volumeOunces: 12, abvPercent: 0) == 0)
    #expect(StandardDrink.count(volumeOunces: -12, abvPercent: 5) == 0)
  }

  @Test("US standard drink is 14 g of ethanol")
  func usGrams() {
    #expect(abs(Region.unitedStates.gramsPureAlcoholPerStandardDrink - 14.0) < 0.05)
  }

  /// Plural forms are declared per region rather than built by appending "s".
  /// Six call sites used to do the latter, which is an English rule applied by
  /// string surgery and the first thing to break under translation.
  @Test("Each region declares both forms, and agreement picks the right one")
  func unitNameAgreement() {
    for region in Region.allCases {
      #expect(region.unitName(for: 1) == region.unitName)
      #expect(region.unitName(for: 0) == region.unitNamePlural)
      #expect(region.unitName(for: 2) == region.unitNamePlural)
      #expect(region.unitName(for: 0.5) == region.unitNamePlural)
      // The default beer computes to 1.0000000000000002 and displays as "1".
      #expect(region.unitName(for: 12 * 0.05 / 0.6) == region.unitName)
      #expect(region.unitName(for: 1.04) == region.unitName)
      #expect(region.unitName(for: 1.06) == region.unitNamePlural)
      #expect(region.unitNamePlural != region.unitName)
    }
    #expect(Region.unitedKingdom.unitNamePlural == "units")
    #expect(Region.unitedStates.unitNamePlural == "standard drinks")
  }

  @Test("UK and Australian units derive from their gram definitions")
  func regionalUnits() {
    #expect(Region.unitedKingdom.gramsPureAlcoholPerStandardDrink == 8)
    #expect(Region.australia.gramsPureAlcoholPerStandardDrink == 10)

    // A UK unit is smaller than a US standard drink, so the same pint counts for more.
    let pintUS = StandardDrink.count(volumeOunces: 16, abvPercent: 5, region: .unitedStates)
    let pintUK = StandardDrink.count(volumeOunces: 16, abvPercent: 5, region: .unitedKingdom)
    let pintAU = StandardDrink.count(volumeOunces: 16, abvPercent: 5, region: .australia)
    #expect(pintUK > pintAU)
    #expect(pintAU > pintUS)
  }

  /// The brief's UK line reads "0.28 fl oz / 8g", but those two figures do not
  /// describe the same quantity: 8 g of ethanol is ~0.343 US fl oz. The gram
  /// figure matches the published UK unit, so that is what the code uses.
  @Test("UK fl oz is derived from 8 g, not the brief's 0.28 figure")
  func ukFluidOunceDiscrepancy() {
    let derived = Region.unitedKingdom.flOzPureAlcoholPerStandardDrink
    #expect(abs(derived - 0.3429) < 0.001)
    #expect(abs(derived - 0.28) > 0.05)
  }

  @Test("Formatting drops trailing decimals on whole numbers")
  func formatting() {
    #expect(StandardDrink.formatted(1.0) == "1")
    #expect(StandardDrink.formatted(2.44) == "2.4")
    #expect(StandardDrink.formatted(0) == "0")
    #expect(StandardDrink.liveEstimate(1.0) == "≈ 1 standard drink")
    #expect(StandardDrink.liveEstimate(2.5) == "≈ 2.5 standard drinks")
    #expect(StandardDrink.liveEstimate(1.0, region: .unitedKingdom) == "≈ 1 unit")
  }

  /// The noun agrees with the digits on screen, not with the value behind them.
  ///
  /// `formatted` rounds to one decimal, so 1.02 displays as "1" and has to take
  /// the singular. Call sites that decided on the raw value produced "1 standard
  /// drinks" for the most common logged day there is — one drink at the default
  /// size.
  @Test("A count that displays as 1 takes the singular, however it rounded")
  func singularFollowsTheDisplayedDigits() {
    #expect(StandardDrink.readsAsOne(1.0))
    #expect(StandardDrink.readsAsOne(1.02))
    #expect(StandardDrink.readsAsOne(0.96))
    #expect(!StandardDrink.readsAsOne(1.06))
    #expect(!StandardDrink.readsAsOne(0.9))

    #expect(StandardDrink.amountPhrase(1.02) == "1 standard drink")
    #expect(StandardDrink.liveEstimate(1.02) == "≈ 1 standard drink")
  }

  @Test("The amount phrase names the region's unit and agrees with the count")
  func amountPhraseIsRegionalAndPlural() {
    #expect(StandardDrink.amountPhrase(1.0) == "1 standard drink")
    #expect(StandardDrink.amountPhrase(2.6) == "2.6 standard drinks")
    #expect(StandardDrink.amountPhrase(0) == "0 standard drinks")
    #expect(StandardDrink.amountPhrase(1.0, region: .unitedKingdom) == "1 unit")
    #expect(StandardDrink.amountPhrase(4.5, region: .unitedKingdom) == "4.5 units")
    #expect(StandardDrink.amountPhrase(2.0, region: .australia) == "2 standard drinks")
  }

  /// Spoken, so the symbol becomes a word. VoiceOver has no reading for "≈".
  @Test("The spoken estimate says the word instead of the symbol")
  func accessibleEstimateSpellsItOut() {
    #expect(StandardDrink.accessibleEstimate(1.0) == "Approximately 1 standard drink")
    #expect(StandardDrink.accessibleEstimate(2.6) == "Approximately 2.6 standard drinks")
    #expect(StandardDrink.accessibleEstimate(1.0, region: .unitedKingdom) == "Approximately 1 unit")
  }
}

@Suite("Per-type defaults")
struct DrinkTypeDefaultsTests {

  @Test("Defaults match the brief's configuration table")
  func defaultsTable() {
    #expect(DrinkType.beer.defaultVolumeOunces == 12)
    #expect(DrinkType.beer.defaultABVPercent == 5)
    #expect(DrinkType.wine.defaultVolumeOunces == 5)
    #expect(DrinkType.wine.defaultABVPercent == 12)
    #expect(DrinkType.spirit.defaultVolumeOunces == 1.5)
    #expect(DrinkType.spirit.defaultABVPercent == 40)
    // A cocktail is the whole drink (ADR-0037): 4 oz at a mixed 15%, which is
    // the same 0.6 fl oz of ethanol as the 1.5 oz pour at 40% it is made from.
    #expect(DrinkType.cocktail.defaultVolumeOunces == 4)
    #expect(DrinkType.cocktail.defaultABVPercent == 15)
    #expect(DrinkType.other.defaultVolumeOunces == 8)
    #expect(DrinkType.other.defaultABVPercent == 10)
  }

  /// The one-drink invariant, now a settled decision rather than a discrepancy:
  /// every type with a real serving size opens at almost exactly 1.0 standard
  /// drink. Spirit moved from the 1 oz shot (0.67) to the 1.5 oz shot, which at
  /// 40% is 0.6 fl oz of ethanol — the US definition exactly.
  /// See docs/decisions/0005-spirit-defaults-to-the-1_5-oz-shot.md.
  @Test("Every type with a real serving size defaults to 1.0 standard drink")
  func defaultsHitTheOneDrinkInvariant() {
    for type in [DrinkType.beer, .wine, .spirit, .cocktail] {
      #expect(abs(drinks(type) - 1.0) < 0.01, "\(type.displayName) should open at one drink")
    }
    // The cocktail's default is spirit's standard pour mixed to a glass
    // (ADR-0037), so the two defaults hold the same ethanol by construction —
    // 4 × 15 and 1.5 × 40 are the same product — not merely the same rounding.
    #expect(abs(drinks(.cocktail) - drinks(.spirit)) < 1e-9)
  }

  /// Other is the deliberate exception, not an oversight: it has no presets and
  /// no typical serving to anchor to, so its default seeds the Custom field
  /// rather than describing a real drink.
  @Test("Other is exempt from the one-drink invariant")
  func otherIsExempt() {
    #expect(abs(drinks(.other) - 1.3333) < 0.01)
  }

  /// The pre-selected pill and the default volume have to agree, because the
  /// pill's volume is what `DrinkDraft.volumeOunces` actually uses. Before these
  /// were derived from each other, changing one silently did nothing.
  ///
  /// Iterates `selectableCases`, not `allCases`: pills exist only for types the
  /// sheet offers, and `.unspecified` deliberately has none (ADR-0023) — it is
  /// covered by its own assertion in `sizeOptions` below.
  @Test("The default pill matches the default volume for every type")
  func defaultPillMatchesDefaultVolume() {
    for type in DrinkType.selectableCases {
      let selected = type.defaultSizeOption.volumeOunces ?? type.defaultVolumeOunces
      #expect(selected == type.defaultVolumeOunces, "\(type.displayName) pill disagrees")
    }
    #expect(DrinkType.spirit.defaultSizeOption.label == "1.5 oz shot")
    // The middle pill, not the first: ADR-0005 freed position to be about
    // presentation, and this is the first type whose default is not first.
    #expect(DrinkType.cocktail.defaultSizeOption.label == "4 oz")
    #expect(DrinkType.other.defaultSizeOption.isCustom)
  }

  /// A structural pin against ADR-0022's failure: no pill the sheet offers
  /// may record a zero volume, and a draft opened on any selectable type is
  /// a drink that can be repeated. A future Custom-only or 0 oz pill would
  /// otherwise mint the "Other, 0oz" row by design rather than by bug.
  @Test("Every offered size is a real size, and every type opens repeatable")
  func everyPillHasVolume() {
    for type in DrinkType.selectableCases {
      for option in type.sizeOptions where !option.isCustom {
        #expect((option.volumeOunces ?? 0) > 0, "\(type.displayName): \(option.label)")
      }
      let draft = DrinkDraft(type: type)
      #expect(draft.makeLoggedDrink(region: .unitedStates).isRepeatable, "\(type.displayName) opens unrepeatable")
    }
  }

  private func drinks(_ type: DrinkType) -> Double {
    StandardDrink.count(
      volumeOunces: type.defaultVolumeOunces,
      abvPercent: type.defaultABVPercent
    )
  }

  @Test("Only Other is custom-only")
  func sizeOptions() {
    // Beer dropped the 22 oz bottle and later gained the 40 oz (ADR-0035):
    // the can, the pint, the forty, and Custom.
    #expect(DrinkType.beer.sizeOptions.count == 4)
    #expect(!DrinkType.beer.sizeOptions.contains { $0.volumeOunces == 22 })
    #expect(DrinkType.beer.sizeOptions.contains { $0.volumeOunces == 40 && $0.label == "40 oz bottle" })
    #expect(DrinkType.wine.sizeOptions.count == 3)
    #expect(DrinkType.spirit.sizeOptions.count == 4)
    // A cocktail's pills are glass sizes — the three the owner named, in
    // ascending order, with no vessel noun (ADR-0037) — and none is the spirit
    // pour ADR-0035 offered, so no label can be read under the old model.
    #expect(DrinkType.cocktail.sizeOptions.count == 4)
    #expect(DrinkType.cocktail.sizeOptions.map(\.volumeOunces) == [3, 4, 6, nil])
    #expect(DrinkType.cocktail.sizeOptions.dropLast().map(\.label) == ["3 oz", "4 oz", "6 oz"])
    #expect(!DrinkType.cocktail.sizeOptions.contains { $0.label.contains("spirit") })
    #expect(DrinkType.other.sizeOptions == [.custom])
    // Every type the sheet offers can reach Custom, so no size is unreachable.
    for type in DrinkType.selectableCases {
      #expect(type.sizeOptions.contains(.custom))
    }
    // The untyped drink is the one type with no sizes at all, which is the
    // point of it: the sheet hides the size section until a type is chosen,
    // and a Custom pill there would invite editing the standard-drink
    // definition (ADR-0023).
    #expect(DrinkType.unspecified.sizeOptions.isEmpty)
  }

  /// The glyphs are catalog symbols now (ADR-0036), and the catalog is built
  /// by `scripts/make-drink-symbols.py` from a fixed list of names. This pins
  /// the package's side of that contract: every type names a `tally.` symbol,
  /// no two share one, and the two companions are in the same list the
  /// generator writes — so a renamed case cannot silently render nothing.
  @Test("Every type names its own catalog symbol")
  func symbolNames() {
    let names = DrinkType.allCases.map(\.symbolName)
    #expect(Set(names).count == names.count)
    for name in names + [DrinkType.Symbol.health, DrinkType.Symbol.alcoholFree] {
      #expect(name.hasPrefix("tally."), "\(name) is not a catalog symbol")
      #expect(DrinkType.Symbol.all.contains(name), "\(name) is not in the generator's list")
    }
    #expect(DrinkType.Symbol.all.count == 8)
    #expect(Set(DrinkType.Symbol.all).count == 8)
    // The untyped drink is a measure, not a vessel — its own glyph, shared
    // with nothing.
    #expect(DrinkType.unspecified.symbolName == DrinkType.Symbol.standard)
  }
}

@Suite("Drink draft")
struct DrinkDraftTests {

  /// Region is a display lens, not a property of the drink. An entry logged under
  /// one region must re-express in whatever region the caller asks for, otherwise
  /// totals would sum UK units and US standard drinks together.
  @Test("Totals use the caller's region, not the one stamped on the entry")
  func regionIsADisplayLens() {
    let loggedUnderUK = LoggedDrink(
      type: .beer,
      volumeOunces: 12,
      abvPercent: 5,
      region: .unitedKingdom
    )
    #expect(abs(loggedUnderUK.standardDrinks(in: .unitedStates) - 1.0) < 0.001)
    #expect(abs(loggedUnderUK.standardDrinks(in: .unitedKingdom) - 1.75) < 0.01)
    #expect(abs(loggedUnderUK.standardDrinks(in: .australia) - 1.4) < 0.01)

    // The underlying alcohol is identical regardless of the lens.
    #expect(abs(loggedUnderUK.gramsOfAlcohol - 14.0) < 0.05)
  }

  @Test("A mixed-region history sums coherently in one unit")
  func mixedHistorySumsCoherently() {
    let drinks = [
      LoggedDrink(type: .beer, volumeOunces: 12, abvPercent: 5, region: .unitedStates),
      LoggedDrink(type: .beer, volumeOunces: 12, abvPercent: 5, region: .unitedKingdom)
    ]
    // Two identical beers are two US standard drinks, whatever they were logged under.
    let inUS = drinks.reduce(0) { $0 + $1.standardDrinks(in: .unitedStates) }
    #expect(abs(inUS - 2.0) < 0.001)

    let inUK = drinks.reduce(0) { $0 + $1.standardDrinks(in: .unitedKingdom) }
    #expect(abs(inUK - 3.5) < 0.02)
  }

  @Test("A fresh draft is immediately loggable with the type's defaults")
  func freshDraft() {
    let draft = DrinkDraft(type: .beer)
    #expect(draft.volumeOunces == 12)
    #expect(draft.abvPercent == 5)
    #expect(draft.editingEntryID == nil)
    #expect(abs(draft.standardDrinks(region: .unitedStates) - 1.0) < 0.0001)
  }

  /// The end-to-end payoff of ADR-0005, at the layer the user actually touches:
  /// tapping Spirit and logging without adjusting anything records one drink.
  @Test("A fresh spirit draft opens on the 1.5 oz shot and reads as one drink")
  func freshSpiritDraft() {
    let draft = DrinkDraft(type: .spirit)
    #expect(draft.selectedSize.label == "1.5 oz shot")
    #expect(draft.volumeOunces == 1.5)
    #expect(draft.abvPercent == 40)
    #expect(abs(draft.standardDrinks(region: .unitedStates) - 1.0) < 0.0001)
  }

  @Test("Other opens on the Custom pill seeded with 8 oz")
  func otherDraft() {
    let draft = DrinkDraft(type: .other)
    #expect(draft.selectedSize.isCustom)
    #expect(draft.volumeOunces == 8)
  }

  @Test("Editing an entry restores its preset pill when one matches")
  func editRestoresPreset() {
    let entry = LoggedDrink(type: .beer, volumeOunces: 16, abvPercent: 6)
    let draft = DrinkDraft(editing: entry)
    #expect(draft.selectedSize.label == "16 oz pint")
    #expect(draft.abvPercent == 6)
    #expect(draft.editingEntryID == entry.id)
  }

  @Test("Editing an off-preset volume falls back to Custom")
  func editFallsBackToCustom() {
    let entry = LoggedDrink(type: .beer, volumeOunces: 13.5, abvPercent: 5)
    let draft = DrinkDraft(editing: entry)
    #expect(draft.selectedSize.isCustom)
    #expect(draft.customVolumeOunces == 13.5)
    #expect(draft.volumeOunces == 13.5)
  }

  @Test("Quantity produces that many separate entries with distinct identities")
  func quantityMakesSeparateEntries() {
    var draft = DrinkDraft(type: .beer)
    draft.quantity = 3
    let drinks = draft.makeLoggedDrinks(region: .unitedStates)

    #expect(drinks.count == 3)
    // Distinct ids, so each stays individually editable and removable.
    #expect(Set(drinks.map(\.id)).count == 3)
    // Same drink, so they contribute equally.
    #expect(drinks.allSatisfy { $0.volumeOunces == 12 && $0.abvPercent == 5 })
    #expect(abs(drinks.reduce(0) { $0 + $1.standardDrinks(in: .unitedStates) } - 3.0) < 0.001)
    // Staggered so ordering is deterministic, but only just.
    let times = drinks.map(\.loggedAt).sorted()
    #expect(times == drinks.map(\.loggedAt))
    #expect(times.last!.timeIntervalSince(times.first!) == 2)
  }

  @Test("Quantity is ignored when editing, and never goes below one")
  func quantityBounds() {
    let existing = LoggedDrink(type: .wine, volumeOunces: 5, abvPercent: 12)
    var editing = DrinkDraft(editing: existing)
    editing.quantity = 4
    // Editing one entry must not fan it out into four.
    #expect(editing.makeLoggedDrinks(region: .unitedStates).count == 1)
    #expect(editing.makeLoggedDrinks(region: .unitedStates).first?.id == existing.id)

    var zero = DrinkDraft(type: .beer)
    zero.quantity = 0
    #expect(zero.makeLoggedDrinks(region: .unitedStates).count == 1)
  }

  @Test("Quick count seeds from the most-logged type at its last-logged size")
  func quickCountSeedsFromHistory() {
    let history = [
      LoggedDrink(loggedAt: Date(timeIntervalSince1970: 1_000), type: .wine, volumeOunces: 5, abvPercent: 12),
      LoggedDrink(loggedAt: Date(timeIntervalSince1970: 3_000), type: .wine, volumeOunces: 8, abvPercent: 13),
      LoggedDrink(loggedAt: Date(timeIntervalSince1970: 2_000), type: .beer, volumeOunces: 12, abvPercent: 5)
    ]
    let draft = DrinkDraft.quickCount(3, from: history)
    #expect(draft.type == .wine)
    #expect(draft.volumeOunces == 8)
    #expect(draft.abvPercent == 13)
    #expect(draft.quantity == 3)
    #expect(draft.editingEntryID == nil)
    #expect(draft.makeLoggedDrinks(region: .unitedStates).count == 3)
  }

  @Test("Quick count with no history is beer's defaults — one standard drink each")
  func quickCountEmptyHistory() {
    let draft = DrinkDraft.quickCount(2, from: [])
    #expect(draft.type == .beer)
    #expect(abs(draft.standardDrinks(region: .unitedStates) - 1.0) < 0.01)
    #expect(draft.quantity == 2)
  }

  @Test("Quick count never produces fewer than one drink")
  func quickCountClampsToOne() {
    #expect(DrinkDraft.quickCount(0, from: []).quantity == 1)
    #expect(DrinkDraft.quickCount(-3, from: []).quantity == 1)
  }

  @Test("A zero-volume row never becomes the template, marker or no marker")
  func quickCountRefusesAZeroTemplate() {
    // The shape a Health import has, built through the *plain* initializer so
    // `countedDrinks` is nil — a store shared with a build that predates the
    // attribute mirrors those rows back stripped of it, and the provenance
    // filter cannot see them (ADR-0022). Three of them outnumber the beer, so
    // `.other` legitimately wins the type; only the template is refused.
    let stripped = (1...3).map { index in
      LoggedDrink(
        loggedAt: Date(timeIntervalSince1970: Double(1_000 * index)),
        type: .other,
        volumeOunces: 0,
        abvPercent: 0
      )
    }
    let history = stripped + [
      LoggedDrink(loggedAt: Date(timeIntervalSince1970: 500), type: .beer, volumeOunces: 12, abvPercent: 5)
    ]

    let draft = DrinkDraft.quickCount(1, from: history)
    #expect(draft.type == .other)
    #expect(draft.volumeOunces == DrinkType.other.defaultVolumeOunces)
    #expect(draft.abvPercent == DrinkType.other.defaultABVPercent)
    #expect(draft.standardDrinks(region: .unitedStates) > 0)
  }

  @Test("The refusal does not reach a real drink the user logged at 0%")
  func quickCountRepeatsADeliberateZeroStrength() {
    // A real size at 0% is a drink someone chose to record that way. Rewriting
    // it to the type's default strength would log alcohol they did not have,
    // so it stays repeatable — volume alone separates the two cases.
    let history = [
      LoggedDrink(loggedAt: Date(timeIntervalSince1970: 1_000), type: .other, volumeOunces: 12, abvPercent: 0)
    ]
    let draft = DrinkDraft.quickCount(1, from: history)
    #expect(draft.type == .other)
    #expect(draft.volumeOunces == 12)
    #expect(draft.abvPercent == 0)
  }

  @Test("No count-first seed ever writes a drink with no size")
  func quickCountAlwaysHasVolume() {
    let histories: [[LoggedDrink]] = [
      [],
      [LoggedDrink.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: Date())],
      [LoggedDrink(type: .other, volumeOunces: 0, abvPercent: 0)],
      [LoggedDrink(type: .spirit, volumeOunces: 1.5, abvPercent: 40)]
    ]
    for history in histories {
      let drink = DrinkDraft.quickCount(1, from: history).makeLoggedDrink(region: .unitedStates)
      #expect(drink.volumeOunces > 0)
      #expect(drink.isRepeatable)
    }
  }

    @Test("Repeating a drink copies it but makes a new entry")
  func repeatingADrink() {
    let original = LoggedDrink(
      loggedAt: Date(timeIntervalSince1970: 1_700_000_000),
      type: .beer,
      volumeOunces: 16,
      abvPercent: 6.5
    )
    let later = Date(timeIntervalSince1970: 1_700_003_600)
    let draft = DrinkDraft.repeating(original, region: original.region, at: later)

    #expect(draft.type == .beer)
    #expect(draft.volumeOunces == 16)
    #expect(draft.abvPercent == 6.5)
    #expect(draft.loggedAt == later)
    // Crucially not an edit — the original stays put.
    #expect(draft.editingEntryID == nil)
    #expect(draft.makeLoggedDrink(region: .unitedStates).id != original.id)
  }

  @Test("Changing type resets size and ABV to the new type's defaults")
  func changeType() {
    var draft = DrinkDraft(type: .beer)
    draft.abvPercent = 9
    draft.changeType(to: .wine)
    #expect(draft.volumeOunces == 5)
    #expect(draft.abvPercent == 12)
  }
}

@Suite("Trend aggregation")
struct TrendSummaryTests {

  private var calendar: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    return cal
  }

  private func day(_ offset: Int, from reference: Date) -> Date {
    calendar.date(byAdding: .day, value: offset, to: reference)!
  }

  @Test("Empty days are kept in the series with a zero total")
  func continuousAxis() {
    let today = Date(timeIntervalSince1970: 1_700_000_000)
    let entries = [
      LoggedDrink(loggedAt: today, type: .beer, volumeOunces: 12, abvPercent: 5),
      LoggedDrink(loggedAt: day(-2, from: today), type: .wine, volumeOunces: 5, abvPercent: 12)
    ]
    let totals = TrendSummary.dailyTotals(
      range: .week,
      endingOn: today,
      drinks: entries,
      region: .unitedStates,
      calendar: calendar
    )
    #expect(totals.count == 7)
    let dates: [Date] = totals.map(\.date)
    #expect(dates == dates.sorted())
    #expect(abs(TrendSummary.sum(totals) - 2.0) < 0.0001)
    #expect(TrendSummary.daysWithoutDrinks(totals) == 5)
    #expect(abs(TrendSummary.dailyAverage(totals) - 2.0 / 7.0) < 0.0001)
  }

  @Test("Multiple entries on one day sum together")
  func sameDaySum() {
    let today = Date(timeIntervalSince1970: 1_700_000_000)
    let entries = [
      LoggedDrink(loggedAt: today, type: .beer, volumeOunces: 12, abvPercent: 5),
      LoggedDrink(loggedAt: today, type: .beer, volumeOunces: 12, abvPercent: 5)
    ]
    let total = TrendSummary.total(
      for: today,
      in: entries,
      region: .unitedStates,
      calendar: calendar
    )
    #expect(abs(total - 2.0) < 0.0001)
  }

  @Test("Grouping puts newest day first and newest drink first within a day")
  func grouping() {
    let today = Date(timeIntervalSince1970: 1_700_000_000)
    let earlier = today.addingTimeInterval(-3600)
    let twoDaysAgo = day(-2, from: today)

    let groups = TrendSummary.groupedByDay(
      [
        LoggedDrink(loggedAt: earlier, type: .beer, volumeOunces: 12, abvPercent: 5),
        LoggedDrink(loggedAt: twoDaysAgo, type: .wine, volumeOunces: 5, abvPercent: 12),
        LoggedDrink(loggedAt: today, type: .spirit, volumeOunces: 1.5, abvPercent: 40)
      ],
      calendar: calendar
    )

    #expect(groups.count == 2)
    #expect(groups[0].day > groups[1].day)
    // Newest first within the day: the spirit was logged after the beer.
    #expect(groups[0].drinks.map(\.type) == [.spirit, .beer])
    #expect(abs(groups[0].total(in: .unitedStates) - 2.0) < 0.001)
  }

  @Test("Grouping omits days with nothing logged")
  func groupingOmitsEmptyDays() {
    let today = Date(timeIntervalSince1970: 1_700_000_000)
    let groups = TrendSummary.groupedByDay(
      [
        LoggedDrink(loggedAt: today, type: .beer, volumeOunces: 12, abvPercent: 5),
        LoggedDrink(loggedAt: day(-5, from: today), type: .beer, volumeOunces: 12, abvPercent: 5)
      ],
      calendar: calendar
    )
    // Five days apart, but only the two days with entries appear.
    #expect(groups.count == 2)
    #expect(TrendSummary.groupedByDay([], calendar: calendar).isEmpty)
  }

  @Test("Averages over an empty series do not divide by zero")
  func emptySeries() {
    #expect(TrendSummary.dailyAverage([]) == 0)
    #expect(TrendSummary.sum([]) == 0)
  }
}

@Suite("Imported Health drinks")
struct ImportedDrinkTests {

  @Test("A count-based drink is the same number in every region")
  func countIsRegionIndependent() {
    let imported = LoggedDrink.importedFromHealth(
      sampleID: UUID(),
      count: 3,
      loggedAt: Date()
    )
    for region in Region.allCases {
      #expect(imported.standardDrinks(in: region) == 3)
    }
  }

  @Test("A gram-based drink still re-expresses per region")
  func gramBasedStillLensed() {
    let beer = LoggedDrink(type: .beer, volumeOunces: 16, abvPercent: 5)
    #expect(beer.standardDrinks(in: .unitedStates) != beer.standardDrinks(in: .unitedKingdom))
  }

  @Test("Imported drinks never seed the quick-log template")
  func importedNeverSeeds() {
    let importedOnly = [
      LoggedDrink.importedFromHealth(sampleID: UUID(), count: 2, loggedAt: Date()),
      LoggedDrink.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: Date()),
    ]
    #expect(TrendSummary.mostLoggedType(in: importedOnly) == nil)

    // One real wine among many imported "other" shells: the wine wins, and the
    // most-recent lookup skips the shells too.
    let mixed = importedOnly + [LoggedDrink(type: .wine, volumeOunces: 5, abvPercent: 12)]
    #expect(TrendSummary.mostLoggedType(in: mixed) == .wine)
    #expect(TrendSummary.mostRecentDrink(ofType: .other, in: mixed) == nil)
  }

  @Test("An import is not repeatable; a real drink is")
  func importsAreNotRepeatable() {
    let imported = LoggedDrink.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: Date())
    #expect(!imported.isRepeatable)
    // Same shape with the marker stripped, which is what an older build's store
    // mirrors back — still refused, because volume is the test.
    #expect(!LoggedDrink(type: .other, volumeOunces: 0, abvPercent: 0).isRepeatable)
    #expect(LoggedDrink(type: .beer, volumeOunces: 12, abvPercent: 5).isRepeatable)
  }

  @Test("A negative external count clamps to zero rather than subtracting")
  func negativeCountClamps() {
    let imported = LoggedDrink.importedFromHealth(sampleID: UUID(), count: -2, loggedAt: Date())
    #expect(imported.standardDrinks(in: .unitedStates) == 0)
  }

  @Test("The imported summary line says where the drink came from")
  func importedSummaryLine() {
    let one = LoggedDrink.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: Date())
    let three = LoggedDrink.importedFromHealth(sampleID: UUID(), count: 3, loggedAt: Date())
    #expect(one.summaryLine == "From Apple Health, 1 drink")
    #expect(three.summaryLine == "From Apple Health, 3 drinks")
  }
}

@Suite("Long trend ranges")
struct LongTrendRangeTests {

  /// UTC and Gregorian so expected dates don't depend on the machine.
  private var calendar: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    return cal
  }

  private func date(_ y: Int, _ mo: Int, _ d: Int, _ h: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h))!
  }

  @Test("A quarter is 12 complete calendar weeks plus the current partial one")
  func quarterSpan() {
    // 2026-08-26 is a Wednesday; with a Sunday-first calendar the current week
    // began Sunday the 23rd, so the range starts 12 weeks before that.
    let today = date(2026, 8, 26)
    let start = TrendRange.quarter.startDate(endingOn: today, calendar: calendar)
    #expect(start == calendar.startOfDay(for: date(2026, 5, 31)))

    let totals = TrendSummary.dailyTotals(
      range: .quarter, endingOn: today, drinks: [], region: .unitedStates, calendar: calendar
    )
    // 12 full weeks + Sunday..Wednesday of the current week.
    #expect(totals.count == 12 * 7 + 4)

    let buckets = TrendSummary.bucketed(totals, by: .weekOfYear, calendar: calendar)
    #expect(buckets.count == 13)
    #expect(buckets.allSatisfy { calendar.dateInterval(of: .weekOfYear, for: $0.start)?.start == $0.start })
    #expect(buckets.dropLast().allSatisfy { $0.dayCount == 7 })
    #expect(buckets.last?.dayCount == 4)
  }

  @Test("Week starts follow the calendar's first weekday, Monday-first included")
  func quarterRespectsFirstWeekday() {
    var monday = calendar
    monday.firstWeekday = 2
    let today = date(2026, 8, 26)
    let start = TrendRange.quarter.startDate(endingOn: today, calendar: monday)
    // Monday-first: the current week began Monday the 24th; 12 weeks earlier
    // is Monday June 1st.
    #expect(start == monday.startOfDay(for: date(2026, 6, 1)))
  }

  @Test("A year is 11 complete calendar months plus the current partial one")
  func yearSpan() {
    let today = date(2026, 8, 26)
    let start = TrendRange.year.startDate(endingOn: today, calendar: calendar)
    #expect(start == calendar.startOfDay(for: date(2025, 9, 1)))

    let totals = TrendSummary.dailyTotals(
      range: .year, endingOn: today, drinks: [], region: .unitedStates, calendar: calendar
    )
    let buckets = TrendSummary.bucketed(totals, by: .month, calendar: calendar)
    #expect(buckets.count == 12)
    #expect(buckets.first?.start == calendar.startOfDay(for: date(2025, 9, 1)))
    #expect(buckets.first?.dayCount == 30)
    #expect(buckets.last?.start == calendar.startOfDay(for: date(2026, 8, 1)))
    #expect(buckets.last?.dayCount == 26)
  }

  @Test("A midnight daylight-saving change drifts nothing: every day keeps its total")
  func midnightTransitionKeepsEveryDay() {
    // Chile moves its clocks at 00:00 on 2026-09-06, so that day starts at
    // 01:00 and has no midnight. The 1.2 day loop chained from that stamp and
    // never matched another day's key; this pins both halves of the fix.
    var santiago = Calendar(identifier: .gregorian)
    santiago.timeZone = TimeZone(identifier: "America/Santiago")!
    santiago.firstWeekday = 1
    func noon(_ month: Int, _ day: Int) -> Date {
      santiago.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }
    let drinks = [noon(9, 6), noon(9, 7), noon(9, 16)].map {
      LoggedDrink(loggedAt: $0, type: .beer, volumeOunces: 12, abvPercent: 5)
    }

    let month = TrendSummary.dailyTotals(
      range: .month, endingOn: noon(9, 26), drinks: drinks, region: .unitedStates, calendar: santiago
    )
    #expect(month.count == 30)
    #expect(abs(month.reduce(0) { $0 + $1.standardDrinks } - 3.0) < 0.0001)
    #expect(month.last?.date == santiago.startOfDay(for: noon(9, 26)))

    // The week that begins on the transition day is seven days long and
    // therefore complete, so the three beers average over twelve weeks.
    let quarter = TrendSummary.dailyTotals(
      range: .quarter, endingOn: noon(10, 16), drinks: drinks, region: .unitedStates, calendar: santiago
    )
    let buckets = TrendSummary.bucketed(quarter, by: .weekOfYear, calendar: santiago)
    let transitionWeek = buckets.first { santiago.isDate($0.start, inSameDayAs: noon(9, 6)) }
    #expect(transitionWeek?.dayCount == 7)
    let average = TrendSummary.bucketAverage(buckets, unit: .weekOfYear, calendar: santiago)
    #expect(average.map { abs($0 - 3.0 / 12) < 0.0001 } == true)
  }

  @Test("Buckets sum their days, and empty weeks stay in the series as zero")
  func bucketSums() {
    let today = date(2026, 8, 26)
    let drinks = [
      // Two beers in the current partial week.
      LoggedDrink(loggedAt: date(2026, 8, 24), type: .beer, volumeOunces: 12, abvPercent: 5),
      LoggedDrink(loggedAt: date(2026, 8, 25), type: .beer, volumeOunces: 12, abvPercent: 5),
      // One in the first week of the range.
      LoggedDrink(loggedAt: date(2026, 6, 2), type: .beer, volumeOunces: 12, abvPercent: 5),
    ]
    let totals = TrendSummary.dailyTotals(
      range: .quarter, endingOn: today, drinks: drinks, region: .unitedStates, calendar: calendar
    )
    let buckets = TrendSummary.bucketed(totals, by: .weekOfYear, calendar: calendar)
    #expect(buckets.count == 13)
    #expect(abs(buckets.first!.standardDrinks - 1.0) < 0.0001)
    #expect(abs(buckets.last!.standardDrinks - 2.0) < 0.0001)
    #expect(buckets.dropFirst().dropLast().allSatisfy { $0.standardDrinks == 0 })
    #expect(abs(TrendSummary.sum(totals) - 3.0) < 0.0001)
  }

  @Test("The bucket average uses completed buckets only")
  func bucketAverageExcludesPartial() {
    let today = date(2026, 8, 26)
    let drinks = [
      // Heavy partial week that must NOT drag the completed-week mean.
      LoggedDrink(loggedAt: date(2026, 8, 24), type: .beer, volumeOunces: 12, abvPercent: 5),
      LoggedDrink(loggedAt: date(2026, 8, 24), type: .beer, volumeOunces: 12, abvPercent: 5),
      // One drink in each of two completed weeks.
      LoggedDrink(loggedAt: date(2026, 8, 18), type: .beer, volumeOunces: 12, abvPercent: 5),
      LoggedDrink(loggedAt: date(2026, 8, 11), type: .beer, volumeOunces: 12, abvPercent: 5),
    ]
    let totals = TrendSummary.dailyTotals(
      range: .quarter, endingOn: today, drinks: drinks, region: .unitedStates, calendar: calendar
    )
    let buckets = TrendSummary.bucketed(totals, by: .weekOfYear, calendar: calendar)
    let average = TrendSummary.bucketAverage(buckets, unit: .weekOfYear, calendar: calendar)
    // 2 drinks over 12 completed weeks — the partial week's 2.0 is excluded.
    #expect(average != nil)
    #expect(abs(average! - 2.0 / 12.0) < 0.0001)
  }

  @Test("No completed bucket means no average line")
  func bucketAverageNilWhenAllPartial() {
    let today = date(2026, 8, 26)
    let partialWeek = [
      PeriodTotal(start: calendar.dateInterval(of: .weekOfYear, for: today)!.start,
                  standardDrinks: 2, dayCount: 4)
    ]
    #expect(TrendSummary.bucketAverage(partialWeek, unit: .weekOfYear, calendar: calendar) == nil)
  }

  /// Tokyo, Sunday-first, in the Japanese calendar a reader can choose in
  /// Settings, and the Gregorian one beside it for the expected lengths.
  private func tokyo(_ identifier: Calendar.Identifier) -> Calendar {
    var cal = Calendar(identifier: identifier)
    cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    cal.firstWeekday = 1
    return cal
  }

  /// The Japanese calendar starts its day count again with each era: Heisei
  /// on 1989-01-08, Reiwa on 2019-05-01. `periodLength` once counted day
  /// ordinals within the era, so a period that ended in a new era measured
  /// −11,040 days (April 2019) or −11,063 (the week of 28 April 2019), and no
  /// bucket that crossed an era could ever count as complete.
  @Test("A period that ends in a new Japanese era keeps its length")
  func periodLengthAcrossJapaneseEras() {
    let japanese = tokyo(.japanese)
    let gregorian = tokyo(.gregorian)
    func noon(_ y: Int, _ m: Int, _ d: Int) -> Date {
      gregorian.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }
    let april2019: Int? = TrendSummary.periodLength(of: .month, containing: noon(2019, 4, 15), calendar: japanese)
    let reiwaWeek: Int? = TrendSummary.periodLength(of: .weekOfYear, containing: noon(2019, 4, 30), calendar: japanese)
    let january1989: Int? = TrendSummary.periodLength(of: .month, containing: noon(1989, 1, 3), calendar: japanese)
    let heiseiWeek: Int? = TrendSummary.periodLength(of: .weekOfYear, containing: noon(1989, 1, 3), calendar: japanese)
    let thirty: Int? = 30
    let thirtyOne: Int? = 31
    let seven: Int? = 7
    #expect(april2019 == thirty)
    #expect(reiwaWeek == seven)
    #expect(january1989 == thirtyOne)
    #expect(heiseiWeek == seven)

    // Every month and every week from 1985 through 2030, both era changes
    // among them, measures what it measures in the Gregorian calendar.
    var mismatches: [String] = []
    let stop = noon(2031, 1, 1)
    for unit in [Calendar.Component.month, .weekOfYear] {
      var start = gregorian.dateInterval(of: unit, for: noon(1985, 1, 1))!.start
      while start < stop {
        let inJapanese = TrendSummary.periodLength(of: unit, containing: start, calendar: japanese)
        let inGregorian = TrendSummary.periodLength(of: unit, containing: start, calendar: gregorian)
        if inJapanese != inGregorian {
          mismatches.append("\(unit) at \(start): \(String(describing: inJapanese))")
        }
        start = gregorian.dateInterval(of: unit, for: start)!.end
      }
    }
    #expect(mismatches.isEmpty, "\(mismatches.prefix(4))")
  }

  @Test("A month that ends in a new Japanese era counts toward the Year line")
  func bucketAverageAcrossJapaneseEra() {
    let japanese = tokyo(.japanese)
    let gregorian = tokyo(.gregorian)
    func noon(_ y: Int, _ m: Int, _ d: Int) -> Date {
      gregorian.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }
    // Twelve standard drinks, all in April 2019, the last month of Heisei. The
    // Year range ending 31 August 2019 holds twelve whole months, so the line
    // is one a month; leaving April out, as the era count did, gave zero.
    let wine = LoggedDrink(loggedAt: noon(2019, 4, 15), type: .wine, volumeOunces: 5, abvPercent: 12)
    let drinks = Array(repeating: wine, count: 12)
    let totals = TrendSummary.dailyTotals(
      range: .year, endingOn: noon(2019, 8, 31), drinks: drinks, region: .unitedStates, calendar: japanese
    )
    let months = TrendSummary.bucketed(totals, by: .month, calendar: japanese)
    let twelve: Int = 12
    #expect(months.count == twelve)
    let average: Double? = TrendSummary.bucketAverage(months, unit: .month, calendar: japanese)
    let one: Double = 1
    let tolerance: Double = 0.0001
    #expect(average.map { abs($0 - one) < tolerance } == true)
  }

  @Test("A year of mixed-region history sums under the current lens only")
  func regionLensOverAYear() {
    // Invariant 3: entries carry their logged region as provenance, but a
    // year-long total is always one region's number, never a mixed sum.
    let today = date(2026, 8, 26)
    let drinks = [
      LoggedDrink(loggedAt: date(2025, 10, 10), type: .beer, volumeOunces: 12, abvPercent: 5, region: .unitedKingdom),
      LoggedDrink(loggedAt: date(2026, 3, 3), type: .beer, volumeOunces: 12, abvPercent: 5, region: .australia),
      LoggedDrink(loggedAt: date(2026, 8, 20), type: .beer, volumeOunces: 12, abvPercent: 5, region: .unitedStates),
    ]
    let totals = TrendSummary.dailyTotals(
      range: .year, endingOn: today, drinks: drinks, region: .unitedStates, calendar: calendar
    )
    // Three identical beers = exactly 3.0 US standard drinks, regardless of
    // the regions they were logged under.
    #expect(abs(TrendSummary.sum(totals) - 3.0) < 0.0001)
  }

  @Test("Rolling ranges are unchanged: week is 7 days, month 30")
  func rollingRangesUnchanged() {
    let today = date(2026, 8, 26)
    for (range, count) in [(TrendRange.week, 7), (.month, 30)] {
      let totals = TrendSummary.dailyTotals(
        range: range, endingOn: today, drinks: [], region: .unitedStates, calendar: calendar
      )
      #expect(totals.count == count)
      #expect(totals.last?.date == calendar.startOfDay(for: today))
    }
  }
}

@Suite("Import adoption")
struct ImportAdoptionTests {

  @Test("Only single-count imports are adoptable")
  func adoptabilityBoundary() {
    let one = LoggedDrink.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: Date())
    let three = LoggedDrink.importedFromHealth(sampleID: UUID(), count: 3, loggedAt: Date())
    let typed = LoggedDrink(type: .beer, volumeOunces: 12, abvPercent: 5)
    #expect(one.isAdoptable)
    #expect(!three.isAdoptable)
    #expect(!typed.isAdoptable)
  }

  @Test("Adoption keeps identity, time, and the external sample id")
  func adoptionPreservesTheRecord() {
    let sampleID = UUID()
    let loggedAt = Date(timeIntervalSince1970: 1_700_000_000)
    let imported = LoggedDrink.importedFromHealth(sampleID: sampleID, count: 1, loggedAt: loggedAt)

    let adopted = imported.adopting(
      type: .wine, volumeOunces: 5, abvPercent: 12, region: .unitedStates
    )

    #expect(adopted.id == imported.id)
    #expect(adopted.loggedAt == loggedAt)
    // The sample id survives on purpose: it is the dedup key that stops a
    // re-import from resurrecting the count, and it keeps the entry out of
    // the HealthKit backfill (ADR-0016).
    #expect(adopted.healthKitSampleID == sampleID)
    #expect(adopted.countedDrinks == nil)
    #expect(!adopted.isImportedFromHealth)
  }

  @Test("An adopted drink counts by its physical facts, under any lens")
  func adoptionJoinsTheMath() {
    let imported = LoggedDrink.importedFromHealth(sampleID: UUID(), count: 1, loggedAt: Date())
    // As an import it is 1 in every region.
    #expect(imported.standardDrinks(in: .unitedKingdom) == 1)

    let adopted = imported.adopting(
      type: .beer, volumeOunces: 12, abvPercent: 5, region: .unitedStates
    )
    // Adopted, it is a 12oz 5% beer: 1.0 US standard drinks but ~1.75 UK
    // units — the region lens applies because the facts now exist.
    #expect(abs(adopted.standardDrinks(in: .unitedStates) - 1.0) < 0.0001)
    #expect(abs(adopted.standardDrinks(in: .unitedKingdom) - 1.75) < 0.01)
    #expect(adopted.summaryLine == "Beer, 12oz, 5% ABV")
  }
}

@Suite("Intent drafts")
struct IntentDraftTests {

  @Test("Nothing specified means the type's own defaults — identical to a widget tap")
  func defaultsMatchFastPath() throws {
    let intent = try #require(DrinkDraft.forIntent(type: .beer))
    let tap = DrinkDraft(type: .beer)
    #expect(intent.volumeOunces == tap.volumeOunces)
    #expect(intent.abvPercent == tap.abvPercent)
    #expect(intent.quantity == 1)
  }

  @Test("Specified size and strength are honored, including custom volumes")
  func specifiedValuesHonored() throws {
    let known = try #require(DrinkDraft.forIntent(type: .beer, volumeOunces: 16))
    #expect(known.volumeOunces == 16)

    let custom = try #require(DrinkDraft.forIntent(type: .wine, volumeOunces: 6.5, abvPercent: 13))
    #expect(custom.selectedSize == .custom)
    #expect(custom.volumeOunces == 6.5)
    #expect(custom.abvPercent == 13)
  }

  /// "Log a cocktail in Tallyist" is one standard drink at the defaults, and
  /// a spoken size is the whole drink, matched to its pill (ADR-0037). A
  /// spoken 1.5 — the pour, under the model ADR-0035 had — is honoured as
  /// stated, as Custom at the mixed strength: the intent records what was
  /// said, and the plausible under-count that follows is the trap ADR-0037
  /// accepts rather than second-guesses.
  @Test("A cocktail intent is one standard drink, and a spoken glass size finds its pill")
  func cocktailIntent() throws {
    let plain = try #require(DrinkDraft.forIntent(type: .cocktail))
    #expect(abs(plain.standardDrinks(region: .unitedStates) - 1.0) < 0.001)
    let tall = try #require(DrinkDraft.forIntent(type: .cocktail, volumeOunces: 6))
    #expect(tall.selectedSize.label == "6 oz")
    #expect(tall.volumeOunces == 6)
    let pour = try #require(DrinkDraft.forIntent(type: .cocktail, volumeOunces: 1.5))
    #expect(pour.selectedSize == .custom)
    #expect(abs(pour.standardDrinks(region: .unitedStates) - 0.375) < 0.001)
  }

  @Test("A non-finite size falls back to the type's default, as strength does")
  func nonFiniteSizeFallsBack() throws {
    let infinite = try #require(DrinkDraft.forIntent(type: .beer, volumeOunces: .infinity))
    #expect(infinite.volumeOunces == DrinkType.beer.defaultVolumeOunces)
    let nan = try #require(DrinkDraft.forIntent(type: .beer, volumeOunces: .nan))
    #expect(nan.volumeOunces == DrinkType.beer.defaultVolumeOunces)
  }

  @Test("A batch logged just before midnight stays on its day, every stamp distinct")
  func batchNeverCrossesMidnight() throws {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    let late = utc.date(
      from: DateComponents(year: 2026, month: 9, day: 1, hour: 23, minute: 59, second: 50)
    )!
    var draft = DrinkDraft(type: .beer, loggedAt: late)
    draft.quantity = 12
    let drinks = draft.makeLoggedDrinks(region: .unitedStates, calendar: utc)
    #expect(drinks.count == 12)
    #expect(drinks.allSatisfy { utc.isDate($0.loggedAt, inSameDayAs: late) })
    #expect(Set(drinks.map(\.loggedAt)).count == 12)
    // Nowhere near midnight, the first drink keeps the stated time.
    let early = utc.date(from: DateComponents(year: 2026, month: 9, day: 1, hour: 20))!
    var afternoon = DrinkDraft(type: .beer, loggedAt: early)
    afternoon.quantity = 3
    #expect(afternoon.makeLoggedDrinks(region: .unitedStates, calendar: utc).first?.loggedAt == early)
  }

  @Test("ABV clamps to the type's slider range, volume must be positive")
  func boundsMatchTheApp() throws {
    let strong = try #require(DrinkDraft.forIntent(type: .beer, abvPercent: 90))
    #expect(strong.abvPercent == DrinkType.beer.abvRange.upperBound)

    let zero = try #require(DrinkDraft.forIntent(type: .beer, volumeOunces: 0))
    #expect(zero.volumeOunces == DrinkType.beer.defaultVolumeOunces)

    let negative = try #require(DrinkDraft.forIntent(type: .beer, volumeOunces: -4))
    #expect(negative.volumeOunces == DrinkType.beer.defaultVolumeOunces)
  }

  /// The log may under-record; it must never over-record. A Shortcuts
  /// automation whose count evaluates to zero — or a spoken "none" — has to
  /// write nothing, not round up to one drink the user never had.
  @Test("A request for no drinks produces no draft, never one drink")
  func zeroQuantityRefusesToInvent() {
    #expect(DrinkDraft.forIntent(type: .beer, quantity: 0) == nil)
    #expect(DrinkDraft.forIntent(type: .beer, quantity: -3) == nil)
  }

  @Test("Quantity clamps down to the ceiling and produces that many entries")
  func quantityClampsDown() throws {
    let capped = try #require(DrinkDraft.forIntent(type: .beer, quantity: 500))
    #expect(capped.quantity == DrinkDraft.intentQuantityLimit)

    let three = try #require(DrinkDraft.forIntent(type: .beer, quantity: 3))
    #expect(three.makeLoggedDrinks(region: .unitedStates).count == 3)
  }

  /// A non-finite ABV would otherwise survive min/max and reach the draft.
  @Test("A non-finite strength falls back to the type's default")
  func nonFiniteABVIgnored() throws {
    let nan = try #require(DrinkDraft.forIntent(type: .beer, abvPercent: .nan))
    #expect(nan.abvPercent == DrinkType.beer.defaultABVPercent)

    let infinite = try #require(DrinkDraft.forIntent(type: .beer, abvPercent: .infinity))
    #expect(infinite.abvPercent == DrinkType.beer.defaultABVPercent)
  }
}

/// ADR-0020: the package owns the names the user reads, resolved through
/// `Bundle.module`. These pin the parts a silent regression would break.
@Suite("Package localization")
struct PackageLocalizationTests {

  @Test("The resource bundle exists and carries the string catalog")
  func bundleCarriesTheCatalog() throws {
    // Bundle.module traps if the bundle is missing, so reaching this line is
    // itself the assertion that resource processing is still wired up.
    let bundle = Bundle.module
    #expect(bundle.bundleURL.lastPathComponent.contains("DrinkTrackerCore"))

    // Which form depends on the build system, not on the package. SwiftPM's
    // native build system copies the catalog verbatim; Swift Build — Xcode's
    // engine, and `swift test`'s default from Swift 6.4 — compiles it to
    // en.lproj/Localizable.strings, which is also what ships. Either way the
    // file has to be in the bundle: if this resource vanishes, every display
    // name silently becomes its own key.
    let catalog = bundle.url(forResource: "Localizable", withExtension: "xcstrings")
    let compiled = bundle.url(forResource: "Localizable", withExtension: "strings")
    #expect(catalog != nil || compiled != nil, "the package's string catalog is not in the bundle")
  }

  /// The keys of the catalog as it is written, read from the source tree.
  ///
  /// Not from `Bundle.module`, because only one of the two build systems leaves
  /// an `.xcstrings` there to parse (the test above; ADR-0020's amendment), and
  /// a test that reads the bundle passes on one toolchain and fails on the
  /// other. The tests that call this are about the keys a person typed — the
  /// file `xcstringstool generate-symbols` reads — so they read that file, and
  /// get one answer from either build.
  ///
  /// `#filePath` is where this file was compiled, so this holds wherever the
  /// tests are built and run from one checkout, which is the only way they run:
  /// no scheme or test plan includes the package's own tests.
  private static func sourceCatalogKeys() throws -> Set<String> {
    let catalog = URL(fileURLWithPath: #filePath)  // …/Tests/DrinkTrackerCoreTests/<this file>
      .deletingLastPathComponent()                 // …/Tests/DrinkTrackerCoreTests
      .deletingLastPathComponent()                 // …/Tests
      .deletingLastPathComponent()                 // the package root
      .appendingPathComponent("Sources/DrinkTrackerCore/Resources/Localizable.xcstrings")
    let data = try Data(contentsOf: catalog)
    let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    let strings = try #require(json["strings"] as? [String: Any], "the catalog has no strings table")
    // An empty table would let the collision test pass having compared nothing.
    try #require(!strings.isEmpty, "the catalog has no keys")
    return Set(strings.keys)
  }

  /// Every key the code asks for must exist in the catalog. A lookup with no
  /// entry still *works* — it falls back to the key — so nothing fails until
  /// a translator finds half the app missing from their file.
  @Test("Every display string the code produces is a key in the catalog")
  func catalogCoversTheDisplayStrings() throws {
    let keys = try Self.sourceCatalogKeys()

    // Plain names, exactly as written.
    for type in DrinkType.allCases {
      #expect(keys.contains(type.displayName), "missing drink type: \(type.displayName)")
    }
    for region in Region.allCases {
      #expect(keys.contains(region.displayName), "missing region: \(region.displayName)")
      #expect(keys.contains(region.shortName), "missing short name: \(region.shortName)")
      #expect(keys.contains(region.unitName), "missing unit: \(region.unitName)")
      #expect(keys.contains(region.unitNamePlural), "missing plural unit: \(region.unitNamePlural)")
    }
    // Argument-bearing keys are checked by their catalog form rather than by a
    // rendered example. That form is what `String.LocalizationValue` builds:
    // plain `%@` in source order, never positional.
    for key in ["%@, %@oz, %@%% ABV", "From Apple Health, 1 drink",
                "One standard drink",
                "From Apple Health, %@ drinks", "%@ standard drink",
                "%@ standard drinks", "%@ unit", "%@ units",
                "Approximately %@ standard drink", "Approximately %@ standard drinks",
                "Approximately %@ unit", "Approximately %@ units",
                "No alcohol recorded", "Imported drink"] {
      #expect(keys.contains(key), "missing key: \(key)")
    }

    // A positional specifier in a *key* is a silent localization failure, and
    // the reason this assertion exists: the ABV line was once filed under
    // "%1$@, %2$@oz, %3$@%% ABV", which no lookup ever asks for. English still
    // rendered — the fallback is the key itself, interpolated — so nothing
    // looked wrong until a translation simply failed to appear. Positional
    // specifiers belong in a localization's value, never in the key.
    for key in keys {
      #expect(
        key.range(of: "%[0-9]+\\$", options: .regularExpression) == nil,
        "key carries a positional specifier and can never be looked up: \(key)"
      )
    }
  }

  /// The build failure this test exists to prevent: `xcstringstool
  /// generate-symbols` derives a Swift symbol from every key and folds case, so
  /// two keys differing only in capitalisation are a hard error — not a warning,
  /// and not visible until a CI build compiles the catalog. ADR-0023 hit it by
  /// adding "Standard drink" beside the region unit name "standard drink".
  ///
  /// Same family as the "≈" collision recorded in `StandardDrink.liveEstimate`:
  /// what the symbol generator ignores is what makes two distinct keys the same
  /// key. This checks the axis that is mechanical; the app and widget catalogs
  /// are not covered because only the package generates symbols.
  ///
  /// Whether `swift test` reaches this test depends on the build system. Swift
  /// Build runs that same generator over the source catalog, so from Swift 6.4
  /// the collision stops the build first, with the generator's own error. The
  /// native build system generates no symbols, so there — CI's domain job,
  /// until its runner image moves — this test is the only thing at tier 1 that
  /// fails. Both were checked by adding ADR-0023's key to a scratch copy.
  @Test("No two keys in the package catalog differ only by case")
  func catalogKeysCannotCollideAsSymbols() throws {
    let keys = try Self.sourceCatalogKeys()

    var byFoldedCase: [String: [String]] = [:]
    for key in keys {
      byFoldedCase[key.lowercased(), default: []].append(key)
    }
    for (folded, colliding) in byFoldedCase {
      #expect(
        colliding.count == 1,
        "these keys generate one symbol and fail the build: \(colliding.sorted()) (as \(folded))"
      )
    }
  }

  @Test("The export's header never localizes, whatever the values do")
  func exportHeaderStaysMachineReadable() {
    // ADR-0015 pinned the column layout as a contract; ADR-0020 localizes the
    // values only. This is that split, asserted.
    #expect(LogExport.header == "date,time,entry,volume_oz,abv_percent,standard_drinks,unit,source")
    #expect(LogExport.appName == "Tallyist")
    #expect(LogExport.healthName == "Apple Health")
  }
}

@Suite("The untyped standard drink")
struct UntypedStandardDrinkTests {

  @Test("One standard drink is exactly one standard drink, in every region")
  func exactlyOneAtLogTime() {
    for region in Region.allCases {
      let drink = LoggedDrink.standardDrink(in: region)
      #expect(
        abs(drink.standardDrinks(in: region) - 1.0) < 0.0001,
        "\(region.displayName) logged \(drink.standardDrinks(in: region))"
      )
    }
  }

  /// The ADR-0022 guard, restated for the shape ADR-0023 introduces. An untyped
  /// drink carries real facts precisely so that it can never be mistaken for the
  /// empty "Other, 0oz, 0%" rows of the field bug — including by a build that
  /// predates `.unspecified` and decodes the type to `.other`.
  @Test("An untyped drink has a real volume, so it is a safe template")
  func carriesRealFacts() {
    for region in Region.allCases {
      let drink = LoggedDrink.standardDrink(in: region)
      #expect(drink.volumeOunces > 0)
      #expect(drink.isRepeatable)
    }
  }

  @Test("Read by a build that cannot see the type, it still totals one drink")
  func degradesToCorrectArithmetic() {
    // What `DrinkEntry.logged`'s `DrinkType(rawValue:) ?? .other` produces on a
    // binary shipped before this case existed: the type is lost, the physical
    // facts are not. The label is wrong; the number is not.
    let asOlderBuildSeesIt = LoggedDrink(
      type: .other,
      volumeOunces: Region.unitedStates.flOzPureAlcoholPerStandardDrink,
      abvPercent: 100
    )
    #expect(abs(asOlderBuildSeesIt.standardDrinks(in: .unitedStates) - 1.0) < 0.0001)
    #expect(asOlderBuildSeesIt.isRepeatable)
  }

  @Test("The region stays a lens, exactly as it is for a typed drink")
  func reExpressesUnderAnotherRegion() {
    let us = LoggedDrink.standardDrink(in: .unitedStates)
    let beer = LoggedDrink(type: .beer, volumeOunces: 12, abvPercent: 5)
    // 14 g of ethanol read against the UK's 8 g unit — the same answer a 12 oz
    // 5% beer gives, because they are the same amount of alcohol.
    #expect(abs(us.standardDrinks(in: .unitedKingdom) - beer.standardDrinks(in: .unitedKingdom)) < 0.0001)
    #expect(us.standardDrinks(in: .unitedKingdom) > 1.7)
  }

  @Test("An untyped drink says what it is and no more")
  func summaryStatesNoSize() {
    let drink = LoggedDrink.standardDrink(in: .unitedStates)
    #expect(drink.summaryLine == "One standard drink")
    // The stored definition must never surface as though the user typed it.
    #expect(!drink.summaryLine.contains("100"))
    #expect(!drink.summaryLine.contains("oz"))
    #expect(!drink.recordsSizeAndStrength)
  }

  @Test("The export blanks size and strength but still carries the amount")
  func exportOmitsTheDefinition() throws {
    let csv = LogExport.csv(
      drinks: [LoggedDrink.standardDrink(in: .unitedStates, at: Date())],
      alcoholFreeDays: [],
      region: .unitedStates
    )
    let row = try #require(csv.split(separator: "\n").last.map(String.init))
    let columns = row.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
    // date,time,entry,volume_oz,abv_percent,standard_drinks,unit,source
    #expect(columns[2] == DrinkType.unspecified.displayName)
    #expect(columns[3].isEmpty, "volume column leaked the definition: \(columns[3])")
    #expect(columns[4].isEmpty, "abv column leaked the definition: \(columns[4])")
    #expect(columns[5] == "1")
    #expect(columns[7] == LogExport.appName)
  }

  @Test("No picker can offer the untyped case")
  func neverSelectable() {
    #expect(!DrinkType.selectableCases.contains(.unspecified))
    // Five since ADR-0035 — cocktail sits between spirit and other, in the
    // picker and in `allCases` alike, so the two orders never disagree.
    #expect(DrinkType.selectableCases == [.beer, .wine, .spirit, .cocktail, .other])
    #expect(DrinkType.allCases == DrinkType.selectableCases + [.unspecified])
    // It stays in allCases, which is what the seed tie-break orders against.
    #expect(DrinkType.allCases.contains(.unspecified))
  }

  @Test("An untyped drink casts no vote for a type")
  func castsNoSeedVote() {
    let untyped = (0..<5).map { _ in LoggedDrink.standardDrink(in: .unitedStates) }
    let oneWine = LoggedDrink(type: .wine, volumeOunces: 5, abvPercent: 12)
    // Five untyped drinks against one wine: without the filter, "no answer"
    // wins the plurality and hands itself back as the seed.
    #expect(TrendSummary.mostLoggedType(in: untyped + [oneWine]) == .wine)
    #expect(TrendSummary.mostLoggedType(in: untyped) == nil)
  }

  // MARK: The default seed's day memory (ADR-0023 revision)
  //
  // A fixed UTC calendar and explicit timestamps: these tests are about day
  // boundaries, and the machine's zone or a DST edge must not decide them.

  private static var utc: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    return cal
  }

  /// Noon UTC on an arbitrary fixed day, plus whole days and hours.
  private static func stamp(day: Int, hour: Int) -> Date {
    Date(timeIntervalSince1970: 1_000_166_400 + Double(day) * 86_400 + Double(hour) * 3_600)
  }

  @Test("A day starts at one standard drink, whatever other days hold")
  func dayStartsAtStandardDrink() {
    // Nine spirits yesterday: a habit, and under this seed not an answer —
    // no drink has been described *today*.
    let history = (0..<9).map { i in
      LoggedDrink(loggedAt: Self.stamp(day: 0, hour: 10 + i % 8), type: .spirit, volumeOunces: 2, abvPercent: 40)
    }
    let draft = DrinkDraft.quickCount(
      1, from: history, seed: .standardDrink, region: .australia,
      at: Self.stamp(day: 1, hour: 9), calendar: Self.utc
    )
    #expect(draft.type == .unspecified)
    #expect(draft.needsType)
    #expect(abs(draft.makeLoggedDrink(region: .australia).standardDrinks(in: .australia) - 1.0) < 0.0001)
  }

  @Test("Describing a drink makes the count mean another of it, for that day")
  func followsTheDayLatestDescribedDrink() {
    let beer = LoggedDrink(loggedAt: Self.stamp(day: 1, hour: 13), type: .beer, volumeOunces: 16, abvPercent: 6)
    var draft = DrinkDraft.quickCount(
      1, from: [beer], seed: .standardDrink, at: Self.stamp(day: 1, hour: 14), calendar: Self.utc
    )
    #expect(draft.type == .beer)
    #expect(draft.volumeOunces == 16)
    #expect(draft.abvPercent == 6)

    // A later description moves the template: the count follows what the
    // user said most recently, not what they said first.
    let wine = LoggedDrink(loggedAt: Self.stamp(day: 1, hour: 15), type: .wine, volumeOunces: 8, abvPercent: 12)
    draft = DrinkDraft.quickCount(
      1, from: [beer, wine], seed: .standardDrink, at: Self.stamp(day: 1, hour: 16), calendar: Self.utc
    )
    #expect(draft.type == .wine)
    #expect(draft.volumeOunces == 8)
  }

  @Test("Recording a standard drink again is the way back, same day")
  func standardDrinkEntryClearsTheFollow() {
    let beer = LoggedDrink(loggedAt: Self.stamp(day: 1, hour: 13), type: .beer, volumeOunces: 16, abvPercent: 6)
    let untyped = LoggedDrink.standardDrink(in: .unitedStates, at: Self.stamp(day: 1, hour: 15))
    let draft = DrinkDraft.quickCount(
      1, from: [beer, untyped], seed: .standardDrink, at: Self.stamp(day: 1, hour: 16), calendar: Self.utc
    )
    #expect(draft.type == .unspecified)
  }

  @Test("Midnight resets the follow — the next day starts standard")
  func midnightResets() {
    let lateBeer = LoggedDrink(loggedAt: Self.stamp(day: 1, hour: 23), type: .beer, volumeOunces: 16, abvPercent: 6)
    let draft = DrinkDraft.quickCount(
      1, from: [lateBeer], seed: .standardDrink, at: Self.stamp(day: 2, hour: 1), calendar: Self.utc
    )
    #expect(draft.type == .unspecified)
  }

  @Test("An import on the day is never the template; an earlier described drink is")
  func importsNeverTemplateTheDay() {
    let beer = LoggedDrink(loggedAt: Self.stamp(day: 1, hour: 13), type: .beer, volumeOunces: 16, abvPercent: 6)
    let imported = LoggedDrink.importedFromHealth(
      sampleID: UUID(), count: 1, loggedAt: Self.stamp(day: 1, hour: 15)
    )
    let withBeer = DrinkDraft.quickCount(
      1, from: [beer, imported], seed: .standardDrink, at: Self.stamp(day: 1, hour: 16), calendar: Self.utc
    )
    #expect(withBeer.type == .beer)

    // An import-only day has had nothing described: standard drink.
    let importsOnly = DrinkDraft.quickCount(
      1, from: [imported], seed: .standardDrink, at: Self.stamp(day: 1, hour: 16), calendar: Self.utc
    )
    #expect(importsOnly.type == .unspecified)
  }

  @Test("The follow repeats as N separate entries, like any count")
  func followedCountStaysSeparateEntries() {
    let beer = LoggedDrink(loggedAt: Self.stamp(day: 1, hour: 13), type: .beer, volumeOunces: 16, abvPercent: 6)
    let drinks = DrinkDraft.quickCount(
      3, from: [beer], seed: .standardDrink, at: Self.stamp(day: 1, hour: 14), calendar: Self.utc
    ).makeLoggedDrinks(region: .unitedStates)
    #expect(drinks.count == 3)
    #expect(Set(drinks.map(\.id)).count == 3)
    #expect(drinks.allSatisfy { $0.type == .beer && $0.volumeOunces == 16 })
  }

  @Test("The usual-drink seed is ADR-0009's rule, unchanged")
  func usualSeedStillRepeats() {
    let history = [
      LoggedDrink(type: .wine, volumeOunces: 8, abvPercent: 13),
      LoggedDrink(type: .wine, volumeOunces: 5, abvPercent: 12)
    ]
    let draft = DrinkDraft.quickCount(1, from: history, seed: .usualDrink, region: .unitedStates)
    #expect(draft.type == .wine)
    #expect(!draft.needsType)
  }

  @Test("A log of nothing but untyped drinks still seeds a typed path")
  func typedPathFallsBackToBeer() {
    let untyped = (0..<3).map { _ in LoggedDrink.standardDrink(in: .unitedStates) }
    // .usualDrink with no votes falls to beer, as it always has — the untyped
    // rows neither win nor block.
    #expect(DrinkDraft.quickCount(1, from: untyped, seed: .usualDrink).type == .beer)
  }

  @Test("An intent's untyped drink follows the region, not the enum's fallback")
  func intentDraftIsRegionAware() throws {
    let uk = try #require(DrinkDraft.forIntent(type: .unspecified, region: .unitedKingdom))
    #expect(uk.type == .unspecified)
    #expect(
      abs(uk.makeLoggedDrink(region: .unitedKingdom).standardDrinks(in: .unitedKingdom) - 1.0) < 0.0001
    )
    // Size and strength are refusals here, not overrides: a caller who knows
    // them is describing a drink they can name.
    let withFacts = try #require(
      DrinkDraft.forIntent(type: .unspecified, volumeOunces: 16, abvPercent: 7, region: .unitedKingdom)
    )
    #expect(withFacts.volumeOunces == uk.volumeOunces)
    #expect(withFacts.abvPercent == uk.abvPercent)
  }

  /// The repeat control on Today offers "another one of those" for the newest
  /// repeatable drink, and an untyped standard drink qualifies (it has a real
  /// volume). Repeating one must produce another untyped standard drink — not
  /// a typed drink carrying 0.6oz at 100%, which is what a stray
  /// `DrinkDraft(editing:)` path would hand back.
  @Test("Repeating an untyped drink gives another untyped standard drink")
  func repeatingStaysUntyped() {
    let original = LoggedDrink.standardDrink(in: .unitedKingdom)
    let repeated = DrinkDraft.repeating(original, region: .unitedKingdom)
      .makeLoggedDrink(region: .unitedKingdom)
    #expect(repeated.isTypeUnspecified)
    #expect(repeated.id != original.id)
    #expect(abs(repeated.standardDrinks(in: .unitedKingdom) - 1.0) < 0.0001)
    #expect(!repeated.recordsSizeAndStrength)
  }

  @Test("Repeating an untyped drink after a region change follows the new region")
  func repeatingRebuildsFromTheCurrentRegion() {
    // Logged under the US definition, repeated under the UK one: another
    // standard drink means one unit now, not the 1.75 the stored 0.6oz makes.
    let original = LoggedDrink.standardDrink(in: .unitedStates)
    let repeated = DrinkDraft.repeating(original, region: .unitedKingdom)
      .makeLoggedDrink(region: .unitedKingdom)
    #expect(repeated.isTypeUnspecified)
    #expect(abs(repeated.standardDrinks(in: .unitedKingdom) - 1.0) < 0.0001)

    // A typed drink is a size the user chose, and is copied exactly.
    let beer = LoggedDrink(loggedAt: Date(), type: .beer, volumeOunces: 16, abvPercent: 6)
    let again = DrinkDraft.repeating(beer, region: .unitedKingdom)
      .makeLoggedDrink(region: .unitedKingdom)
    #expect(again.type == .beer && again.volumeOunces == 16 && again.abvPercent == 6)
  }

  @Test("Adding a type replaces the definition with that type's own facts")
  func choosingATypeClearsTheDefinition() {
    var draft = DrinkDraft.standardDrink(region: .unitedStates)
    draft.changeType(to: .wine)
    #expect(draft.type == .wine)
    #expect(!draft.needsType)
    #expect(draft.volumeOunces == DrinkType.wine.defaultVolumeOunces)
    #expect(draft.abvPercent == DrinkType.wine.defaultABVPercent)
  }
}
