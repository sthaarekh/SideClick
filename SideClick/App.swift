import ApplicationServices
import ServiceManagement
import SwiftUI

#if !TESTING
  @main struct SideClickApp: App {
    @NSApplicationDelegateAdaptor(Controller.self) var controller
    var body: some Scene {
      MenuBarExtra {
        Tray().environmentObject(controller)
      } label: {
        Image(nsImage: trayIcon)
      }.menuBarExtraStyle(.window)
    }
  }
#endif
@MainActor final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate, ObservableObject {
  @Published var message = ""
  @Published var launch = SMAppService.mainApp.status == .enabled
  let devices = Devices()
  @Published var device = "Checking mouse…"
  @Published var step = 0
  var showing = false { didSet { link?.send(.visible(showing)) } }
  var buttons: [Int] {
    var result = seen.union(config.sides)
    for profile in config.profiles.values {
      for key in profile.rules.keys {
        if let n = Int(key.prefix(while: { $0 != "/" })) { result.insert(n) }
      }
    }
    return result.sorted()
  }
  func reset() {
    if launch { login(false) }
    step = 0
    page = "Mouse"
    editing = "*"
    found = []
    selected = 3
    detecting = false
    config = Config()
  }
  func restore(_ b: Int) {
    var rules = config.profiles[editing]?.rules ?? [:]
    for t in Trigger.available(for: b) { rules["\(b)/\(t.rawValue)"] = editing == "*" ? nil : .native }
    config.profiles[editing]?.rules = rules
  }
  @Published var page = "Mouse"
  @Published var spaceDiagnostic = ""
  var pendingSpace: UUID?
  @objc func spaceChanged() {
    guard pendingSpace != nil else { return }
    pendingSpace = nil
    spaceDiagnostic = "macOS reported a Space change."
  }
  @Published var diagnostic = "Press a button to identify it."
  @Published var found = [Int]()
  var link: MouseLink?
  var engineMonitor: DispatchSourceProcess?
  @Published var config = Store.load() {
    didSet {
      if !config.enabled || !config.setup { cancel() }
      if oldValue.dock != config.dock { setDock() }
      #if !TESTING
        UserDefaults.standard.set(try? JSONEncoder().encode(config), forKey: "settings")
        UserDefaults.standard.synchronize()
        link?.send(.settings)
      #endif
      sync()
    }
  }
  @Published var detecting = false {
    didSet {
      link?.send(.detect(detecting))
      cancel()
      sync()
    }
  }
  enum AccessState: String {
    case offline = "SideClick Mouse unavailable"
    case denied = "Allow SideClick Mouse in Accessibility"
    case unavailable = "Accessibility granted · Mouse listener unavailable"
    case active = "Accessibility enabled"
    static func check(trusted: Bool, start: () -> Bool) -> Self {
      guard trusted else { return .denied }
      return start() ? .active : .unavailable
    }
  }
  @Published var access = AccessState.denied
  var ready: Bool { access == .active }
  private var accessRetry: Task<Void, Never>?
  @Published var selected = 3
  @Published var pressed = Set<Int>()
  @Published var seen = Set([0, 1, 2, 3, 4])
  @Published var active = "*"
  @Published var editing = "*"
  func applicationDidFinishLaunching(_ notification: Notification) {
    devices.changed = { [weak self] name in
      self?.device = name
      self?.cancel()
      self?.refresh()
    }
    devices.start()
    selected = config.sides[0]
    setDock()
    startEngine()
    let center = NSWorkspace.shared.notificationCenter
    center.addObserver(self, selector: #selector(spaceChanged),
      name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    center.addObserver(
      self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
    center.addObserver(
      self, selector: #selector(sleeping), name: NSWorkspace.willSleepNotification, object: nil)
    for name in [NSWorkspace.didActivateApplicationNotification] {
      center.addObserver(self, selector: #selector(refresh), name: name, object: nil)
    }
    refresh()
  }
  func cancel() {
    link?.send(.reset)
    pressed.removeAll()
  }
  private(set) var settingsWindow: NSWindow?

  func setDock() {
    let policy: NSApplication.ActivationPolicy = settingsWindow != nil && config.dock ? .regular : .accessory
    if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
  }

  // Finder reopens and login launches must never create a settings window.
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    false
  }

  func openSettings() {
    if settingsWindow == nil {
      let controller = NSHostingController(rootView: SettingsPanel().environmentObject(self))
      let window = NSWindow(contentViewController: controller)
      window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
      window.title = "SideClick"
      window.identifier = NSUserInterfaceItemIdentifier("settings")
      window.isReleasedWhenClosed = false
      window.isRestorable = false
      window.delegate = self
      window.setContentSize(NSSize(width: 860, height: 580))
      window.contentMinSize = NSSize(width: 800, height: 520)
      window.center()
      window.setFrameAutosaveName("SideClickSettings")
      settingsWindow = window
    }
    setDock()
    NSApp.activate(ignoringOtherApps: true)
    if settingsWindow?.isMiniaturized == true { settingsWindow?.deminiaturize(nil) }
    settingsWindow?.makeKeyAndOrderFront(nil)
    checkAgain()
  }

  func windowWillClose(_ notification: Notification) {
    guard let window = notification.object as? NSWindow, window === settingsWindow else { return }
    settingsWindow = nil
    showing = false
    detecting = false
    setDock()
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
  func applicationWillTerminate(_ notification: Notification) {
    devices.stop()
    stopEngine()
    NSWorkspace.shared.notificationCenter.removeObserver(self)
  }
  func applicationDidBecomeActive(_ notification: Notification) { checkAgain() }
  func checkAgain() {
    if access == .offline { startEngine() }
    refresh()
    accessRetry?.cancel()
    guard !ready else { return }
    accessRetry = Task { [weak self] in
      for _ in 0..<30 {
        do { try await Task.sleep(nanoseconds: 1_000_000_000) } catch { return }
        guard let self, !self.ready, self.showing else { return }
        self.refresh()
      }
    }
  }
  @objc func sleeping() {
    link?.send(.sleep)
    cancel()
  }
  @objc func wake() {
    link?.send(.wake)
    refresh()
  }
  @objc func refresh() {
    launch = SMAppService.mainApp.status == .enabled
    link?.send(.check)
    sync()
  }
  func sync() {
    let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "*"
    active = config.profiles[id] == nil ? "*" : id
  }

  func permission() {
    link?.send(.request)
    checkAgain()
    guard access == .denied else { return }
    NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
  }
}
struct Tray: View {
  @EnvironmentObject var c: Controller
  @LocalState private var trayDetection = false
  var body: some View {
    VStack(alignment: .leading, spacing: 11) {
      HStack {
        Text("SideClick").font(.headline)
        Spacer()
        Toggle("Enable remapping", isOn: $c.config.enabled).labelsHidden().toggleStyle(.switch)
      }
      Label(c.device, systemImage: "computermouse").lineLimit(1)
      Text(
        !c.config.setup
          ? "Open Settings to finish setup"
          : !c.ready
            ? c.access.rawValue
            : c.detecting
              ? "Detecting buttons"
              : c.config.enabled
                ? c.config.profiles[c.active]?.name ?? "All Applications" : "Paused"
      ).foregroundStyle(.secondary)
      Divider()
      if c.detecting { Text(c.diagnostic).font(.callout) }
      Button(c.detecting ? "Stop Detecting" : "Detect Buttons") {
        c.detecting.toggle()
        trayDetection = c.detecting
      }.disabled(!c.ready || !c.config.setup)
      Toggle("Launch at login", isOn: Binding(get: { c.launch }, set: c.login))
      Divider()
      HStack {
        Button("Settings…") {
          trayDetection = false
          c.openSettings()
        }.keyboardShortcut(",")
        Spacer()
        Button("Quit SideClick") { NSApp.terminate(nil) }.keyboardShortcut("q")
      }
    }.padding(16).frame(width: 266).onAppear { c.refresh() }
      .onDisappear {
        if trayDetection { c.detecting = false; trayDetection = false }
      }
  }
}
@MainActor let trayIcon: NSImage = {
  let icon = NSImage(size: NSSize(width: 19, height: 19), flipped: false) { _ in
    NSColor.black.set()
    let body = NSBezierPath(
      roundedRect: NSRect(x: 4, y: 1.5, width: 12, height: 16), xRadius: 6, yRadius: 6)
    body.lineWidth = 1.5
    body.stroke()
    for rect in [
      NSRect(x: 9, y: 11, width: 2, height: 4), NSRect(x: 1, y: 6, width: 1.5, height: 3),
      NSRect(x: 1, y: 10, width: 1.5, height: 3),
    ] { NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill() }
    return true
  }
  icon.isTemplate = true
  icon.accessibilityDescription = "SideClick"
  return icon
}()
