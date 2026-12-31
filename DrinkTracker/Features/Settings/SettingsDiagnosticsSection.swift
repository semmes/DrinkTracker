import SwiftUI

/// Debug and TestFlight builds only — see `Diagnostics.isVisible`.
///
/// Exists for one job: telling you why a widget tap did nothing. On a device you
/// can't read the App Group's container, and the extension's console output is
/// largely unreadable, so the breadcrumb it leaves is surfaced here instead.
struct SettingsDiagnosticsSection: View {
  @Environment(TipJar.self) private var tipJar

  /// Counts the readings. Nothing announces a change to most of these values,
  /// so they are read again each time the page comes up or the app comes back.
  @State private var reading = 0

  // iCloud's answers change while the page is up, and the row further up that
  // puts them in words changes with them. Watched here too, so the two agree.
  @AppStorage(Diagnostics.cloudKitStatusKey, store: AppGroup.defaults)
  private var iCloudStatus: String?
  @AppStorage(Diagnostics.syncSucceededKey, store: AppGroup.defaults)
  private var lastSynced: Double?
  @AppStorage(Diagnostics.syncFailureKey, store: AppGroup.defaults)
  private var lastSyncFailure: String?

  var body: some View {
    SettingsSection(title: "Diagnostics (test build)") {
      SettingsCard {
        values
          .id(reading)
          .settingsRow()
        SettingsNote("Tap the widget's log button, then come back here. \"never ran\" means the tap didn't reach the intent, and anything starting \"failed\" means the write broke. Store mode is what was requested when the store opened. iCloud sync is what actually happened, and the two can disagree: a store can open with CloudKit requested and no iCloud account, then never sync. \"IN MEMORY\" means nothing is being saved.")
          .settingsRow()
      }
    }
    .onPageShown { reading += 1 }
  }

  private var values: some View {
    VStack(alignment: .leading, spacing: GlassTokens.Spacing.tight) {
      row("App Group", value: AppGroup.isAvailable ? "shared" : "UNAVAILABLE")
      row("Group ID", value: AppGroup.identifier)
      row("Store mode", value: Diagnostics.storeMode ?? "not opened yet")
      row("iCloud sync", value: iCloudStatus ?? "not checked yet")
      // Three different questions, and the third is the one that was never
      // asked: what was requested, whether an account exists, and whether
      // data has moved. A stall shows here as an old date beside a healthy
      // account — which is exactly the shape of the owner's cellular
      // evening, and was unreadable before.
      row(
        "Last synced",
        value: lastSynced
          .map { Date(timeIntervalSince1970: $0).formatted(date: .abbreviated, time: .shortened) }
          ?? "never on this device"
      )
      row("Last sync failure", value: lastSyncFailure ?? "none since the last success")
      // The Apple Health pairing's reads, timed by the code that ships
      // (ADR-0049): per metric, the days asked for and the wall time —
      // never a value. Phase 0's open question on query cost is answered by
      // reading these off a real phone.
      let healthReads = Diagnostics.lastHealthPairingReads
      if healthReads.isEmpty {
        row("Last Health read", value: "none yet")
      } else {
        ForEach(healthReads, id: \.metric) { read in
          row("Last Health read (\(read.metric))", value: read.line)
        }
      }
      // The tip jar's renewal reminder (ADR-0012's amendment of 2026-09-26):
      // whether the recurring tip renews or ends, when the reminder is due,
      // and whether this device will show it. TestFlight renews on an
      // accelerated schedule, so there this renewal's reminder is already due
      // and the rest are counted a period apart from that near expiration:
      // the line shows what the system holds, not what a production
      // subscriber gets.
      row("Recurring tip", value: tipJar.diagnosticLine)
      row("Intent last built by", value: Diagnostics.lastIntentBuild ?? "never built")
      row("Last widget tap", value: Diagnostics.lastWidgetLog ?? "never ran")
      // Oldest first, so it reads as what happened in order (ADR-0047). At
      // the time of a ＋ tap: `intent: entered … · Widget` means it ran;
      // `app active` with no `intent:` line means it missed the ＋ and
      // opened the app. Read the time, not whether a widget build is nearby
      // — the app asks the widget to redraw for reasons of its own.
      row(
        "Widget timeline",
        value: Diagnostics.timeline.isEmpty
          ? "nothing recorded yet"
          : Diagnostics.timeline.joined(separator: "\n")
      )
    }
  }

  /// Plain `String` on purpose: the breadcrumb *values* are diagnostics, not
  /// product copy. The section's own title and note do go through the shared
  /// pieces, so those two land in the catalog — a couple of keys a translator
  /// can skip, which beat a second verbatim code path.
  private func row(_ label: String, value: String) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(label)
        .font(.caption2)
        .foregroundStyle(.secondaryInk)
      Text(value)
        .font(.caption.monospaced())
        .foregroundStyle(.primary)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
