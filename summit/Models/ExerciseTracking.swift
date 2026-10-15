import Foundation

enum ExerciseTrackingType: String, CaseIterable, Identifiable, Codable {
    case reps, distance, time
    var id: String { rawValue }
    var title: String { switch self { case .reps: "Reps"; case .distance: "Distance"; case .time: "Time" } }
    var symbol: String { switch self { case .reps: "repeat"; case .distance: "figure.walk"; case .time: "clock" } }
    var unit: String { switch self { case .reps: "reps"; case .distance: "m"; case .time: "s" } }

    func formatted(_ value: Double) -> String {
        guard value.isFinite, value >= 0, value < Double(Int.max) else { return "—" }
        switch self {
        case .reps: return "\(Int(value)) reps"
        case .distance: return value.formatted(.number.precision(.fractionLength(0...2))) + " m"
        case .time: return String(format: "%d:%02d", Int(value) / 60, Int(value) % 60)
        }
    }
}

enum ExerciseWeightBasis: String, CaseIterable, Identifiable, Codable {
    case total, perHand
    var id: String { rawValue }
    var title: String { self == .total ? "Total" : "Per hand" }
    var multiplier: Double { self == .perHand ? 2 : 1 }
    func label(totalKg: Double, unit: WeightUnit) -> String {
        if self == .perHand {
            return "\(unit.format(totalKg / 2)) \(unit.symbol) per hand · \(unit.format(totalKg)) \(unit.symbol) total"
        }
        return "\(unit.format(totalKg)) \(unit.symbol)"
    }
}
