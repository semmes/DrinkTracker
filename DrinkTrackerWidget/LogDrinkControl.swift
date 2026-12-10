import DrinkTrackerCore
import SwiftUI
import WidgetKit

/// "Log a drink": a control for the Lock Screen, Control Center and the Action
/// button (ADR-0063). A press logs one drink by the counter's seed rule, the
/// same write as every other ＋, and it does so on a locked phone: its intent,
/// `ControlLogOneDrinkIntent`, declares `.alwaysAllowed` by the owner's
/// decision. That is the one route that logs without unlocking; the Lock
/// Screen widget's ＋ is inactive until the phone is unlocked (Apple's rule).
///
/// The Lock Screen draws a control as its symbol alone, the app's drop, and
/// runs it on a press-and-hold; a short tap does nothing (Phase 0, on the
/// simulator). The press-and-hold is the accident guard a pocket needs, and
/// the Action button is a press-and-hold too.
///
/// A button, so it has no state and no value provider: it never shows the
/// count. A count in a control would be a second surface printing it, on the
/// Lock Screen and in Control Center, and its own decision (ADR-0063's
/// reopen). There is no "Remove a drink" control: a removal from a locked
/// phone with no count in sight is one the reader cannot see (decision 4).
///
/// The title is a verb phrase and says nothing about the reader, so it needs
/// no `privacySensitive`. `kind` is the identity of every placed control
/// across updates; never rename it once shipped.
struct LogDrinkControl: ControlWidget {
  static let kind = "LogDrinkControl"

  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: Self.kind) {
      ControlWidgetButton(action: ControlLogOneDrinkIntent()) {
        Label("Log a drink", image: DrinkType.Symbol.standard)
          .controlWidgetActionHint("Log a drink")
      }
    }
    .displayName("Log a drink")
    .description("Logs one drink, the same way the app's counter does.")
  }
}
