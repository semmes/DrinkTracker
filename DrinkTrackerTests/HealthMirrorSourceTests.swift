import Foundation
import Testing

/// What the app must keep doing with Health, read from its source: the service
/// and the store that use HealthKit are app code, which no test compiles. What
/// Health answers was checked on a simulator (ADR-0004's second
/// 2026-12-22 amendment, and ADR-0016's).
@Suite("Mirroring to Health, from its source")
struct HealthMirrorSourceTests {
  private let service = "DrinkTracker/Services/HealthKitService.swift"
  private let store = "DrinkTracker/Persistence/DrinkStore.swift"

  /// Without the pair, two devices' backfills leave two samples for one drink.
  /// HealthKit refuses the identifier alone, and ignores a version that does
  /// not rise.
  @Test("Every sample the app writes carries its entry's id and a version above the one it replaces")
  func samplesCarryTheirEntry() throws {
    let code = try SourceScan.code(service)
    let written: Int = code.components(separatedBy: "HKQuantitySample(").count - 1
    #expect(written == 1, "A second place writes samples")
    let save = try SourceScan.body(of: "func save(_ drink:", in: service)
    #expect(save.contains("HKMetadataKeySyncIdentifier: drink.id.uuidString"))
    #expect(save.contains(
      "let version = HealthSampleVersion.next(after: standing.compactMap(\\.version), isFirst: isFirst, at: Date())"
    ))
    #expect(save.contains("HKMetadataKeySyncVersion: version.number"))
  }

  /// Taken for a first sample, an edit's would have a device that has not heard of the
  /// edit name it on its own row, and send that row out over the edit.
  @Test("Only a drink that was never mirrored, nor removed and put back, has a first sample")
  func whatIsFirst() throws {
    let mirror = try SourceScan.block("func mirror(_ drink:", in: try SourceScan.code(store))
    #expect(mirror.contains("inPlaceOf: standing, isFirst: isNew && debt == nil)"))
    // One that Health refused is backfill's too, and no first sample for that.
    #expect(mirror.contains("if sampleID != nil { health.settled(drink.id, debt) }"))
    let saved = try SourceScan.body(of: "func save(_ drink:", in: store)
    #expect(saved.contains("if !isNew { health.owe(drink.id, drink.healthKitSampleID, isRemoval: false) }"))
    let asked = try SourceScan.body(of: "func standing(for drinks:", in: service)
    #expect(asked.contains("isEdit: isOwn && (Self.version(of: sample).map { !$0.isFirst } ?? arrived.contains(sample.uuid))"))
    let removal = try SourceScan.body(of: "func removeWhatIsGone(", in: store)
    #expect(removal.contains("health.standing(for: some, arrived: delta.unidentified)"))
  }

  /// The other way round, an app stopped between the two left Health without the
  /// drink, which the log would now take for somebody's deletion (ADR-0071).
  @Test("An edit's sample is in before an older one goes")
  func newBeforeOld() throws {
    let save = try SourceScan.body(of: "func save(_ drink:", in: service)
    let saved = try #require(save.range(of: "try await store.save(sample)"))
    let deleted = try #require(save.range(of: "await store.deleteObjects("))
    #expect(saved.lowerBound < deleted.lowerBound)
    // And one Health will not let go of is not left beside it.
    let refused = try #require(save.range(of: "guard let deleted, deleted > 0 else {"))
    #expect(save[refused.upperBound...].contains("await retract(sample.uuid)"))
  }

  /// A query leaves other apps' samples out when read access is off, and does
  /// not say so. What the app wrote itself it always shows.
  @Test("A sample is ours if Health shows one of ours, and finding none never makes it so")
  func ownershipNeedsNoRead() throws {
    let own = try SourceScan.body(of: "func ownSamples(", in: service)
    #expect(own.contains("found.filter(Self.isOwn)"))
    #expect(own.contains("else { return (.unknown, []) }"))
    #expect(own.contains("if !standing.isEmpty || sampleID.map(gone.contains) == true { return (.ours, standing) }"))
    #expect(own.contains("return (found.contains { $0.uuid == sampleID } ? .notOurs : .unseen, [])"))
    // Both ways to a drink's samples go by its own id as well as the row's.
    let samples = try SourceScan.block("func samples(for entryID:", in: try SourceScan.code(service))
    #expect(samples.contains("HKMetadataKeySyncIdentifier"))
    #expect(own.contains("Self.samples(for: entryID, named: sampleID)"))
    let retire = try SourceScan.body(of: "func retireSample(", in: service)
    #expect(retire.contains("Self.samples(for: entryID, named: sampleID)"))
  }

  /// Two edits of one drink that overlapped left Health without it for good, and
  /// a save that overlapped the backfill left the row naming a sample Health had
  /// replaced. `Turns` is tier 1; that everything takes one is here.
  @Test("Whatever the app does in Health for a drink, it does in a turn, after the log has the change")
  func healthTakesTurns() throws {
    let code = try SourceScan.code(store)
    func calls(_ call: String) -> Int { code.components(separatedBy: call).count - 1 }

    let save = try SourceScan.block("func save(_ drink:", in: code)
    let written = try #require(save.range(of: "try repository.saveOrThrow(drink)"))
    let turn = try #require(save.range(of: "await health.turns.take({ await mirror("))
    #expect(written.lowerBound < turn.lowerBound)

    let delete = try SourceScan.block("func delete(_ drink:", in: code)
    let removed = try #require(delete.range(of: "try repository.deleteOrThrow("))
    let retired = try #require(delete.range(of: "await health.turns.take { await health.retireSample("))
    #expect(removed.lowerBound < retired.lowerBound)

    // One for each drink, so a tap waits for one of them and not for all.
    let each = try SourceScan.block("for id in repository.awaitingHealthKitSync()", in: code)
    let step = try SourceScan.block("await health.turns.take", in: each)
    #expect(step.contains("return await mirror("))

    // What Health is behind with is done the same way.
    let settled = try SourceScan.block("for entryID in health.owed.keys", in: code)
    #expect(settled.contains("if await !health.turns.take({ await settle(entryID, afterICloud: false) }) {"))
    #expect(settled.contains("_ = await health.turns.take { await settle(entryID, afterICloud: true) }"))
    #expect(calls("await settle(") == 2)
    let again = try SourceScan.block("func settle(_ entryID:", in: code)
    #expect(again.contains("await mirror(row, isNew: false)") && again.contains("await health.deleteSamples(left)"))
    #expect(calls("health.leftBehind(") == 1 && calls("health.deleteSamples(") == 1)

    // And nothing outside those reaches Health for a drink. `mirror` calls itself
    // when the log changed while Health answered, still in the same turn.
    let mirror = try SourceScan.block("func mirror(_ drink:", in: code)
    let removal = try SourceScan.block("func removeWhatIsGone(", in: code)
    #expect(removal.contains("await mirror(drink, isNew: false)"))
    #expect(calls("await removeWhatIsGone(") == 1)
    #expect(calls("await mirror(") == 5 && mirror.contains("return await mirror(now, isNew: false)"))
    #expect(calls("health.save(") == 1 && mirror.contains("await health.save("))
    #expect(calls("health.ownSamples(") == 1 && mirror.contains("await health.ownSamples("))
    #expect(calls("health.retireSample(") == 2 && mirror.contains("await health.retireSample("))
    #expect(calls("health.retract(") == mirror.components(separatedBy: "health.retract(").count - 1)
    #expect(try SourceScan.code(service).contains("let turns = Turns()"))
  }

  /// The log does not wait for a turn, so by the time one comes the row can say
  /// something else, or name another sample.
  @Test("A turn goes by what the row says when it comes")
  func turnsReadTheRowAgain() throws {
    let mirror = try SourceScan.block("func mirror(_ drink:", in: try SourceScan.code(store))
    let again = try #require(mirror.range(of: "try repository.entryOrThrow(with: drink.id)?.logged"))
    let taken = try #require(mirror.range(of: "drink = now"))
    let first = try #require(mirror.range(of: "if isNew, old != nil { return .unchanged }"))
    let health = try #require(mirror.range(of: "await health."))
    #expect(again.lowerBound < taken.lowerBound && taken.lowerBound < first.lowerBound)
    #expect(first.lowerBound < health.lowerBound)
  }

  /// An edit or a removal waiting its turn can name a sample the turn before it
  /// replaced. Asked for that one, Health finds nothing, which is also its answer
  /// for another app's sample, and the drink was then never written again.
  @Test("A sample known to be in Health no longer is not taken for another app's, or named again")
  func goneSamplesAreRemembered() throws {
    let save = try SourceScan.body(of: "func save(_ drink:", in: service)
    #expect(save.contains("gone.formUnion(standing.map(\\.id))"))
    let own = try SourceScan.body(of: "func ownSamples(", in: service)
    #expect(own.contains("if !standing.isEmpty, let sampleID, !standing.contains(where: { $0.id == sampleID }) { gone.insert(sampleID) }"))
    let retire = try SourceScan.body(of: "func retireSample(", in: service)
    #expect(retire.contains("if deleted > 0, let sampleID { gone.insert(sampleID) }"))
    #expect(retire.contains("return deleted > 0 || isGone ? .retired : .notOurs"))
    let look = try SourceScan.body(of: "func fetchExternalChanges(", in: service)
    #expect(look.contains("gone.formUnion(hiddenBefore == nil ? deleted : Set(identified.map(\\.uuid)))"))
    let written = try SourceScan.body(of: "func save(_ drink:", in: store)
    #expect(written.contains("drink.healthKitSampleID = named.flatMap { health.isGone($0) ? nil : $0 }"))
  }

  /// With no turn of its own coming, another device's edit that arrived while
  /// Health answered left Health without the drink.
  @Test("A drink edited while Health answered is mirrored again, and only a removed one's sample goes")
  func editedMeanwhile() throws {
    let mirror = try SourceScan.block("func mirror(_ drink:", in: try SourceScan.code(store))
    let stale = try #require(mirror.range(of: "case .stale:"))
    let gone = try SourceScan.block("guard let now = try repository.entryOrThrow(", in: String(mirror[stale.upperBound...]))
    #expect(gone.contains("await health.retireSample(sampleID, for: drink.id)"))
    let again = try #require(mirror.range(of: "return await mirror(now, isNew: false)"))
    #expect(stale.lowerBound < again.lowerBound)
  }

  /// A sample from 1.8 has no identifier, so Health keeps it beside ours.
  @Test("A drink another device mirrored meanwhile keeps that device's sample if Health has it")
  func anotherDevicesSampleStands() throws {
    let mirror = try SourceScan.block("func mirror(_ drink:", in: try SourceScan.code(store))
    let theirs = try #require(mirror.range(of: "case .alreadyMirrored(let theirs):"))
    let stale = try #require(mirror.range(of: "case .stale:"))
    #expect(mirror[theirs.upperBound..<stale.lowerBound].contains("await health.holds(theirs) { await health.retract(sampleID) }"))
  }

  @Test("The app looks for duplicate imports when it opens a store and after every iCloud import")
  func duplicatesAreLookedFor() throws {
    let root = try SourceScan.block("struct StoreRoot: View", in: try SourceScan.code("DrinkTracker/DrinkTrackerApp.swift"))
    #expect(root.contains(".task(id: ObjectIdentifier(store.container)) { removeDuplicateImports() }"))
    #expect(root.contains("if note.finishedImport?.succeeded == true { removeDuplicateImports() }"))
  }

  /// A store that opens after a launch on memory rebuilds the screens, and for a
  /// moment there are two Todays.
  @Test("Foreground sweeps wait for one another whichever Today asked")
  func sweepsAreChainedOnTheService() throws {
    let today = try SourceScan.code("DrinkTracker/Features/Today/TodayView.swift")
    let turn = try SourceScan.block("await health.sweeps.take", in: SourceScan.block("func runForegroundSweep()", in: today))
    let refresh = try #require(turn.range(of: "health.refreshAuthorization()"))
    let sweep = try #require(turn.range(of: "await store.sweep()"))
    #expect(refresh.lowerBound < sweep.lowerBound)
    #expect(calls("store.sweep()", in: today) == 1)
    #expect(try SourceScan.code(service).contains("let sweeps = Turns()"))
  }

  /// A drink deleted in Health, or logged in another app, waited behind whatever the log
  /// had for Health, which waits for iCloud.
  @Test("Each foreground hears what Health has to tell before it does anything there")
  func healthIsHeardFirst() throws {
    let sweep = try SourceScan.body(of: "func sweep()", in: store)
    let sync = try #require(sweep.range(of: "await syncFromHealth()"))
    let settle = try #require(sweep.range(of: "await settleWithHealth()"))
    let backfill = try #require(sweep.range(of: "await backfillHealthKit()"))
    #expect(sync.lowerBound < settle.lowerBound && settle.lowerBound < backfill.lowerBound)
  }

  @Test("A removed drink goes to its Undo naming a sample only if ours was not removed")
  func undoIsToldWhatHealthDid() throws {
    let delete = try SourceScan.body(of: "func delete(_ drink:", in: store)
    #expect(delete.contains("HealthSampleRetirement.sampleIDForUndo("))
  }

  /// Committed early, a sweep that was cut short would skip what it had not
  /// applied. In one go, it would hold the main actor for all of it.
  @Test("A sweep yields between its steps, and moves the anchor after the last one")
  func sweepYieldsThenCommits() throws {
    let steps = try SourceScan.block("while !sweep.isFinished", in: try SourceScan.body(of: "func takeIn(", in: store))
    #expect(steps.contains("await Task.yield()"))
    let sync = try SourceScan.body(of: "func syncFromHealth(", in: store)
    let last = try #require(sync.range(of: "try await takeIn(delta)", options: .backwards))
    let commit = try #require(sync.range(of: "health.commit(delta)"))
    #expect(last.lowerBound < commit.lowerBound)
    #expect(sync.components(separatedBy: "health.commit(").count == 2)
  }

  // MARK: - A drink deleted in Health leaves the log (ADR-0071)

  /// A removal cannot be taken back and iCloud carries it everywhere, while
  /// another device's edit can arrive as a deletion first and its sample after.
  @Test("A drink leaves the log only when a second look at Health agrees")
  func twoLooks() throws {
    let sync = try SourceScan.body(of: "func syncFromHealth(", in: store)
    let first = try #require(sync.range(of: "var missing = try await followDeletions(in: delta)"))
    let wait = try #require(sync.range(of: "try await Task.sleep(for: .seconds(2))"))
    let second = try #require(sync.range(of: "missing = try await followDeletions(in: delta, after: missing, isLast: looks == 4)"))
    #expect(first.lowerBound < wait.lowerBound && wait.lowerBound < second.lowerBound)
    // One that is still in doubt is asked about again next time.
    #expect(sync.contains("if missing.isEmpty { health.commit(delta) }"))

    let removal = try SourceScan.body(of: "func removeWhatIsGone(", in: store)
    #expect(removal.contains("let leaving = gone.filter { earlier.contains($0.id) }"))
    #expect(removal.contains("try repository.removeDeletedInHealth(leaving)"))
    #expect(try SourceScan.code(store).components(separatedBy: "removeDeletedInHealth(").count == 2)
  }

  /// Somebody who turns Tallyist's access off can have Health delete what it saved
  /// in the same step, and what was deleted before 1.9 was deleted when the app
  /// said the log would keep it.
  @Test("Nothing is followed while Tallyist may not write to Health, or from before it followed at all")
  func whenItFollows() throws {
    let follow = try SourceScan.body(of: "func followDeletions(", in: store)
    let guarded = try #require(follow.range(of: "guard delta.followsDeletions else { return [] }"))
    let turn = try #require(follow.range(of: "try await health.turns.take"))
    #expect(guarded.lowerBound < turn.lowerBound)
    #expect(follow[turn.upperBound...].contains("await removeWhatIsGone("))
    // Asked at every look, and by what the reader allows then: a sweep goes on for a
    // while after the app is left, for the Settings app too.
    let removal = try SourceScan.body(of: "func removeWhatIsGone(", in: store)
    let allowed = try #require(removal.range(of: "guard health.authorization == .authorized else { return [] }"))
    let asked = try #require(removal.range(of: "await "))
    #expect(allowed.lowerBound < asked.lowerBound)
    let changes = try SourceScan.body(of: "func fetchExternalChanges(", in: service)
    let refreshed = try #require(changes.range(of: "refreshAuthorization()"))
    let guards = try #require(changes.range(of: "guard authorization == .authorized || authorization == .denied else { return nil }"))
    #expect(refreshed.lowerBound < guards.lowerBound)

    let look = try SourceScan.code(service)
    #expect(look.contains("followsDeletions: Self.followsDeletions"))
    #expect(try SourceScan.block("static func storeAnchor(", in: look).contains("AppGroup.defaults.set(true, forKey: followsDeletionsKey)"))
  }

  /// Health has to say that it holds a drink no longer. That it did not answer is
  /// something else.
  @Test("Clearing Tallyist out of Health empties nothing, and a Health that will not answer removes nothing")
  func doubtKeepsTheLog() throws {
    let removal = try SourceScan.body(of: "func removeWhatIsGone(", in: store)
    let clearing = try #require(removal.range(
      of: "HealthDeletions.isClearing(missing, healthHoldsOthers: try await health.holdsAny(besides: delta.ownAdded))"
    ))
    let goes = try #require(removal.range(of: "removeDeletedInHealth("))
    #expect(clearing.lowerBound < goes.lowerBound)
    for question in ["func standing(for drinks:", "func holdsAny("] {
      let asked = try SourceScan.body(of: question, in: service)
      #expect(asked.contains("return try await query.result(for: store)"))
      #expect(!asked.contains("try?"))
    }
  }

  /// The backfill runs before the look, so once anything had been logged since, Health
  /// held something of the app's again and a clearing passed for deletions.
  @Test("What the app has written since the last look does not say that anything was left in Health")
  func clearingThenLogging() throws {
    let look = try SourceScan.body(of: "func fetchExternalChanges(", in: service)
    #expect(look.contains("let own = addedSamples.filter(Self.isOwn)"))
    #expect(look.contains("ownAdded: Set(own.map(\\.uuid))"))
    let any = try SourceScan.body(of: "func holdsAny(", in: service)
    #expect(any.contains("limit: recent.count + 1") && any.contains("!recent.contains($0.uuid)"))
    // Asked by what every sample of the app's says, whichever device wrote it.
    #expect(any.contains("predicateForObjects(withMetadataKey: Self.gramsOfAlcoholKey)"))
  }

  /// 1.8 deletes a drink's sample and writes another that does not say whose it is. If
  /// it corrected the time, nothing in Health connects the two.
  @Test("While a sample from 1.8 has no row that names it, nothing leaves the log")
  func anOlderDeviceIsWaitedFor() throws {
    let removal = try SourceScan.body(of: "func removeWhatIsGone(", in: store)
    let waits = try #require(removal.range(of: "isSuperset(of: delta.unidentified) {"))
    let goes = try #require(removal.range(of: "removeDeletedInHealth("))
    #expect(waits.lowerBound < goes.lowerBound)
    #expect(removal[waits.upperBound...].contains("return isLast ? [] : Set(gone.map(\\.id))"))
  }

  /// The change is the later word. Without this, an edit made here between the look
  /// and the deletion went with the drink.
  @Test("A drink the log has changed since Health had it is written again, not removed")
  func aChangeOutlastsADeletion() throws {
    let removal = try SourceScan.body(of: "func removeWhatIsGone(", in: store)
    let again = try #require(removal.range(of: "for drink in named where owed[drink.id] != nil { _ = await mirror(drink, isNew: false) }"))
    let left = try #require(removal.range(of: "let drinks = named.filter { owed[$0.id] == nil }"))
    let asked = try #require(removal.range(of: "health.standing(for:"))
    #expect(again.lowerBound < left.lowerBound && left.lowerBound < asked.lowerBound)
  }

  /// The drink may have been put back on the device that wrote it.
  @Test("An old removal deletes only what it left behind, and never by the entry's id alone")
  func anOldRemovalWaits() throws {
    let left = try SourceScan.body(of: "func leftBehind(", in: service)
    #expect(left.contains("HealthSampleRetirement.isLeftBehind($0.version, by: debt.since, asOf: Date())"))
    let deleted = try SourceScan.body(of: "func deleteSamples(", in: service)
    #expect(deleted.contains("predicate: HKQuery.predicateForObjects(with: sampleIDs)"))
    let settle = try SourceScan.block("func settle(_ entryID:", in: try SourceScan.code(store))
    #expect(settle.contains("guard let left = await health.leftBehind(by: debt, for: entryID) else { return true }"))
    // When a drink was deleted in Health is not known, so none from the last week is
    // taken for older.
    let removal = try SourceScan.body(of: "func removeWhatIsGone(", in: store)
    #expect(removal.contains("let since = Date().addingTimeInterval(-HealthSampleRetirement.aWeek)"))
    #expect(removal.contains("isRemoval: true, since: since)"))
  }

  /// A row goes to iCloud whole. Written on a device that has not heard of an edit made
  /// on another, it goes out as the newer word and takes the edit back everywhere.
  @Test("What nobody asked for is written only after iCloud has gone first")
  func iCloudGoesFirst() throws {
    let code = try SourceScan.code(store)
    let backfill = try SourceScan.block("func backfillHealthKit()", in: code)
    #expect(try follows("for id in repository.awaitingHealthKitSync()", "await iCloudHasGoneFirst() else { return }", in: backfill))
    let each = try SourceScan.block("for id in repository.awaitingHealthKitSync()", in: backfill)
    #expect(try follows("await health.turns.take", "guard await iCloudHasGoneFirst() else { return }", in: each))

    // Whatever else a foreground writes, it stops short of the first time.
    let settle = try SourceScan.block("func settle(_ entryID:", in: code)
    let held = "guard afterICloud else { return false }"
    let writes = settle.components(separatedBy: held).dropFirst()
    #expect(writes.count == 2 && calls("await mirror(", in: settle) == 1)
    #expect(writes.first?.contains("_ = await mirror(row, isNew: false)") == true)
    #expect(writes.last?.contains("await health.deleteSamples(left)") == true)
    let owed = try SourceScan.block("func settleWithHealth()", in: code)
    #expect(try follows("guard await iCloudHasGoneFirst() else { return }", "settle(entryID, afterICloud: false)", in: owed))
    #expect(try follows("settle(entryID, afterICloud: true)", "guard await iCloudHasGoneFirst() else { return }", in: owed))

    let look = try SourceScan.block("func removeWhatIsGone(", in: code)
    #expect(try follows("await mirror(drink, isNew: false)", "guard afterICloud || named.allSatisfy({ owed[$0.id] == nil }) else { return nil }", in: look))
    #expect(try follows("repository.recordHealthSample(sample", "guard afterICloud || found.moved.isEmpty else { return nil }", in: look))
    // Health is asked again after the wait. A sample that came in it, for an edit made on
    // 1.8, was otherwise taken for one that had been there all along, and the edit undone.
    let follow = try SourceScan.block("func followDeletions(", in: code)
    let asks = "guard await iCloudHasGoneFirst(), let now = await health.fetchExternalChanges() else { throw CancellationError() }"
    #expect(try follows(asks, "if let missing = try await look(at: delta, afterICloud: false) { return missing }", in: follow))
    #expect(try follows("return try await look(at: now, afterICloud: true) ?? []", asks, in: follow))
    // What the reader asks for by a tap waits for nothing.
    #expect(calls("await iCloudHasGoneFirst()", in: code) == 4)
    #expect(calls("iCloud.goesFirst", in: code) == 1)
  }

  /// Each of these let the app write before iCloud had brought the edit: an import that
  /// failed for want of a connection, a look at the app that was over before the import
  /// was, and an app that iOS had suspended in the middle of the wait.
  @Test("The wait for iCloud ends when it has brought what it had, and not because the app was left")
  func whatEndsTheWait() throws {
    #expect(try SourceScan.code("DrinkTracker/DrinkTrackerApp.swift").contains("CloudArrival.shared.start()"))
    let arrival = try SourceScan.code("DrinkTracker/Persistence/CloudArrival.swift")
    #expect(arrival.contains("guard note.finishedImport?.succeeded == true else { return }"))
    #expect(arrival.contains("UIApplication.willEnterForegroundNotification"))
    #expect(!arrival.contains("didEnterBackground"))
    let first = try SourceScan.block("func goesFirst(unless isOvertaken: @MainActor () -> Bool) async -> Bool", in: arrival)
    #expect(first.contains("guard ![\"noAccount\", \"restricted\"].contains(Diagnostics.cloudKitStatusCode) else { return true }"))
    let wait = try SourceScan.block("while !wait.isOver(at: .now)", in: first)
    #expect(wait.contains("if wait.isCutShort || isOvertaken() { return false }"))
    let gap = try SourceScan.block("if .now - before > .seconds(5)", in: wait)
    #expect(try follows("return false", "wait.comeToFront(at: .now)", in: gap))
    #expect(try SourceScan.code(store).contains("await iCloud.goesFirst { health.sweeps.isAnotherWaiting }"))

    // It goes on where the app is left, on the time iOS gives, which is given back. When
    // that is up, a sweep that goes on later writes nothing.
    let sweep = try SourceScan.block("func runForegroundSweep()", in: try SourceScan.code("DrinkTracker/Features/Today/TodayView.swift"))
    let held = try #require(sweep.range(of: "let time = BackgroundTime(for: \"Health sweep\") { CloudArrival.shared.timeIsUp() }"))
    #expect(try SourceScan.block("func timeIsUp()", in: arrival).contains("wait.cutShort()"))
    let work = try #require(sweep.range(of: "await health.sweeps.take {"))
    let done = try #require(sweep.range(of: "time.end()"))
    #expect(held.lowerBound < work.lowerBound && work.lowerBound < done.lowerBound)
    let time = try SourceScan.code("DrinkTracker/Persistence/BackgroundTime.swift")
    let isUp = try SourceScan.block("beginBackgroundTask(withName: name)", in: time)
    #expect(try follows("self?.end()", "whenUp()", in: isUp))
    #expect(time.contains("UIApplication.shared.endBackgroundTask(id)"))
  }

  private func calls(_ call: String, in text: some StringProtocol) -> Int {
    text.components(separatedBy: call).count - 1
  }

  private func follows(_ last: String, _ first: String, in text: some StringProtocol) throws -> Bool {
    let one = try #require(text.range(of: first), "\(first) is not there")
    let other = try #require(text.range(of: last), "\(last) is not there")
    return one.upperBound <= other.lowerBound
  }

  /// On iOS 27 a reader can let the app read only from a day on. Health then tells it
  /// that another app's older record went, and not that it was written again.
  @Test("Another app's older record is not taken for deleted where the app may read only later ones")
  func readingLimited() throws {
    let look = try SourceScan.body(of: "func fetchExternalChanges(", in: service)
    let asked = try #require(look.range(of: "do { hiddenBefore = try await readLimit() } catch { return nil }"))
    let known = try #require(look.range(of: "gone.formUnion("))
    #expect(asked.lowerBound < known.lowerBound)
    let limit = try SourceScan.body(of: "func readLimit(", in: service)
    #expect(limit.contains("try await store.earliestAuthorizedSampleDate(for: [beverageType])[beverageType]"))
    // CI's SDK has no way to ask. What it builds follows none of them on iOS 27.
    #expect(limit.contains("return .distantFuture"))
    let removal = try SourceScan.body(of: "func removeWhatIsGone(", in: store)
    #expect(removal.contains("hiddenBefore: delta.hiddenBefore, own: delta.deletedEntries"))
  }

  /// Written down after Health was asked, a change that Health refused, or that the
  /// app was stopped in the middle of, was one it never got.
  @Test("What the log changed is written down before Health is asked, and done again at the next foreground")
  func whatHealthIsOwed() throws {
    for function in ["func save(_ drink:", "func delete(_ drink:"] {
      let body = try SourceScan.body(of: function, in: store)
      let owed = try #require(body.range(of: "health.owe("), "\(function) writes nothing down")
      let turn = try #require(body.range(of: "health.turns.take"))
      #expect(owed.lowerBound < turn.lowerBound, "\(function) asks Health first")
    }
    #expect(try SourceScan.body(of: "func sweep()", in: store).contains("await settleWithHealth()"))
  }

  /// Two edits a moment apart: the first one's turn gave Health both, and struck out the
  /// only note. The app was then stopped in the second one's, and the row named a sample
  /// that was gone, for good.
  @Test("A turn that finds its change struck out writes it down again before it asks Health")
  func writtenDownAgain() throws {
    let mirror = try SourceScan.block("func mirror(_ drink:", in: try SourceScan.code(store))
    let again = try #require(mirror.range(of: "if !isNew, health.owed[drink.id] == nil { health.owe(drink.id, old, isRemoval: false) }"))
    let read = try #require(mirror.range(of: "let debt = health.owed[drink.id]"))
    let asked = try #require(mirror.range(of: "await "))
    #expect(again.lowerBound < read.lowerBound && read.lowerBound < asked.lowerBound)
  }

  /// A drink removed while the app was still asking about another device's sample for
  /// it: the older turn struck out the removal, and the sample stayed in Health.
  @Test("A turn strikes out only the change it read, not one made since")
  func onlyWhatWasRead() throws {
    let strike = try SourceScan.block("func settled(_ entryID: UUID, _ debt: Debt?)", in: try SourceScan.code(service))
    let same = try #require(strike.range(of: "guard let debt, owed[entryID] == debt else { return }"))
    let struck = try #require(strike.range(of: "owed[entryID] = nil"))
    #expect(same.lowerBound < struck.lowerBound)
    // It is read with the row, before Health is asked anything.
    let code = try SourceScan.code(store)
    for (function, reads) in [
      ("func mirror(_ drink:", "let debt = health.owed[drink.id]"),
      ("func settle(_ entryID:", "guard let debt = health.owed[entryID] else { return true }")
    ] {
      let body = try SourceScan.block(function, in: code)
      let read = try #require(body.range(of: reads), "\(function) reads none")
      let asked = try #require(body.range(of: "await "))
      #expect(read.lowerBound < asked.lowerBound, "\(function) reads it late")
    }
  }
}
