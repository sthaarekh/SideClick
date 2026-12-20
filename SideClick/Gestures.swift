import Cocoa

@MainActor final class Gestures {
  struct Session {
    let press: Press
    var fired = false
    var second = false
    var timer: DispatchWorkItem?
  }
  struct Pending {
    let press: Press
    let released: Double
    let timer: DispatchWorkItem
  }
  var sessions = [Int: Session]()
  var pending = [Int: Pending]()
  var perform: (Action) -> Void = { _ in }
  func cancel() {
    for s in sessions.values { s.timer?.cancel() }
    for p in pending.values { p.timer.cancel() }
    sessions.removeAll()
    pending.removeAll()
  }
  func fire(_ action: Action?) { if let action { perform(action) } }
  func down(_ p: Press) {
    let b = p.button
    sessions[b]?.timer?.cancel()
    var s = Session(press: p)
    if let prior = pending.removeValue(forKey: b) {
      prior.timer.cancel()
      s.second = p.time - prior.released <= p.config.interval && prior.press.rules == p.rules
      if !s.second { fire(prior.press.rules[.click]) }
    }
    guard !p.rules.isEmpty else {
      sessions[b] = nil
      return
    }
    if p.rules.count == 1, let a = p.rules[.click] {
      perform(a)
      return
    }
    if let a = p.rules[.long] {
      let timer = DispatchWorkItem { [weak self] in
        guard let self, self.sessions[b]?.fired == false else { return }
        self.sessions[b]?.fired = true
        self.perform(a)
      }
      s.timer = timer
      DispatchQueue.main.asyncAfter(deadline: .now() + p.config.duration, execute: timer)
    }
    sessions[b] = s
  }
  func up(_ b: Int, _ time: Double) {
    guard let s = sessions.removeValue(forKey: b) else { return }
    s.timer?.cancel()
    if s.fired { return }
    let p = s.press
    if time - p.time >= p.config.duration, let action = p.rules[.long] ?? p.rules[.hold] {
      perform(action)
      return
    }
    if s.second {
      fire(p.rules[.double])
      return
    }
    if p.rules[.double] != nil {
      let timer = DispatchWorkItem { [weak self] in
        self?.pending[b] = nil
        self?.fire(p.rules[.click])
      }
      pending[b] = Pending(press: p, released: time, timer: timer)
      DispatchQueue.main.asyncAfter(deadline: .now() + p.config.interval, execute: timer)
    } else {
      fire(p.rules[.click])
    }
  }
}
