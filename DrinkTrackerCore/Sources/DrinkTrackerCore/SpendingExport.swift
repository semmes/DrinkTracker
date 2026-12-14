import Foundation

/// The export's second file (the spending plan's decision 9): every spending
/// entry, one row each, beside `LogExport`'s file rather than in it.
///
/// A second file, not rows or columns in the first: `LogExport.header` is
/// machine-readable, and a new row kind or column changes what every existing
/// reader of that file parses (ADR-0015). Like that header, this one is never
/// localized, and every field is machine-readable: the ISO date, the amount
/// exactly as stored, the currency's code and the place's raw value.
public enum SpendingExport {
  /// The column names. Never localized: they are the file's contract with
  /// whatever reads it.
  public static let header = "date,amount,currency,place"

  /// The file: the header, then one row per entry, oldest date first and a
  /// date's entries in the order given (the repository gives them in the order
  /// they were recorded). The instant an entry was recorded is not a column:
  /// it orders a day's entries and is never shown (ADR-0066).
  public static func csv(_ records: [SpendingRecord]) -> String {
    let rows = records.enumerated()
      .sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }
      .map { line($0.element) }
    return ([header] + rows).joined(separator: "\n") + "\n"
  }

  static func line(_ record: SpendingRecord) -> String {
    [
      record.date.isoString,
      amountText(record.amount),
      record.amount.currencyCode,
      record.place?.rawValue ?? "",
    ].joined(separator: ",")
  }

  /// The amount exactly as stored (ADR-0067): its minor units with a decimal
  /// point at its scale, so "24.00", "1250" and "1.250". No grouping, no
  /// symbol and no locale, so a spreadsheet reads the same number anywhere,
  /// and nothing a double would round.
  public static func amountText(_ amount: MoneyAmount) -> String {
    let digits = String(amount.minorUnits)
    guard amount.scale > 0 else { return digits }
    let padded = String(repeating: "0", count: max(0, amount.scale + 1 - digits.count)) + digits
    return "\(padded.dropLast(amount.scale)).\(padded.suffix(amount.scale))"
  }
}
