import Foundation

/// The entries mirrored from other apps' Health samples, and the rule that
/// leaves one for each sample (ADR-0014's 2026-12-22 amendment).
public enum HealthMirrors {

  /// What leaves one entry for each Health sample.
  public struct Merge: Equatable, Sendable {
    /// The imports to remove, by entry id.
    public fileprivate(set) var imports: Set<UUID> = []
    /// Imports that stay, as they are to read from now on: in the words the reader
    /// gave another entry of the same sample.
    public fileprivate(set) var described: [LoggedDrink] = []
    /// The entries those words came from, which go too.
    public fileprivate(set) var takenOver: Set<UUID> = []

    public var isEmpty: Bool { imports.isEmpty && takenOver.isEmpty }
  }

  /// How to come down to one entry for each Health sample.
  ///
  /// Two devices each import a sample before iCloud has brought either one the
  /// other's row: each finds the sample unknown in its own store and writes it.
  /// Once the rows meet, the drink counts twice, in entries the reader cannot
  /// remove (ADR-0014).
  ///
  /// - **The entry with the smallest id stays, whatever else is known of it.**
  ///   Every device holding the same rows then keeps the same one, and one that
  ///   holds only some of them never removes the last. If each kept its own, both
  ///   would remove the other's, and once those removals met the drink would be
  ///   gone.
  /// - What the reader said of a drink (ADR-0016) is theirs and is never lost. If
  ///   it was said of an entry that goes, the one that stays takes it over. To
  ///   keep the described entry instead was a second rule beside the first, and
  ///   the two could each remove what the other kept: one device had not yet
  ///   heard that the reader of the other had described it.
  /// - A second entry they described stays as it is.
  ///
  /// Two imports that share an id as well are left as they are: no device could
  /// say which of them another would keep.
  public static func merge(_ drinks: [LoggedDrink]) -> Merge {
    var merge = Merge()
    let mirrors = drinks.filter { $0.healthKitSampleID != nil }
    for entries in Dictionary(grouping: mirrors, by: \.healthKitSampleID).values {
      let imports = entries.filter(\.isImportedFromHealth).map(\.id)
      guard let first = imports.min(by: precedes) else { continue }
      let own = entries.filter { !$0.isImportedFromHealth }.min { precedes($0.id, $1.id) }
      if let own, !precedes(first, own.id) || imports.filter({ $0 == first }).count > 1 {
        merge.imports.formUnion(imports)
        continue
      }
      merge.imports.formUnion(imports.filter { $0 != first })
      if var own {
        merge.takenOver.insert(own.id)
        own.id = first
        merge.described.append(own)
      }
    }
    return merge
  }

  private static func precedes(_ lhs: UUID, _ rhs: UUID) -> Bool {
    lhs.uuidString < rhs.uuidString
  }
}
