import Foundation

/// Repetition mode is independent from equipment weight entry.
/// Version 2 stores combined external kilograms per movement; legacy each-side logs retain their scale.
nonisolated enum RepEntryMode: String, Codable, CaseIterable, Identifiable {
    case total, eachSide
    var id: String { rawValue }
    var title: String { self == .total ? "Total" : "Each side" }
    var historySuffix: String { self == .total ? "" : "|eachSide" }
}

nonisolated struct SidePerformance: Codable, Equatable {
    var reps: Int? = nil
    var weightKg: Double? = nil // nil follows the exercise-wide weight
    var notPerformed = false
    var recorded: Bool { !notPerformed && (reps ?? 0) > 0 }
    var resolved: Bool { recorded || notPerformed }
}

nonisolated struct SideSet: Codable, Equatable {
    var left = SidePerformance()
    var right = SidePerformance()
    var hasRecordedWork: Bool { left.recorded || right.recorded }
    var complete: Bool { hasRecordedWork && left.resolved && right.resolved }
}

/// Weight-entry basis does not partition analytics; repetition convention does.
nonisolated enum RepAnalyticsMode: String, CaseIterable, Identifiable {
    case total, perSide, legacyEachSide
    var id: String { rawValue }
    var title: String {
        switch self { case .total: "Together"; case .perSide: "Per side"; case .legacyEachSide: "Earlier each-side" }
    }
    var historySuffix: String {
        switch self { case .total: ""; case .perSide: "|perSideV2"; case .legacyEachSide: "|eachSide" }
    }
}
