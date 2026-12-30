import Cocoa

enum Store {
  enum Invalid: LocalizedError {
    case configuration
    var errorDescription: String? { "Invalid or unsupported SideClick configuration." }
  }
  static func read(_ data: Data) throws -> Config {
    guard data.count <= 2_000_000 else { throw Invalid.configuration }
    var c = try JSONDecoder().decode(Config.self, from: data)
    if c.version == 0 {
      c.version = 1
      c.enabled = false
    }
    if c.version == 1 {
      let removed = ["Move left", "Move right", "Move up", "Move down"]
      for (id, profile) in c.profiles {
        c.profiles[id]?.rules = profile.rules.filter { key, _ in
          !removed.contains(where: { key.hasSuffix("/" + $0) })
        }
      }
      c.version = 2
    }
    if c.version == 2 {
      for (id, profile) in c.profiles {
        for (key, action) in profile.rules where action == .preset("Next window") {
          c.profiles[id]?.rules[key] = .keys([Chord(code: 50, flags: CGEventFlags.maskCommand.rawValue, name: "⌘`")])
        }
      }
      c.version = 3
    }
    if c.version == 3 {
      for id in c.profiles.keys {
        c.profiles[id]?.rules.removeValue(forKey: "1/Single click")
      }
      c.version = 4
    }
    guard c.version == 4, c.profiles["*"] != nil, c.profiles.count <= 256, c.sides.count == 2,
      Set(c.sides).count == 2, c.sides.allSatisfy({ (3...255).contains($0) }),
      (0.2...2).contains(c.duration), (0.15...0.7).contains(c.interval)
    else { throw Invalid.configuration }
    for (id, profile) in c.profiles {
      guard !id.isEmpty, !profile.name.isEmpty, profile.name.count <= 256 else {
        throw Invalid.configuration
      }
      for (key, action) in profile.rules {
        let parts = key.components(separatedBy: "/")
        guard parts.count == 2, let b = Int(parts[0]), (1...255).contains(b),
          let t = Trigger(rawValue: parts[1]), Trigger.available(for: b).contains(t), key == "\(b)/\(t.rawValue)"
        else { throw Invalid.configuration }
        switch action {
        case .keys(let keys):
          guard (1...16).contains(keys.count), keys.allSatisfy(\.valid) else {
            throw Invalid.configuration
          }
        case .preset(let title): guard presets[title] != nil else { throw Invalid.configuration }
        case .open(let u):
          guard u.web || (u.isFileURL && (u.host ?? "").isEmpty && u.path.hasPrefix("/")) else {
            throw Invalid.configuration
          }
        default: break
        }
      }
    }
    return c
  }
}
extension Chord {
  static let special: [UInt16: String] = [
    48: "⇥", 49: "Space", 51: "⌫", 36: "↩", 123: "←", 124: "→", 125: "↓", 126: "↑", 115: "Home",
    119: "End", 116: "Page Up", 121: "Page Down", 117: "⌦",
  ]
  static let function: [UInt16] = [
    122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
  ]
  static let mods: [(NSEvent.ModifierFlags, String)] = [
    (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
  ]
  static let mask = mods.reduce(UInt(0)) { $0 | $1.0.rawValue }
  var valid: Bool {
    if code == 45 && flags == CGEventFlags.maskSecondaryFn.rawValue { return name == "Notification Center" }
    if code == 103 && flags == CGEventFlags.maskSecondaryFn.rawValue { return name == "Show Desktop" }
    return code < 128 && !(53...63).contains(code) && flags & ~UInt64(Self.mask) == 0
      && (flags != 0 || Self.function.contains(code) || Self.special[code] != nil) && !name.isEmpty
      && name.count < 64
  }
  init?(_ e: NSEvent) {
    let key = e.keyCode
    let symbol =
      Self.function.firstIndex(of: key).map { "F\($0+1)" } ?? Self.special[key] ?? e
      .charactersIgnoringModifiers?.uppercased() ?? ""
    guard !symbol.isEmpty else { return nil }
    self.init(
      code: key, flags: UInt64(e.modifierFlags.rawValue & Self.mask),
      name: Self.mods.filter { e.modifierFlags.contains($0.0) }.map { $0.1 }.joined() + symbol)
    if !valid { return nil }
  }
}
extension URL {
  var web: Bool { ["https", "http"].contains(scheme?.lowercased() ?? "") && !(host ?? "").isEmpty }
}
