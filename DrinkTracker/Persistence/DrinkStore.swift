import DrinkTrackerCore
import Foundation
import SwiftData

/// All writes to the drink log from inside the app.
///
/// Persistence itself lives in the shared `DrinkRepository`; this adds the parts
/// only the app can do — mirroring to HealthKit, and replacing the Health sample
/// when an entry is edited.
///
/// **The log is written first, and Health follows it** (ADR-0004's third
/// 2026-09-16 amendment). A row waiting for its sample is a state the app
/// already finishes on its own — it is how every drink the widget and the
/// watch log arrives, and `backfillHealthKit` mirrors it. A sample for a drink
/// the log does not hold is not: Tallyist never imports its own samples, so
/// nothing in the app can see it, and Health's count is simply wrong for good.
/// The save used to write Health first and then swallow a store save that
/// failed, which is how the second state was reached.
///
/// **One thing comes the other way: a drink somebody deletes in Health leaves the
/// log** (ADR-0071, `followDeletions`).
///
/// **What follows in Health happens one drink at a time** (`HealthKitService.turns`,
/// ADR-0004's second 2026-12-22 amendment). The log never waits for it: a tap is
/// in the store before Health is asked anything, whatever else Health is busy with.
///
/// **What nobody asked for lets iCloud go first** (`CloudArrival`, ADR-0071): the
/// foreground sweeps give drinks the names of their samples, and a row written on a
/// device that has not heard of an edit made on another takes the edit back.
@MainActor
struct DrinkStore {
  let repository: DrinkRepository
  let health: HealthKitService
  let iCloud: CloudArrival

  init(context: ModelContext, health: HealthKitService, iCloud: CloudArrival? = nil) {
    self.repository = DrinkRepository(context: context)
    self.health = health
    self.iCloud = iCloud ?? .shared
  }

  /// Saves a drink, replacing the existing entry when the draft came from Edit.
  ///
  /// Returns the persisted value so callers can show the "last logged" line.
  /// Throws, having written nothing to the log or to Health, when the entry
  /// cannot be read or the save fails; the failure is on the Diagnostics
  /// timeline.
  @discardableResult
  func save(_ drink: LoggedDrink) async throws -> LoggedDrink {
    var drink = drink

    // The log first. Until Health answers, the row keeps pointing at the
    // sample it already mirrors — none, for a new drink, which is the state a
    // widget-logged drink waits in for backfill.
    //
    // Which sample that is comes from the stored row — or, when the row is
    // already gone, from the value itself. Remove → Undo re-saves the deleted
    // `LoggedDrink` after the hard delete, so reading only the row sent every
    // undo down the fresh-sample path: an undone adopted import got a
    // Tallyist sample beside the other app's and lost its foreign id. The
    // decision is `HealthSampleRetirement` (tier 1); a draft's
    // `makeLoggedDrink` never carries a sample id, so only a value read back
    // from the store can supply one here.
    //
    // A throwing read: an entry that could not be read is not a new drink.
    let isNew: Bool
    do {
      let stored = try repository.entryOrThrow(with: drink.id)
      let named = HealthSampleRetirement(
        existingSampleID: stored?.healthKitSampleID,
        incomingSampleID: drink.healthKitSampleID
      ).sampleToRetire
      // One that Health is known to hold no longer is not written down again. The
      // row then names none, and is backfill's to finish whatever becomes of this
      // process.
      drink.healthKitSampleID = named.flatMap { health.isGone($0) ? nil : $0 }
      isNew = stored == nil && drink.healthKitSampleID == nil
    } catch {
      Diagnostics.appendTimeline("app save not written — entry unreadable: \(error)")
      throw error
    }
    do {
      try repository.saveOrThrow(drink)
    } catch {
      Diagnostics.appendTimeline("app save not written: \(error)")
      throw error
    }
    WidgetReloads.reload(because: "app saved a drink")

    // Nothing goes to Health from memory standing in for a store that could not
    // be opened (ADR-0004's 2026-12-21 amendment). The row ends with the process
    // and the sample would not: a drink in Health that no log holds, which
    // nothing in the app can see again. If the store opens later the row is
    // carried into it unsampled, and backfill mirrors it.
    guard !repository.isInMemory else { return drink }

    // Then Health. A drink the log has never held is backfill's until it names a
    // sample. Any other change is written down until Health has it.
    if !isNew { health.owe(drink.id, drink.healthKitSampleID, isRemoval: false) }
    let saved = drink
    switch await health.turns.take({ await mirror(saved, isNew: isNew) }) {
    case .recorded(let sampleID):
      drink.healthKitSampleID = sampleID
      // The widgets drew this drink a moment ago, before Health answered,
      // with a − that could remove it. Now that Health owns it, their − is
      // dimmed (ADR-0062), so they redraw — otherwise a phone locked within
      // one Health round trip shows a live − over it until the next write.
      WidgetReloads.reload(because: "Health sample recorded")
    case .unchanged:
      break
    case .unrecorded(let error):
      Diagnostics.appendTimeline("Health sample not recorded on the row: \(error)")
    }
    return drink
  }

  /// What `mirror` did about the sample the row names.
  private enum Mirroring {
    /// It names this one now. None, when Health held none and took none: the
    /// drink then waits for backfill.
    case recorded(UUID?)
    /// It names what it did.
    case unchanged
    /// It could not be told. The drink is in the log, which is the record.
    case unrecorded(any Error)
  }

  /// Makes Health say what the log says of one drink: a sample for it as it now
  /// reads is written, in the place of the one that stood for it, and the row
  /// learns its id.
  ///
  /// Only ever inside a turn (`HealthKitService.turns`). It waits for Health two
  /// or three times, and another save, removal or backfill of the same drink
  /// landing between them left Health without the drink, or the row naming a
  /// sample Health had replaced.
  ///
  /// - Parameter isNew: the drink has never had a sample, so there is nothing in
  ///   Health to look for.
  private func mirror(_ drink: LoggedDrink, isNew: Bool) async -> Mirroring {
    // The log does not wait its turn, so it may have moved on, and it is what the
    // row says now that Health is to say. A log that cannot be read just now is
    // taken as it was.
    var drink = drink
    do {
      guard let now = try repository.entryOrThrow(with: drink.id)?.logged else { return .unchanged }
      drink = now
    } catch {}
    let old = drink.healthKitSampleID
    // A new drink the backfill got to first.
    if isNew, old != nil { return .unchanged }
    // Two edits can be in the log before the first has its turn. That turn gave Health
    // both and struck them out, and this one writes the drink once more. Stopped in the
    // middle of it, the app has to find that written down.
    if !isNew, health.owed[drink.id] == nil { health.owe(drink.id, old, isRemoval: false) }
    let debt = health.owed[drink.id]

    // Nothing is written where the row names a sample that is not this app's. An
    // adopted import (ADR-0016) keeps the other app's sample id as its dedup key
    // and its backfill guard; overwriting that id let a re-delivered sample insert
    // a duplicate row, and writing our own sample doubled the drink in Health.
    // The same holds while Health is not authorized: the old sample is still
    // there, so the row keeps pointing at it rather than entering the
    // backfill queue and being mirrored a second time when access returns, and
    // the next authorized edit replaces it.
    var standing: [HealthKitService.OwnSample] = []
    if !isNew {
      let held = await health.ownSamples(for: drink.id, named: old)
      let retirement = HealthSampleRetirement(existingSampleID: old, incomingSampleID: nil)
      guard retirement.resolution(for: held.owner) == .writeFresh else {
        // Another app's, so there is nothing to change. One Health does not show may
        // still be on its way.
        if held.owner == .notOurs { health.settled(drink.id, debt) }
        return .unchanged
      }
      standing = held.standing
    }
    // Put back after a removal, it has a history that another device may know of.
    let sampleID = await health.save(drink, inPlaceOf: standing, isFirst: isNew && debt == nil)
    // Health took none. What it held stands, the row goes on naming it, and the
    // change is still owed.
    if sampleID == nil, old == nil || !standing.isEmpty { return .unchanged }

    do {
      switch try repository.recordHealthSample(sampleID, for: drink, replacing: old) {
      case .recorded:
        // With none taken the change is still owed, and the sample that Health takes
        // for it later has to say that it is not the drink's first.
        if sampleID != nil { health.settled(drink.id, debt) }
        return .recorded(sampleID)
      case .alreadyMirrored(let theirs):
        // Another device mirrored the drink, and iCloud brought its row while
        // Health answered. If Health has that device's sample as well, it was
        // written by 1.8 or earlier, with nothing to say the two are one drink.
        if let sampleID, await health.holds(theirs) { await health.retract(sampleID) }
        health.settled(drink.id, debt)
        return .unchanged
      case .stale:
        guard let sampleID else { return .unchanged }
        // Removed while Health answered, and the sample stands for nothing. Or
        // edited, here or on another device, and it stands for the drink as it
        // was: then once more, since no turn is coming for the other device's.
        guard let now = try repository.entryOrThrow(with: drink.id)?.logged else {
          health.owe(drink.id, sampleID, isRemoval: true)
          _ = await health.retireSample(sampleID, for: drink.id)
          return .unchanged
        }
        return await mirror(now, isNew: false)
      }
    } catch {
      // A new drink's row still names no sample, so its sample goes and backfill
      // mirrors the drink later. An edit's row names the one just replaced, and
      // backfill passes it by: its sample stays, where the next edit or removal
      // finds it by the entry's id.
      if old == nil, let sampleID { await health.retract(sampleID) }
      return .unrecorded(error)
    }
  }

  /// Saves several drinks in one go, returning the last for the "just logged" line.
  ///
  /// Each is written individually so every one gets its own HealthKit sample and
  /// stays separately editable.
  ///
  /// Throws only when nothing was saved. A failure partway leaves the earlier
  /// drinks written, and saying the whole thing failed would invite the retry
  /// that writes them twice — the rule `LogDrinkIntent.write` states for Siri.
  @discardableResult
  func save(_ drinks: [LoggedDrink]) async throws -> LoggedDrink? {
    var saved: LoggedDrink?
    for drink in drinks {
      do {
        saved = try await save(drink)
      } catch {
        guard saved != nil else { throw error }
        return saved
      }
    }
    return saved
  }

  /// Persists an adopted import — deliberately NOT `save(_:)` (ADR-0016).
  ///
  /// `save` writes a fresh Health sample and retires the entry's old one, and
  /// both halves are wrong here: the old sample belongs to *another app* (we
  /// couldn't delete it, and mustn't want to — it is the Health record), and
  /// writing our own would double-count the drink in Health. Adoption changes
  /// what the *log* knows, and Health already knows everything it should.
  @discardableResult
  func adopt(_ adopted: LoggedDrink) throws -> LoggedDrink {
    do {
      try repository.saveOrThrow(adopted)
    } catch {
      Diagnostics.appendTimeline("adoption not written: \(error)")
      throw error
    }
    WidgetReloads.reload(because: "app adopted a Health drink")
    return adopted
  }

  /// Records that a day had no alcohol.
  ///
  /// Returns Void rather than the repository's Bool: the calendar only offers this
  /// on a day with no entries, so the refusal case can't be reached from there, and
  /// a discarded Bool at every call site would suggest otherwise.
  ///
  /// No widget reload here. The Lock Screen's widget says "No alcohol today",
  /// but it cannot be seen while the app is in front, and the app reloads every
  /// widget when it is left (`WidgetReloads.appLeftForeground`).
  func markAlcoholFree(_ day: Date) {
    repository.markAlcoholFree(day)
  }

  func unmarkAlcoholFree(_ day: Date) {
    repository.unmarkAlcoholFree(day)
  }

  /// Removes a drink from the log, then retires its Health sample — in that
  /// order, for the reason the type's comment gives.
  ///
  /// Returns the drink for an undo to re-save: as it was stored, but naming no
  /// sample once Health has removed ours, so putting it back writes a fresh one
  /// (`HealthSampleRetirement.sampleIDForUndo`). An adopted import still names
  /// the other app's.
  ///
  /// The sample is looked for by the entry even when the row names none: on a
  /// second device Health can arrive before the row that says which sample it
  /// was given.
  ///
  /// Throws, having removed nothing from either, when the entry cannot be read
  /// or the removal cannot be saved. It used to retire the sample first and
  /// then swallow a failed removal, which left a row pointing at a sample Health
  /// no longer had — a drink backfill never mirrors again, because its id is not
  /// nil.
  @discardableResult
  func delete(_ drink: LoggedDrink) async throws -> LoggedDrink {
    var removed: LoggedDrink
    do {
      removed = try repository.deleteOrThrow(id: drink.id) ?? drink
    } catch {
      Diagnostics.appendTimeline("app removal not written: \(error)")
      throw error
    }
    WidgetReloads.reload(because: "app removed a drink")
    // A drink logged on memory was never written to Health (`save`).
    guard !repository.isInMemory else { return removed }
    let (sampleID, entryID) = (removed.healthKitSampleID, removed.id)
    health.owe(entryID, sampleID, isRemoval: true)
    let outcome = await health.turns.take { await health.retireSample(sampleID, for: entryID) }
    removed.healthKitSampleID = HealthSampleRetirement.sampleIDForUndo(sampleID, after: outcome)
    return removed
  }

  /// What the app does about Health each time it comes to the front, in this order.
  ///
  /// First what Health has to tell. A drink deleted there, or logged in another app, then
  /// does not stand behind what the log has for Health, which is held back for iCloud and
  /// can take a while.
  func sweep() async {
    await syncFromHealth()
    await settleWithHealth()
    await backfillHealthKit()
  }

  /// Whether what nobody asked for may be written now. Not once another sweep is waiting
  /// for this one to end, with the app back in front: that one hears from Health first,
  /// and then does what this one leaves.
  private func iCloudHasGoneFirst() async -> Bool {
    await iCloud.goesFirst { health.sweeps.isAnotherWaiting }
  }

  /// Makes in Health the changes it has not taken yet: those it refused, and those
  /// the app was stopped before making (`HealthKitService.owed`, ADR-0071).
  ///
  /// By what the log says now, so a drink edited again, or removed and put back,
  /// needs nothing remembered but that Health may be behind. One that Health does not
  /// show, and a removed one, are looked at again until their month is over
  /// (`Debt.isRemembered`).
  func settleWithHealth() async {
    guard health.authorization == .authorized, !repository.isInMemory else { return }
    for entryID in health.owed.keys {
      // A drink removed weeks ago has nothing left there as a rule, and then there is
      // nothing to wait for.
      if await !health.turns.take({ await settle(entryID, afterICloud: false) }) {
        guard await iCloudHasGoneFirst() else { return }
        _ = await health.turns.take { await settle(entryID, afterICloud: true) }
      }
    }
  }

  /// False when there is something to change that is to wait for iCloud.
  private func settle(_ entryID: UUID, afterICloud: Bool) async -> Bool {
    // Read at its turn: the drink's own may have come first.
    guard let debt = health.owed[entryID] else { return true }
    do {
      if let row = try repository.entryOrThrow(with: entryID)?.logged {
        // Back since it was removed, with the sample whoever put it back gave it.
        if debt.isRemoval, let named = row.healthKitSampleID, await health.holds(named) {
          health.settled(entryID, debt)
        } else {
          guard afterICloud else { return false }
          _ = await mirror(row, isNew: false)
        }
      } else if debt.isRemoval {
        guard let left = await health.leftBehind(by: debt, for: entryID) else { return true }
        if !left.isEmpty {
          guard afterICloud else { return false }
          guard await health.deleteSamples(left) else { return true }
        }
      }
      if Date().timeIntervalSince(debt.since) > HealthKitService.Debt.isRemembered { health.settled(entryID, debt) }
    } catch {
      // The log cannot be read just now, so it is left for next time.
    }
    return true
  }

  /// Mirrors anything logged outside the app — currently the widget — into Health.
  ///
  /// The widget writes to SwiftData only, because writing to Health from a
  /// short-lived extension process is unreliable. Those entries land with no sample
  /// id, and this sweeps them up the next time the app is foregrounded.
  ///
  /// Cheap to call repeatedly: with Health denied nothing is ever written, the ids
  /// stay nil, and each pass is one fetch that changes nothing. Nothing is
  /// written from a log on memory either, for `save`'s reason.
  ///
  /// A drink from the watch waits on every device, and iCloud may be bringing the row
  /// of one that has mirrored it, or on which it was edited since. So it goes first.
  ///
  /// Each sample id is saved as soon as Health answers, never held unsaved
  /// across the next await: a store write that fails meanwhile rolls the
  /// context back (`DrinkRepository`'s `commit`) and takes the id with it. The
  /// ids are read as values, not models, so a row removed while Health answers
  /// is a missed compare rather than a write to a deleted model.
  func backfillHealthKit() async {
    guard health.authorization == .authorized, !repository.isInMemory,
          !repository.awaitingHealthKitSync().isEmpty, await iCloudHasGoneFirst() else { return }
    // Each drink stamped here becomes one the widgets' − may no longer remove
    // (ADR-0062), so they redraw once the sweep has stamped any — at the end,
    // or where it stops.
    var stamped = 0
    defer {
      if stamped > 0 { WidgetReloads.reload(because: "Health samples recorded") }
    }
    for id in repository.awaitingHealthKitSync().map(\.entryID) {
      // Asked again for each: there can be hundreds, and iOS can suspend the app in the
      // middle of them.
      guard await iCloudHasGoneFirst() else { return }
      // A turn for each, so a drink logged meanwhile waits for one of them and
      // not for all.
      let mirrored = await health.turns.take { () -> Mirroring in
        // Read again at its turn, never from the list above: a save may have
        // mirrored this row since, or an edit changed what it says.
        guard let row = try? repository.entryOrThrow(with: id),
              row.healthKitSampleID == nil else { return .unchanged }
        return await mirror(row.logged, isNew: true)
      }
      switch mirrored {
      case .recorded:
        stamped += 1
      case .unchanged:
        break
      case .unrecorded(let error):
        Diagnostics.appendTimeline("Health backfill stopped: \(error)")
        return
      }
    }
  }

  /// The other direction: mirrors alcohol data other apps put in Health into the
  /// log — a positive count as a count-based entry (ADR-0014), a zero as a
  /// no-alcohol marker (ADR-0025) — and removes either kind of mirror when its
  /// sample is deleted at the source. A drink of the log's own leaves it when its
  /// sample is deleted in Health (`followDeletions`).
  ///
  /// Incremental and idempotent — the anchored query returns only changes, and
  /// the repository dedups by sample UUID — so it rides the same foreground
  /// sweep as `backfillHealthKit`. The two never touch the same rows: backfill
  /// writes entries with no sample id, imports arrive with one.
  ///
  /// A step at a time, saved, with a yield between: a first import can hold
  /// years of another app's samples, and applied in one go it held the main
  /// actor, and so every tap, until the last was in.
  ///
  /// Not on memory standing in for a store that could not be opened (ADR-0004's
  /// 2026-12-21 amendment). The anchor outlives the process and what was applied
  /// to memory does not, so every drink, zero and deletion such a sweep took in
  /// would be passed over for good. `fetchExternalChanges` moves the anchor
  /// itself when Health has nothing for the log, so it is not asked either.
  func syncFromHealth() async {
    guard !repository.isInMemory else { return }
    guard var delta = await health.fetchExternalChanges() else { return }
    // The repository owns the order (deletions first — see
    // `applyExternalChanges`); the anchor advances only once it has applied
    // everything, so a sweep cut short replays rather than skips — and so
    // does a sweep whose reads or saves failed, which is why a throw here
    // withholds the commit (ADR-0025's second 2026-09-16 amendment).
    do {
      // Before the additions: a drink that moves to a sample among them is then
      // not imported beside itself.
      var missing = try await followDeletions(in: delta)
      try await takeIn(delta)
      // Another device's change can reach this Health as a deletion now and the
      // new sample a moment later, so a drink leaves only when a second look says
      // so too.
      var looks = 1
      while !missing.isEmpty, looks < 4 {
        try await Task.sleep(for: .seconds(2))
        guard let again = await health.fetchExternalChanges() else { break }
        delta = again
        looks += 1
        missing = try await followDeletions(in: delta, after: missing, isLast: looks == 4)
        try await takeIn(delta)
      }
      // One still missing is looked at again next time, from the same anchor.
      if missing.isEmpty { health.commit(delta) }
    } catch {
      Diagnostics.appendTimeline("Health changes not applied, anchor kept: \(error)")
    }
    // Either way: a sweep that stopped partway may still have changed the log.
    WidgetReloads.reload(because: "Health changes applied")
  }

  /// Applies what other apps added and deleted.
  private func takeIn(_ delta: HealthKitService.ExternalBeverageDelta) async throws {
    var sweep = ExternalSweep(added: delta.added, deletedIDs: delta.deletedIDs)
    while !sweep.isFinished {
      try repository.applyNextStep(of: &sweep)
      await Task.yield()
    }
  }

  /// Takes the drinks somebody deleted in Health out of the log (ADR-0071).
  ///
  /// `HealthDeletions` has the rule. A drink it finds gone leaves only if it is in
  /// `earlier`, what the look before this one found; the others are returned, for
  /// the next. So the first look removes nothing.
  ///
  /// Nothing is followed while Tallyist may not write to Health: turning that off
  /// there and clearing out what it saved go together. Health can hold the report
  /// back until access returns, and then it is followed by the same rules.
  ///
  /// Throws when Health or the log cannot be read, having removed nothing: that
  /// Health holds a drink no longer has to be its answer, not its silence.
  ///
  /// iCloud goes first only where a row or Health is to be written. A drink that Health
  /// holds nowhere is on its way out of the log everywhere, and does not wait for it.
  /// Health is asked again after the wait, or a sample that came in it would not be
  /// known for new, and so for an edit's (`HealthKitService.standing`).
  private func followDeletions(
    in delta: HealthKitService.ExternalBeverageDelta, after earlier: Set<UUID> = [], isLast: Bool = false
  ) async throws -> Set<UUID> {
    guard delta.followsDeletions else { return [] }
    guard try !repository.drinks(naming: Set(delta.deletedIDs)).isEmpty else { return [] }
    // In a turn: a drink edited since has its new sample in Health by then.
    func look(at delta: HealthKitService.ExternalBeverageDelta, afterICloud: Bool) async throws -> Set<UUID>? {
      try await health.turns.take { () -> Result<Set<UUID>?, any Error> in
        do {
          return .success(
            try await removeWhatIsGone(in: delta, after: earlier, isLast: isLast, afterICloud: afterICloud)
          )
        } catch {
          return .failure(error)
        }
      }.get()
    }
    if let missing = try await look(at: delta, afterICloud: false) { return missing }
    guard await iCloudHasGoneFirst(), let now = await health.fetchExternalChanges() else { throw CancellationError() }
    return try await look(at: now, afterICloud: true) ?? []
  }

  /// None when there is something to write that is to wait for iCloud.
  private func removeWhatIsGone(
    in delta: HealthKitService.ExternalBeverageDelta, after earlier: Set<UUID>, isLast: Bool, afterICloud: Bool
  ) async throws -> Set<UUID>? {
    guard health.authorization == .authorized else { return [] }
    // One with a change that Health has not taken is not gone, and Health is told of
    // the change again.
    let owed = health.owed
    let named = try repository.drinks(naming: Set(delta.deletedIDs))
    guard afterICloud || named.allSatisfy({ owed[$0.id] == nil }) else { return nil }
    for drink in named where owed[drink.id] != nil { _ = await mirror(drink, isNew: false) }
    let drinks = named.filter { owed[$0.id] == nil }

    // Those gone, and with them those that may be, which stay and still count as days
    // that Health was cleared of.
    var gone: [LoggedDrink] = [], missing: [LoggedDrink] = []
    // A hundred at a time, and no further than it takes to see that it was.
    for start in stride(from: 0, to: drinks.count, by: 100)
    where !HealthDeletions.isClearing(missing, healthHoldsOthers: true) {
      let some = Array(drinks[start..<min(start + 100, drinks.count)])
      let standing = try await health.standing(for: some, arrived: delta.unidentified)
      let found = HealthDeletions(
        of: some, standing: standing, taken: try repository.samplesNamed(among: standing.map(\.id)),
        hiddenBefore: delta.hiddenBefore, own: delta.deletedEntries
      )
      guard afterICloud || found.moved.isEmpty else { return nil }
      for drink in some {
        if let sample = found.moved[drink.id] {
          _ = try repository.recordHealthSample(sample, for: drink, replacing: drink.healthKitSampleID)
        } else if found.gone.contains(drink.id) {
          gone.append(drink)
          missing.append(drink)
        } else if found.unseen.contains(drink.id) {
          missing.append(drink)
        }
      }
    }

    // Health is asked for others only where that makes the difference. What the app
    // has written since the last look does not say that anything was left.
    if HealthDeletions.isClearing(missing, healthHoldsOthers: false),
       HealthDeletions.isClearing(missing, healthHoldsOthers: try await health.holdsAny(besides: delta.ownAdded)) {
      Diagnostics.appendTimeline("\(missing.count) or more drinks gone from Health at once, log kept")
      return []
    }
    // A device still on 1.8 has written a sample that iCloud has not told the log of.
    // It does not say which drink it is for, and may be for one of these, whose time
    // was corrected there. They wait for iCloud, and then stay.
    if !gone.isEmpty, try !repository.samplesNamed(among: Array(delta.unidentified)).isSuperset(of: delta.unidentified) {
      return isLast ? [] : Set(gone.map(\.id))
    }
    let leaving = gone.filter { earlier.contains($0.id) }
    let removed = try repository.removeDeletedInHealth(leaving)
    if removed > 0 {
      // Health may yet be sent a sample another device wrote for one of them. When it
      // was deleted there is not known, so none from the last week is taken for older.
      let since = Date().addingTimeInterval(-HealthSampleRetirement.aWeek)
      for drink in leaving { health.owe(drink.id, drink.healthKitSampleID, isRemoval: true, since: since) }
      Diagnostics.appendTimeline("removed \(removed) deleted in Health")
    }
    return Set(gone.map(\.id)).subtracting(earlier)
  }

  /// Leaves one entry for each Health sample that this device and another both
  /// imported (`DrinkRepository.removeDuplicateImports`).
  ///
  /// Run when the app's root appears and whenever an iCloud import ends
  /// (`StoreRoot`): a sweep never writes a sample this store has a row for, so
  /// iCloud is the only way a second one arrives. A failure is recorded and
  /// nothing else, since the rows are still there for the next pass.
  func removeDuplicateImports() {
    guard !repository.isInMemory else { return }
    do {
      let removed = try repository.removeDuplicateImports()
      guard removed > 0 else { return }
      Diagnostics.appendTimeline("removed \(removed) duplicate Health imports")
      WidgetReloads.reload(because: "duplicate Health imports removed")
    } catch {
      Diagnostics.appendTimeline("duplicate Health imports not removed: \(error)")
    }
  }
}
