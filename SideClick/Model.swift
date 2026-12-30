import AppKit

enum Trigger: String, CaseIterable, Codable {
  case click = "Single click"
  case double = "Double click"
  case long = "Long press"
  case hold = "Click and hold"

  static func available(for button: Int) -> [Trigger] {
    switch button {
    case 0: return []
    case 1: return [.double, .long, .hold]
    default: return allCases
    }
  }
}
// Keep preset identifiers stable across saved configurations.
struct WindowShortcut: Identifiable {
  let id: String
  let title: String
  let symbol: String

  static let all = [
    WindowShortcut(id: "Mission Control", title: "Mission Control", symbol: "rectangle.3.group"),
    WindowShortcut(id: "Application windows", title: "Application Windows", symbol: "macwindow.on.rectangle"),
    WindowShortcut(id: "Notification Center", title: "Notification Center", symbol: "bell"),
    WindowShortcut(id: "Show desktop", title: "Show Desktop", symbol: "desktopcomputer"),
    WindowShortcut(id: "Previous application", title: "Previous Application", symbol: "square.stack")
  ]

  var chord: Chord {
    let (code, flags, _) = presets[id]!
    return Chord(code: code, flags: flags.rawValue, name: title)
  }
}

struct Chord: Codable, Equatable {
  var displayName: String {
    WindowShortcut.all.first { $0.chord.code == code && $0.chord.flags == flags }?.title ?? name
  }
  var code: UInt16
  var flags: UInt64
  var name: String
}
enum Action: Codable, Equatable {
  case native, disabled
  case preset(String)
  case open(URL)
  case keys([Chord])
  var title: String {
    switch self {
    case .native: return "Original"
    case .disabled: return "Disabled"
    case .preset(let s): return WindowShortcut.all.first { $0.id == s }?.title ?? s
    case .open(let u):
      return u.isFileURL ? u.deletingPathExtension().lastPathComponent : u.absoluteString
    case .keys(let k): return k.map(\.displayName).joined(separator: " → ")
    }
  }
}
typealias Rules = [String: Action]
struct Profile: Codable {
  var name: String
  var rules: Rules = [:]
}
struct Config: Codable {
  var version = 4
  var enabled = true
  var setup = false
  var dock = true
  var sides = [3, 4]
  var profiles = ["*": Profile(name: "All Applications")]
  var duration = 0.55, interval = 0.28
  func rules(_ id: String, _ b: Int) -> [Trigger: Action] {
    guard b > 0 else { return [:] }
    var result = [Trigger: Action]()
    for t in Trigger.available(for: b) {
      let key = "\(b)/\(t.rawValue)"
      if let a = profiles[id]?.rules[key] ?? profiles["*"]?.rules[key], a != .native {
        result[t] = a
      }
    }
    return result
  }
}
func label(_ b: Int) -> String {
  ["Primary click", "Secondary click", "Middle click"].indices.contains(b)
    ? ["Primary click", "Secondary click", "Middle click"][b] : "Button \(b+1)"
}
