import Cocoa
import ServiceManagement
import UniformTypeIdentifiers

extension Store {
  static func load() -> Config {
    guard let data = UserDefaults.standard.data(forKey: "settings") else { return Config() }
    do {
      let config = try read(data)
      #if !TESTING
      if let saved = try? JSONDecoder().decode(Config.self, from: data), saved.version != config.version {
        UserDefaults.standard.set(data, forKey: "preMigrationBackup")
        UserDefaults.standard.set(try JSONEncoder().encode(config), forKey: "settings")
      }
      #endif
      return config
    } catch {
      UserDefaults.standard.set(data, forKey: "unreadableBackup")
      return Config()
    }
  }
}
extension Controller {
  func profile(copy: Bool) {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.application]
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    guard panel.runModal() == .OK, let u = panel.url, let id = Bundle(url: u)?.bundleIdentifier
    else { return }
    guard config.profiles[id] == nil else {
      editing = id
      message = "This application already has a profile."
      return
    }
    guard config.profiles.count < 256 else {
      message = "Profile limit reached."
      return
    }
    config.profiles[id] = Profile(
      name: u.deletingPathExtension().lastPathComponent,
      rules: copy ? config.profiles[editing]?.rules ?? [:] : [:])
    editing = id
  }
  func transfer(importing: Bool) {
    do {
      if importing {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.json]
        guard p.runModal() == .OK, let u = p.url else { return }
        var next = try Store.read(Data(contentsOf: u))
        next.enabled = false
        next.setup = config.setup
        next.dock = config.dock
        editing = "*"
        selected = next.sides[0]
        config = next
        message = "Imported with remapping paused. Review all actions before enabling."
      } else {
        let p = NSSavePanel()
        p.allowedContentTypes = [.json]
        p.nameFieldStringValue = "SideClick.json"
        guard p.runModal() == .OK, let u = p.url else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(config).write(to: u, options: .atomic)
      }
    } catch { message = error.localizedDescription }
  }
  func login(_ value: Bool) {
    do {
      if value {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      if SMAppService.mainApp.status == .requiresApproval {
        SMAppService.openSystemSettingsLoginItems()
      }
    } catch { message = error.localizedDescription }
    launch = SMAppService.mainApp.status == .enabled
  }
}
