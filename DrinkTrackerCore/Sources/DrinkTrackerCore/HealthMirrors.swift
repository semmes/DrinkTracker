import Foundation

/// The entries mirrored from other apps' Health samples, and the rule that
/// leaves one for each sample (ADR-0014's 2026-12-22 amendment).
public enum HealthMirrors {

  /// The entries to remove so that each Health sample has one, by entry id.
  ///
  /// Two devices each import a sample before iCloud has brought either one the
  /// other's row: each finds the sample unknown in its own store and writes it.
  /// Once the rows meet, the drink counts twice, in entries the reader cannot
  /// remove (ADR-0014).
  ///
  /// - An entry the reader has given a type and size is their own record
  ///   (ADR-0016) and is never surplus. Where one names a sample, every mirror
  ///   of that sample is.
  /// - Among mirrors alone, the one with the smallest id stays. Every device
  ///   holding the same rows then keeps the same one. If each kept its own, both
  ///   would remove the other's, and once those removals met the drink would be
  ///   gone.
  ///
  /// Two entries that share an id as well are left as they are: no device could
  /// say which of them another would keep.
  public static func surplus(in drinks: [LoggedDrink]) -> Set<UUID> {
    var typed = Set<UUID>()
    var mirrors: [UUID: [UUID]] = [:]
    for drink in drinks {
      guard let sample = drink.healthKitSampleID else { continue }
      if drink.isImportedFromHealth {
        mirrors[sample, default: []].append(drink.id)
      } else {
        typed.insert(sample)
      }
    }
    var surplus = Set<UUID>()
    for (sample, entries) in mirrors {
      if typed.contains(sample) {
        surplus.formUnion(entries)
      } else if entries.count > 1, let kept = entries.min(by: { $0.uuidString < $1.uuidString }) {
        surplus.formUnion(entries.filter { $0 != kept })
      }
    }
    return surplus
  }
}
