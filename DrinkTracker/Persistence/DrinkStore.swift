import DrinkTrackerCore
import Foundation
import SwiftData

/// All writes to the drink log from inside the app.
///
/// Persistence itself lives in the shared `DrinkRepository`; this adds the parts
/// only the app can do — mirroring to HealthKit, and retiring the old Health sample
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
/// **What follows in Health happens one drink at a time** (`HealthKitService.turns`,
/// ADR-0004's second 2026-12-22 amendment). The log never waits for it: a tap is
/// in the store before Health is asked anything, whatever else Health is busy with.
@MainActor
struct DrinkStore {
  let repository: DrinkRepository
  let health: HealthKitService

  init(context: ModelContext, health: HealthKitService) {
    self.repository = DrinkRepository(context: context)
    self.health = health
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
      drink.healthKitSampleID = HealthSampleRetirement(
        existingSampleID: stored?.healthKitSampleID,
        incomingSampleID: drink.healthKitSampleID
      ).sampleToRetire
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

    // Then Health. A drink the log has never held has nothing there to replace.
    let saved = drink
    switch await health.turns.take({ await mirror(saved, retiringFirst: !isNew) }) {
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
    /// It names this one now. None, when the old one is gone and Health took no
    /// other: the drink then waits for backfill.
    case recorded(UUID?)
    /// It names what it did.
    case unchanged
    /// It could not be told. The drink is in the log, which is the record.
    case unrecorded(any Error)
  }

  /// Makes Health say what the log says of one drink: the sample that stood for
  /// it goes, a fresh one is written, and the row learns its id.
  ///
  /// Only ever inside a turn (`HealthKitService.turns`). It waits for Health two
  /// or three times, and another save, removal or backfill of the same drink
  /// landing between them left Health without the drink, or the row naming a
  /// sample Health had replaced.
  private func mirror(_ drink: LoggedDrink, retiringFirst: Bool) async -> Mirroring {
    // The log does not wait its turn, so it may have moved on. A drink edited
    // again or removed since has a turn of its own behind this one. One that says
    // the same may name another sample by now, and that is then the one to
    // replace. A log that cannot be read just now is taken as it was.
    var drink = drink
    do {
      guard let now = try repository.entryOrThrow(with: drink.id)?.logged else { return .unchanged }
      drink.healthKitSampleID = now.healthKitSampleID
      guard now == drink else { return .unchanged }
    } catch {}
    let old = drink.healthKitSampleID
    // A new drink the backfill got to first.
    if !retiringFirst, old != nil { return .unchanged }

    // The old sample goes before the replacement is written, so an edit never
    // leaves two beverages behind in Health.
    //
    // Unless there is no sample of ours to retire. An adopted import
    // (ADR-0016) keeps the other app's sample id as its dedup key and its
    // backfill guard; overwriting that id let a re-delivered sample insert a
    // duplicate row, and writing our own sample doubled the drink in Health.
    // Health cannot say which it is when the app may not read other apps'
    // samples, so the app replaces only a sample that proved to be its own.
    // The same holds while Health is not authorized: the old sample is still
    // there, so the row keeps pointing at it rather than entering the
    // backfill queue and being mirrored a second time when access returns.
    // Either way nothing new is written, and the next authorized edit of a
    // Tallyist-owned row retires its sample as before.
    if retiringFirst {
      let outcome = await health.retireSample(old, for: drink.id)
      let retirement = HealthSampleRetirement(existingSampleID: old, incomingSampleID: nil)
      guard retirement.resolution(after: outcome) == .writeFresh else { return .unchanged }
    }
    let sampleID = await health.save(drink)
    guard sampleID != old else { return .unchanged }

    do {
      switch try repository.recordHealthSample(sampleID, for: drink, replacing: old) {
      case .recorded:
        return .recorded(sampleID)
      case .alreadyMirrored(let theirs):
        // Another device mirrored the drink, and iCloud brought its row while
        // Health answered. If Health has that device's sample as well, it was
        // written by 1.8 or earlier, with nothing to say the two are one drink.
        if let sampleID, await health.holds(theirs) { await health.retract(sampleID) }
        return .unchanged
      case .stale:
        // Edited or removed while Health answered, so this sample mirrors
        // nothing the log holds. The edit writes its own.
        if let sampleID { await health.retract(sampleID) }
        return .unchanged
      }
    } catch {
      // A new drink's row still names no sample, so its sample goes and backfill
      // mirrors the drink later. An edit's row names the one just retired, and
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
  /// `save` retires the entry's old Health sample and writes a fresh one, and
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
    let outcome = await health.turns.take { await health.retireSample(sampleID, for: entryID) }
    removed.healthKitSampleID = HealthSampleRetirement.sampleIDForUndo(sampleID, after: outcome)
    return removed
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
  /// Each sample id is saved as soon as Health answers, never held unsaved
  /// across the next await: a store write that fails meanwhile rolls the
  /// context back (`DrinkRepository`'s `commit`) and takes the id with it. The
  /// ids are read as values, not models, so a row removed while Health answers
  /// is a missed compare rather than a write to a deleted model.
  func backfillHealthKit() async {
    guard health.authorization == .authorized, !repository.isInMemory else { return }
    // Each drink stamped here becomes one the widgets' − may no longer remove
    // (ADR-0062), so they redraw once the sweep has stamped any — at the end,
    // or where it stops.
    var stamped = 0
    defer {
      if stamped > 0 { WidgetReloads.reload(because: "Health samples recorded") }
    }
    for id in repository.awaitingHealthKitSync().map(\.entryID) {
      // A turn for each, so a drink logged meanwhile waits for one of them and
      // not for all.
      let mirrored = await health.turns.take { () -> Mirroring in
        // Read again at its turn, never from the list above: a save may have
        // mirrored this row since, or an edit changed what it says.
        guard let row = try? repository.entryOrThrow(with: id),
              row.healthKitSampleID == nil else { return .unchanged }
        return await mirror(row.logged, retiringFirst: false)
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
  /// sample is deleted at the source.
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
    guard let delta = await health.fetchExternalChanges() else { return }
    // The repository owns the order (deletions first — see
    // `applyExternalChanges`); the anchor advances only once it has applied
    // everything, so a sweep cut short replays rather than skips — and so
    // does a sweep whose reads or saves failed, which is why a throw here
    // withholds the commit (ADR-0025's second 2026-09-16 amendment).
    do {
      var sweep = ExternalSweep(added: delta.added, deletedIDs: delta.deletedIDs)
      while !sweep.isFinished {
        try repository.applyNextStep(of: &sweep)
        await Task.yield()
      }
      health.commit(delta)
    } catch {
      Diagnostics.appendTimeline("Health changes not applied, anchor kept: \(error)")
    }
    // Either way: a sweep that stopped partway may still have changed the log.
    WidgetReloads.reload(because: "Health changes applied")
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
