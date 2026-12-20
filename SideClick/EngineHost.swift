import Cocoa

extension Controller {
  var helperURL: URL {
    Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/SideClick Mouse.app")
  }

  func startEngine() {
    guard link == nil else { return }
    let id = UUID().uuidString
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(id)
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
        attributes: [.posixPermissions: 0o700])
      let connection = try MouseLink(folder: folder, host: true)
      link = connection
      connection.received = { [weak self] message in self?.handleEngine(message) }
      let launch = NSWorkspace.OpenConfiguration()
      launch.activates = false
      launch.createsNewApplicationInstance = true
      launch.arguments = ["--sideclick", String(getpid()), id]
      NSWorkspace.shared.openApplication(at: helperURL, configuration: launch) { [weak self] app, error in
        DispatchQueue.main.async {
          guard let self else { return }
          guard let app, !app.isTerminated else {
            self.engineFailed(error?.localizedDescription ?? "SideClick Mouse stopped during startup.")
            return
          }
          let observer = DispatchSource.makeProcessSource(identifier: app.processIdentifier,
            eventMask: .exit, queue: .main)
          observer.setEventHandler { [weak self] in
            self?.engineFailed("SideClick Mouse stopped. Click Check Again to restart it.")
          }
          self.engineMonitor = observer
          observer.resume()
          connection.send(.visible(self.showing))
          connection.send(.detect(self.detecting))
          connection.send(.check)
        }
      }
    } catch { engineFailed(error.localizedDescription) }
  }

  func engineFailed(_ reason: String) {
    stopEngine()
    access = .offline
    message = reason
  }

  func stopEngine() {
    engineMonitor?.cancel()
    engineMonitor = nil
    link?.closeHost()
    link = nil
  }

  func handleEngine(_ message: EngineMessage) {
    switch message {
    case .status(let trusted, let listening):
      let next = AccessState.check(trusted: trusted, start: { listening })
      if access != next { access = next }
      if !ready { pressed.removeAll() }
    case .button(let b, let down):
      if down {
        if showing { pressed.insert(b) }
        if !seen.contains(b) { seen.insert(b) }
      } else { pressed.remove(b) }
      if detecting || (!config.setup && step == 2) {
        if down && b > 0 { selected = b }
        if down && !config.setup && b >= 3 && !found.contains(b) && found.count < 2 { found.append(b) }
        diagnostic = (down ? "Down" : "Up") + " · " + label(b) + " · CG " + String(b)
      }
    case .spaceRequested(let key):
      let id = UUID()
      let direction = key == 123 ? "Previous Space" : "Next Space"
      pendingSpace = id
      spaceDiagnostic = direction + " requested…"
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
        guard let self, self.pendingSpace == id else { return }
        self.pendingSpace = nil
        self.spaceDiagnostic = direction + " sent. No Space change detected. Check for an adjacent desktop and the Mission Control shortcuts."
      }
    case .paused: config.enabled = false
    case .error(let text): self.message = text
    default: break
    }
  }
}
