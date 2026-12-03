import Foundation

/// Comparable distance/time observations; never feeds lifting-volume or 1RM calculations.
struct MeasuredExerciseSample: Identifiable {
    let id: UUID
    let date: Date
    let type: ExerciseTrackingType
    let totalKg: Double
    let basis: ExerciseWeightBasis
    let longest: Double
    let total: Double
    let measurements: [Double]

    init?(_ log: ExerciseLog) {
        guard log.trackingType != .reps, let session = log.session, session.isCompleted,
              log.weight.isFinite, log.weight >= 0, let longest = log.recordedValues.max() else { return nil }
        let total = log.recordedValues.reduce(0, +)
        guard total.isFinite else { return nil }
        self.id = log.id
        self.date = session.date
        self.type = log.trackingType
        self.totalKg = log.weight
        self.basis = log.weightBasis
        self.longest = longest
        self.total = total
        self.measurements = log.recordedValues
    }

    static func matching(_ samples: [Self], type: ExerciseTrackingType, load: Double?, from: Date, through: Date) -> [Self] {
        samples.filter { $0.type == type && $0.date >= from && $0.date <= through && (load == nil || $0.totalKg == load) }
            .sorted { $0.date < $1.date }
    }
}
