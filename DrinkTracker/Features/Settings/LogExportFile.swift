import CoreTransferable
import DrinkTrackerCore
import Foundation
import SwiftData
import UniformTypeIdentifiers

/// The whole log as a shareable CSV file — what Settings' "Export log as CSV"
/// row hands to the share sheet (ADR-0015) — and, where spending was recorded, its
/// second file beside it (the spending plan's decision 9). One type for both,
/// because a share of several items takes items of one type.
///
/// Nothing is fetched or rendered until the user actually picks a share
/// destination: the export closure runs then, off the main actor, with its
/// own `ModelContext` from the shared container. Opening Settings therefore
/// costs nothing, and a large log never blocks the UI.
struct LogExportFile: Transferable {
  /// Which file: the drinks and no-alcohol days (`LogExport`), or the
  /// spending (`SpendingExport`), every entry whether or not Track spending
  /// is on now.
  enum Kind: String {
    case log
    case spending
  }

  let container: ModelContainer
  /// The current region — the lens every total is expressed in (invariant 3).
  let region: Region
  let fileName: String
  var kind: Kind = .log

  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(exportedContentType: .commaSeparatedText) { file in
      SentTransferredFile(try file.write())
    }
  }

  private func write() throws -> URL {
    let csv = try contents()

    // Every export is staged under a directory of its kind that is cleared
    // before that kind's next export, and the whole of them on every launch,
    // so the staging copy does not outlive the share that needed it — the
    // policy says the app keeps no copy, and until this the file sat in tmp
    // until iOS got round to purging it. A fresh subdirectory per export keeps
    // the human-readable file name without two exports racing over one path.
    // Per kind, because one share writes both files: a clear of the whole
    // staging directory before the second write would remove the first file
    // while the share sheet still needs it.
    Self.removeStaleExports(of: kind)
    let directory = Self.exportsDirectory
      .appendingPathComponent(kind.rawValue, isDirectory: true)
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent(fileName)
    try Data(csv.utf8).write(to: url, options: .atomic)
    return url
  }

  private func contents() throws -> String {
    let context = ModelContext(container)
    if kind == .spending {
      return SpendingExport.csv(try DrinkRepository(context: context).spendingOrThrow())
    }
    let drinks = try context.fetch(FetchDescriptor<DrinkEntry>()).map(\.logged)
    let markers = try context.fetch(FetchDescriptor<AlcoholFreeDay>())

    // Markers split by who recorded them, so the source column stays true
    // for a no-alcohol day another app put in Health (ADR-0025).
    let calendar = Calendar.current
    return LogExport.csv(
      drinks: drinks,
      alcoholFreeDays: Set(markers.filter { !$0.isImportedFromHealth }.map { $0.start(in: calendar) }),
      alcoholFreeDaysFromHealth: Set(markers.filter(\.isImportedFromHealth).map { $0.start(in: calendar) }),
      region: region,
      calendar: calendar
    )
  }

  /// Where exports are staged for the share sheet.
  static var exportsDirectory: URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("Exports", isDirectory: true)
  }

  /// Deletes every previously staged export. Called before each export and
  /// at launch (`DrinkTrackerApp`), so a staged file lives only as long as
  /// the share sheet that reads it.
  /// Every staged export, both kinds: on launch.
  static func removeStaleExports() {
    try? FileManager.default.removeItem(at: exportsDirectory)
  }

  private static func removeStaleExports(of kind: Kind) {
    try? FileManager.default.removeItem(
      at: exportsDirectory.appendingPathComponent(kind.rawValue, isDirectory: true))
  }

  /// `tallyist-log-2026-08-26.csv` — dated so successive exports sort and
  /// don't silently overwrite each other in the receiver's files.
  static func defaultFileName(on date: Date = Date(), calendar: Calendar = .current) -> String {
    "tallyist-log-\(LogExport.dayString(date, calendar: calendar)).csv"
  }

  static func spendingFileName(on date: Date = Date(), calendar: Calendar = .current) -> String {
    "tallyist-spending-\(LogExport.dayString(date, calendar: calendar)).csv"
  }
}
