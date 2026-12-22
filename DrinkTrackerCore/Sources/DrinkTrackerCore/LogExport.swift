import Foundation

/// Renders the complete log as CSV — the export behind Settings' "Export log as
/// CSV" row (ADR-0015).
///
/// Lives in the domain layer so the file's exact shape is pinned by tier-1
/// tests: an export that silently drifts is worse than none, because the one
/// place it will be read carefully is across a desk from a professional.
///
/// Three row shapes share one chronological table:
/// - a drink logged in the app, carrying its physical facts (volume, ABV);
/// - a drink imported from Apple Health, carrying only its count (ADR-0014) —
///   volume and ABV stay empty rather than pretending;
/// - a day recorded as alcohol-free, because "no alcohol" is a recorded fact,
///   not an absence (the calendar's distinction, kept in the export) — by the
///   user here, or by another app's zero in Health (ADR-0025); the source
///   column says which.
///
/// The `standard_drinks` column is expressed in the *current* region, like
/// every total in the app (PRD invariant 3); the `unit` column names that
/// unit on every row so the file stays unambiguous away from the app. Volume
/// and ABV ride along so the math can be rechecked from the physical facts.
public enum LogExport {

  /// **Never localized.** The header is the machine-readable half of the file
  /// — the contract ADR-0015 pinned — so a spreadsheet or script keyed on
  /// `standard_drinks` keeps working whatever language the app is in. The row
  /// *values* do localize, because the file's audience is people (ADR-0020
  /// amends ADR-0015 with exactly this split).
  public static let header = "date,time,entry,volume_oz,abv_percent,standard_drinks,unit,source"

  /// The whole log, oldest first, as a CSV string.
  ///
  /// - Parameters:
  ///   - drinks: Every logged drink, in any order.
  ///   - alcoholFreeDays: Start-of-day dates the user marked alcohol-free in
  ///     this app. A marker on a day that has drinks is left out, whoever wrote
  ///     it: two devices can each write one before CloudKit merges, and the
  ///     drinks are what every screen shows for that day (ADR-0011).
  ///   - alcoholFreeDaysFromHealth: Start-of-day dates marked by another
  ///     app's zero-count Health sample (ADR-0025). Printed with Apple Health
  ///     as the source, exactly as an imported drink is. A day in both sets
  ///     (two devices acting before CloudKit merged) is printed once, as
  ///     Apple Health's — the precedence the day sheet and Today use.
  ///   - region: The unit lens for the `standard_drinks` column — the user's
  ///     current region, never a per-entry one (PRD invariant 3).
  ///   - calendar: Supplies the time zone dates are rendered in, matching how
  ///     the app itself groups entries into days. Never the year: see
  ///     `formatter`.
  public static func csv(
    drinks: [LoggedDrink],
    alcoholFreeDays: Set<Date>,
    alcoholFreeDaysFromHealth: Set<Date> = [],
    region: Region,
    calendar: Calendar = .current
  ) -> String {
    let unit = "\(region.shortName) \(region.unitName)"

    var rows: [(sortKey: Date, line: String)] = drinks.map { drink in
      (drink.loggedAt, drinkLine(drink, unit: unit, region: region, calendar: calendar))
    }
    let markerLine = { (day: Date, source: String) -> (sortKey: Date, line: String) in
      let line = fields([
        dayString(day, calendar: calendar), "",
        localized("No alcohol recorded", comment: "CSV entry column: a day recorded as having no alcohol"),
        "", "", "0", unit, source,
      ])
      return (day, line)
    }
    let daysWithDrinks = Set(drinks.map { calendar.startOfDay(for: $0.loggedAt) })
    let stands = { (day: Date) in !daysWithDrinks.contains(calendar.startOfDay(for: day)) }
    rows += alcoholFreeDays.subtracting(alcoholFreeDaysFromHealth).filter(stands)
      .map { markerLine($0, appName) }
    rows += alcoholFreeDaysFromHealth.filter(stands).map { markerLine($0, healthName) }

    // Oldest first: the file reads as a timeline. Ties (two drinks can share a
    // second) break by line content so the output is deterministic.
    let sorted = rows
      .sorted { ($0.sortKey, $0.line) < ($1.sortKey, $1.line) }
      .map(\.line)

    return ([header] + sorted).joined(separator: "\n") + "\n"
  }

  private static func drinkLine(
    _ drink: LoggedDrink,
    unit: String,
    region: Region,
    calendar: Calendar
  ) -> String {
    let imported = drink.isImportedFromHealth
    // Size and strength are blank for anything that recorded a count rather
    // than a measurement — imports, and untyped standard drinks. Printing an
    // untyped drink's stored 0.6 / 100 would put the standard-drink
    // definition in the columns a reader takes for what the user poured
    // (ADR-0023). The standard-drinks column still carries the amount, which
    // is the fact that was actually stated.
    let measured = drink.recordsSizeAndStrength
    return fields([
      dayString(drink.loggedAt, calendar: calendar),
      timeString(drink.loggedAt, calendar: calendar),
      imported
        ? localized("Imported drink", comment: "CSV entry column: a drink mirrored from another app's Health data")
        : drink.type.displayName,
      measured ? number(drink.volumeOunces) : "",
      measured ? number(drink.abvPercent) : "",
      number(drink.standardDrinks(in: region)),
      unit,
      imported ? healthName : appName,
    ])
  }

  /// Product names, deliberately outside the localized set: "Tallyist" and
  /// "Apple Health" are the same words in every language, and translating a
  /// source column would make the file's provenance harder to read, not
  /// easier.
  static let appName = "Tallyist"
  static let healthName = "Apple Health"

  // MARK: - Formatting

  /// Two decimal places, trailing zeros trimmed — finer than the app's
  /// one-decimal display so summed columns track the app's own totals, without
  /// implying more precision than an ABV estimate can carry.
  static func number(_ value: Double) -> String {
    let rounded = (value * 100).rounded() / 100
    if rounded == rounded.rounded() { return String(format: "%.0f", rounded) }
    if rounded == (value * 10).rounded() / 10 { return String(format: "%.1f", rounded) }
    return String(format: "%.2f", rounded)
  }

  /// `yyyy-MM-dd` / `HH:mm` in the calendar's time zone, matching how the app
  /// assigns entries to days. Fixed `en_US_POSIX` locale: this is a data
  /// format, and a device set to a 12-hour locale must not change the file.
  /// Public because the app also dates both exports' file names with it.
  public static func dayString(_ date: Date, calendar: Calendar) -> String {
    formatter(format: "yyyy-MM-dd", calendar: calendar).string(from: date)
  }

  static func timeString(_ date: Date, calendar: Calendar) -> String {
    formatter(format: "HH:mm", calendar: calendar).string(from: date)
  }

  /// Always the Gregorian calendar, whichever the device is set to, for the
  /// locale's reason: the year is data. The device's own calendar wrote
  /// 2026-12-23 as 2569-12-23 under the Buddhist calendar and as 0008-12-23
  /// under the Japanese one, which numbers years within an era. Spending's file
  /// already writes ISO dates (`CalendarDate`).
  private static func formatter(format: String, calendar: Calendar) -> DateFormatter {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.timeZone = calendar.timeZone
    formatter.dateFormat = format
    return formatter
  }

  // MARK: - CSV escaping

  static func fields(_ values: [String]) -> String {
    values.map(escaped).joined(separator: ",")
  }

  /// RFC 4180: quote a field containing a comma, quote, or newline; double
  /// any embedded quotes. Today's field values never need it — this exists so
  /// a future display name with a comma degrades to a correct file, not a
  /// shifted column.
  static func escaped(_ field: String) -> String {
    guard field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else {
      return field
    }
    return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
  }
}
