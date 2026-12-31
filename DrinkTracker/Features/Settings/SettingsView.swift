import DrinkTrackerCore
import SwiftUI

/// Settings: what the counter logs, the published comparisons, where the log is
/// kept and what Apple Health adds to it, appearance, and what the app is.
///
/// A page of its own in the tab bar since ADR-0040 — it was a sheet over Today
/// with a Done button — so it has no dismissal of its own, and the stack it
/// pushes the privacy policy and the tip jar onto belongs to `AppTabs`.
///
/// Its order and its cards are the owner's, from the design canvas of
/// 2026-12-29 (ADR-0072): headed groups of the cards Trends and the calendar
/// use, where every setting had been a section of its own.
struct SettingsView: View {
  /// The widest the column grows: a window wider than a phone, an iPad or the
  /// open iPhone Duo, keeps a readable line and each switch near its label
  /// rather than running edge to edge (the critique of 2026-12-14). Wider
  /// than any iPhone's column, so a phone draws what it drew.
  private static let readableWidth: CGFloat = 600

  var body: some View {
    ScrollView {
      VStack(spacing: GlassTokens.Spacing.section) {
        SettingsTipSection()
        SettingsLoggingSection()
        SettingsComparisonsSection()
        SettingsHealthSection()
        SettingsAppearanceSection()
        SettingsAboutSection()
        if Diagnostics.isVisible {
          SettingsDiagnosticsSection()
        }
      }
      .frame(maxWidth: Self.readableWidth)
      .frame(maxWidth: .infinity)
      .screenMargin()
      .padding(.vertical, GlassTokens.Spacing.section)
    }
    .navigationTitle("Settings")
    .tabRootTitle()
  }
}

// MARK: - Enjoying Tallyist

/// The tip jar, first on the page: the owner's test of whether more people tip
/// from there (2026-12-29, ADR-0012's note of that date). It had been a row
/// near the bottom, between the policy and the terms. Still offered and never
/// pushed: a row like the others, and nothing elsewhere in the app points at it.
private struct SettingsTipSection: View {
  var body: some View {
    SettingsSection(title: "Enjoying Tallyist") {
      SettingsCard {
        NavigationLink {
          SupportView()
        } label: {
          SettingsLinkRow(title: "Buy me a drink", symbol: "gift", tail: "chevron.right")
        }
        .buttonStyle(.plain)
      }
    }
  }
}

// MARK: - Logging

/// What a tap records, what else can be kept beside it, and the country whose
/// standard drink counts it all.
///
/// The two switches are off by default (1.2 spec: every new behavioral surface
/// ships optional and off). Session pace says "logged", not "had": the count is
/// what was logged in the sitting (the owner's choice, 2026-12-16).
private struct SettingsLoggingSection: View {
  @Environment(AppSettings.self) private var settings

  var body: some View {
    @Bindable var settings = settings
    SettingsSection(title: "Logging") {
      SettingsCounterCard()
      SettingsCard {
        SettingsSwitch(
          title: "Show session pace",
          caption: "How many drinks you've logged in the current sitting.",
          isOn: $settings.showsSessionPace
        )
        SettingsSwitch(
          title: "Track spending",
          caption: "What you spend on drinks, by day",
          isOn: $settings.tracksSpending
        )
      }
      SettingsCountryCard()
    }
  }
}

/// The seed rule, as a setting rather than a decision taken for the user
/// (ADR-0023). Defaults to the standard drink.
///
/// A choice of two rather than a switch: neither answer is the "on" state, and
/// a switch labelled "log a standard drink" would imply the other option is the
/// absence of something. The note states what the one chosen records, without
/// recommending either.
private struct SettingsCounterCard: View {
  @Environment(AppSettings.self) private var settings

  var body: some View {
    @Bindable var settings = settings
    SettingsCard {
      VStack(alignment: .leading, spacing: GlassTokens.Spacing.regular) {
        CardTitle("What the counter logs")
        SettingsChoices(
          title: "What the counter logs",
          // The two notes differ by a line.
          selection: $settings.counterSeed.animation(.settingsCard),
          choices: [
            .init(value: .standardDrink, label: "Standard drink"),
            .init(value: .usualDrink, label: "My usual drink"),
          ]
        )
        SettingsNote(note)
      }
      .settingsRow()
    }
  }

  /// The owner's wording (2026-12-16), under the card's title, "What the
  /// counter logs", so each starts with the verb. The standard-drink line
  /// keeps its third sentence for the day rule (`DrinkDraft.dayTemplate`):
  /// without it the first would be untrue on any day ＋ is repeating a drink
  /// the reader described. The usual drink's ends on "it", at the owner's
  /// word, because the size and strength are the last ones logged for that
  /// type, not for the last drink of any type.
  private var note: LocalizedStringKey {
    switch settings.counterSeed {
    case .standardDrink:
      return "Logs one standard drink. You can add details later. Once a drink has details, each tap repeats it for the rest of the day."
    case .usualDrink:
      return "Logs your most frequent drink type at the size and strength you last logged it."
    }
  }
}

/// The region picked during onboarding persists here and can be changed at any
/// time, which is what the onboarding copy ("you can set this later") promises.
///
/// Titled "Country" since the owner's pass of 2026-12-16 (it was "Standard
/// drink size"): every choice is one, and each row's caption names its
/// country's standard drink.
private struct SettingsCountryCard: View {
  @Environment(AppSettings.self) private var settings

  var body: some View {
    SettingsCard(title: "Country") {
      ForEach(Region.allCases) { region in
        SettingsChoiceRow(
          title: Text(region.displayName),
          caption: Text(caption(for: region)),
          isSelected: settings.region == region
        ) {
          withAnimation(.snappy) { settings.region = region }
        }
      }
      SettingsNote(note)
        .settingsRow()
    }
  }

  /// Naming the actual size keeps the choice concrete, and shows the swap is real:
  /// a 16 oz 5% beer is 1.3 US standard drinks but 2.3 UK units. The figure
  /// carries its unit, the region's own (the critique of 2026-12-14: it ended
  /// on a bare "1.3"), and "16 oz" its space, as every size in the app does.
  private func caption(for region: Region) -> LocalizedStringKey {
    let grams = region.gramsPureAlcoholPerStandardDrink
    let examplePint = StandardDrink.count(volumeOunces: 16, abvPercent: 5, region: region)
    return "One \(region.unitName) = \(String(format: "%.0f", grams))g · a 16 oz 5% beer is \(StandardDrink.amountPhrase(examplePint, region: region))"
  }

  private var note: LocalizedStringKey {
    if settings.isUsingFallbackRegion {
      return "You skipped this during setup, so totals use the US definition until you pick one."
    }
    // ADR-0002's lens in three short sentences, the owner's wording of
    // 2026-12-16: every day is recounted, the stored facts are not touched.
    return "Totals are shown by your country's standard drink size. Changing the country also changes how past drinks are measured. What you drank doesn't change though."
  }
}

// MARK: - Comparisons

/// Which of the published comparisons appear, and which of the survey's
/// columns the weekly average is placed against (ADR-0038, ADR-0039).
///
/// The weekly average's switch carries the choice of column while it is on.
/// Its three are the columns the source prints and no more: a fourth that read
/// the total under another name would be a question asked to no effect, so the
/// default, "All adults", is what a reader who is neither of the other two, or
/// who would rather not say, already has.
private struct SettingsComparisonsSection: View {
  @Environment(AppSettings.self) private var settings
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    @Bindable var settings = settings
    SettingsSection(title: "Comparisons") {
      SettingsCard {
        SettingsSwitch(
          title: "Weekly average",
          caption: "Alcohol Research Group, 2020 National Alcohol Survey",
          isOn: $settings.showsWeeklyAverageComparison.animation(.settingsCard)
        ) {
          if settings.showsWeeklyAverageComparison {
            VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
              Text("Compare with")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondaryInk)
              SettingsChoices(
                title: "Compare with",
                selection: $settings.comparisonColumn,
                choices: [
                  .init(value: .allAdults, label: "All adults"),
                  .init(value: .men, label: "Men"),
                  .init(value: .women, label: "Women"),
                ]
              )
              // As rows, the last one's own space is what stands above the line.
              .padding(.bottom, dynamicTypeSize.isAccessibilitySize ? -GlassTokens.Spacing.regular : 0)
            }
            .transition(.opacity)
          }
        }
        SettingsSwitch(
          title: "Drinking days",
          caption: "NIAAA, NESARC-III, 2012–13",
          isOn: $settings.showsDrinkingDaysComparison
        )
        SettingsSwitch(
          title: "Weekend and weekdays",
          caption: "Liang and Chikritzhs, 2015 (NHANES 2005–10)",
          isOn: $settings.showsWeekendComparison
        )
        SettingsNote(note)
          .settingsRow()
      }
    }
  }

  /// In two forms: with the choice of column on screen it says that only the
  /// weekly average's source has columns to pick from; without it, what turning
  /// a comparison off does. Neither recommends a setting.
  ///
  /// Plainer since the owner's copy pass of 2026-09-23. The first sentence says
  /// where the comparing happens rather than "nothing about your log leaves this
  /// device", which on its own reads as untrue of a log that syncs to iCloud.
  /// The owner's pass of 2026-12-16 removed the two sentences on what Compare
  /// with picks, ADR-0039's "a choice of reference, not a question about you"
  /// among them (that ADR's note); the picker's own label, "Compare with",
  /// still frames it as a reference, and the result's sentence names the
  /// column it read.
  private var note: LocalizedStringKey {
    settings.showsWeeklyAverageComparison
      ? "Your figures are compared on this device with published US statistics built into the app, never with data from other Tallyist users. The other two sources publish figures for all adults only."
      : "Your figures are compared on this device with published US statistics built into the app, never with data from other Tallyist users. A comparison that's off doesn't appear on Trends or the calendar's Year page."
  }
}

// MARK: - Appearance

/// A display preference only (1.2 spec, Feature A). The widget deliberately
/// keeps following the device — see `AppearancePreference`. No note since the
/// owner's copy pass of 2026-09-23, which removed the one saying so; the
/// behaviour is unchanged.
private struct SettingsAppearanceSection: View {
  @AppStorage(AppearancePreference.storageKey)
  private var appearance = AppearancePreference.system
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    SettingsSection(title: "Appearance") {
      SettingsCard {
        SettingsChoices(
          title: "Appearance",
          selection: $appearance,
          choices: AppearancePreference.allCases.map { .init(value: $0, label: $0.label) }
        )
        // As rows, each brings its own.
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 0 : GlassTokens.Spacing.regular)
      }
    }
  }
}

// MARK: - About

private struct SettingsAboutSection: View {
  var body: some View {
    SettingsSection(title: "About") {
      SettingsCard {
        Text("Tallyist keeps a record of what you drink so you can see your own pattern. It doesn't set goals, keep streaks, or offer advice.")
          .font(GlassTokens.Typography.supporting)
          .foregroundStyle(.secondaryInk)
          .fixedSize(horizontal: false, vertical: true)
          .settingsRow()

        // Guideline 5.1.1: the policy has to be reachable inside the app, not
        // only from the App Store listing. It's also simply owed to the user.
        NavigationLink {
          PrivacyPolicyView()
        } label: {
          SettingsLinkRow(title: "Privacy Policy", symbol: "hand.raised", tail: "chevron.right")
        }
        .buttonStyle(.plain)

        // Apple's standard EULA. Required to be reachable in-app once the app
        // sells auto-renewing subscriptions (guideline 3.1.2(c) and Apple's
        // subscriptions page); it also appears beside the subscription
        // controls themselves.
        Link(destination: SupportView.termsOfUseURL) {
          SettingsLinkRow(title: "Terms of Use", symbol: "doc.text", tail: "arrow.up.right")
        }
        .buttonStyle(.plain)
      }
    }
  }
}
