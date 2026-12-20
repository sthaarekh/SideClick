import Cocoa

// Opt-in integration check. Run from a regular desktop with Mission Control closed.
@main struct OverviewCheck {
  @MainActor static func main() {
    _ = NSApplication.shared
    let executor = Executor()
    executor.error = { fatalError($0) }
    func dockWindows() -> Set<Int> {
      let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID)
        as? [[String: Any]] ?? []
      return Set(windows.compactMap { window in
        guard window["kCGWindowOwnerName"] as? String == "Dock",
              window["kCGWindowLayer"] as? Int == 20 else { return nil }
        return window["kCGWindowNumber"] as? Int
      })
    }
    let before = dockWindows()
    executor.run(.preset("Mission Control"))
    RunLoop.current.run(until: Date().addingTimeInterval(0.8))
    guard !dockWindows().subtracting(before).isEmpty else {
      print("No new Dock layer-20 window detected. Verify the overview visually.")
      exit(1)
    }
    print("SideClick Mission Control action produced a new Dock layer-20 window.")
  }
}
