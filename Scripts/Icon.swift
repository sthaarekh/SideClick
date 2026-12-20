import AppKit

func rgb(_ hex: Int) -> NSColor {
  NSColor(
    srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: 1)
}
func box(
  _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ top: Int, _ base: Int
) {
  let path = NSBezierPath(
    roundedRect: .init(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
  NSGradient(starting: rgb(top), ending: rgb(base))!.draw(in: path, angle: -90)
}
let folder = URL(fileURLWithPath: "build/SideClick.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for pt in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let pixels = pt * scale
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    let k = CGFloat(pixels) / 1024
    context.cgContext.scaleBy(x: k, y: k)
    context.cgContext.setShadow(
      offset: .init(width: 0, height: -12 * k), blur: 18 * k,
      color: NSColor.black.withAlphaComponent(0.28).cgColor)
    box(100, 100, 824, 824, 186, 0x245578, 0x0c2038)
    context.cgContext.translateBy(x: 518, y: 515)
    context.cgContext.rotate(by: -0.25)
    box(-187, -300, 390, 592, 191, 0xe2e8f3, 0x8297ae)
    context.cgContext.setShadow(offset: .zero, blur: 0, color: nil)
    box(-187, -280, 390, 575, 193, 0xffffff, 0xc8d7e9)
    box(0, 90, 15, 205, 5, 0x385167, 0x263d56)
    box(-23, 73, 61, 130, 30, 0x193750, 0x53687c)
    box(-10, 92, 35, 94, 17, 0x607b96, 0x17283e)
    for y in [-53, 75] {
      box(-243, CGFloat(y) - 5, 73, 120, 35, 0x0c283f, 0x152c44)
      box(-237, CGFloat(y) + 2, 58, 108, 28, 0x80fff4, 0x09b7c5)
    }
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 2 ? "@2x" : ""
    try rep.representation(using: .png, properties: [:])!.write(
      to: folder.appendingPathComponent("icon_\(pt)x\(pt)\(suffix).png"))
  }
}

func chunk(_ type: String, _ payload: Data) -> Data {
  var length = UInt32(payload.count + 8).bigEndian
  return Data(type.utf8) + Data(bytes: &length, count: 4) + payload
}
var chunks = Data()
for (pt, low, high) in [
  (16, "icp4", "ic11"), (32, "icp5", "ic12"), (128, "ic07", "ic13"), (256, "ic08", "ic14"),
  (512, "ic09", "ic10"),
] {
  for (suffix, type) in [("", low), ("@2x", high)] {
    let file = folder.appendingPathComponent("icon_\(pt)x\(pt)\(suffix).png")
    chunks += chunk(type, try Data(contentsOf: file))
  }
}
let output = URL(fileURLWithPath: "SideClick/SideClick.icns")
try chunk("icns", chunks).write(to: output)
let icon = NSImage(contentsOf: output)!
print(icon.representations.map(\.pixelsWide))
