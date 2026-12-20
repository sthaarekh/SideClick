import Cocoa
import ApplicationServices

@main @MainActor final class MouseEngine: NSObject, NSApplicationDelegate {
  static func main() {
    let app = NSApplication.shared
    let engine = MouseEngine()
    app.delegate = engine
    withExtendedLifetime(engine) { app.run() }
  }
  let input = Input()
  let gestures = Gestures()
  let executor = Executor()
  var config = Config()
  var link: MouseLink!
  var observing: DispatchSourceProcess?
  var detecting = false
  var visible = false
  let host = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

  func applicationDidFinishLaunching(_ notification: Notification) {
    let args = CommandLine.arguments
    guard let marker = args.firstIndex(of: "--sideclick"), args.count > marker + 2,
          let pid = Int32(args[marker + 1]),
          let parent = NSRunningApplication(processIdentifier: pid),
          parent.bundleURL?.resolvingSymlinksInPath().path == host.resolvingSymlinksInPath().path,
          let uuid = UUID(uuidString: args[marker + 2]),
          let connection = try? MouseLink(folder: FileManager.default.temporaryDirectory.appendingPathComponent(uuid.uuidString), host: false)
    else { NSApp.terminate(nil); return }
    link = connection
    let exit = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)
    exit.setEventHandler { NSApp.terminate(nil) }
    observing = exit
    exit.resume()
    guard !parent.isTerminated else { NSApp.terminate(nil); return }
    connection.received = { [weak self] in self?.receive($0) }
    executor.spaceRequested = { [weak self] in self?.link.send(.spaceRequested($0)) }
    executor.error = { [weak self] in self?.link.send(.error($0)) }
    gestures.perform = { [weak self] in self?.executor.run($0) }
    input.reset = { [weak self] in self?.cancel() }
    input.receive = { [weak self] press, type, time in
      guard let self else { return }
      let down = type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown
      if press.emergency {
        self.config.enabled = false
        self.cancel()
        self.link.send(.paused)
      }
      if self.visible || self.detecting { self.link.send(.button(press.button, down)) }
      if !down { self.gestures.up(press.button, time) }
      else if self.config.enabled && !self.detecting { self.gestures.down(press) }
    }
    NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(sync),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    receive(.settings)
    receive(.check)
  }
  func cancel() { gestures.cancel(); executor.cancel() }
  @objc func sync() {
    let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "*"
    input.update(config, id, detecting)
  }
  func receive(_ message: EngineMessage) {
    switch message {
    case .settings:
      let defaults = UserDefaults(suiteName: "local.sideclick.SideClick")
      defaults?.synchronize()
      let data = defaults?.data(forKey: "settings") ?? Data()
      config = (try? Store.read(data)) ?? Config()
      if !config.enabled || !config.setup { cancel() }
      sync()
    case .visible(let value): visible = value
    case .detect(let value): detecting = value; cancel(); sync()
    case .request:
      _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary)
      receive(.check)
    case .check, .wake:
      let trusted = AXIsProcessTrusted()
      if !trusted { input.stop(); cancel() }
      link.send(.status(trusted: trusted, listening: trusted && input.start()))
    case .sleep: input.stop(); cancel()
    case .reset: cancel()
    case .stop: NSApp.terminate(nil)
    default: break
    }
  }
  func applicationWillTerminate(_ notification: Notification) {
    input.stop()
    cancel()
    observing?.cancel()
    NSWorkspace.shared.notificationCenter.removeObserver(self)
  }
}
