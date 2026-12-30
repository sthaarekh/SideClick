import AppKit

@main struct Checks {
  @MainActor static func main() async throws {
    var count = 0
    func check(_ value: Bool, _ description: String) {
      precondition(value, description)
      count += 1
    }
    for shortcut in WindowShortcut.all {
      check(shortcut.chord.valid, "valid system shortcut")
      check(Action.preset(shortcut.id).title == shortcut.title, "named preset")
    }
    check(Action.keys([Chord(code: 126, flags: CGEventFlags.maskControl.rawValue, name: "⌃↑")]).title == "Mission Control", "legacy shortcut label")
    typealias Access = Controller.AccessState
    check(Access.check(trusted: false) { fatalError("Unauthorized tap") } == .denied, "no tap without trust")
    check(Access.check(trusted: true) { false } == .unavailable, "listener failure")
    check(Access.check(trusted: true) { true } == .active, "permission granted")
    let executor = Executor()
    var clockPressCount = 0
    var fallback: [CGEvent] = []
    executor.openNotificationCenter = { clockPressCount += 1; return true }
    executor.postNotificationKey = { fallback.append($0) }
    executor.run(.preset("Notification Center"))
    check(clockPressCount == 1 && fallback.isEmpty, "clock first, no double toggle")
    executor.openNotificationCenter = { false }
    executor.run(.preset("Notification Center"))
    let nEvents = fallback.filter { $0.getIntegerValueField(.keyboardEventKeycode) == 45 }
    check(nEvents.map(\.type) == [.keyDown, .keyUp], "paired notification keys")
    check(nEvents.allSatisfy { $0.flags == .maskSecondaryFn }, "Fn-N fallback")
    check(Executor.notificationEvents(physical: .maskSecondaryFn).count == 2, "respect held Fn")
    var overviews = [WindowOverview]()
    executor.launchOverview = { overviews.append($0) }
    executor.run(.preset("Mission Control"))
    executor.run(.preset("Application windows"))
    check(overviews == [.missionControl, .applicationWindows], "named overview routing")
    check(overviews.map(\.arguments) == [[], ["2"]], "system helper arguments")
    executor.run(.keys([Chord(code: 125, flags: CGEventFlags.maskControl.rawValue, name: "⌃↓"),
                        Chord(code: 126, flags: CGEventFlags.maskControl.rawValue, name: "⌃↑")]))
    try await Task.sleep(nanoseconds: 350_000_000)
    check(overviews.suffix(2) == [.applicationWindows, .missionControl], "legacy sequence routing")
    check(WindowOverview(code: 125, flags: []) == nil, "plain arrows preserved")
    check(WindowOverview(code: 126, flags: [.maskControl, .maskShift]) == nil, "extra modifiers preserved")
    check(Bundle(url: WindowOverview.application)?.bundleIdentifier == "com.apple.exposelauncher", "Mission Control app bundle")
    check(!WindowShortcut.all.contains { $0.id == "Next window" }, "removed switch picker")
    check(presets["Back"]?.0 == 33 && presets["Back"]?.1 == .maskCommand, "page back")
    check(presets["Forward"]?.0 == 30 && presets["Forward"]?.1 == .maskCommand, "page forward")
    check(SpaceDirection.left.action.mappingTitle == "Previous Space", "previous Space title")
    check(SpaceDirection.right.action.mappingTitle == "Next Space", "next Space title")
    for (direction, code) in [(SpaceDirection.left, UInt16(123)), (.right, UInt16(124))] {
      let key = presets[direction.rawValue]
      check(key?.0 == code && key?.1 == .maskControl, "Control-arrow Space mapping")
      let sequence = Executor.spaceEvents(code, physical: [])
      check(sequence.map { $0.getIntegerValueField(.keyboardEventKeycode) } == [59,Int64(code),Int64(code),59], "bracket the Space hotkey with Control")
      check(sequence[1].type == .keyDown && sequence[2].type == .keyUp, "paired arrows")
      let flags: CGEventFlags = [.maskControl, .maskNumericPad, .maskSecondaryFn]
      check(sequence.map(\.flags) == [.maskControl, flags, flags, []], "physical arrow flags")
      check(Executor.spaceEvents(code, physical: .maskControl).count == 2, "preserve held Control")
      var emitted: [CGEvent] = []
      executor.postSpaceEvent = { emitted.append($0) }
      executor.run(direction.action)
      check(emitted.filter { $0.flags == flags && $0.getIntegerValueField(.keyboardEventKeycode) == Int64(code) }.count == 2, "preset sends HID arrow pair")
    }
    var previous = Config()
    previous.version = 2
    previous.profiles["*"]?.rules["3/Single click"] = .preset("Next window")
    let converted = try Store.read(JSONEncoder().encode(previous))
    check(converted.rules("*",3)[.click]?.title == "⌘`", "legacy switch preserved as shortcut")
    var old = Config()
    old.version = 1
    old.profiles["*"]?.rules = ["4/Move left": .preset("Next window"), "3/Single click": .preset("Mission Control")]
    let migrated = try Store.read(JSONEncoder().encode(old))
    check(migrated.version == 4 && migrated.profiles["*"]?.rules == ["3/Single click": .preset("Mission Control")], "remove only directional bindings")
    check(Trigger.allCases == [.click, .double, .long, .hold], "supported interactions")
    var c = Config()
    c.setup = true
    let back = Action.preset("Back")
    let forward = Action.preset("Forward")
    c.profiles["*"]?.rules = ["3/Single click": back, "3/Double click": forward]
    c.profiles["test"] = Profile(name: "Test", rules: ["3/Single click": .native])
    check(c.rules("test", 3) == [.double: forward], "individual inheritance")
    check(c.rules("else", 3)[.click] == back, "global fallback")
    check(c.rules("*", 0).isEmpty, "primary protected")
    let encoder = JSONEncoder()
    let copy = try Store.read(encoder.encode(c))
    check(copy.profiles["*"]?.rules == c.profiles["*"]?.rules, "round trip")
    func rejects(_ mutate: (inout Config) -> Void) -> Bool {
      var bad = c
      mutate(&bad)
      return (try? Store.read(encoder.encode(bad))) == nil
    }
    var legacy = c
    legacy.version = 3
    legacy.profiles["*"]?.rules["1/Single click"] = .native
    legacy.profiles["*"]?.rules["1/Double click"] = .preset("Hide application")
    legacy.profiles["test"]?.rules["1/Single click"] = .disabled
    legacy.profiles["test"]?.rules["1/Long press"] = .preset("Notification Center")
    let protected = try Store.read(encoder.encode(legacy))
    check(protected.profiles.values.allSatisfy { $0.rules["1/Single click"] == nil }, "remove old right clicks")
    check(protected.rules("test",1) == [.double: .preset("Hide application"), .long: .preset("Notification Center")], "secondary gestures preserved")
    check(Trigger.available(for: 1) == [.double, .long, .hold], "secondary menu options")
    check(rejects { $0.profiles["*"]?.rules["1/Single click"] = .disabled }, "protected right-click import")
    check(rejects { $0.version = 20 }, "unknown schema")
    check(rejects { $0.sides = [3, 3] }, "duplicate sides")
    check(rejects { $0.duration = 0 }, "timing bounds")
    check(rejects { $0.profiles["*"]?.rules["0/Single click"] = back }, "primary import")
    check(
      rejects { $0.profiles["*"]?.rules["1/Long press"] = .open(URL(string: "javascript:foo")!) },
      "unsafe scheme")
    check(rejects { $0.profiles["*"]?.rules["3/Double click"] = .keys([]) }, "empty macro")
    check(Chord(code: 8, flags: CGEventFlags.maskCommand.rawValue, name: "⌘C").valid, "shortcut")
    check(!Chord(code: 8, flags: 0, name: "C").valid, "bare letter")
    check(Chord(code: 122, flags: 0, name: "F1").valid, "function")
    check(!Chord(code: 53, flags: 0, name: "Esc").valid, "escape")
    let g = Gestures()
    var actions = [Action]()
    g.perform = { actions.append($0) }
    func press(_ rules: [Trigger: Action], _ time: Double = 1) -> Press {
      Press(button: 3, rules: rules, config: c, time: time)
    }
    g.down(press([.click: back]))
    check(actions == [back], "immediate single")
    g.up(3, 1.1)
    check(actions == [back], "no repeat")
    actions = []
    let pair: [Trigger: Action] = [.click: back, .double: forward]
    g.down(press(pair))
    g.up(3, 1.05)
    check(actions.isEmpty, "deferred single")
    g.down(press(pair, 1.08))
    g.up(3, 1.12)
    check(actions == [forward], "double")
    actions = []
    g.down(press([.click: back, .hold: forward]))
    g.up(3, 2)
    check(actions == [forward], "hold on release")
    actions = []
    c.duration = 0.2
    c.interval = 0.15
    g.down(press([.click: back, .long: forward]))
    try await Task.sleep(nanoseconds: 300_000_000)
    check(actions == [forward], "long before release")
    g.up(3, 2)
    g.down(press(pair))
    g.up(3, 1.1)
    try await Task.sleep(nanoseconds: 250_000_000)
    check(actions == [forward, back], "deferred single fires")
    let input = Input()
    input.update(c, "*", false)
    let event = CGEvent(source: nil)!
    event.flags = []
    func handle(_ type: CGEventType, _ b: Int64) -> Bool {
      event.type = type
      event.setIntegerValueField(.mouseEventButtonNumber, value: b)
      return input.handle(type, event)
    }
    input.update(protected,"test",false)
    check(!handle(.rightMouseDown, 1), "native right down with mapped gestures")
    check(!handle(.rightMouseDragged, 1), "native right drag")
    check(!handle(.rightMouseUp, 1), "native right release")
    check(!handle(.otherMouseDown, 1), "nonstandard secondary passes")
    check(!handle(.otherMouseUp, 1), "nonstandard secondary release")
    input.update(c,"*",false)
    check(!handle(.leftMouseDown, 0), "left passes")
    check(!handle(.otherMouseDown, 9), "unmapped passes")
    check(handle(.otherMouseDown, 3), "mapped down")
    input.update(c, "*", true)
    check(handle(.otherMouseDragged, 3), "drag remains paired")
    check(handle(.otherMouseUp, 3), "up remains paired")
    check(!handle(.otherMouseDown, 3), "detection passes")
    input.update(c, "*", false)
    check(!handle(.otherMouseUp, 3), "native up")
    event.flags = [.maskCommand, .maskShift, .maskControl, .maskAlternate]
    check(!handle(.otherMouseDown, 3), "emergency bypass")
    event.flags = []
    check(!handle(.otherMouseDown, 3), "emergency persists")
    let start = DispatchTime.now().uptimeNanoseconds
    for _ in 0..<100000 { _ = input.handle(.otherMouseDragged, event) }
    print(
      "\(count) checks passed. Unmapped drag handler, 100000 calls in \((DispatchTime.now().uptimeNanoseconds-start)/1_000_000) ms."
    )
  }
}
