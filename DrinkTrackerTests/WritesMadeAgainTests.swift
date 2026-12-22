import DrinkTrackerCore
import Foundation
import SwiftData
import Testing

/// Tier 2: a write whose save failed, made again as soon as the store answers.
///
/// On iOS 26 a context goes on answering as if the failed write had landed
/// until the store has answered it something else. An import was then taken for
/// one already there and skipped, with Health's anchor moving past it; a removal
/// found nothing to remove; an edit found nothing to change. iOS 27 settles by
/// itself, so on 27 these pass either way, and CI runs them on 26.
@Suite("Writes made again")
struct WritesMadeAgainTests {

  enum Write: String, CaseIterable, CustomTestStringConvertible {
    case newDrink, edit, removal, counterMinus
    case noAlcohol, noAlcoholTakenBack
    case sampleID, importedDrink, importedZero, deletedDrink, deletedZero, deletedOwnDrink, duplicate
    case spending, spendingEdit, spendingRemoval
    var testDescription: String { rawValue }
  }

  private let day = Calendar.current.startOfDay(for: Date()).addingTimeInterval(12 * 60 * 60)

  @Test("A write that failed lands when it is made again", arguments: Write.allCases)
  func again(_ write: Write) throws {
    let store = try DamageableStore()
    let context = ModelContext(store.container)
    let repository = DrinkRepository(context: context)
    let step = try steps(for: write, in: repository)
    try step.before()

    store.damageOnNextSave(of: context)
    #expect(throws: (any Error).self) { _ = try step.write() }
    try store.restore()

    #expect(try step.write(), "it said it did nothing")
    #expect(try step.landed(DrinkRepository(context: ModelContext(store.container))))
  }

  /// What has to be there first, the write and whether it says it was made, and
  /// what a fresh look at the store says once it has landed.
  private struct Steps {
    var before: () throws -> Void = {}
    let write: () throws -> Bool
    let landed: (DrinkRepository) throws -> Bool
  }

  private func steps(for write: Write, in repository: DrinkRepository) throws -> Steps {
    let beer = LoggedDrink(loggedAt: day, type: .beer, volumeOunces: 12, abvPercent: 5)
    let tall = LoggedDrink(id: beer.id, loggedAt: day, type: .beer, volumeOunces: 16, abvPercent: 5)
    let sample = ExternalBeverageSample(id: UUID(), count: 2, loggedAt: day)
    let zero = ExternalBeverageSample(id: UUID(), count: 0, loggedAt: day)
    let sampleID = UUID()
    let date = try #require(CalendarDate(containing: day, calendar: .current))
    let twelve = try #require(MoneyAmount(minorUnits: 1250, scale: 2, currencyCode: "USD"))
    let twenty = try #require(MoneyAmount(minorUnits: 2000, scale: 2, currencyCode: "USD"))
    let round = SpendingRecord(date: date, amount: twelve)
    let dearer = SpendingRecord(id: round.id, date: date, amount: twenty)
    let day = day

    switch write {
    case .newDrink:
      return Steps(write: { try repository.saveOrThrow(beer); return true }, landed: { $0.drinks(on: day).map(\.id) == [beer.id] })
    case .edit:
      return Steps(before: { try repository.saveOrThrow(beer) }, write: { try repository.saveOrThrow(tall); return true },
                   landed: { $0.drinks(on: day).map(\.volumeOunces) == [16] })
    case .removal:
      return Steps(before: { try repository.saveOrThrow(beer) },
                   write: { try repository.deleteOrThrow(id: beer.id)?.id == beer.id },
                   landed: { $0.drinks(on: day).isEmpty })
    case .counterMinus:
      return Steps(before: { try repository.saveOrThrow(beer) },
                   write: { try repository.removeRemovableNewest(on: day) == .removed(beer) },
                   landed: { $0.drinks(on: day).isEmpty })
    case .noAlcohol:
      return Steps(write: { try repository.markAlcoholFreeOrThrow(day) }, landed: { $0.isMarkedAlcoholFree(day) })
    case .noAlcoholTakenBack:
      return Steps(before: { try repository.markAlcoholFreeOrThrow(day) }, write: { try repository.unmarkAlcoholFreeOrThrow(day); return true },
                   landed: { !$0.isMarkedAlcoholFree(day) })
    case .sampleID:
      return Steps(before: { try repository.saveOrThrow(beer) },
                   write: { try repository.recordHealthSample(sampleID, for: beer, replacing: nil) == .recorded },
                   landed: { $0.entry(with: beer.id)?.healthKitSampleID == sampleID })
    case .importedDrink:
      return Steps(write: { try repository.applyExternalChanges(added: [sample], deletedIDs: []); return true },
                   landed: { $0.drinks(on: day).map(\.healthKitSampleID) == [sample.id] })
    case .importedZero:
      return Steps(write: { try repository.applyExternalChanges(added: [zero], deletedIDs: []); return true }, landed: { $0.isMarkedAlcoholFree(day) })
    case .deletedDrink:
      return Steps(before: { try repository.applyExternalChanges(added: [sample], deletedIDs: []) },
                   write: { try repository.applyExternalChanges(added: [], deletedIDs: [sample.id]); return true },
                   landed: { $0.drinks(on: day).isEmpty })
    case .deletedZero:
      return Steps(before: { try repository.applyExternalChanges(added: [zero], deletedIDs: []) },
                   write: { try repository.applyExternalChanges(added: [], deletedIDs: [zero.id]); return true },
                   landed: { !$0.isMarkedAlcoholFree(day) })
    case .deletedOwnDrink:
      return Steps(before: { try repository.saveOrThrow(beer) },
                   write: { try repository.removeDeletedInHealth([beer]) == 1 },
                   landed: { $0.drinks(on: day).isEmpty })
    case .duplicate:
      return Steps(before: {
        for _ in 1...2 {
          repository.context.insert(DrinkEntry(.importedFromHealth(sampleID: sample.id, count: 2, loggedAt: day)))
        }
        try repository.context.save()
      }, write: { try repository.removeDuplicateImports() == 1 }, landed: { $0.drinks(on: day).count == 1 })
    case .spending:
      return Steps(write: { try repository.saveSpendingOrThrow(round); return true }, landed: { try $0.spendingOrThrow() == [round] })
    case .spendingEdit:
      return Steps(before: { try repository.saveSpendingOrThrow(round) }, write: { try repository.saveSpendingOrThrow(dearer); return true },
                   landed: { try $0.spendingOrThrow() == [dearer] })
    case .spendingRemoval:
      return Steps(before: { try repository.saveSpendingOrThrow(round) },
                   write: { try repository.deleteSpendingOrThrow(id: round.id)?.record == round },
                   landed: { try $0.spendingOrThrow().isEmpty })
    }
  }
}
