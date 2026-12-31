import DrinkTrackerCore
import Foundation
import Testing

/// Tier 2 (docs/PRD.md §4) — the preferences the app and the widget share.
///
/// Each test gets its own `UserDefaults` suite rather than the App Group's, so
/// they neither read the developer's real settings nor leak into each other.
@Suite("App settings")
@MainActor
struct AppSettingsTests {

  let defaults: UserDefaults
  private let suiteName: String

  init() throws {
    suiteName = "AppSettingsTests.\(UUID().uuidString)"
    defaults = try #require(UserDefaults(suiteName: suiteName))
  }

  // MARK: - Region

  @Test("A chosen region round-trips through defaults")
  func regionRoundTrips() {
    let settings = AppSettings(defaults: defaults)
    settings.region = .australia

    let reloaded = AppSettings(defaults: defaults)
    #expect(reloaded.region == .australia)
  }

  /// Skipping the onboarding step is a distinct state from explicitly choosing the
  /// US, and Settings relies on the difference to say the value is only a default.
  @Test("Never choosing a region is distinct from choosing the US")
  func unsetRegionIsNotUS() {
    let skipped = AppSettings(defaults: defaults)
    #expect(skipped.region == nil)
    #expect(skipped.isUsingFallbackRegion)
    #expect(skipped.effectiveRegion == .unitedStates)

    skipped.region = .unitedStates
    #expect(skipped.isUsingFallbackRegion == false)
    #expect(skipped.effectiveRegion == .unitedStates)
  }

  @Test("Clearing the region returns to the fallback state")
  func clearingRegionRestoresFallback() {
    let settings = AppSettings(defaults: defaults)
    settings.region = .unitedKingdom
    settings.region = nil

    let reloaded = AppSettings(defaults: defaults)
    #expect(reloaded.region == nil)
    #expect(reloaded.isUsingFallbackRegion)
  }

  /// `storedRegion` is how the widget's intent reads the region: another process,
  /// off the main actor, with no live `AppSettings`. If these two ever disagreed,
  /// a widget tap would log in different units than the app displays.
  @Test("storedRegion reads back what AppSettings wrote")
  func storedRegionMatchesAppSettings() {
    let settings = AppSettings(defaults: defaults)
    settings.region = .unitedKingdom

    #expect(AppSettings.storedRegion(defaults: defaults) == .unitedKingdom)
  }

  @Test("storedRegion falls back to the US when nothing was ever chosen")
  func storedRegionFallsBack() {
    #expect(AppSettings.storedRegion(defaults: defaults) == .unitedStates)
  }

  @Test("An unrecognised stored region falls back rather than crashing")
  func unknownStoredRegionFallsBack() {
    defaults.set("atlantis", forKey: "region")

    #expect(AppSettings(defaults: defaults).region == nil)
    #expect(AppSettings.storedRegion(defaults: defaults) == .unitedStates)
  }

  // MARK: - Retired keys

  /// `prefersDetailedLogging` was Today's typed-disclosure preference and is
  /// gone (ADR-0034); the typed path is now the always-present "Add drink type"
  /// link, so there is nothing left to remember.
  ///
  /// The key stays in every existing install's App Group defaults, and the
  /// only failure this removal can produce is an initialiser that trips over
  /// it. Nothing reads it, so this asserts the one thing that matters: a
  /// defaults dictionary carrying the retired key still yields a settings
  /// object with its real values intact.
  @Test("A defaults store still holding the retired key initialises cleanly")
  func retiredDetailedLoggingKeyIsHarmless() {
    defaults.set(true, forKey: "prefersDetailedLogging")
    defaults.set(Region.unitedKingdom.rawValue, forKey: "region")

    let settings = AppSettings(defaults: defaults)

    #expect(settings.region == .unitedKingdom)
    #expect(settings.counterSeed == .standardDrink)
    #expect(settings.showsSessionPace == false)
  }

  // MARK: - Comparisons

  /// The three published comparisons start shown (ADR-0038) — a stored false
  /// is the only thing that hides one — and each survives a relaunch alone.
  @Test("The comparisons default to shown and each round-trips off on its own")
  func comparisonsDefaultToShown() {
    let settings = AppSettings(defaults: defaults)
    #expect(settings.showsWeeklyAverageComparison)
    #expect(settings.showsDrinkingDaysComparison)
    #expect(settings.showsWeekendComparison)

    settings.showsWeeklyAverageComparison = false
    settings.showsWeekendComparison = false
    let reloaded = AppSettings(defaults: defaults)
    #expect(reloaded.showsWeeklyAverageComparison == false)
    #expect(reloaded.showsDrinkingDaysComparison)
    #expect(reloaded.showsWeekendComparison == false)
  }

  /// `bool(forKey:)` reads an absent key as false, which would turn "never
  /// set" into "off". The default lives in the initialiser instead, so only a
  /// stored Bool is read as one — anything else falls back to shown.
  @Test("Only a stored Bool hides a comparison; anything else reads as shown")
  func comparisonFlagReadsOnlyBools() {
    defaults.set("no", forKey: "showsDrinkingDaysComparison")
    #expect(AppSettings(defaults: defaults).showsDrinkingDaysComparison)

    defaults.set(false, forKey: "showsDrinkingDaysComparison")
    #expect(AppSettings(defaults: defaults).showsDrinkingDaysComparison == false)
  }

  /// The column the weekly average reads (ADR-0039) starts on the survey's
  /// total and survives a relaunch once chosen — a choice of reference,
  /// stored as the column's raw name.
  @Test("The comparison column defaults to all adults and round-trips")
  func comparisonColumnRoundTrips() {
    let settings = AppSettings(defaults: defaults)
    #expect(settings.comparisonColumn == .allAdults)

    settings.comparisonColumn = .women
    #expect(AppSettings(defaults: defaults).comparisonColumn == .women)
  }

  @Test("An unrecognised stored column falls back to all adults")
  func unknownStoredColumnFallsBack() {
    defaults.set("everyone", forKey: "comparisonColumn")

    #expect(AppSettings(defaults: defaults).comparisonColumn == .allAdults)
  }

  // MARK: - Onboarding

  @Test("The onboarding flag round-trips and starts false")
  func onboardingRoundTrips() {
    let settings = AppSettings(defaults: defaults)
    #expect(settings.hasCompletedOnboarding == false)

    settings.hasCompletedOnboarding = true
    #expect(AppSettings(defaults: defaults).hasCompletedOnboarding)
  }

  // MARK: - Spending (ADR-0066)

  /// Off by default (the plan's decision 7): a device that never touched the
  /// switch shows no spending anywhere, Today's "Add spending" included.
  @Test("Track spending starts off and round-trips, on this device's defaults")
  func trackSpendingStartsOff() {
    let settings = AppSettings(defaults: defaults)
    #expect(settings.tracksSpending == false)

    settings.tracksSpending = true
    #expect(defaults.object(forKey: "tracksSpending") as? Bool == true)
    #expect(AppSettings(defaults: defaults).tracksSpending)

    settings.tracksSpending = false
    #expect(AppSettings(defaults: defaults).tracksSpending == false)
  }

  // MARK: - Apple Health on Trends (ADR-0050, ADR-0051)

  @Test("The pairing switches start off and the offer starts unanswered")
  func pairingSwitchesStartOff() {
    let settings = AppSettings(defaults: defaults)
    #expect(settings.showsRestingHeartRatePairing == false)
    #expect(settings.showsSleepPairing == false)
    #expect(settings.showsHeartRateVariabilityPairing == false)
    #expect(settings.showsWristTemperaturePairing == false)
    #expect(settings.isAnyHealthPairingOn == false)
    #expect(settings.hasAnsweredHealthPairingOffer == false)
  }

  /// A metric that ships later arrives switched on for anyone with a pairing
  /// switch on (the design's decision 1; ADR-0051): sleep, meeting a device
  /// where resting heart rate is on and its own key has never been written.
  @Test("Sleep arrives on where resting heart rate is on, and off where it is not")
  func sleepInheritsAnEarlierSwitchOnce() throws {
    defaults.set(true, forKey: "showsRestingHeartRatePairing")
    let inherited = AppSettings(defaults: defaults)
    #expect(inherited.showsSleepPairing)
    // Written at that moment, so the two are independent from then on.
    #expect(defaults.object(forKey: "showsSleepPairing") as? Bool == true)

    inherited.showsRestingHeartRatePairing = false
    #expect(AppSettings(defaults: defaults).showsSleepPairing, "turning the earlier switch off later does not follow")

    let fresh = try #require(UserDefaults(suiteName: "AppSettingsTests.\(UUID().uuidString)"))
    #expect(AppSettings(defaults: fresh).showsSleepPairing == false)
    // Off is written too, so a fresh install's later switch does not inherit
    // a resting heart rate switch turned on afterwards.
    #expect(fresh.object(forKey: "showsSleepPairing") as? Bool == false)
  }

  @Test("A stored sleep switch is read as stored, whatever the earlier switch says")
  func storedSleepSwitchWins() {
    defaults.set(true, forKey: "showsRestingHeartRatePairing")
    defaults.set(false, forKey: "showsSleepPairing")
    #expect(AppSettings(defaults: defaults).showsSleepPairing == false)

    defaults.set(false, forKey: "showsRestingHeartRatePairing")
    defaults.set(true, forKey: "showsSleepPairing")
    let settings = AppSettings(defaults: defaults)
    #expect(settings.showsSleepPairing)
    #expect(settings.isAnyHealthPairingOn)
  }

  @Test("Each pairing switch and the offer's answer round-trip on their own")
  func pairingFlagsRoundTrip() {
    let settings = AppSettings(defaults: defaults)
    settings.showsSleepPairing = true
    settings.hasAnsweredHealthPairingOffer = true

    let reloaded = AppSettings(defaults: defaults)
    #expect(reloaded.showsSleepPairing)
    #expect(reloaded.showsRestingHeartRatePairing == false)
    #expect(reloaded.hasAnsweredHealthPairingOffer)
    #expect(reloaded.showsHeartRateVariabilityPairing == false)
  }

  /// The privacy policy says heart rate is read only once somebody turns it on
  /// (ADR-0073), so unlike a later overnight metric it never arrives switched
  /// on, and it isn't one of the switches a later metric inherits from.
  @Test("Heart rate around a first drink is off until its own switch, whatever the others say")
  func heartRateAroundFirstDrinkIsNeverInherited() {
    for key in [
      "showsRestingHeartRatePairing", "showsSleepPairing", "showsHeartRateVariabilityPairing",
      "showsWristTemperaturePairing", "hasAnsweredHealthPairingOffer",
    ] {
      defaults.set(true, forKey: key)
    }
    #expect(AppSettings(defaults: defaults).showsHeartRateAroundFirstDrink == false)
  }

  @Test("Heart rate around a first drink round-trips, and turns no overnight switch on")
  func heartRateAroundFirstDrinkRoundTrips() {
    let settings = AppSettings(defaults: defaults)
    settings.showsHeartRateAroundFirstDrink = true
    #expect(settings.isAnyHealthPairingOn == false)

    let reloaded = AppSettings(defaults: defaults)
    #expect(reloaded.showsHeartRateAroundFirstDrink)
    #expect(reloaded.isAnyHealthPairingOn == false)

    reloaded.showsHeartRateAroundFirstDrink = false
    #expect(AppSettings(defaults: defaults).showsHeartRateAroundFirstDrink == false)
  }

  /// Phase 5's switch inherits from the two before it, or-ed (ADR-0052): on
  /// where either earlier switch is on, off where neither is, once, and
  /// written either way.
  @Test("Heart rate variability arrives on where either earlier switch is on, and off where neither is")
  func heartRateVariabilityInheritsFromEitherEarlierSwitch() throws {
    defaults.set(true, forKey: "showsRestingHeartRatePairing")
    defaults.set(false, forKey: "showsSleepPairing")
    #expect(AppSettings(defaults: defaults).showsHeartRateVariabilityPairing)
    #expect(defaults.object(forKey: "showsHeartRateVariabilityPairing") as? Bool == true)

    let sleepOnly = try #require(UserDefaults(suiteName: "AppSettingsTests.\(UUID().uuidString)"))
    sleepOnly.set(false, forKey: "showsRestingHeartRatePairing")
    sleepOnly.set(true, forKey: "showsSleepPairing")
    #expect(AppSettings(defaults: sleepOnly).showsHeartRateVariabilityPairing)

    // Sleep's own inheritance counts: a Phase 3 install with resting heart
    // rate on and no sleep key gets sleep on and heart rate variability on
    // in the same launch.
    let phaseThree = try #require(UserDefaults(suiteName: "AppSettingsTests.\(UUID().uuidString)"))
    phaseThree.set(true, forKey: "showsRestingHeartRatePairing")
    let inherited = AppSettings(defaults: phaseThree)
    #expect(inherited.showsSleepPairing)
    #expect(inherited.showsHeartRateVariabilityPairing)

    let neither = try #require(UserDefaults(suiteName: "AppSettingsTests.\(UUID().uuidString)"))
    #expect(AppSettings(defaults: neither).showsHeartRateVariabilityPairing == false)
    #expect(neither.object(forKey: "showsHeartRateVariabilityPairing") as? Bool == false)

    // Written once: the earlier switches turning on afterwards do not pull it on.
    let later = AppSettings(defaults: neither)
    later.showsRestingHeartRatePairing = true
    later.showsSleepPairing = true
    #expect(AppSettings(defaults: neither).showsHeartRateVariabilityPairing == false)
  }

  @Test("A stored heart rate variability switch is read as stored, whatever the earlier switches say")
  func storedHeartRateVariabilitySwitchWins() {
    defaults.set(true, forKey: "showsRestingHeartRatePairing")
    defaults.set(true, forKey: "showsSleepPairing")
    defaults.set(false, forKey: "showsHeartRateVariabilityPairing")
    #expect(AppSettings(defaults: defaults).showsHeartRateVariabilityPairing == false)

    defaults.set(false, forKey: "showsRestingHeartRatePairing")
    defaults.set(false, forKey: "showsSleepPairing")
    defaults.set(true, forKey: "showsHeartRateVariabilityPairing")
    let settings = AppSettings(defaults: defaults)
    #expect(settings.showsHeartRateVariabilityPairing)
    #expect(settings.isAnyHealthPairingOn)
  }

  /// Phase 6's switch inherits from the three before it, or-ed (ADR-0053):
  /// on where any earlier switch is on, off where none is, once, and
  /// written either way.
  @Test("Wrist temperature arrives on where any earlier switch is on, and off where none is")
  func wristTemperatureInheritsFromAnyEarlierSwitch() throws {
    defaults.set(false, forKey: "showsRestingHeartRatePairing")
    defaults.set(false, forKey: "showsSleepPairing")
    defaults.set(true, forKey: "showsHeartRateVariabilityPairing")
    #expect(AppSettings(defaults: defaults).showsWristTemperaturePairing)
    #expect(defaults.object(forKey: "showsWristTemperaturePairing") as? Bool == true)

    let sleepOnly = try #require(UserDefaults(suiteName: "AppSettingsTests.\(UUID().uuidString)"))
    sleepOnly.set(true, forKey: "showsSleepPairing")
    sleepOnly.set(false, forKey: "showsHeartRateVariabilityPairing")
    #expect(AppSettings(defaults: sleepOnly).showsWristTemperaturePairing)

    // A Phase 3 install with resting heart rate on and no later key gets all
    // three later switches on in the same launch.
    let phaseThree = try #require(UserDefaults(suiteName: "AppSettingsTests.\(UUID().uuidString)"))
    phaseThree.set(true, forKey: "showsRestingHeartRatePairing")
    let inherited = AppSettings(defaults: phaseThree)
    #expect(inherited.showsSleepPairing)
    #expect(inherited.showsHeartRateVariabilityPairing)
    #expect(inherited.showsWristTemperaturePairing)

    let none = try #require(UserDefaults(suiteName: "AppSettingsTests.\(UUID().uuidString)"))
    #expect(AppSettings(defaults: none).showsWristTemperaturePairing == false)
    #expect(none.object(forKey: "showsWristTemperaturePairing") as? Bool == false)

    // Written once: an earlier switch turning on afterwards does not pull it on.
    AppSettings(defaults: none).showsHeartRateVariabilityPairing = true
    #expect(AppSettings(defaults: none).showsWristTemperaturePairing == false)

    // A stored value wins, whatever the earlier switches say.
    let stored = try #require(UserDefaults(suiteName: "AppSettingsTests.\(UUID().uuidString)"))
    stored.set(true, forKey: "showsRestingHeartRatePairing")
    stored.set(false, forKey: "showsWristTemperaturePairing")
    #expect(AppSettings(defaults: stored).showsWristTemperaturePairing == false)
  }
}
