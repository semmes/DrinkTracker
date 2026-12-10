import DrinkTrackerCore
import SwiftData
import SwiftUI
import WidgetKit

/// "Log a drink": a control for the Lock Screen, Control Center and the Action
/// button (ADR-0063). A press logs one drink by the counter's seed rule, the
/// same write as every other ＋, and it does so on a locked phone: its intent,
/// `ControlLogOneDrinkIntent`, declares `.alwaysAllowed` by the owner's
/// decision. The Lock Screen widget's ＋ is inactive until the phone is
/// unlocked (Apple's rule). Siri's App Shortcuts declare no policy, so they
/// keep the same default; whether Siri runs them on a locked phone is Siri's
/// own setting, not checked here.
///
/// The Lock Screen draws a control as its symbol alone and runs it on a
/// press-and-hold; a short tap does nothing (Phase 0, on the simulator). The
/// press-and-hold is the accident guard a pocket needs, and the Action button
/// is a press-and-hold too.
///
/// **The symbol carries today's count** (ADR-0063's amendment, the owner's
/// call after the first device pass): the drop alone on a day with nothing
/// on it, and the drop with the count in a badge at its top right from the
/// first drink, "9+" above nine. Without it a press changed nothing on the
/// screen but a haptic, and the natural answer to no answer is to press
/// again. The Lock Screen takes only a symbol, so each count is a symbol of
/// its own (`ControlCount`); the value is re-read after every press, and
/// `CounterSurfaces` asks again on every other write. The template is
/// privacy-sensitive, so the system redacts it on a locked phone, as it does
/// the Lock Screen widget's count (ADR-0045's rule).
///
/// No "Remove a drink" control, by the owner's decision 4: the − stays
/// beside the count, on the Lock Screen widget, where a removal can be
/// checked against the drink it takes.
///
/// `kind` is the identity of every placed control across updates; never
/// rename it once shipped.
struct LogDrinkControl: ControlWidget {
  static let kind = "LogDrinkControl"

  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: Self.kind, provider: TodaysCount()) { count in
      ControlWidgetButton(action: ControlLogOneDrinkIntent()) {
        Label("Log a drink", image: ControlCount.symbolName(for: count))
          .controlWidgetActionHint("Log a drink")
      }
      .privacySensitive()
    }
    .displayName("Log a drink")
    .description("Logs one drink, the same way the app's counter does.")
  }
}

extension LogDrinkControl {
  /// Today's count of drinks, the figure both widgets print, or nil when the
  /// store could not be read, which draws the plain drop: never a figure the
  /// control did not read (ADR-0047). The gallery shows the plain drop too,
  /// the control as it looks before the first drink.
  struct TodaysCount: ControlValueProvider {
    var previewValue: Int? { nil }

    func currentValue() async throws -> Int? {
      Self.read(now: Date())
    }

    /// The widgets' read, line for line: without the App Group, `open()`
    /// returns a private store of this extension's own, an empty log that is
    /// not the user's, so that is checked first.
    static func read(now: Date) -> Int? {
      guard AppGroup.isAvailable else { return nil }
      do {
        let opened = try SharedModelContainer.open()
        let repository = DrinkRepository(context: ModelContext(opened.container))
        let count = try repository.drinksOrThrow(on: now).count
        Diagnostics.recordControlRead(at: now)
        Diagnostics.appendTimelineCollapsingRepeats("control: read \(count) · \(opened.mode)")
        return count
      } catch {
        Diagnostics.appendTimelineCollapsingRepeats("control: read failed — \(error)")
        return nil
      }
    }
  }
}
