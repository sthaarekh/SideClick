import AppKit

// Finder draws both draggable icons and their labels over the empty track.
let width = 584, height = 300
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let app = CommandLine.arguments[2]
func color(_ hex: Int) -> NSColor {
  NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
          blue: CGFloat(hex & 255) / 255, alpha: 1)
}
func text(_ value: String, x: CGFloat, top: CGFloat, size: CGFloat, weight: NSFont.Weight, ink: Int) {
  let attrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color(ink)]
  let box = value.size(withAttributes: attrs)
  value.draw(at: NSPoint(x: (x - box.width / 2).rounded(), y: CGFloat(height) - top - box.height),
             withAttributes: attrs)
}

for pass in (CommandLine.arguments.contains("--preview") ? [1, 2, 3] : [1, 2]) {
  let scale = min(pass, 2)
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width * scale,
    pixelsHigh: height * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
    isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  let context = NSGraphicsContext(bitmapImageRep: rep)!
  NSGraphicsContext.current = context
  context.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
  color(0xf5f8fc).setFill()
  NSRect(x: 0, y: 0, width: width, height: height).fill()
  text("Install SideClick", x: 292, top: 30, size: 25, weight: .semibold, ink: 0x142d45)
  text("Drag SideClick to the Applications folder.", x: 292, top: 67,
       size: 15, weight: .regular, ink: 0x42566b)

  let track = NSBezierPath(roundedRect: NSRect(x: 61, y: 67, width: 462, height: 126),
                           xRadius: 63, yRadius: 63)
  NSGradient(starting: color(0xddeaf7), ending: color(0xe6f1fb))!.draw(in: track, angle: -90)
  color(0xd3e3f2).setStroke()
  track.stroke()
  for x in [124, 460] {
    let well = NSBezierPath(ovalIn: NSRect(x: x - 55, y: 75, width: 110, height: 110))
    color(0xf9fcff).setFill()
    well.fill()
  }
  for (i, ink) in [0x9bbfdc, 0x5899c8, 0x126da9].enumerated() {
    let x = 264 + 22 * i
    let mark = NSBezierPath()
    mark.move(to: NSPoint(x: x, y: 144))
    mark.line(to: NSPoint(x: x + 14, y: 130))
    mark.line(to: NSPoint(x: x, y: 116))
    mark.lineWidth = 6
    mark.lineCapStyle = .round
    mark.lineJoinStyle = .round
    color(ink).setStroke()
    mark.stroke()
  }
  let filename = scale == 1 ? "Slide.png" : "Slide@2x.png"
  if pass != 3 { try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(filename)) }
  if pass == 3 {
    for (x, path, name) in [(124, app, "SideClick"), (460, "/Applications", "Applications")] {
      let icon = path == app ? NSImage(contentsOfFile: "SideClick/SideClick.icns")! : NSWorkspace.shared.icon(forFile: path)
      icon.draw(in: NSRect(x: x - 48, y: 82, width: 96, height: 96))
      text(name, x: CGFloat(x), top: 237, size: 14, weight: .medium, ink: 0x152a40)
    }
    try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("Preview.png"))
  }
  NSGraphicsContext.restoreGraphicsState()
}
