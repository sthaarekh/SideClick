import Foundation
import IOKit.hid

final class Devices {
  private let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
  var changed: (String) -> Void = { _ in }
  func start() {
    IOHIDManagerSetDeviceMatching(
      manager, [kIOHIDDeviceUsagePageKey: 1, kIOHIDDeviceUsageKey: 2] as CFDictionary)
    let callback: IOHIDDeviceCallback = { context, _, _, _ in
      let instance = Unmanaged<Devices>.fromOpaque(context!).takeUnretainedValue()
      DispatchQueue.main.async { [weak instance] in instance?.read() }
    }
    let context = Unmanaged.passUnretained(self).toOpaque()
    IOHIDManagerRegisterDeviceMatchingCallback(manager, callback, context)
    IOHIDManagerRegisterDeviceRemovalCallback(manager, callback, context)
    IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    read()
  }
  func read() {
    let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? []
    let names = devices.compactMap {
      IOHIDDeviceGetProperty($0, kIOHIDProductKey as CFString) as? String
    }.sorted()
    changed(
      names.first.map { $0 + (names.count > 1 ? " + \(names.count-1)" : "") }
        ?? (devices.isEmpty ? "No HID mouse detected" : "Mouse connected"))
  }
  func stop() {
    IOHIDManagerUnscheduleFromRunLoop(
      manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
  }
}
