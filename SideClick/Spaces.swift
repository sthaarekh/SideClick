import Foundation

enum SpaceDirection: String, CaseIterable {
  case left = "Previous desktop"
  case right = "Next desktop"

  var title: String { self == .left ? "Previous Space" : "Next Space" }
  var action: Action { .preset(rawValue) }
}

extension Action {
  var mappingTitle: String {
    if case .preset(let name) = self, let direction = SpaceDirection(rawValue: name) {
      return direction.title
    }
    return title
  }
}
