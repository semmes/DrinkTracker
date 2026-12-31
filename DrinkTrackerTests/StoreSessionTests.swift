import DrinkTrackerCore
import Foundation
import SwiftData
import Testing

/// Tier 2 (docs/PRD.md §4) — an app whose store cannot be opened, and its way
/// back (ADR-0004's 2026-12-21 amendment).
///
/// The two apps are app-target code no test bundle reaches, so what they rely on
/// is pinned here through the shared session with its opener passed in, and the
/// phone's Health guards are read from the source, `InkTests`' way.
@Suite("A store that could not be opened")
@MainActor
struct StoreSessionTests {
  private struct CannotOpen: Error {}

  /// Noon today, so no test sits near a day boundary.
  private let day = Calendar.current.startOfDay(for: Date()).addingTimeInterval(12 * 60 * 60)

  /// An opener that fails `failures` times and then hands back `store`.
  private func opener(
    failing failures: Int, then store: DamageableStore
  ) -> () throws -> (container: ModelContainer, mode: String) {
    var remaining = failures
    return {
      if remaining > 0 {
        remaining -= 1
        throw CannotOpen()
      }
      return (store.container, "shared, test")
    }
  }

  // MARK: - The launch

  @Test("A launch whose store opens runs on it, and asking again does nothing")
  func opensAtLaunch() throws {
    let store = try DamageableStore()
    var modes: [String] = []
    let session = oneStoreAtATime {
      StoreSession(open: opener(failing: 0, then: store), recordMode: { modes.append($0) })
    }

    #expect(session.container === store.container)
    #expect(!session.isInMemory)
    guard case .notNeeded = session.retryIfInMemory() else {
      Issue.record("Asked for a store that was already open")
      return
    }
    #expect(modes == ["shared, test"])
  }

  @Test("A launch whose store will not open runs on memory, says so, and keeps what it logged when asking again fails")
  func staysOnMemory() throws {
    let store = try DamageableStore()
    var modes: [String] = []
    let session = oneStoreAtATime {
      StoreSession(open: opener(failing: 2, then: store), recordMode: { modes.append($0) })
    }
    let onMemory = session.container
    try DrinkRepository(context: onMemory.mainContext).saveOrThrow(beer(at: day))

    #expect(session.isInMemory)
    #expect(DrinkRepository(context: onMemory.mainContext).isInMemory)
    // Settings' Diagnostics prints the mode, and its note explains these words.
    #expect(modes.count == 1)
    #expect(modes.first?.hasPrefix("IN MEMORY") == true)

    guard case .failed = session.retryIfInMemory() else {
      Issue.record("The opener failed and the session did not say so")
      return
    }
    #expect(session.container === onMemory)
    #expect(session.isInMemory)
    #expect(DrinkRepository(context: session.container.mainContext).drinks(on: day).count == 1)
    #expect(modes.count == 1)
  }

  // MARK: - The way back

  @Test("Once the store opens, it holds what it had and everything logged on memory")
  func carriesMemoryIntoTheStore() throws {
    let store = try DamageableStore()
    let stored = beer(at: day.addingTimeInterval(-60))
    try DrinkRepository(context: ModelContext(store.container)).saveOrThrow(stored)

    var modes: [String] = []
    let session = oneStoreAtATime {
      StoreSession(open: opener(failing: 1, then: store), recordMode: { modes.append($0) })
    }
    let memory = DrinkRepository(context: session.container.mainContext)
    let wine = LoggedDrink(loggedAt: day, type: .wine, volumeOunces: 5, abvPercent: 12)
    let earlier = day.addingTimeInterval(-3 * 24 * 60 * 60)
    let tab = try spending()
    let recorded = day.addingTimeInterval(-30)
    try memory.saveOrThrow(wine)
    try memory.markAlcoholFreeOrThrow(earlier)
    try memory.saveSpendingOrThrow(tab, recordedAt: recorded)

    guard case .reopened = session.retryIfInMemory() else {
      Issue.record("The store opened and the session did not move to it")
      return
    }
    #expect(session.container === store.container)
    #expect(!session.isInMemory)
    #expect(modes.last == "shared, test")

    // Read back from the store itself, not the context that wrote it.
    let fresh = DrinkRepository(context: ModelContext(store.container))
    #expect(!fresh.isInMemory)
    #expect(fresh.drinks(on: day) == [wine, stored])
    #expect(fresh.isMarkedAlcoholFree(earlier))
    #expect(try fresh.spendingOrThrow() == [tab])
    // Undo and the day's order read when an entry was first recorded.
    #expect(try fresh.deleteSpendingOrThrow(id: tab.id)?.recordedAt == recorded)
  }

  @Test("A day's drinks still outweigh its marker when the two were logged on either side")
  func evidenceStillBeatsAssertion() throws {
    let store = try DamageableStore()
    let before = DrinkRepository(context: ModelContext(store.container))
    let drinkDay = day.addingTimeInterval(-24 * 60 * 60)
    // The store: today marked, yesterday with a drink.
    try before.markAlcoholFreeOrThrow(day)
    try before.saveOrThrow(beer(at: drinkDay))

    let session = oneStoreAtATime {
      StoreSession(open: opener(failing: 1, then: store), recordMode: { _ in })
    }
    let memory = DrinkRepository(context: session.container.mainContext)
    // Memory, which showed both days empty: the other way round.
    try memory.saveOrThrow(beer(at: day))
    try memory.markAlcoholFreeOrThrow(drinkDay)

    _ = session.retryIfInMemory()
    let fresh = DrinkRepository(context: ModelContext(store.container))
    #expect(fresh.drinks(on: day).count == 1)
    #expect(!fresh.isMarkedAlcoholFree(day))
    #expect(fresh.drinks(on: drinkDay).count == 1)
    #expect(!fresh.isMarkedAlcoholFree(drinkDay))
  }

  /// The store opens and then refuses a write, as a full disk does. Moving to it
  /// anyway would lose what had not been written yet.
  @Test("A store that opens but will not take the rows leaves the app on memory, and the next try writes each once")
  func aFailedCarryIsTriedAgain() throws {
    let store = try DamageableStore()
    var modes: [String] = []
    let session = oneStoreAtATime {
      StoreSession(open: opener(failing: 1, then: store), recordMode: { modes.append($0) })
    }
    let onMemory = session.container
    let memory = DrinkRepository(context: onMemory.mainContext)
    let first = beer(at: day.addingTimeInterval(-60))
    let second = beer(at: day)
    try memory.saveOrThrow(first)
    try memory.saveOrThrow(second)

    store.damageOnNextSave(of: store.container.mainContext)
    guard case .failed = session.retryIfInMemory() else {
      Issue.record("The store refused a write and the session moved to it")
      return
    }
    #expect(session.container === onMemory)
    #expect(session.isInMemory)
    #expect(modes.count == 1)
    #expect(DrinkRepository(context: onMemory.mainContext).drinks(on: day).count == 2)

    try store.restore()
    guard case .reopened = session.retryIfInMemory() else {
      Issue.record("The store takes writes again and the session did not move to it")
      return
    }
    let fresh = DrinkRepository(context: ModelContext(store.container))
    #expect(fresh.drinks(on: day).map(\.id) == [second.id, first.id])
  }

  /// A store that took one drink and refused the next left the reader on memory,
  /// where they could remove the drink that had landed. The next try carried what
  /// memory held by then, and the removed drink was back.
  @Test("Everything logged on memory goes into the store in one save")
  func theCarryIsOneSave() throws {
    let store = try DamageableStore()
    let session = oneStoreAtATime {
      StoreSession(open: opener(failing: 1, then: store), recordMode: { _ in })
    }
    let memory = DrinkRepository(context: session.container.mainContext)
    try memory.saveOrThrow(beer(at: day.addingTimeInterval(-60)))
    try memory.saveOrThrow(beer(at: day))
    try memory.markAlcoholFreeOrThrow(day.addingTimeInterval(-3 * 24 * 60 * 60))
    try memory.saveSpendingOrThrow(try spending())

    var saves = 0
    let observer = NotificationCenter.default.addObserver(
      forName: ModelContext.willSave, object: store.container.mainContext, queue: nil
    ) { _ in saves += 1 }
    defer { NotificationCenter.default.removeObserver(observer) }
    guard case .reopened = session.retryIfInMemory() else {
      Issue.record("The store opened and the session did not move to it")
      return
    }
    #expect(saves == 1)
  }

  /// A context does not keep its container, and asking one whose container has
  /// gone for anything ends the process. A foreground sweep that was waiting
  /// when the store opened holds nothing but the context.
  @Test("The memory the app moved on from lasts as long as the session")
  func theOldContainerIsKept() throws {
    let store = try DamageableStore()
    let session = oneStoreAtATime {
      StoreSession(open: opener(failing: 1, then: store), recordMode: { _ in })
    }
    weak var memory: ModelContainer?
    memory = session.container
    guard case .reopened = session.retryIfInMemory() else {
      Issue.record("The store opened and the session did not move to it")
      return
    }
    #expect(session.container === store.container)
    #expect(memory != nil)
  }

  // MARK: - The apps, from their source

  @Test("Both apps ask for the store again each time they are opened, and draw themselves on the one they have", arguments: [
    "DrinkTracker/DrinkTrackerApp.swift", "DrinkTrackerWatch/DrinkTrackerWatchApp.swift",
  ])
  func theAppsAskAgain(_ path: String) throws {
    let code = try SourceScan.code(path)
    let onChange = try SourceScan.block(".onChange(of: scenePhase)", in: code)
    if path.contains("Watch") {
      #expect(onChange.contains("guard phase == .active else { return }"))
      #expect(onChange.contains("store.retryIfInMemory()"))
      #expect(code.contains("CounterView(isStoreInMemory: store.isInMemory)"))
    } else {
      // Before anything else that reads the log.
      let active = try #require(onChange.range(of: "case .active:"))
      let first = onChange[active.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
      #expect(first.hasPrefix("session.reopenStoreIfNeeded()"))
      #expect(try SourceScan.block("func reopenStoreIfNeeded()", in: code).contains("store.retryIfInMemory()"))
    }
    let root = try SourceScan.block("struct StoreRoot: View", in: code)
    #expect(root.contains(".id(ObjectIdentifier(store.container))"))
    #expect(root.contains(".modelContainer(store.container)"))
  }

  /// The day drawn over memory is an ordinary empty one.
  /// In a test bundle, which has no iCloud container, a configuration that asks
  /// for mirroring and one that refuses it look the same.
  @Test("Memory is never mirrored to iCloud, where the store sends the same rows")
  func memoryIsNotMirrored() throws {
    let memory = try SourceScan.block(
      "static func inMemory() -> ModelContainer", in: SourceScan.code("Shared/AppGroup.swift")
    )
    #expect(memory.contains("isStoredInMemoryOnly: true, cloudKitDatabase: .none)"))
  }

  @Test("The phone reads its settings again when the store comes back")
  func settingsComeBackToo() throws {
    let app = try SourceScan.code("DrinkTracker/DrinkTrackerApp.swift")
    let reopen = try SourceScan.block("func reopenStoreIfNeeded()", in: app)
    let reopened = try #require(reopen.range(of: "case .reopened:"))
    let failed = try #require(reopen.range(of: "case .failed("))
    #expect(reopen[reopened.upperBound..<failed.lowerBound].contains("settings = Self.readSettings()"))
    // One way to make them, so the watch goes on hearing of a change.
    #expect(app.components(separatedBy: "AppSettings()").count == 2)
    #expect(try SourceScan.block("static func readSettings()", in: app).contains("settings.watchBridge = {"))
  }

  @Test("Today says when nothing is being saved")
  func todaySaysSo() throws {
    let today = try SourceScan.code("DrinkTracker/Features/Today/TodayView.swift")
    #expect(today.contains("private var isStoreInMemory: Bool { store.repository.isInMemory }"))
    #expect(try SourceScan.block("func counterSection(lowered:", in: today).contains("if isStoreInMemory { StorageWarningStrip() }"))
  }

  // MARK: - Health, while on memory

  /// `DrinkStore` is the one type that writes the log to Health, and no tier
  /// reaches it. Each of its five ways to Health asks `isInMemory` before the
  /// first thing it asks of Health, authorization aside.
  @Test("The phone neither writes to Health nor takes from it while on memory", arguments: [
    "func save(_ drink:", "func delete(_ drink:", "func backfillHealthKit(", "func syncFromHealth(",
    "func settleWithHealth(",
  ])
  func healthIsLeftAloneOnMemory(_ function: String) throws {
    let body = try SourceScan.body(of: function, in: "DrinkTracker/Persistence/DrinkStore.swift")
    let guardRange = try #require(
      body.range(of: "!repository.isInMemory"), "\(function) no longer asks whether it runs on memory"
    )
    let firstCall = try #require(body.range(of: "await health."), "\(function) no longer reaches Health")
    #expect(guardRange.lowerBound < firstCall.lowerBound, "\(function) reaches Health before asking")
  }

  // MARK: - Settings, while on memory

  private static let settings = "DrinkTracker/Features/Settings/SettingsHealthSection.swift"

  /// Two rows of one card say what becomes of the log, and neither asks by
  /// itself whether there is a store.
  @Test("Settings asks the log whether it runs on memory, and tells both of its statuses")
  func settingsAsksTheLog() throws {
    let card = try SourceScan.block("struct SettingsStatusCard: View", in: SourceScan.code(Self.settings))
    // Asked of the log itself, as Today asks it: any process in the App Group
    // can write `Diagnostics.storeMode`.
    #expect(card.contains("private var isStoreInMemory: Bool { DrinkRepository(context: modelContext).isInMemory }"))
    #expect(card.contains("HealthStatusRow(isStoreInMemory: isStoreInMemory)"))
    #expect(card.contains("CloudStatusRow(isStoreInMemory: isStoreInMemory)"))
  }

  /// Its Apple Health line was built from the permission alone, so with Health
  /// allowed it went on showing a tick and "Saving to Health" while nothing went
  /// there.
  @Test("Settings does not say drinks are saved to Health while on memory", arguments: [
    ("private var healthStatusText:", "\"Not saving to Health\""),
    ("private var healthStatusSymbol:", "\"circle.dashed\""),
    ("private var healthNote:", "\"Nothing is saved to Health until the app can store it.\""),
  ])
  func settingsSaysSo(_ property: String, _ onMemory: String) throws {
    #expect(try SourceScan.block("private var healthStatusColor:", in: SourceScan.code(Self.settings))
      .contains("health.authorization == .authorized && !isStoreInMemory ? .accentColor"))
    #expect(try whatSettingsSays(property, onMemoryWith: "authorized") == onMemory)
  }

  /// The row beneath says whether anything is saved at all, so memory comes
  /// before anything iCloud answers.
  @Test("Settings says nothing is being saved while on memory, whatever iCloud answers", arguments: [
    ("private var cloudStatusText:", "if isStoreInMemory { return \"Not saving — storage unavailable\" }"),
    ("private var cloudStatusSymbol:", "if isStoreInMemory { return \"exclamationmark.triangle\" }"),
    ("private var cloudNote:", "if isStoreInMemory {"),
  ])
  func settingsSaysNothingIsSaved(_ property: String, _ onMemory: String) throws {
    let settings = try SourceScan.code(Self.settings)
    let said = try SourceScan.block(property, in: settings).trimmingCharacters(in: .whitespacesAndNewlines)
    #expect(said.hasPrefix(onMemory))
    #expect(try SourceScan.block("private var cloudStatusColor:", in: settings)
      .contains("account == \"available\" && !isStoreInMemory ? .accentColor"))
    // The note's two forms, before and after a press that did not help.
    let note = try SourceScan.block("if isStoreInMemory {", in: SourceScan.block("private var cloudNote:", in: settings))
    #expect(note.components(separatedBy: "so drinks you log aren't saved yet.").count == 3)
  }

  /// With any other answer from Health its note says that the log is kept in
  /// the app, which is not so on memory either. There that sentence is left out,
  /// and with it the whole note where it says nothing else.
  @Test("No Health note says the log is kept in the app while on memory", arguments: [
    ("denied", "\"Turn on access in the Settings app, under Privacy & Security and then Health, to save drinks there and see what other apps record.\""),
    ("notDetermined", "\"Set up Apple Health to save drinks there and see what other apps record.\""),
    ("unavailable", "nil"),
  ])
  func healthNotesClaimNothing(_ answer: String, _ onMemory: String) throws {
    #expect(try whatSettingsSays("private var healthNote:", onMemoryWith: answer) == onMemory)
  }

  /// A switch takes the first case that fits, so the one for memory is drawn
  /// only if it stands before the plain one.
  private func whatSettingsSays(_ property: String, onMemoryWith answer: String) throws -> String {
    let cases = try SourceScan.block(property, in: SourceScan.code(Self.settings))
    let memory = try #require(
      cases.range(of: "case .\(answer) where isStoreInMemory:"),
      "\(property) no longer asks whether it runs on memory, with Health \(answer)"
    )
    let plain = try #require(cases.range(of: "case .\(answer):"), "\(property) no longer has a plain case for \(answer)")
    try #require(memory.upperBound < plain.lowerBound, "\(property) never reaches its case for memory, with Health \(answer)")
    return cases[memory.upperBound..<plain.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
  }

  // MARK: - Helpers

  private func beer(at date: Date) -> LoggedDrink {
    LoggedDrink(loggedAt: date, type: .beer, volumeOunces: 12, abvPercent: 5)
  }

  private func spending() throws -> SpendingRecord {
    let date = try #require(CalendarDate(containing: day, calendar: .current))
    let amount = try #require(MoneyAmount(minorUnits: 1_250, scale: 2, currencyCode: "USD"))
    return SpendingRecord(date: date, amount: amount, place: .out)
  }
}
