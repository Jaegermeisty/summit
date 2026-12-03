import SwiftUI

/// Worksheet accents share Home's canvas, ink and orange, with evergreen for recorded sets.
enum SessionStyle {
    static let evergreen = Color(hex: "#38624D")
    static let recordedTint = Color(hex: "#E8EFE6")
    static let inputBoundary = Color(hex: "#80796D")
}

enum SessionInput: Hashable {
    case weight(UUID)
    case bodyweight(UUID)
    case reps(UUID, Int)
    case sideReps(UUID, Int, Bool)
    case distance(UUID, Int)
    case minutes(UUID, Int)
    case seconds(UUID, Int)
}

struct SessionInputFocusKey: PreferenceKey {
    static var defaultValue: Bool { false }
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}
