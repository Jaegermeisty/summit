import Foundation
import Testing
@testable import summit

struct HomeProgressSnapshotTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func sample(daysAgo: Int, duration: Double? = 1800, loads: [Double] = [], completed: Bool = true) -> HomeProgressSnapshot.Sample {
        let date = calendar.date(byAdding: .day, value: -daysAgo, to: now)!
        return .init(date: date, completedAt: duration.map { date.addingTimeInterval($0) }, isCompleted: completed, externalLoads: loads)
    }

    @Test func excludesUnfinishedFutureAndOlderSessions() {
        let result = HomeProgressSnapshot(samples: [
            sample(daysAgo: 1, loads: [60]),
            sample(daysAgo: 2, loads: [999], completed: false),
            sample(daysAgo: -1, loads: [999]),
            sample(daysAgo: 61, loads: [999])
        ], now: now, calendar: calendar)
        #expect(result.workoutCount == 1)
        #expect(result.elapsedSeconds == 1800)
        #expect(result.topLiftKg == 60)
    }

    @Test func thirtyDayBoundaryBelongsOnlyToCurrentWindow() {
        let result = HomeProgressSnapshot(samples: [
            sample(daysAgo: 30, duration: 5400, loads: [75]),
            sample(daysAgo: 31, duration: 3600, loads: [50])
        ], now: now, calendar: calendar)
        #expect(result.workoutCount == 1)
        #expect(result.timeChange == 50)
        #expect(result.liftChange == 50)
    }

    @Test func partialDurationCoverageSuppressesMisleadingTimeTrend() {
        let result = HomeProgressSnapshot(samples: [
            sample(daysAgo: 1), sample(daysAgo: 2, duration: nil),
            sample(daysAgo: 3, duration: -10), sample(daysAgo: 40)
        ], now: now, calendar: calendar)
        #expect(result.workoutCount == 3)
        #expect(result.timedWorkoutCount == 1)
        #expect(result.elapsedSeconds == 1800)
        #expect(result.timeChange == nil)
    }

    @Test func missingAndInvalidLoadValuesDoNotInventMetrics() {
        let result = HomeProgressSnapshot(samples: [sample(daysAgo: 1, duration: 0, loads: [0, -10, .nan, .infinity])], now: now, calendar: calendar)
        #expect(result.elapsedSeconds == nil)
        #expect(result.topLiftKg == nil)
        #expect(result.timeChange == nil)
        #expect(result.liftChange == nil)
        let empty = HomeProgressSnapshot(samples: [], now: now, calendar: calendar)
        #expect(empty.workoutCount == 0)
        #expect(empty.elapsedSeconds == nil)
    }
}
