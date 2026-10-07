import Foundation

/// Read-only Home summaries. Does not write or reinterpret the stored training records.
struct HomeProgressSnapshot {
    struct Sample {
        let date: Date
        let completedAt: Date?
        let isCompleted: Bool
        let externalLoads: [Double]
        var timingStartedAt: Date? = nil
        var durationOverrideSeconds: Double? = nil
    }

    let workoutCount: Int
    let elapsedSeconds: TimeInterval?
    let timedWorkoutCount: Int
    let topLiftKg: Double?
    let timeChange: Double?
    let liftChange: Double?

    init(samples: [Sample], now: Date = .now, calendar: Calendar = .current) {
        let start = calendar.date(byAdding: .day, value: -30, to: now) ?? now
        let previousStart = calendar.date(byAdding: .day, value: -30, to: start) ?? start
        let completed = samples.filter { $0.isCompleted && $0.date <= now }
        let current = completed.filter { $0.date >= start }
        let previous = completed.filter { $0.date >= previousStart && $0.date < start }
        let times = current.compactMap { SessionDuration.seconds(start: $0.timingStartedAt ?? $0.date, end: $0.completedAt, override: $0.durationOverrideSeconds, now: now) }
        let previousTimes = previous.compactMap { SessionDuration.seconds(start: $0.timingStartedAt ?? $0.date, end: $0.completedAt, override: $0.durationOverrideSeconds, now: now) }
        workoutCount = current.count
        timedWorkoutCount = times.count
        elapsedSeconds = times.isEmpty ? nil : times.reduce(0, +)
        topLiftKg = Self.topLoad(current)
        timeChange = times.count == current.count && previousTimes.count == previous.count
            ? Self.change(from: previousTimes.isEmpty ? nil : previousTimes.reduce(0, +), to: elapsedSeconds)
            : nil
        liftChange = Self.change(from: Self.topLoad(previous), to: topLiftKg)
    }

    static func elapsed(start: Date, end: Date?, now: Date) -> TimeInterval? {
        guard let end, end <= now else { return nil }
        let duration = end.timeIntervalSince(start)
        return duration > 0 && duration.isFinite ? duration : nil
    }

    private static func topLoad(_ samples: [Sample]) -> Double? {
        samples.flatMap(\.externalLoads).filter { $0.isFinite && $0 > 0 }.max()
    }

    private static func change(from previous: Double?, to current: Double?) -> Double? {
        guard let previous, let current, previous > 0 else { return nil }
        return (current - previous) / previous * 100
    }
}
