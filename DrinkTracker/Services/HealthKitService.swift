import DrinkTrackerCore
import Foundation
import HealthKit
import Observation

/// Reads and writes `numberOfAlcoholicBeverages` in Apple Health.
///
/// Every failure path here is deliberately silent to the caller: the log itself
/// lives in SwiftData, so a denied or unavailable Health store degrades the app
/// to local-only rather than blocking the primary action.
@Observable
@MainActor
final class HealthKitService {

  enum Authorization: Equatable {
    case notDetermined
    case authorized
    case denied
    case unavailable
  }

  private(set) var authorization: Authorization = .notDetermined

  private let store = HKHealthStore()

  /// The foreground sweeps, one at a time (`TodayView.runForegroundSweep`). Here
  /// because there is one service for the life of the process, whatever becomes of the
  /// views.
  let sweeps = Turns()

  /// What a save, a removal and a backfilled drink each do here, one at a time
  /// and in the order asked (`DrinkStore`). One queue for the process, as above.
  let turns = Turns()

  /// Samples known to be in Health no longer: replaced or deleted by the app since
  /// it started, or gone by Health's own account. An edit or a removal written to
  /// the log while the sample its row names was being replaced still names that one
  /// when its own turn comes, and an Undo can put back a drink whose sample
  /// somebody deleted in Health. Asked for it, Health finds nothing, which is also
  /// its answer for another app's sample. A new one may take this one's place.
  @ObservationIgnored private var gone: Set<UUID> = []

  func isGone(_ sampleID: UUID) -> Bool { gone.contains(sampleID) }

  private var beverageType: HKQuantityType {
    HKQuantityType(.numberOfAlcoholicBeverages)
  }

  init() {
    refreshAuthorization()
  }

  /// Re-derives the stored state from the system's remembered answer, without
  /// prompting.
  ///
  /// HealthKit persists the user's choice across launches, but this service's
  /// state used to be set only by the onboarding prompt — so on every later
  /// launch of an existing install it sat at `.notDetermined`, and the guards
  /// on save, backfill, and import all silently declined. Fresh installs always
  /// looked fine (onboarding ran in the same session), which is exactly how it
  /// escaped device testing. Called from init, on every foregrounding and each
  /// time Settings comes up, since the user can change access in the Health app
  /// at any time.
  ///
  /// `authorizationStatus` reports *share* permission; read remains invisible
  /// by design, which is why the import path also accepts `.denied` — a user
  /// can grant read while refusing write.
  func refreshAuthorization() {
    guard HKHealthStore.isHealthDataAvailable() else {
      authorization = .unavailable
      return
    }
    switch store.authorizationStatus(for: beverageType) {
    case .sharingAuthorized:
      authorization = .authorized
    case .sharingDenied:
      authorization = .denied
    case .notDetermined:
      authorization = .notDetermined
    @unknown default:
      authorization = .notDetermined
    }
  }

  /// Fires the system permission sheet. Called from the HealthKit context
  /// screen's Continue button, immediately after the explanatory copy.
  func requestAuthorization() async {
    guard HKHealthStore.isHealthDataAvailable() else {
      authorization = .unavailable
      return
    }
    do {
      try await store.requestAuthorization(
        toShare: [beverageType],
        read: [beverageType]
      )
      // `authorizationStatus` only reports share permission; read access is
      // deliberately opaque in HealthKit. Sharing is what the app needs.
      authorization = store.authorizationStatus(for: beverageType) == .sharingAuthorized
        ? .authorized
        : .denied
    } catch {
      authorization = .denied
    }
  }

  /// Writes one beverage sample, in the place of any the app has in Health for the
  /// same drink. Returns its UUID, or `nil` if Health is unavailable or not
  /// authorized, or would not take it; then what it held still stands.
  ///
  /// **The sample carries its entry's id, as a sync identifier, and the time it
  /// was written, as its version.** Health keeps one sample for an identifier:
  /// a save with a higher version replaces the one it holds, and a lower one is
  /// ignored. That is for two devices that each backfill a drink before iCloud
  /// has brought either the other's row, which left two samples. Apple says the
  /// identifier holds across a person's devices; here it was seen on one, and a
  /// device still on 1.8 writes none. The version is the time, so there is nothing
  /// to store and count from, and it says whether the sample only mirrors the drink or
  /// stands for a change to it (`HealthSampleVersion`).
  ///
  /// Two things follow for whoever keeps the returned id (both seen on iOS
  /// 27.2, ADR-0004's second 2026-12-22 amendment). A save that is ignored still
  /// reports success, and a replaced sample can no longer be found under its
  /// own id. So the id a row names may be a sample Health no longer holds, and
  /// `ownSamples` and `retireSample` look for the entry's identifier as well.
  ///
  /// **The new sample is in before an old one goes**, so there is no moment, and
  /// no way for the app to be stopped, in which Health is without a drink the log
  /// has. That is what lets the log take a drink's absence from Health for
  /// somebody's deletion (ADR-0071). Health itself replaces one that has the
  /// identifier. One written before 1.9 has none and is deleted here.
  ///
  /// - Parameters:
  ///   - standing: what `ownSamples` found. A drink the log has never mirrored has
  ///     nothing there to ask for.
  ///   - isFirst: whether the drink is only being mirrored, and nobody has changed it or
  ///     put it back.
  func save(_ drink: LoggedDrink, inPlaceOf standing: [OwnSample], isFirst: Bool) async -> UUID? {
    guard authorization == .authorized else { return nil }

    // The Health type counts beverages, not standard drinks, so a single logged
    // drink is one beverage. The gram equivalent rides along as metadata — and
    // only the grams: it is the region-free fact, where a "standard drinks"
    // figure would freeze whichever display region was active at write time
    // into an immutable external record (invariant 3, ADR-0002). A reader can
    // derive standard drinks for any region from grams; the reverse loses data.
    //
    // The typed binding is load-bearing. This dictionary is [String: Any], and
    // an unapplied method reference (`drink.standardDrinks` — the region-lens
    // *method*) once type-checked here as a value, crashing every authorized
    // save at HealthKit's runtime validation with "(Function)". `Double` makes
    // that mistake a compile error.
    let grams: Double = drink.gramsOfAlcohol
    let version = HealthSampleVersion.next(after: standing.compactMap(\.version), isFirst: isFirst, at: Date())
    let sample = HKQuantitySample(
      type: beverageType,
      quantity: HKQuantity(unit: .count(), doubleValue: 1),
      start: drink.loggedAt,
      end: drink.loggedAt,
      metadata: [
        HKMetadataKeyWasUserEntered: true,
        Self.gramsOfAlcoholKey: grams,
        HKMetadataKeySyncIdentifier: drink.id.uuidString,
        HKMetadataKeySyncVersion: version.number
      ]
    )

    do {
      try await store.save(sample)
    } catch {
      return nil
    }
    let unidentified = Set(standing.filter { $0.version == nil }.map(\.id))
    if !unidentified.isEmpty {
      let deleted = try? await store.deleteObjects(
        of: beverageType, predicate: HKQuery.predicateForObjects(with: unidentified)
      )
      guard let deleted, deleted > 0 else {
        // Health will not let go of it, so the drink has two. The new one goes.
        await retract(sample.uuid)
        return nil
      }
    }
    gone.formUnion(standing.map(\.id))
    return sample.uuid
  }

  /// A sample of this app's that Health holds for an entry.
  struct OwnSample: Equatable, Sendable {
    let id: UUID
    /// None before 1.9, whose samples do not say which entry they are for either.
    let version: HealthSampleVersion?
  }

  /// What Health holds of this app's for an entry, and whose that makes the
  /// sample its row names.
  ///
  /// Found by the sample id the row names, or by the entry's own identifier,
  /// which every sample has carried since 1.9: the row's id may be of a sample
  /// Health has since replaced (`save`).
  ///
  /// **Health always shows the app what the app wrote, so finding nothing means
  /// the row's sample is another app's, or not in this Health.** It does not
  /// mean that it was ours and is gone. With read access off a query leaves other
  /// apps' samples out and does not say so, and an edit of an adopted drink that
  /// took its silence that way wrote a second sample beside the other app's.
  ///
  /// The answer is what lets `DrinkStore` keep an adopted entry's foreign
  /// sample id instead of overwriting it with a fresh Tallyist sample's — the
  /// overwrite doubled the drink in Health and let a re-delivered sample
  /// insert a duplicate row.
  func ownSamples(
    for entryID: UUID, named sampleID: UUID?
  ) async -> (owner: HealthSampleRetirement.Owner, standing: [OwnSample]) {
    guard authorization == .authorized else { return (.unknown, []) }
    let query = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: beverageType, predicate: Self.samples(for: entryID, named: sampleID))],
      sortDescriptors: []
    )
    guard let found = try? await query.result(for: store) else { return (.unknown, []) }
    let standing = found.filter(Self.isOwn).map { sample in
      OwnSample(id: sample.uuid, version: Self.version(of: sample))
    }
    // One of ours stands for the entry under another id, so the one its row names
    // was ours too, and has been replaced.
    if !standing.isEmpty, let sampleID, !standing.contains(where: { $0.id == sampleID }) { gone.insert(sampleID) }
    if !standing.isEmpty || sampleID.map(gone.contains) == true { return (.ours, standing) }
    return (found.contains { $0.uuid == sampleID } ? .notOurs : .unseen, [])
  }

  private static func samples(for entryID: UUID, named sampleID: UUID?) -> NSPredicate {
    let identified = HKQuery.predicateForObjects(
      withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [entryID.uuidString]
    )
    guard let sampleID else { return identified }
    return NSCompoundPredicate(orPredicateWithSubpredicates: [identified, HKQuery.predicateForObject(with: sampleID)])
  }

  private static func isOwn(_ sample: HKSample) -> Bool {
    sample.sourceRevision.source.bundleIdentifier == (Bundle.main.bundleIdentifier ?? "")
  }

  private static func version(of sample: HKSample) -> HealthSampleVersion? {
    (sample.metadata?[HKMetadataKeySyncVersion] as? NSNumber).map { HealthSampleVersion($0.intValue) }
  }

  /// What Health holds under these drinks' samples or ids, or at their moments,
  /// whoever wrote it (ADR-0071).
  ///
  /// Throws when Health cannot be asked, which is not the same as holding nothing.
  /// It always shows the app what the app wrote. Another app's samples it shows
  /// only where the app may read them.
  ///
  /// - Parameter arrived: the app's own without an identifier that came since the last
  ///   look. A device still on 1.8 edits by deleting a sample and writing another, so
  ///   one of those may be an edit's. One that was there before stood beside the
  ///   sample its row names: two such devices had each mirrored the drink.
  func standing(for drinks: [LoggedDrink], arrived: Set<UUID>) async throws -> [StandingSample] {
    guard !drinks.isEmpty else { return [] }
    var either = [
      HKQuery.predicateForObjects(
        withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: drinks.map(\.id.uuidString)
      ),
      HKQuery.predicateForObjects(with: Set(drinks.compactMap(\.healthKitSampleID)))
    ]
    either += drinks.map { drink in
      HKQuery.predicateForSamples(
        withStart: drink.loggedAt.addingTimeInterval(-0.5), end: drink.loggedAt.addingTimeInterval(0.5)
      )
    }
    let query = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: beverageType, predicate: NSCompoundPredicate(orPredicateWithSubpredicates: either))],
      sortDescriptors: []
    )
    return try await query.result(for: store).map { sample in
      // What another app puts there is its own business.
      let isOwn = Self.isOwn(sample)
      let identifier = isOwn ? sample.metadata?[HKMetadataKeySyncIdentifier] as? String : nil
      return StandingSample(
        id: sample.uuid,
        isEdit: isOwn && (Self.version(of: sample).map { !$0.isFirst } ?? arrived.contains(sample.uuid)),
        drinkID: identifier.flatMap(UUID.init(uuidString:)),
        moment: sample.startDate,
        count: sample.quantity.doubleValue(for: .count())
      )
    }
  }

  /// Whether Health holds any sample of this app's but those `recent` ones. Every
  /// one it has ever written, on any device, says how many grams it stands for.
  func holdsAny(besides recent: Set<UUID>) async throws -> Bool {
    let query = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: beverageType, predicate: HKQuery.predicateForObjects(withMetadataKey: Self.gramsOfAlcoholKey))],
      sortDescriptors: [],
      limit: recent.count + 1
    )
    return try await query.result(for: store).contains { !recent.contains($0.uuid) }
  }

  /// What became of a sample the app asked to delete.
  ///
  /// Defined in the core package, so what a removed drink carries into its Undo
  /// is a pure value pinned at tier 1 (`HealthSampleRetirement`). This service is
  /// the only thing that produces one.
  typealias RetireOutcome = HealthSampleRetirement.Outcome

  /// Deletes this app's samples for an entry that has just been removed, and says
  /// whether there was one. Health deletes only what this app wrote, and says how
  /// many it deleted.
  func retireSample(_ sampleID: UUID?, for entryID: UUID) async -> RetireOutcome {
    // Replaced or deleted a turn ago, it was ours no less, and it is not in Health
    // whatever that says now.
    let isGone = sampleID.map(gone.contains) == true
    guard authorization == .authorized else { return isGone ? .retired : .kept }
    do {
      let deleted = try await store.deleteObjects(
        of: beverageType, predicate: Self.samples(for: entryID, named: sampleID)
      )
      if deleted > 0, let sampleID { gone.insert(sampleID) }
      return deleted > 0 || isGone ? .retired : .notOurs
    } catch {
      return isGone ? .retired : .kept
    }
  }

  /// What an entry removed some time ago has left in Health, or been sent there since
  /// (`HealthSampleRetirement.isLeftBehind`). None when Health would not say.
  func leftBehind(by debt: Debt, for entryID: UUID) async -> Set<UUID>? {
    let held = await ownSamples(for: entryID, named: debt.sampleID)
    guard held.owner != .unknown else { return nil }
    return Set(held.standing.filter {
      $0.id == debt.sampleID || HealthSampleRetirement.isLeftBehind($0.version, by: debt.since, asOf: Date())
    }.map(\.id))
  }

  /// Deletes these samples of the app's by their own ids alone. False when Health
  /// would not.
  func deleteSamples(_ sampleIDs: Set<UUID>) async -> Bool {
    let deleted = try? await store.deleteObjects(
      of: beverageType, predicate: HKQuery.predicateForObjects(with: sampleIDs)
    )
    return deleted != nil
  }

  /// Takes back one sample the app has just written, by its own id alone.
  func retract(_ sampleID: UUID) async {
    _ = try? await store.deleteObjects(of: beverageType, predicate: HKQuery.predicateForObject(with: sampleID))
  }

  /// Whether Health holds this sample of the app's. It can always read what it
  /// wrote itself, whatever it may read of other apps'.
  func holds(_ sampleID: UUID) async -> Bool {
    let query = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: beverageType, predicate: HKQuery.predicateForObject(with: sampleID))],
      sortDescriptors: [],
      limit: 1
    )
    guard let found = try? await query.result(for: store) else { return false }
    return !found.isEmpty
  }

  // MARK: - What Health has yet to hear of (ADR-0071)

  /// A change to the log that Health may not have.
  struct Debt: Codable, Equatable, Sendable {
    /// The sample the entry's row named, if any.
    var sampleID: UUID?
    /// When the log had the change.
    var since: Date
    /// Whether the log removed the drink. A changed one whose row is not there was
    /// not removed: the log empties for a time when iCloud is signed out of.
    var isRemoval: Bool

    /// For how long one is looked at again. After a removal, another device can
    /// have written a sample for the drink before iCloud told it, and that reaches
    /// this Health whenever the two next sync. An edit may be waiting for the
    /// sample it is to replace, on a new device whose Health is still filling.
    static let isRemembered: TimeInterval = 30 * 24 * 60 * 60
  }

  /// The entries the log has changed or removed, until Health is known to have it.
  ///
  /// Health can refuse, with its access turned off or the phone locked, and the
  /// app can be stopped before it has asked. Either left Health with the drink as
  /// it was, or with one the log had removed, for good. Now each is written down as
  /// the log changes, and done again at the next foreground unless it has been
  /// struck out (`DrinkStore.settleWithHealth`). In the App Group's defaults,
  /// because the process that wrote it may be gone by then.
  private(set) var owed: [UUID: Debt] {
    get {
      guard let stored = AppGroup.defaults.data(forKey: Self.owedKey) else { return [:] }
      return (try? JSONDecoder().decode([UUID: Debt].self, from: stored)) ?? [:]
    }
    set {
      AppGroup.defaults.set(newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue), forKey: Self.owedKey)
    }
  }

  private static let owedKey = "healthOwedEntries"

  /// A drink with no sample, where the app may not write one, has nothing in Health
  /// for a change to reach.
  func owe(_ entryID: UUID, _ sampleID: UUID?, isRemoval: Bool, since: Date = Date()) {
    guard sampleID != nil || authorization == .authorized else { return }
    owed[entryID] = Debt(sampleID: sampleID, since: since, isRemoval: isRemoval)
  }

  /// Strikes one out, unless the log has changed the drink again since `debt` was read.
  /// That change has a turn of its own coming, and Health may not have it yet.
  func settled(_ entryID: UUID, _ debt: Debt?) {
    guard let debt, owed[entryID] == debt else { return }
    owed[entryID] = nil
  }

  // "DrinkTrackerStandardDrinks" existed as a second key but never shipped a
  // sample: the value passed for it was the crashing method reference above, so
  // every save that would have written it threw instead. No compatibility to
  // keep — and per the comment in save(), it was the wrong fact to freeze anyway.
  private static let gramsOfAlcoholKey = "DrinkTrackerGramsOfAlcohol"

  // MARK: - Reading other apps' data (ADR-0014, ADR-0025)

  /// What changed in Health since the last look.
  struct ExternalBeverageDelta: Sendable {
    let added: [ExternalBeverageSample]
    /// The app's own among those added, from this device or another. Never taken in.
    let ownAdded: Set<UUID>
    /// Those of them that do not say which drink they are for, which a device still
    /// on 1.8 wrote.
    let unidentified: Set<UUID>
    /// Every sample Health no longer holds, whoever wrote it and whoever deleted it.
    let deletedIDs: [UUID]
    /// The entries the app's own samples among those stood for. Health keeps the
    /// identifier of a sample it no longer holds (`save`), and nothing else of it.
    let deletedEntries: Set<UUID>
    /// From when the app may read what other apps write, where the reader gave it
    /// less than everything (iOS 27). It is told of an older record's deletion all
    /// the same, and not that it was written again.
    let hiddenBefore: Date?
    /// Whether a drink may leave the log on the strength of them. Not the first
    /// time this version looks: what was deleted before then was deleted when
    /// Tallyist said the log would keep it (ADR-0071).
    let followsDeletions: Bool
    /// The anchor this delta advances to, archived. Written by `commit`, not
    /// by the fetch, so a sweep killed mid-application replays what it never
    /// applied instead of skipping it — which matters most on the one-time
    /// re-walk a generation bump triggers.
    fileprivate let anchor: Data
  }

  /// Everything alcohol-related other apps have put into (or removed from)
  /// Health since the previous call. Incremental via a persisted anchor, so the
  /// first call walks all history and later calls return only changes.
  ///
  /// Read authorization is deliberately invisible in HealthKit — a denied read
  /// looks exactly like an empty store — so this is best-effort by design:
  /// attempted whenever Health exists and the permission prompt has been shown,
  /// returning nil only when there is nothing to report. The app's own samples
  /// are filtered out by source; importing them back would double every drink.
  ///
  /// Every external sample comes back, zero-valued ones included: a zero is
  /// another app's record of a no-alcohol day, and the repository turns it
  /// into a marker (ADR-0025). Until 1.2 this dropped zeros here, silently,
  /// which is why the anchor carries a generation — see `anchorGenerationKey`.
  ///
  /// The caller applies the delta and then calls `commit(_:)`; an unapplied
  /// delta advances nothing.
  func fetchExternalChanges() async -> ExternalBeverageDelta? {
    // A sweep can go on for a while after the app is left, and what these changes mean
    // hangs on what the reader allows now (`DrinkStore.followDeletions`).
    refreshAuthorization()
    guard authorization == .authorized || authorization == .denied else { return nil }

    let stored = Self.storedAnchor()
    let generationIsCurrent = Self.anchorGenerationIsCurrent
    var addedSamples: [HKQuantitySample] = []
    var deletedObjects: [HKDeletedObject] = []

    // A stale generation means "walk history again from nothing". Apple does
    // not say that a walk from no anchor reports deletions (on iOS 26.5 and
    // 27.2 it does), so drain the outgoing one first, or anything deleted at
    // the source since the last sweep under the old reading would leave a
    // mirror nothing can ever remove.
    if let stored, !generationIsCurrent {
      let drain = HKAnchoredObjectQueryDescriptor(
        predicates: [.quantitySample(type: beverageType)],
        anchor: stored
      )
      guard let drained = try? await drain.result(for: store) else { return nil }
      addedSamples += drained.addedSamples
      deletedObjects += drained.deletedObjects
    }

    let descriptor = HKAnchoredObjectQueryDescriptor(
      predicates: [.quantitySample(type: beverageType)],
      anchor: generationIsCurrent ? stored : nil
    )
    guard let result = try? await descriptor.result(for: store) else { return nil }
    addedSamples += result.addedSamples
    deletedObjects += result.deletedObjects
    guard let anchor = Self.archive(result.newAnchor) else { return nil }

    var seen = Set<UUID>()
    let added = addedSamples.compactMap { sample -> ExternalBeverageSample? in
      guard !Self.isOwn(sample) else { return nil }
      // The drain and the walk overlap; one offer per sample is enough.
      guard seen.insert(sample.uuid).inserted else { return nil }
      let count = sample.quantity.doubleValue(for: .count())
      // HealthKit refuses negative and non-finite quantities at write time, so
      // this guard documents the contract more than it filters; what a count
      // *means* — drinks, or a recorded zero — is the repository's call.
      guard count.isFinite, count >= 0 else { return nil }
      return ExternalBeverageSample(id: sample.uuid, count: count, loggedAt: sample.startDate)
    }
    let own = addedSamples.filter(Self.isOwn)
    // Reported for every source, this app's own edits among them. Which of them
    // the log follows is for `HealthDeletions` to say.
    let deleted = Set(deletedObjects.map(\.uuid))
    let identified = deletedObjects.filter { $0.metadata?[HKMetadataKeySyncIdentifier] is String }
    var hiddenBefore: Date?
    if !deleted.isEmpty {
      do { hiddenBefore = try await readLimit() } catch { return nil }
    }
    // An edit writes a sample of the app's own where the one its row names is known
    // to be gone. Another app's may have been written again out of sight.
    gone.formUnion(hiddenBefore == nil ? deleted : Set(identified.map(\.uuid)))

    guard !added.isEmpty || !deleted.isEmpty else {
      // Nothing to apply, so nothing to lose by advancing now.
      Self.storeAnchor(anchor)
      return nil
    }
    return ExternalBeverageDelta(
      added: added, ownAdded: Set(own.map(\.uuid)),
      unidentified: Set(own.filter { $0.metadata?[HKMetadataKeySyncIdentifier] == nil }.map(\.uuid)),
      deletedIDs: Array(deleted),
      deletedEntries: Set(identified.compactMap {
        ($0.metadata?[HKMetadataKeySyncIdentifier] as? String).flatMap(UUID.init(uuidString:))
      }),
      hiddenBefore: hiddenBefore, followsDeletions: Self.followsDeletions, anchor: anchor
    )
  }

  /// From when the app may read what other apps write. None where the reader set no
  /// such day, which Health says of an app that may read nothing too.
  private func readLimit() async throws -> Date? {
    guard #available(iOS 27, *) else { return nil }
    #if compiler(>=6.4)
    return try await store.earliestAuthorizedSampleDate(for: [beverageType])[beverageType]
    #else
    // Built without the means to ask, so nothing of another app's is taken for gone.
    return .distantFuture
    #endif
  }

  /// Records that `delta` has been applied: the anchor advances and the
  /// generation is stamped current. Until this is called the next sweep
  /// offers the same changes again, which dedup makes harmless.
  func commit(_ delta: ExternalBeverageDelta) {
    Self.storeAnchor(delta.anchor)
  }

  /// The anchor lives in the App Group so a reinstall that keeps the group
  /// container resumes instead of re-walking history (dedup makes a re-walk
  /// harmless, just slow).
  private static let anchorKey = "healthImportAnchor"

  /// Which *reading* of Health the stored anchor belongs to.
  ///
  /// An anchor says "everything before this point has been handled", and that
  /// is only true for the rules in force when it was written. Generation 1 —
  /// 1.1's import — dropped zero-valued samples on the floor, so on an
  /// existing install every no-alcohol day another app ever recorded sits
  /// behind the anchor, unreachable. A different generation makes the next
  /// sweep drain the old anchor for its deletions, then walk history from
  /// nothing, once: drinks re-offered by the walk dedup by sample id
  /// (adopted ones included — they keep the id), and the zeros become
  /// markers. Bump it again only when the reading changes again.
  private static let anchorGenerationKey = "healthImportAnchorGeneration"
  private static let currentAnchorGeneration = 2

  private static var anchorGenerationIsCurrent: Bool {
    AppGroup.defaults.integer(forKey: anchorGenerationKey) == currentAnchorGeneration
  }

  /// The stored anchor regardless of generation — the caller decides what a
  /// stale one is still good for.
  private static func storedAnchor() -> HKQueryAnchor? {
    guard let data = AppGroup.defaults.data(forKey: anchorKey) else { return nil }
    return try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data)
  }

  private static func archive(_ anchor: HKQueryAnchor) -> Data? {
    try? NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true)
  }

  private static func storeAnchor(_ anchor: Data) {
    AppGroup.defaults.set(anchor, forKey: anchorKey)
    AppGroup.defaults.set(currentAnchorGeneration, forKey: anchorGenerationKey)
    AppGroup.defaults.set(true, forKey: followsDeletionsKey)
  }

  /// Whether the stored anchor is this version's, so that what is reported from it
  /// was deleted while the log followed deletions. A generation of its own would
  /// walk all of Health's history again to say as much.
  private static let followsDeletionsKey = "healthDeletionsFollowed"

  private static var followsDeletions: Bool {
    AppGroup.defaults.bool(forKey: followsDeletionsKey)
  }

  // MARK: - The health pairing's reads (ADR-0048, ADR-0049)

  /// The types the pairing reads for `metrics`: only what the shipped build
  /// shows, and only what the caller names. Resting heart rate is Phase 3's
  /// metric, sleep analysis Phase 4's and heart rate variability — SDNN, the
  /// type every Apple Watch writes and the one the Health app charts; the
  /// RMSSD type iOS 27 added is ADR-0052's reopen — Phase 5's; a later phase
  /// adds its own to `PairedMetric`. HealthKit prompts only for types the
  /// person has not yet answered, and leaves an already-answered type off the
  /// sheet, so each addition's first request shows a sheet listing its own
  /// type alone — and a request names only the metrics whose switches are on,
  /// so a reader is never asked for a figure they have switched off.
  ///
  /// Nothing here is shared. Every one of these is read-only in HealthKit's
  /// own terms as far as this app is concerned, and the pairing writes
  /// nothing anywhere — not to Health, not to the store, not to a cache.
  private static func readTypes(for metrics: Set<PairedMetric>) -> Set<HKObjectType> {
    Set(metrics.map(readType))
  }

  private static func readType(for metric: PairedMetric) -> HKObjectType {
    switch metric {
    case .restingHeartRate: HKQuantityType(.restingHeartRate)
    case .sleep: HKCategoryType(.sleepAnalysis)
    case .heartRateVariability: HKQuantityType(.heartRateVariabilitySDNN)
    case .wristTemperature: HKQuantityType(.appleSleepingWristTemperature)
    }
  }

  /// Fires the system sheet for `metrics`' read types, listing only the ones
  /// not yet answered; silent when every one is.
  ///
  /// Deliberately not folded into `requestAuthorization()`: that sheet is the
  /// app's own beverage type, asked for on the Health context screen and
  /// again from the Settings toggle, and a person who never turns a pairing
  /// switch on must never be asked about their heart rate. Only the pairing's
  /// switches, its one-time offer, and Trends when `pairingReadsNeedAsking`
  /// says a switched-on type has never been asked for, call this.
  ///
  /// Returns nothing and records nothing. A denied read is invisible in
  /// HealthKit by design — `authorizationStatus(for:)` reports sharing only —
  /// so there is no answer to keep, and keeping one would be pretending to
  /// know what the store refuses to say. The next read either returns values
  /// or it returns none; those are the same state to the pairing.
  func requestPairingAuthorization(for metrics: Set<PairedMetric>) async {
    await requestReading(Self.readTypes(for: metrics))
  }

  /// Resting heart rate, one value per calendar day that has one, over the
  /// days of `range` before the day holding `now` — never that day itself
  /// (`HealthPairing.readWindow`, the pairing's retrospective-only rule made
  /// structural). Each element carries the day's average in beats per minute
  /// between the statistic's own start and end — HealthKit's day, anchored on
  /// the window's first day — so `HealthPairing.nightlyValues(of:for:
  /// attribution: .dayAfter, calendar:)` files it, by its middle, under the
  /// night before it. The middle is what makes that robust: which calendar
  /// HealthKit steps its one-day intervals in is not documented, and a bucket
  /// drifting by an hour across a clock change still has its middle on the
  /// right day. Pass the calendar the domain's nights were built with, so
  /// "today" means the same day on both sides.
  ///
  /// The query is HealthKit's own daily statistics — its discrete average,
  /// which for this type is temporally weighted — anchored on the window's
  /// first day in one-day steps: the shape the plan names for the quantity
  /// types, and the one whose cost at a year the owner asked to have measured
  /// rather than estimated. The measurement is the breadcrumb written after
  /// every query (`Diagnostics.recordHealthPairingRead`): the metric, the
  /// window's day count and the wall time, and nothing that came back. No
  /// query, no breadcrumb — a device without Health, or a range with no day
  /// before today, returns empty before asking.
  ///
  /// Empty means no data. A person who denied the read, one who granted it
  /// with nothing recorded, a watch that cannot measure it, a night it was
  /// not worn, a device the data never synced to, a store that threw: one
  /// state, and this returns the same empty array for every one of them,
  /// with no error to distinguish them by. The result is the caller's for one
  /// render; nothing here keeps it. The beverage type's `authorization` is
  /// not consulted — sharing alcohol samples and reading heart rate are
  /// separate answers.
  func restingHeartRate(
    in range: DateInterval,
    endingBefore now: Date,
    calendar: Calendar = .current
  ) async -> [HealthSample] {
    await dailyAverages(
      of: HKQuantityType(.restingHeartRate),
      unit: .count().unitDivided(by: .minute()),
      named: "resting heart rate",
      in: range,
      endingBefore: now,
      calendar: calendar
    )
  }

  /// Heart rate variability (SDNN), one value per calendar day that has one,
  /// over the same window and through the same daily statistic as resting
  /// heart rate — a discrete, arithmetically aggregated type in the header's
  /// own words, so the average is safe to ask for — in milliseconds, filed
  /// under the night before it by the same `.dayAfter` rule, which is the
  /// day the Health app's own chart shows the figure on (ADR-0052). The
  /// watch samples it through the day and the night both, so a day's average
  /// is not a night's reading; the row's floor is twice the others' for the
  /// noise that leaves, and the model asks for this read at Quarter and Year
  /// only. Everything the resting heart rate read says about empty results,
  /// the breadcrumb and what is kept holds here unchanged.
  func heartRateVariability(
    in range: DateInterval,
    endingBefore now: Date,
    calendar: Calendar = .current
  ) async -> [HealthSample] {
    await dailyAverages(
      of: HKQuantityType(.heartRateVariabilitySDNN),
      unit: .secondUnit(with: .milli),
      named: "heart rate variability",
      in: range,
      endingBefore: now,
      calendar: calendar
    )
  }

  /// Whether the system would show a sheet for `metrics`' read types — true
  /// while at least one of them has never been answered on this device. The
  /// one authorization question HealthKit permits (ADR-0049's reopen, now
  /// needed): it says whether a request is *unnecessary*, never what was
  /// answered, so a person who denied a type is not asked again and is not
  /// told apart from one who allowed it. Trends asks it, for the switched-on
  /// metrics, once per visit and only once the log clears the gate, so a
  /// metric that arrived switched on (a later phase's, for anyone who
  /// accepted the offer) gets its sheet beside the table it feeds rather than
  /// at launch or over a range where nothing could show — the design's
  /// decision 1. An answer HealthKit cannot give (`.unknown`, or a throw)
  /// asks nothing.
  func pairingReadsNeedAsking(for metrics: Set<PairedMetric>) async -> Bool {
    await needsAsking(toRead: Self.readTypes(for: metrics))
  }

  private func requestReading(_ types: Set<HKObjectType>) async {
    guard HKHealthStore.isHealthDataAvailable(), !types.isEmpty else { return }
    try? await store.requestAuthorization(toShare: [], read: types)
  }

  private func needsAsking(toRead types: Set<HKObjectType>) async -> Bool {
    guard HKHealthStore.isHealthDataAvailable(), !types.isEmpty else { return false }
    let status = try? await store.statusForAuthorizationRequest(toShare: [], read: types)
    return status == .shouldRequest
  }

  /// Sleep analysis samples — each a stretch of time in one stage — over the
  /// days of `range` before the day holding `now`, never that day itself.
  /// Every sample that *ends* inside the window is read (`.strictEndDate`),
  /// so a session still running into today is not, and the pairing's
  /// retrospective-only rule holds for a category type the way `readWindow`
  /// holds it for a quantity: no read can return a stretch of the day it is
  /// made on. `HealthPairing.timeAsleep(from:for:calendar:)` merges the
  /// asleep stages and files each stretch by its middle under the night whose
  /// sleep day holds it, the way the Health app was seen to (ADR-0048), so a
  /// session that begins before the window's first day is filed under a night
  /// the domain does not list and drops on its own.
  ///
  /// Sleep typed into Health is read and marked, not left out here as the
  /// averages leave it out (`notTypedIn`). A night is a sum, so without its
  /// typed-in part it would still count, and count short; the domain needs to
  /// know which nights those are to leave them out whole.
  ///
  /// The query is a plain sample query — the second query shape beside
  /// `dailyAverages`, because sleep is a category type with no statistics to
  /// ask for — and its cost is the breadcrumb written after every query, per
  /// metric (`Diagnostics.recordHealthPairingRead`): the name, the window's
  /// day count and the wall time, and nothing that came back. Empty means no
  /// data, for every reason there is, as `restingHeartRate` says; a stage
  /// value this build does not know is dropped rather than guessed at.
  func sleep(
    in range: DateInterval,
    endingBefore now: Date,
    calendar: Calendar = .current
  ) async -> [SleepSample] {
    guard HKHealthStore.isHealthDataAvailable() else { return [] }
    guard let window = HealthPairing.readWindow(for: range, endingBefore: now, calendar: calendar)
    else { return [] }

    let descriptor = HKSampleQueryDescriptor(
      predicates: [
        .categorySample(
          type: HKCategoryType(.sleepAnalysis),
          predicate: HKQuery.predicateForSamples(
            withStart: window.start, end: window.end, options: [.strictEndDate])
        )
      ],
      sortDescriptors: [SortDescriptor(\.startDate)]
    )

    let started = ContinuousClock.now
    let samples = try? await descriptor.result(for: store)
    let elapsed = ContinuousClock.now - started
    // A read the task was cancelled under (a range change mid-query) is not
    // the cost the owner reads off this line; it is a truncated one.
    guard !Task.isCancelled else { return [] }
    Diagnostics.recordHealthPairingRead(
      "sleep",
      days: HealthPairing.days(in: window, calendar: calendar),
      seconds: Double(elapsed.components.seconds)
        + Double(elapsed.components.attoseconds) / 1e18
    )
    guard let samples else { return [] }

    return samples.compactMap { sample -> SleepSample? in
      guard let stage = SleepStage(healthKitValue: sample.value) else { return nil }
      return SleepSample(
        start: sample.startDate, end: sample.endDate, stage: stage,
        isTypedIn: sample.metadata?[HKMetadataKeyWasUserEntered] as? Bool ?? false)
    }
  }

  /// Sleeping wrist temperature: the watch's one aggregated reading a night
  /// (Apple's own description — five-second readings through the night,
  /// corrected and reduced to a single absolute value), over the window's
  /// samples that end inside it, as absolute degrees Celsius. A sample query
  /// rather than a daily statistic, on purpose: the sample is stamped during
  /// the sleep and may start before midnight, so a calendar-day bucket could
  /// file a night under the day before it; the sample's own span lets the
  /// domain file it by its middle under the night whose sleep day holds it
  /// (`HealthPairing.nightlyValues(attribution: .sleepDay)`). What comes back
  /// is the reading Apple stores — not the change from a baseline the Health
  /// app shows, which is the Health app's own statistic and is not in
  /// HealthKit (ADR-0053). Everything the resting heart rate read says about
  /// empty results, the breadcrumb and what is kept holds here unchanged; a
  /// watch that cannot measure it is the same empty as a denied read.
  func wristTemperature(
    in range: DateInterval,
    endingBefore now: Date,
    calendar: Calendar = .current
  ) async -> [HealthSample] {
    guard HKHealthStore.isHealthDataAvailable() else { return [] }
    guard let window = HealthPairing.readWindow(for: range, endingBefore: now, calendar: calendar)
    else { return [] }

    let descriptor = HKSampleQueryDescriptor(
      predicates: [
        .quantitySample(
          type: HKQuantityType(.appleSleepingWristTemperature),
          predicate: HKQuery.predicateForSamples(
            withStart: window.start, end: window.end, options: [.strictEndDate])
        )
      ],
      sortDescriptors: [SortDescriptor(\.startDate)]
    )

    let started = ContinuousClock.now
    let samples = try? await descriptor.result(for: store)
    let elapsed = ContinuousClock.now - started
    guard !Task.isCancelled else { return [] }
    Diagnostics.recordHealthPairingRead(
      "wrist temperature",
      days: HealthPairing.days(in: window, calendar: calendar),
      seconds: Double(elapsed.components.seconds)
        + Double(elapsed.components.attoseconds) / 1e18
    )
    guard let samples else { return [] }

    let celsius = HKUnit.degreeCelsius()
    return samples.map { sample in
      HealthSample(
        start: sample.startDate, end: sample.endDate,
        value: sample.quantity.doubleValue(for: celsius))
    }
  }

  /// The unit the reader's Health app shows wrist temperature in — their own
  /// choice there, or the locale's default (HealthKit's `preferredUnits`:
  /// the header says it gives the reader's own preference only for a type
  /// the app is authorized to read and the locale's default otherwise, and
  /// throws while the type's status is not determined — so the model asks
  /// it beside a read that returned samples, where the answer is the
  /// reader's). Celsius, the stored unit, for every kind of nothing. Read
  /// for one render, never kept.
  func preferredTemperatureUnit() async -> TemperatureUnit {
    guard HKHealthStore.isHealthDataAvailable() else { return .celsius }
    let type = HKQuantityType(.appleSleepingWristTemperature)
    guard let units = try? await store.preferredUnits(for: [type]), let unit = units[type]
    else { return .celsius }
    return unit == HKUnit.degreeFahrenheit() ? .fahrenheit : .celsius
  }

  /// One average a day, shared by every *discrete* per-day quantity the
  /// pairing reads. Adding a metric is a public method above naming its
  /// type, unit and breadcrumb label — never a second copy of this. Two
  /// mistakes there are Objective-C exceptions, which the `try?` below cannot
  /// catch: asking for a discrete average of a cumulative type, and a unit
  /// the type cannot convert to. The four metrics the plan names are all
  /// discrete; check the header's comment on the identifier before adding
  /// one, because the failure is a crash, not an empty array.
  private func dailyAverages(
    of type: HKQuantityType,
    unit: HKUnit,
    named metric: String,
    in range: DateInterval,
    endingBefore now: Date,
    calendar: Calendar
  ) async -> [HealthSample] {
    guard HKHealthStore.isHealthDataAvailable() else { return [] }
    guard let window = HealthPairing.readWindow(for: range, endingBefore: now, calendar: calendar)
    else { return [] }

    let started = ContinuousClock.now
    let days =
      (try? await averages(of: type, unit: unit, every: DateComponents(day: 1), in: window)) ?? []
    let elapsed = ContinuousClock.now - started
    // A read the task was cancelled under (a range change mid-query) is not
    // the cost the owner reads off this line; it is a truncated one.
    guard !Task.isCancelled else { return [] }
    Diagnostics.recordHealthPairingRead(
      metric,
      days: HealthPairing.days(in: window, calendar: calendar),
      seconds: Double(elapsed.components.seconds)
        + Double(elapsed.components.attoseconds) / 1e18
    )
    return days
  }

  // MARK: - Heart rate around a first drink (ADR-0073)

  /// Shows iOS's sheet for heart rate, if it was never answered there.
  ///
  /// Heart rate through the day is asked for by itself and only from its own
  /// switch. It is in no `PairedMetric`, so neither the four overnight
  /// switches nor the offer that turns them on can ask for it.
  func requestHeartRateAuthorization() async {
    await requestReading([HKQuantityType(.heartRate)])
  }

  /// Whether that sheet has yet to be answered on this device.
  func heartRateNeedsAsking() async -> Bool {
    await needsAsking(toRead: [HKQuantityType(.heartRate)])
  }

  /// Heart rate for each clock hour of `range` before the day holding `now`,
  /// for one render: never today's, never kept, and empty for every kind of
  /// nothing, as `restingHeartRate` says.
  ///
  /// Two averages an hour. The figures use the readings marked as taken while
  /// still. The other, of every reading, only says whether somebody was
  /// wearing something at 4 AM (`HourlyHeartRate`), so if it fails the first
  /// is dropped too: without it, sleeping hours would pass for evenings.
  func hourlyHeartRate(
    in range: DateInterval,
    endingBefore now: Date,
    calendar: Calendar = .current
  ) async -> HourlyHeartRate {
    guard
      HKHealthStore.isHealthDataAvailable(),
      let window = HealthPairing.readWindow(for: range, endingBefore: now, calendar: calendar)
    else { return HourlyHeartRate(still: [], all: []) }

    let started = ContinuousClock.now
    async let still = hourlyHeartRates(in: window, whileStill: true)
    async let all = hourlyHeartRates(in: window, whileStill: false)
    let heartRate = try? await HourlyHeartRate(still: still, all: all)
    let elapsed = ContinuousClock.now - started
    guard let heartRate, !Task.isCancelled else { return HourlyHeartRate(still: [], all: []) }
    Diagnostics.recordHealthPairingRead(
      "heart rate",
      days: HealthPairing.days(in: window, calendar: calendar),
      seconds: Double(elapsed.components.seconds)
        + Double(elapsed.components.attoseconds) / 1e18
    )
    return heartRate
  }

  private func hourlyHeartRates(
    in window: DateInterval, whileStill: Bool
  ) async throws -> [HealthSample] {
    let still = HKQuery.predicateForObjects(
      withMetadataKey: HKMetadataKeyHeartRateMotionContext,
      allowedValues: [NSNumber(value: HKHeartRateMotionContext.sedentary.rawValue)])
    return try await averages(
      of: HKQuantityType(.heartRate), unit: .count().unitDivided(by: .minute()),
      every: DateComponents(hour: 1), matching: whileStill ? [still] : [], in: window)
  }

  // MARK: - What every row on the card shares

  /// Leaves out what somebody typed into Health by hand. The card is headed
  /// "From Apple Watch or wearable device", and nothing wore that reading.
  /// Every average has this condition; sleep is a sum and has a rule of its
  /// own; wrist temperature needs neither, because only a watch can write it.
  private static let notTypedIn = NSCompoundPredicate(
    notPredicateWithSubpredicate: HKQuery.predicateForObjects(
      withMetadataKey: HKMetadataKeyWasUserEntered, allowedValues: [NSNumber(value: true)]))

  /// How far back the reader shares each kind of reading on the card. iOS 27
  /// asks them for each kind (`SharedSpan`).
  ///
  /// No limits where Health can't say: before iOS 27, or built without the
  /// means to ask. The card then names its whole range, as it always has.
  func readLimits(for metrics: [PairedMetric], heartRate: Bool) async -> ReadLimits {
    let heartRateType = HKQuantityType(.heartRate)
    var types = Set(metrics.map(Self.readType))
    if heartRate { types.insert(heartRateType) }
    let limits = await limits(of: types)
    var result = ReadLimits(heartRate: limits[heartRateType])
    for metric in metrics {
      result.overnight[metric] = limits[Self.readType(for: metric)]
    }
    return result
  }

  private func limits(of types: Set<HKObjectType>) async -> [HKObjectType: Date] {
    #if compiler(>=6.4)
    if #available(iOS 27, *), !types.isEmpty {
      return (try? await store.earliestAuthorizedSampleDate(for: types)) ?? [:]
    }
    #endif
    return [:]
  }

  // MARK: - The one statistics query

  /// The averages of a *discrete* quantity over `window`, one for each step
  /// that has a reading. A step without one is absent, never zero, which is
  /// what the domain's floors count on. Nothing typed in by hand is in any of
  /// them, whoever asks. It throws when the store couldn't answer, for the one
  /// caller to whom that isn't the same as no readings.
  private func averages(
    of type: HKQuantityType,
    unit: HKUnit,
    every step: DateComponents,
    matching conditions: [NSPredicate] = [],
    in window: DateInterval
  ) async throws -> [HealthSample] {
    let inWindow = HKQuery.predicateForSamples(
      withStart: window.start, end: window.end, options: [.strictStartDate])
    let descriptor = HKStatisticsCollectionQueryDescriptor(
      predicate: .quantitySample(
        type: type,
        predicate: NSCompoundPredicate(
          andPredicateWithSubpredicates: [inWindow, Self.notTypedIn] + conditions)),
      options: .discreteAverage,
      anchorDate: window.start,
      intervalComponents: step
    )
    return try await descriptor.result(for: store).statistics()
      .compactMap { statistics -> HealthSample? in
        guard
          statistics.startDate < window.end, statistics.endDate > window.start,
          let average = statistics.averageQuantity()
        else { return nil }
        let value = average.doubleValue(for: unit)
        guard value.isFinite else { return nil }
        return HealthSample(start: statistics.startDate, end: statistics.endDate, value: value)
      }
      .sorted { $0.start < $1.start }
  }
}

extension SleepStage {
  /// Health's six sleep analysis values, by name, so the domain never has to
  /// know their raw numbers; a value this SDK does not name is nil and the
  /// sample is dropped.
  fileprivate init?(healthKitValue: Int) {
    switch HKCategoryValueSleepAnalysis(rawValue: healthKitValue) {
    case .inBed: self = .inBed
    case .awake: self = .awake
    case .asleepUnspecified: self = .asleepUnspecified
    case .asleepCore: self = .core
    case .asleepDeep: self = .deep
    case .asleepREM: self = .rem
    case .none: return nil
    @unknown default: return nil
    }
  }
}
