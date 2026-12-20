import Cocoa

@main struct LinkTest {
  @MainActor static func main() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
      attributes: [.posixPermissions: 0o700])
    let host = try MouseLink(folder: folder, host: true)
    defer { host.closeHost() }
    let engine = try MouseLink(folder: folder, host: false)
    var events = [Int]()
    host.received = { if case .button(let number, _) = $0 { events.append(number) } }
    engine.received = { [weak engine] request in
      if case .check = request {
        for button in 1...20 { engine?.send(.button(button, true)) }
      }
    }
    host.send(.check)
    for _ in 0..<100 where events.count < 20 { try await Task.sleep(nanoseconds: 10_000_000) }
    precondition(events == Array(1...20))
    print("Private helper link passed bidirectional message and ordering checks.")
  }
}
