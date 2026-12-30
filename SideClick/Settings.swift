import SwiftUI

let pages = ["Mouse", "Button Mappings", "Gestures", "Application Profiles", "General", "About"]
let symbols = [
  "computermouse", "rectangle.and.hand.point.up.left", "hand.draw", "square.stack.3d.up",
  "gearshape", "info.circle",
]

struct SettingsPanel: View {
  @EnvironmentObject var c: Controller
  var body: some View {
    Group {
      if !c.config.setup {
        Welcome()
      } else {
        NavigationSplitView {
          List(selection: $c.page) {
            ForEach(pages.indices, id: \.self) { i in
              Label(pages[i], systemImage: symbols[i]).tag(pages[i])
            }
          }.navigationSplitViewColumnWidth(min: 180, ideal: 194, max: 230)
            .safeAreaInset(edge: .bottom) {
              Toggle("Remapping", isOn: $c.config.enabled).toggleStyle(.switch).controlSize(.small)
                .padding()
            }
        } detail: {
          VStack(spacing: 0) {
            if !c.ready { Access().padding().background(.bar) }
            if c.detecting && c.page != "Mouse" && c.page != "Button Mappings" {
              HStack {
                Text(c.diagnostic)
                Spacer()
                Button("Stop Detecting") { c.detecting = false }
              }.padding()
            }
            if c.page == "Mouse" || c.page == "Button Mappings" {
              HStack {
                ProfileMenu()
                Spacer()
                Button(c.detecting ? "Stop Detecting" : "Detect Buttons") { c.detecting.toggle() }
                  .disabled(!c.ready)
              }
              .padding(.horizontal, 22).padding(.vertical, 14)
              Divider()
              if c.page == "Mouse" { MousePanel() } else { AllMappings() }
            } else {
              Preferences()
            }
          }
          .navigationTitle(c.page)
        }
      }
    }.frame(minWidth: 800, minHeight: 520)
      .onAppear { c.showing = true }
      .onDisappear {
        c.showing = false
        c.detecting = false
      }
      .alert(
        "SideClick",
        isPresented: Binding(get: { !c.message.isEmpty }, set: { if !$0 { c.message = "" } })
      ) {
        Button("OK") { c.message = "" }
      } message: {
        Text(c.message)
      }
  }
}
struct ProfileMenu: View {
  @EnvironmentObject var c: Controller
  var body: some View {
    Picker("Profile", selection: $c.editing) {
      ForEach(c.config.profiles.keys.sorted(), id: \.self) { id in
        Text(c.config.profiles[id]?.name ?? id).tag(id)
      }
    }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: 300)
  }
}
struct MousePanel: View {
  @EnvironmentObject var c: Controller
  var body: some View {
    ScrollView {
      HStack(alignment: .center, spacing: 26) {
        VStack(spacing: 16) {
          Mouse()
          Text(c.detecting ? c.diagnostic : c.device).font(.callout).foregroundStyle(.secondary)
            .lineLimit(2).frame(width: 236)
        }
        VStack(alignment: .leading, spacing: 12) {
          Picker("Button", selection: $c.selected) {
            ForEach(c.buttons, id: \.self) { b in Text(label(b)).tag(b) }
          }.labelsHidden().controlSize(.large)
          if c.selected == 0 {
            Text("Primary click always stays available.").foregroundStyle(.secondary)
          } else {
            ForEach(Trigger.available(for: c.selected), id: \.self) { t in
              Mapping(button: c.selected, trigger: t)
            }
            Divider()
            Button("Restore Button") { c.restore(c.selected) }.controlSize(.small)
            Text(c.selected == 1
              ? "Right-click always opens the app’s context menu when available. Other gestures also run alongside it."
              : "Any assignment takes over the entire button. Unassigned interactions do nothing.")
              .font(.caption).foregroundStyle(.secondary)
          }
        }.frame(maxWidth: 420)
      }.padding(22).frame(maxWidth: .infinity)
    }
  }
}
struct AllMappings: View {
  @EnvironmentObject var c: Controller
  var body: some View {
    Form {
      if c.detecting { Text(c.diagnostic) }
      ForEach(c.buttons.filter { $0 > 0 }, id: \.self) { b in
        Section(label(b)) {
          if b == 1 {
            Label("Native context menu", systemImage: "lock").foregroundStyle(.secondary)
          }
          ForEach(
            Trigger.available(for: b).filter { $0 == .click || c.config.rules(c.editing, b)[$0] != nil },
            id: \.self
          ) { Mapping(button: b, trigger: $0) }
          Button("Edit interactions…") {
            c.selected = b
            c.page = "Mouse"
          }.buttonStyle(.link)
        }
      }
    }.formStyle(.grouped)
  }
}
struct Preferences: View {
  @EnvironmentObject var c: Controller
  @LocalState var confirmation = ""
  var body: some View {
    Form {
      switch c.page {
      case "Gestures":
        Section("Timing") {
          slider("Long press", $c.config.duration, 0.2...2, "s")
          slider("Double click", $c.config.interval, 0.15...0.7, "s")
          Text(
            "Long press fires at the threshold. Click and hold fires on release after the same threshold. If both are set, long press wins. A second press inside the double-click interval replaces the first click."
          ).foregroundStyle(.secondary)
        }
      case "Application Profiles":
        Section {
          ProfileMenu()
          Text(
            c.editing == "*"
              ? "Global mappings apply unless an application overrides them." : c.editing
          ).foregroundStyle(.secondary)
          HStack {
            Button("Add Application…") { c.profile(copy: false) }
            Button("Duplicate To…") { c.profile(copy: true) }
            Button("Edit Mappings") { c.page = "Button Mappings" }
          }
          HStack {
            Button("Reset Profile") { confirmation = "Reset Profile" }
            Button("Delete Profile", role: .destructive) { confirmation = "Delete Profile" }
              .disabled(c.editing == "*")
          }
        }
        Section("Configuration") {
          HStack {
            Button("Import JSON…") { confirmation = "Replace Profiles and Timing" }
            Button("Export JSON…") { c.transfer(importing: false) }
          }
          Text(
            "Import only trusted files. Actions can open applications and files or send shortcuts."
          ).foregroundStyle(.secondary)
        }
      case "General":
        Section {
          Toggle("Launch at login", isOn: Binding(get: { c.launch }, set: c.login))
          Toggle("Show in Dock while Settings is open", isOn: $c.config.dock)
          Toggle("Enable remapping", isOn: $c.config.enabled)
          Text("Emergency pause · Hold ⌃⌥⇧⌘ and click. Primary click always works.")
            .foregroundStyle(.secondary)
        }
        Section("Diagnostics") {
          Access()
          Text(c.device)
          if !c.spaceDiagnostic.isEmpty {
            LabeledContent("Spaces") { Text(c.spaceDiagnostic).fixedSize(horizontal: false, vertical: true) }
          }
          Toggle("Detect buttons", isOn: $c.detecting)
          Text(c.diagnostic).monospacedDigit()
          Text(
            "Detection pauses mappings. Keyboard-only buttons won’t appear. Mouse mappings apply across devices."
          ).foregroundStyle(.secondary)
          Button("Identify Thumb Buttons Again") {
            c.detecting = false
            c.found = []
            c.config.setup = false
            c.step = 2
          }
        }
        Button("Reset Settings…", role: .destructive) { confirmation = "Reset Settings" }
      default:
        Section {
          HStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 80, height: 80)
            VStack(alignment: .leading) {
              Text("SideClick").font(.title2.bold())
              Text("Version 1.0 · Build 3").foregroundStyle(.secondary)
            }
          }
          Text(
            "Customize mouse buttons across your Mac. Settings stay on this Mac. SideClick records shortcuts only when you ask it to."
          )
        }
        Section("Using SideClick") {
          Text(
            "Choose Detect Buttons, then press a mouse button. Stop detection to try its action. Closing this window keeps SideClick running in the menu bar."
          )
          Text(
            "System shortcuts may differ by layout or app. Check System Settings → Keyboard → Keyboard Shortcuts."
          )
        }
      }
    }.formStyle(.grouped)
      .confirmationDialog(
        confirmation + "?",
        isPresented: Binding(get: { !confirmation.isEmpty }, set: { if !$0 { confirmation = "" } })
      ) {
        Button(confirmation, role: .destructive) {
          switch confirmation {
          case "Reset Profile": c.config.profiles[c.editing]?.rules = [:]
          case "Delete Profile":
            let id = c.editing
            c.editing = "*"
            if id != "*" { c.config.profiles[id] = nil }
          case "Reset Settings": c.reset()
          default: c.transfer(importing: true)
          }
        }
      }
  }
  func slider(
    _ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, _ unit: String
  ) -> some View {
    HStack {
      Slider(value: value, in: range, step: 0.01) {
        Text(title).frame(width: 105, alignment: .leading)
      }
      Text(String(format: "%.2f %@", value.wrappedValue, unit)).monospacedDigit().frame(
        width: 84, alignment: .trailing)
    }
  }
}
