import Cocoa

typealias KeySpec = (String, UInt16, CGEventFlags)
private let cmd = CGEventFlags.maskCommand
private let ctrl = CGEventFlags.maskControl
let groups: [(String, [KeySpec])] = [
  (
    "Windows",
    [
      ("Previous application", 48, cmd), ("Notification Center", 45, .maskSecondaryFn),
      ("Application windows", 125, ctrl), ("Mission Control", 126, ctrl),
      ("Show desktop", 103, .maskSecondaryFn), ("Previous desktop", 123, ctrl),
      ("Next desktop", 124, ctrl), ("Minimize", 46, cmd), ("Close window", 13, [cmd, .maskShift]),
      ("Toggle full screen", 3, [cmd, ctrl]), ("Hide application", 4, cmd), ("New window", 45, cmd),
    ]
  ),
  (
    "Navigation",
    [
      ("Back", 33, cmd), ("Forward", 30, cmd), ("Next tab", 48, ctrl),
      ("Previous tab", 48, [ctrl, .maskShift]), ("New tab", 17, cmd), ("Close tab", 13, cmd),
      ("Reopen closed tab", 17, [cmd, .maskShift]), ("Refresh", 15, cmd),
    ]
  ),
  (
    "Productivity",
    [
      ("Copy", 8, cmd), ("Paste", 9, cmd), ("Cut", 7, cmd), ("Undo", 6, cmd),
      ("Redo", 6, [cmd, .maskShift]), ("Select all", 0, cmd), ("Save", 1, cmd),
      ("Spotlight", 49, cmd), ("Screenshot", 21, [cmd, .maskShift]),
      ("Emoji picker", 49, [cmd, ctrl]),
    ]
  ),
  (
    "Media",
    [
      ("Play or pause", 16, []), ("Next track", 17, []), ("Previous track", 18, []),
      ("Volume up", 0, []), ("Volume down", 1, []), ("Mute", 7, []),
    ]
  ),
]
let presets = Dictionary(
  uniqueKeysWithValues: groups.flatMap { group in
    group.1.map { ($0.0, ($0.1, $0.2, group.0 == "Media")) }
  })
// Launch the bundle via Launch Services. Direct execution can be killed by macOS.
enum WindowOverview: Equatable {
  case missionControl, applicationWindows

  static let application = URL(fileURLWithPath: "/System/Applications/Mission Control.app")

  var arguments: [String] {
    switch self {
    case .missionControl: return []
    case .applicationWindows: return ["2"]
    }
  }

  // Both legacy recorded shortcuts and named presets use the same dispatch path.
  init?(code: UInt16, flags: CGEventFlags) {
    guard flags == .maskControl else { return nil }
    switch code {
    case 126: self = .missionControl
    case 125: self = .applicationWindows
    default: return nil
    }
  }
}

@MainActor final class Executor {
  lazy var launchOverview: (WindowOverview) -> Void = { [weak self] overview in
    let url = WindowOverview.application
    switch overview {
    case .missionControl:
      if !NSWorkspace.shared.open(url) {
        self?.error("macOS couldn’t open Mission Control.")
      }
    case .applicationWindows:
      let config = NSWorkspace.OpenConfiguration()
      config.arguments = overview.arguments
      config.activates = false
      config.createsNewApplicationInstance = true
      NSWorkspace.shared.openApplication(at: url, configuration: config) { [weak self] _, failure in
        if let failure {
          DispatchQueue.main.async { self?.error(failure.localizedDescription) }
        }
      }
    }
  }

  var error: (String) -> Void = { _ in }
  private var queue = [Chord]()
  private var task: Task<Void, Never>?
  func cancel() {
    task?.cancel()
    task = nil
    queue.removeAll()
  }
  func run(_ action: Action) {
    switch action {
    case .open(let url):
      if url.pathExtension == "app" && url.isFileURL {
        NSWorkspace.shared.openApplication(at: url, configuration: .init()) { [weak self] _, e in
          if let e { DispatchQueue.main.async { self?.error(e.localizedDescription) } }
        }
      } else if !NSWorkspace.shared.open(url) {
        error("Couldn’t open \(url.lastPathComponent). Check the destination.")
      }
    case .preset(let name):
      if name == "Close window" {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
          let window = element(AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute),
          let close = element(window, kAXCloseButtonAttribute),
          AXUIElementPerformAction(close, kAXPressAction as CFString) == .success
        else {
          error("The focused window doesn’t expose an accessible close button.")
          return
        }
        return
      }
      guard let (code, flags, media) = presets[name] else { return }
      if media {
        for state in [0xa00, 0xb00] {
          NSEvent.otherEvent(
            with: .systemDefined, location: .zero, modifierFlags: .init(rawValue: UInt(state)),
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
            subtype: 8, data1: Int(code) << 16 | state, data2: -1)?.cgEvent?.post(
              tap: .cghidEventTap)
        }
      } else {
        send(code, flags)
      }
    case .keys(let keys):
      guard queue.count + keys.count <= 64 else {
        error("Too many shortcuts queued.")
        return
      }
      queue += keys
      guard task == nil else { return }
      task = Task {
        while !Task.isCancelled && !queue.isEmpty {
          let key = queue.removeFirst()
          send(key.code, CGEventFlags(rawValue: key.flags))
          do { try await Task.sleep(nanoseconds: 100_000_000) } catch { return }
        }
        if !Task.isCancelled { task = nil }
      }
    default: break
    }
  }
  private func element(_ parent: AXUIElement, _ key: String) -> AXUIElement? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(parent, key as CFString, &result) == .success, let result,
      CFGetTypeID(result) == AXUIElementGetTypeID()
    else { return nil }
    return (result as! AXUIElement)
  }
  // Spaces is a system hotkey. Match a physical Control-arrow sequence at the HID tap.
  var postSpaceEvent: (CGEvent) -> Void = { $0.post(tap: .cghidEventTap) }
  var spaceRequested: (UInt16) -> Void = { _ in }

  private static let spaceSource = CGEventSource(stateID: .hidSystemState)
  static func spaceEvents(_ arrow: UInt16, physical: CGEventFlags) -> [CGEvent] {
    guard arrow == 123 || arrow == 124,
          let source = spaceSource else { return [] }
    let controlHeld = physical.contains(.maskControl)
    let arrowFlags: CGEventFlags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
    var steps: [(UInt16, Bool, CGEventFlags)] = [(arrow, true, arrowFlags), (arrow, false, arrowFlags)]
    if !controlHeld {
      steps.insert((59, true, physical.union(.maskControl)), at: 0)
      steps.append((59, false, physical))
    }
    return makeEvents(steps, source: source)
  }

  private static func makeEvents(_ steps: [(UInt16, Bool, CGEventFlags)], source: CGEventSource) -> [CGEvent] {
    var events: [CGEvent] = []
    for (key, down, flags) in steps {
      guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
        else { return [] }
      event.flags = flags
      events.append(event)
    }
    return events
  }

  // Prefer the clock's accessibility action, independent of the keyboard layout.
  // Menu extras moved between system processes across macOS releases.
  static func pressClock() -> Bool {
    for id in ["com.apple.MenuBarAgent", "com.apple.controlcenter", "com.apple.systemuiserver"] {
      for process in NSRunningApplication.runningApplications(withBundleIdentifier: id) {
        let app = AXUIElementCreateApplication(process.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 0.2)
        var bar: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXExtrasMenuBarAttribute as CFString, &bar) == .success,
              let bar, CFGetTypeID(bar) == AXUIElementGetTypeID() else { continue }
        var children: CFTypeRef?
        guard AXUIElementCopyAttributeValue(bar as! AXUIElement, kAXChildrenAttribute as CFString, &children) == .success,
              let items = children as? [AXUIElement] else { continue }
        for item in items {
          var identifier: CFTypeRef?
          guard AXUIElementCopyAttributeValue(item, kAXIdentifierAttribute as CFString, &identifier) == .success,
                identifier as? String == "com.apple.menuextra.clock" else { continue }
          return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
        }
      }
    }
    return false
  }

  var openNotificationCenter: () -> Bool = { Executor.pressClock() }
  var postNotificationKey: (CGEvent) -> Void = { $0.post(tap: .cghidEventTap) }

  static func notificationEvents(physical: CGEventFlags) -> [CGEvent] {
    guard let source = spaceSource else { return [] }
    let fn = CGEventFlags.maskSecondaryFn
    var keys: [(UInt16, Bool, CGEventFlags)] = [(45, true, fn), (45, false, fn)]
    if !physical.contains(fn) {
      keys.insert((63, true, physical.union(fn)), at: 0)
      keys.append((63, false, physical))
    }
    return makeEvents(keys, source: source)
  }

  func send(_ code: UInt16, _ flags: CGEventFlags) {
    if code == 45 && flags == .maskSecondaryFn {
      if openNotificationCenter() { return }
      let events = Self.notificationEvents(physical: CGEventSource.flagsState(.hidSystemState))
      guard !events.isEmpty else { error("Couldn’t open Notification Center."); return }
      for event in events { postNotificationKey(event) }
      return
    }
    if flags == .maskControl && (code == 123 || code == 124) {
      let events = Self.spaceEvents(code, physical: CGEventSource.flagsState(.hidSystemState))
      guard !events.isEmpty else { error("Couldn’t create the desktop shortcut."); return }
      spaceRequested(code)
      for event in events { postSpaceEvent(event) }
      return
    }
    if let overview = WindowOverview(code: code, flags: flags) {
      launchOverview(overview)
      return
    }
    // Scope modifiers to this pair. Never post a key-up for a physical modifier.
    let source = CGEventSource(stateID: .privateState)
    guard let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true),
      let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false)
    else {
      error("Couldn’t create keyboard events.")
      return
    }
    let physical = CGEventSource.flagsState(.hidSystemState)
    let modifiers: [(CGEventFlags, UInt16)] = [
      (.maskControl, 59), (.maskAlternate, 58), (.maskShift, 56), (.maskCommand, 55),
    ]
    var simulated = [(CGEventFlags, CGEvent, CGEvent)]()
    for (mask, key) in modifiers where flags.contains(mask) && !physical.contains(mask) {
      guard let press = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
        let release = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
      else { return }
      simulated.append((mask, press, release))
    }
    var state = physical
    for (mask, press, _) in simulated {
      state.insert(mask)
      press.flags = state
      press.post(tap: .cgSessionEventTap)
    }
    down.flags = flags
    up.flags = flags
    down.post(tap: .cgSessionEventTap)
    up.post(tap: .cgSessionEventTap)
    for (mask, _, release) in simulated.reversed() {
      state.remove(mask)
      release.flags = state
      release.post(tap: .cgSessionEventTap)
    }
  }
}
