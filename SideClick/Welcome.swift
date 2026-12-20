import SwiftUI

struct Access: View {
  @EnvironmentObject var c: Controller
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(c.access.rawValue, systemImage: c.ready ? "checkmark.circle.fill" : "lock")
      if c.access == .denied {
        Text("Drag SideClick Mouse from Finder into Accessibility and enable it. A grant for the main SideClick app won’t cover the helper.")
          .font(.callout).foregroundStyle(.secondary)
      } else if c.access == .unavailable {
        Text("Quit other mouse utilities and try again, or restart SideClick.")
          .font(.callout).foregroundStyle(.secondary)
      }
      HStack {
        if c.access == .denied {
          Button("Open Settings…", action: c.permission)
          Button("Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([c.helperURL])
          }
        }
        Button("Check Again", action: c.checkAgain)
      }
    }
  }
}
struct Welcome: View {
  @EnvironmentObject var c: Controller
  var body: some View {
    HStack(spacing: 54) {
      Mouse()
      VStack(alignment: .leading, spacing: 18) {
        Text(
          [
            "Welcome to SideClick", "Allow Accessibility", "Find the thumb buttons",
            "Choose your shortcuts",
          ][c.step]
        ).font(.title.bold())
        switch c.step {
        case 0:
          Text(
            "Make your mouse feel at home on Mac. Give each thumb button a shortcut, then customize it for the apps you use."
          )
          Text("Your settings stay on this Mac. Primary click is always protected.")
            .foregroundStyle(.secondary)
          Button("Get Started") { c.step = 1 }.buttonStyle(.borderedProminent)
        case 1:
          Text(
            "SideClick Mouse needs Accessibility to intercept mapped clicks and send shortcuts. It doesn’t monitor your typing."
          )
          Text(
            "In Privacy & Security → Accessibility, enable SideClick Mouse. Return here to verify access."
          ).foregroundStyle(.secondary)
          Access()
          Button("Continue") { c.step = 2 }.disabled(!c.ready).buttonStyle(.borderedProminent)
        case 2:
          Text(
            "Press the rear thumb button, then the front one. Each press identifies a button number."
          )
          Text(c.diagnostic).foregroundStyle(.secondary)
          ForEach(0..<2) { i in
            LabeledContent(
              i == 0 ? "Rear" : "Front", value: c.found.count > i ? label(c.found[i]) : "Waiting…")
          }
          HStack {
            Button("Try Again") { c.found = [] }
            Button("Use 4 and 5") { c.found = [3, 4] }
            Button("Continue") {
              c.config.sides = c.found
              c.editing = "*"
              c.step = 3
            }.disabled(c.found.count != 2).buttonStyle(.borderedProminent)
          }
        default:
          ForEach(c.config.sides, id: \.self) { b in
            Text(label(b)).font(.headline)
            Mapping(button: b, trigger: .click)
          }
          Button("Use Back and Forward") {
            for (b, name) in zip(c.config.sides, ["Back", "Forward"]) {
              c.config.profiles["*"]?.rules["\(b)/Single click"] = .preset(name)
            }
          }
          Button("Finish Setup") {
            c.selected = c.config.sides[0]
            c.page = "Mouse"
            c.detecting = false
            c.config.setup = true
          }.buttonStyle(.borderedProminent)
        }
        if c.step > 0 { Button("Back") { c.step -= 1 }.buttonStyle(.link) }
      }.frame(width: 425)
    }.padding(32)
  }
}
