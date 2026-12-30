import SwiftUI

@main struct WindowLifecycle {
  @MainActor static func main() {
    _ = NSApplication.shared
    let model = Controller()
    model.setDock()
    precondition(model.settingsWindow == nil && NSApp.activationPolicy() == .accessory)
    precondition(!model.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false))
    precondition(model.settingsWindow == nil)
    model.openSettings()
    let window = model.settingsWindow!
    precondition(window.isVisible && !window.isRestorable)
    model.openSettings()
    precondition(window === model.settingsWindow)
    window.close()
    precondition(model.settingsWindow == nil && NSApp.activationPolicy() == .accessory)
    model.openSettings()
    precondition(model.settingsWindow?.isVisible == true)
    model.settingsWindow?.close()
    print("Menu-only startup, Finder reopen, Settings reuse, close and reopen passed.")
  }
}
