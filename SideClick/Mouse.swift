import SwiftUI

struct Shell: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.move(to: .init(x: 114, y: 5))
    p.addCurve(
      to: .init(x: 211, y: 110), control1: .init(x: 180, y: 5), control2: .init(x: 206, y: 40))
    p.addCurve(
      to: .init(x: 114, y: 341), control1: .init(x: 218, y: 245), control2: .init(x: 235, y: 341))
    p.addCurve(
      to: .init(x: 17, y: 110), control1: .init(x: -7, y: 341), control2: .init(x: 10, y: 245))
    p.addCurve(to: .init(x: 114, y: 5), control1: .init(x: 22, y: 40), control2: .init(x: 48, y: 5))
    return p
  }
}
struct Mouse: View {
  @EnvironmentObject var c: Controller
  @Environment(\.colorScheme) var mode
  @LocalState<Int?> var hover: Int?
  var dark: Bool { mode == .dark }
  func key<S: Shape>(
    _ shape: S, _ b: Int, _ width: CGFloat, _ height: CGFloat, _ x: CGFloat, _ y: CGFloat
  ) -> some View {
    let selected = c.selected == b
    let pressed = c.pressed.contains(b)
    return Button {
      c.selected = b
    } label: {
      shape.fill(
        pressed
          ? Color.accentColor
          : selected
            ? Color.accentColor.opacity(0.33)
            : hover == b ? Color.accentColor.opacity(0.16) : Color.white.opacity(0.001)
      )
      .overlay(
        shape.stroke(
          selected || pressed ? Color.accentColor : Color.black.opacity(0.28),
          lineWidth: selected ? 2 : 1)
      )
      .contentShape(shape)
    }.buttonStyle(.plain).frame(width: width, height: height).position(x: x, y: y)
      .onHover { if $0 { hover = b } else if hover == b { hover = nil } }
      .accessibilityLabel(label(b)).accessibilityAddTraits(selected ? .isSelected : [])
  }
  var body: some View {
    ZStack {
      Shell().fill(.black.opacity(0.7)).offset(y: 5).shadow(
        color: .black.opacity(0.22), radius: 12, y: 10)
      ZStack {
        LinearGradient(
          colors: (dark ? [0.14, 0.31, 0.26, 0.18, 0.09] : [0.68, 0.94, 0.99, 0.92, 0.69]).map {
            Color(white: $0)
          }, startPoint: .leading, endPoint: .trailing)
        RadialGradient(
          colors: [.white.opacity(0.12), .black.opacity(0.12)], center: .init(x: 0.42, y: 0.37),
          startRadius: 45, endRadius: 210)
        key(RoundedRectangle(cornerRadius: 14), 0, 111, 161, 57, 69)
        key(RoundedRectangle(cornerRadius: 14), 1, 111, 161, 171, 69)
      }.clipShape(Shell())
      Shell().stroke(.white.opacity(0.35), lineWidth: 1).allowsHitTesting(false)
      Capsule().fill(.black.opacity(0.85)).frame(width: 29, height: 80).position(x: 114, y: 85)
      Capsule().fill(
        LinearGradient(colors: [.gray, .black, .gray], startPoint: .leading, endPoint: .trailing)
      ).frame(width: 19, height: 60).overlay {
        VStack(spacing: 3) {
          ForEach(0..<13) { _ in Rectangle().fill(.white.opacity(0.36)).frame(width: 15, height: 1)
          }
        }
      }.position(x: 114, y: 85)
      key(Capsule(), 2, 26, 73, 114, 85)
      ForEach(0..<2) { i in
        let y = CGFloat(130 + i * 58)
        Capsule().fill(Color(white: 0.2)).frame(width: 18, height: 55).position(x: 14, y: y)
        key(Capsule(), c.config.sides[1 - i], 18, 54, 14, y)
      }
    }.frame(width: 228, height: 350)
  }
}
struct Mapping: View {
  @EnvironmentObject var c: Controller
  let button: Int
  let trigger: Trigger
  @LocalState<Bool> var picking = false
  var body: some View {
    let key = "\(button)/\(trigger.rawValue)"
    let local = c.config.profiles[c.editing]?.rules[key]
    let inherited = c.editing != "*" && local == nil
    let action = local ?? c.config.profiles["*"]?.rules[key]
    HStack {
      Text(trigger.rawValue)
      Spacer()
      Button {
        picking = true
      } label: {
        HStack(spacing: 4) {
          if inherited { Image(systemName: "globe") }
          Text(
            action?.mappingTitle
              ?? (trigger == .click && c.config.rules(c.editing, button).isEmpty
                ? "Original" : "None")
          ).lineLimit(1).truncationMode(.middle)
          Image(systemName: "chevron.up.chevron.down").font(.caption2)
        }
      }.accessibilityLabel(trigger.rawValue + ", " + (action?.mappingTitle ?? "Unassigned")).help(
        (inherited ? "Global · " : "") + (action?.mappingTitle ?? "Unassigned")
      )
      .popover(isPresented: $picking) {
        ActionPicker(current: action, inherit: c.editing != "*") {
          c.config.profiles[c.editing]?.rules[key] = $0
        }
      }
    }
  }
}
typealias LocalState<Value> = SwiftUI.State<Value>
