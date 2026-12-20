import SwiftUI
import UniformTypeIdentifiers

struct Recorder: NSViewRepresentable {
  let finish: (Chord?) -> Void
  class Capture: NSTextField {
    var finish: ((Chord?) -> Void)?
    override func becomeFirstResponder() -> Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
      guard window?.firstResponder === self else { return false }
      keyDown(with: event)
      return true
    }
    override func keyDown(with event: NSEvent) {
      if event.isARepeat { return }
      if event.keyCode == 53 {
        finish?(nil)
      } else if let key = Chord(event) {
        finish?(key)
      } else {
        stringValue = "Add a modifier or press Esc"
        NSSound.beep()
      }
    }
    override func resignFirstResponder() -> Bool {
      let done = finish
      finish = nil
      DispatchQueue.main.async { done?(nil) }
      return true
    }
  }
  func makeNSView(context: Context) -> Capture {
    let field = Capture(frame: .zero)
    field.isEditable = false
    field.isBordered = false
    field.drawsBackground = false
    field.stringValue = "Press keys · Esc cancels"
    field.textColor = .controlAccentColor
    field.finish = { [weak field] key in
      field?.finish = nil
      finish(key)
    }
    DispatchQueue.main.async { field.window?.makeFirstResponder(field) }
    return field
  }
  func updateNSView(_ nsView: Capture, context: Context) {}
}
struct ActionPicker: View {
  @Environment(\.dismiss) var dismiss
  let current: Action?
  let inherit: Bool
  let save: (Action?) -> Void
  @LocalState<String> var search = ""
  @LocalState<String> var url = ""
  @LocalState<Bool> var recording = false
  @LocalState<[Chord]> var keys: [Chord] = []
  func choose(_ a: Action?) {
    save(a)
    dismiss()
  }
  func matches(_ s: String) -> Bool { search.isEmpty || s.localizedCaseInsensitiveContains(search) }
  func file(_ kind: String) {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = kind == "Folder"
    panel.canChooseFiles = kind != "Folder"
    if kind == "Application" {
      panel.allowedContentTypes = [.application]
      panel.directoryURL = URL(fileURLWithPath: "/Applications")
    }
    if panel.runModal() == .OK, let u = panel.url { choose(.open(u)) }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      TextField("Find an action", text: $search).textFieldStyle(.roundedBorder)
      ScrollView {
        VStack(alignment: .leading, spacing: 7) {
          let system = WindowShortcut.all.filter {
            matches($0.title) || matches($0.id) || matches("System Shortcuts") || matches("Windows")
          }
          if !system.isEmpty {
            Text("System Shortcuts").font(.headline)
            ForEach(system) { shortcut in
              Button {
                choose(.preset(shortcut.id))
              } label: {
                HStack(spacing: 10) {
                  Image(systemName: shortcut.symbol).frame(width: 20).foregroundStyle(Color.accentColor)
                  Text(shortcut.title)
                  Spacer()
                  if current?.title == shortcut.title { Image(systemName: "checkmark") }
                }.frame(height: 24).contentShape(Rectangle())
              }.buttonStyle(.plain)
            }
            Divider()
          }
          let spaces = SpaceDirection.allCases.filter {
            matches($0.title) || matches($0.rawValue) || matches("Swipe Between Pages") ||
              matches("Switch Spaces") || matches("Full-screen apps") || matches("Windows")
          }
          if !spaces.isEmpty {
            Text("Swipe Between Pages").font(.headline)
            HStack {
              ForEach(spaces, id: \.rawValue) { space in
                Button { choose(space.action) } label: {
                  Label(space.title, systemImage: space == .left ? "arrow.left" : "arrow.right")
                    .frame(maxWidth: .infinity)
                }.controlSize(.small)
              }
            }
            Text("Move between adjacent desktops and full-screen apps.")
              .font(.caption).foregroundStyle(.secondary)
            Divider()
          }
          let directions = ["Back", "Forward"].filter {
            matches($0) || matches("Browser History") || matches("Navigation")
          }
          if !directions.isEmpty {
            Text("Browser History").font(.headline)
            HStack {
              ForEach(directions, id: \.self) { direction in
                Button { choose(.preset(direction)) } label: {
                  Label(direction, systemImage: direction == "Back" ? "arrow.left" : "arrow.right")
                    .frame(maxWidth: .infinity)
                }
                .help("Go " + direction.lowercased() + " one page in apps with navigation history.")
              }
            }
            Divider()
          }
          if search.isEmpty {
            if inherit { Button("Use global mapping") { choose(nil) } }
            Button("Original · no custom action") { choose(.native) }
            Button("Disable button") { choose(.disabled) }
            Divider()
            Text("Shortcut or sequence").font(.headline)
            if !keys.isEmpty {
              Text(keys.map(\.displayName).joined(separator: " → ")).textSelection(.enabled)
              HStack {
                Button("Clear") {
                  keys = []
                  recording = false
                }
                Button("Save") { choose(.keys(keys)) }.buttonStyle(.borderedProminent)
              }
            }
            if recording {
              Recorder { key in
                if let key { keys.append(key) }
                recording = false
              }.frame(height: 24)
            } else {
              Button(keys.isEmpty ? "Record Shortcut" : "Add Shortcut") { recording = true }
                .disabled(keys.count >= 16)
            }
            if keys.count < 16 {
              Menu("Add System Shortcut to Sequence") {
                ForEach(WindowShortcut.all) { shortcut in
                  Button(shortcut.title) { keys.append(shortcut.chord) }
                }
              }
            }
            Divider()
          }
          ForEach(["Application", "File", "Folder"], id: \.self) { kind in
            if matches("Open " + kind) { Button("Open \(kind)…") { file(kind) } }
          }
          if matches("Open URL") {
            HStack {
              TextField("https://example.com", text: $url).textFieldStyle(.roundedBorder)
              Button("Set") { if let u = URL(string: url) { choose(.open(u)) } }.disabled(
                URL(string: url)?.web != true)
            }
          }
          ForEach(groups.indices, id: \.self) { i in
            let items = groups[i].1.filter { item in
              SpaceDirection(rawValue: item.0) == nil && !["Back", "Forward"].contains(item.0) && !WindowShortcut.all.contains { $0.id == item.0 } && (matches(item.0) || matches(groups[i].0))
            }
            if !items.isEmpty {
              Divider()
              Text(groups[i].0).font(.headline)
              ForEach(items, id: \.0) { item in
                Button {
                  choose(.preset(item.0))
                } label: {
                  Text(item.0).frame(maxWidth: .infinity, alignment: .leading).contentShape(
                    Rectangle())
                }.buttonStyle(.link)
              }
            }
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
      }
      Text(
        "Presets use US key positions and default shortcuts. Support varies by app, macOS settings and media device."
      ).font(.caption).foregroundStyle(.secondary)
    }.padding().frame(width: 316, height: 454).onAppear {
      if case .keys(let k) = current { keys = k }
      if case .open(let u) = current, u.web { url = u.absoluteString }
    }
  }
}
