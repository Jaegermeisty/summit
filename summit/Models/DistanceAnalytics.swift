import Foundation

/// External load × distance is a carrying-volume measure, never a strength estimate.
nonisolated enum DistanceAnalyticsMode: String, CaseIterable, Identifiable {
    case volume, weight, distance
    var id: String { rawValue }
    var title: String { switch self { case .volume: "Volume"; case .weight: "Weight"; case .distance: "Distance" } }
}

struct DistanceAnalyticsPoint: Identifiable {
    let sample: MeasuredExerciseSample
    let value: Double
    let distance: Double
    var id: UUID { sample.id }
    var date: Date { sample.date }
}

enum DistanceAnalytics {
    static func matches(_ lhs: Double, _ rhs: Double) -> Bool { abs(lhs - rhs) < 0.000001 }
    static func points(_ samples: [MeasuredExerciseSample], mode: DistanceAnalyticsMode, distance: Double?, load: Double?) -> [DistanceAnalyticsPoint] {
        samples.filter { $0.type == .distance }.compactMap { sample in
            switch mode {
            case .volume:
                guard sample.totalKg > 0, (sample.totalKg * sample.longest).isFinite else { return nil }
                return DistanceAnalyticsPoint(sample: sample, value: sample.totalKg * sample.longest, distance: sample.longest)
            case .weight:
                guard let distance, sample.measurements.contains(where: { matches($0, distance) }) else { return nil }
                return DistanceAnalyticsPoint(sample: sample, value: sample.totalKg, distance: distance)
            case .distance:
                guard load == nil || matches(sample.totalKg, load!) else { return nil }
                return DistanceAnalyticsPoint(sample: sample, value: sample.longest, distance: sample.longest)
            }
        }.sorted { $0.date < $1.date }
    }
    static func totalVolume(_ samples: [MeasuredExerciseSample]) -> Double {
        samples.filter { $0.type == .distance }.reduce(0) { $0 + $1.totalKg * $1.total }
    }
}
