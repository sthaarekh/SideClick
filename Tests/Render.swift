import SwiftUI

@main struct Render {
  @MainActor static func main() throws {
    _ = NSApplication.shared
    let c = Controller()
    c.device = "USB Mouse"
    c.access = .active
    c.config = Config()
    for (name, w, h) in [
      ("setup", 860, 580), ("light", 860, 580), ("dark", 800, 520), ("profiles", 860, 580), ("secondary", 860, 580),
    ] {
      c.selected = name == "secondary" ? 1 : 3
      c.config.setup = name != "setup"
      c.page = name == "profiles" ? pages[3] : pages[0]
      let size = NSSize(width: w, height: h)
      let view = NSHostingView(
        rootView: SettingsPanel().environmentObject(c).background(
          Color(nsColor: .windowBackgroundColor)
        ).frame(width: CGFloat(w), height: CGFloat(h)))
      let window = NSWindow(
        contentRect: .init(origin: .zero, size: size), styleMask: [.titled, .resizable, .closable],
        backing: .buffered, defer: false)
      window.appearance = NSAppearance(named: name == "dark" ? .darkAqua : .aqua)
      window.contentView = view
      window.layoutIfNeeded()
      RunLoop.current.run(until: Date().addingTimeInterval(0.15))
      let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
      view.cacheDisplay(in: view.bounds, to: rep)
      try rep.representation(using: .png, properties: [:])!.write(
        to: URL(fileURLWithPath: "build/" + name + ".png"))
    }
  }
}
