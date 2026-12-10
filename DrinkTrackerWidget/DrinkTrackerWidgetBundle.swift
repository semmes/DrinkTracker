import SwiftUI
import WidgetKit

@main
struct DrinkTrackerWidgetBundle: WidgetBundle {
  var body: some Widget {
    QuickLogWidget()
    LockScreenCounter()
    LogDrinkControl()
  }
}
