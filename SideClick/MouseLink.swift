import Cocoa

// Private, per-launch FIFOs. The engine accepts only state changes, never key or action requests.
enum EngineMessage: Codable {
  case settings, detect(Bool), visible(Bool), check, request, reset, sleep, wake, stop
  case spaceRequested(UInt16)
  case status(trusted: Bool, listening: Bool), button(Int, Bool), paused, error(String)
}

@MainActor final class MouseLink {
  let folder: URL
  private let reader: FileHandle
  private let writer: FileHandle
  private var buffer = Data()
  var received: (EngineMessage) -> Void = { _ in }
  init(folder: URL, host: Bool) throws {
    self.folder = folder
    func pipe(_ name: String) throws -> FileHandle {
      let path = folder.appendingPathComponent(name).path
      if host && mkfifo(path, 0o600) != 0 { throw POSIXError(.EIO) }
      let fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW)
      var info = stat()
      guard fd >= 0, fstat(fd, &info) == 0, info.st_uid == getuid(),
            info.st_mode & S_IFMT == S_IFIFO else {
        if fd >= 0 { close(fd) }
        throw POSIXError(.EIO)
      }
      return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }
    reader = try pipe(host ? "status" : "control")
    writer = try pipe(host ? "control" : "status")
    reader.readabilityHandler = { [weak self] handle in
      var data = Data(count: 8192)
      let n = data.withUnsafeMutableBytes { read(handle.fileDescriptor, $0.baseAddress, $0.count) }
      guard n > 0 else { return }
      let chunk = data.prefix(n)
      DispatchQueue.main.async { self?.append(chunk) }
    }
  }
  private func append(_ data: Data) {
    buffer.append(data)
    while let end = buffer.firstIndex(of: 10) {
      let line = buffer[..<end]
      buffer.removeSubrange(...end)
      if let message = try? JSONDecoder().decode(EngineMessage.self, from: line) { received(message) }
    }
    if buffer.count > 8192 { buffer.removeAll() }
  }
  func send(_ message: EngineMessage) {
    guard var data = try? JSONEncoder().encode(message) else { return }
    data.append(10)
    _ = data.withUnsafeBytes { write(writer.fileDescriptor, $0.baseAddress, $0.count) }
  }
  func closeHost() {
    send(.stop)
    reader.readabilityHandler = nil
    for name in ["control","status"] { unlink(folder.appendingPathComponent(name).path) }
    rmdir(folder.path)
  }
}
