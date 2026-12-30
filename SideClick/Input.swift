import ApplicationServices
import Cocoa

struct Press {
  let button: Int
  let rules: [Trigger: Action]
  let config: Config
  let time: Double
  var emergency = false
}
final class Input {
  private let lock = NSLock()
  private var config = Config(), profile = "*", detecting = false
  private var held = [Int: Press]()
  private var loop: CFRunLoop?
  private var port: CFMachPort?
  var reset: () -> Void = {}
  var receive: (Press, CGEventType, Double) -> Void = { _, _, _ in }
  func update(_ c: Config, _ id: String, _ detect: Bool) {
    lock.withLock {
      config = c
      profile = id
      detecting = detect
    }
  }
  func stop() {
    lock.withLock {

      if let loop { CFRunLoopStop(loop) }
      loop = nil
      if let port { CFMachPortInvalidate(port) }
      port = nil
      held.removeAll()
    }
  }
  func start() -> Bool {
    if let p = lock.withLock({ port }), CFMachPortIsValid(p) {
      CGEvent.tapEnable(tap: p, enable: true)
      return true
    }
    let types: [CGEventType] = [
      .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp,
      .rightMouseDragged, .otherMouseDragged,
    ]
    let mask = types.reduce(UInt64(0)) { $0 | (1 << $1.rawValue) }
    guard
      let p = CGEvent.tapCreate(
        tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
        eventsOfInterest: mask,
        callback: { _, type, event, ptr in
          let input = Unmanaged<Input>.fromOpaque(ptr!).takeUnretainedValue()
          return input.handle(type, event) ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
    else { return false }
    lock.withLock { port = p }
    Thread.detachNewThread { [self] in
      guard
        lock.withLock({
          if !CFMachPortIsValid(p) { return false }
          loop = CFRunLoopGetCurrent()
          return true
        })
      else { return }
      let source = CFMachPortCreateRunLoopSource(nil, p, 0)
      CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
      CGEvent.tapEnable(tap: p, enable: true)
      CFRunLoopRun()
      withExtendedLifetime(self) {}
    }
    return true
  }
  func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      held.removeAll()
      DispatchQueue.main.async { [weak self] in self?.reset() }
      if let port { CGEvent.tapEnable(tap: port, enable: true) }
      return false
    }
    let secondary = type == .rightMouseDown || type == .rightMouseUp || type == .rightMouseDragged
    let b = secondary ? 1 : Int(event.getIntegerValueField(.mouseEventButtonNumber))
    guard (0...255).contains(b) else { return false }
    let down = type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown
    let drag = type == .rightMouseDragged || type == .otherMouseDragged
    if down {
      let bypass = event.flags.contains([.maskControl, .maskAlternate, .maskCommand, .maskShift])
      if bypass { config.enabled = false }
      let rules =
        config.enabled && config.setup && !detecting && type != .leftMouseDown
        ? config.rules(profile, b) : [:]
      held[b] = Press(
        button: b, rules: rules, config: config, time: Double(event.timestamp) / 1e9,
        emergency: bypass)
    }
    guard let press = held[b] else { return false }
    if !down && !drag { held[b] = nil }
    if !drag {
      let time = Double(event.timestamp) / 1e9
      DispatchQueue.main.async { [weak self] in self?.receive(press, type, time) }
    }
    // Secondary gestures are observed alongside native menus and right-button drags.
    return b > 1 && !press.rules.isEmpty
  }
}
