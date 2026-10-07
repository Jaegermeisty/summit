import Foundation
import Testing
@testable import summit

struct SessionTimingReviewTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func message(hours: Double, completed: Bool = false, logged: Bool = true) -> String? {
        SessionTimingReview.message(startedAt: now.addingTimeInterval(-hours * 3600), now: now, isCompleted: completed, hasLoggedSets: logged)
    }

    @Test func promptsOnlyForUnfinishedSessionsOlderThanSixHours() {
        #expect(message(hours: 6) == nil)
        #expect(message(hours: 6.01) != nil)
        #expect(message(hours: -1) == nil)
        #expect(message(hours: 48, completed: true) == nil)
    }

    @Test func roundsDownAndUsesOnlyHoursOrDays() {
        #expect(message(hours: 7.9)?.contains("7 hours ago") == true)
        #expect(message(hours: 23.99)?.contains("23 hours ago") == true)
        #expect(message(hours: 24)?.contains("1 day ago") == true)
        #expect(message(hours: 47.99)?.contains("1 day ago") == true)
        #expect(message(hours: 48)?.contains("2 days ago") == true)
    }

    @Test func unrecordedWorkoutsNeverAskAboutTime() {
        #expect(message(hours: 48, logged: false) == nil)
        #expect(message(hours: 7)?.contains("Your logged sets will be kept") == true)
    }

    @Test func adjustedTimingChangesDurationWithoutMovingWorkoutDate() {
        let date = now.addingTimeInterval(-2 * 86400)
        let sample = HomeProgressSnapshot.Sample(date: date, completedAt: now, isCompleted: true, externalLoads: [60], timingStartedAt: now.addingTimeInterval(-1800))
        let result = HomeProgressSnapshot(samples: [sample], now: now)
        #expect(result.elapsedSeconds == 1800)
        #expect(result.workoutCount == 1)
        #expect(sample.date == date)
    }
}
