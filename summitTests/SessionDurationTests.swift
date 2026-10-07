import Foundation
import Testing
@testable import summit

struct SessionDurationTests {
    @Test func correctedDurationOverridesElapsedTimeInHome() {
        let now = Date()
        let sample = HomeProgressSnapshot.Sample(date: now.addingTimeInterval(-86400), completedAt: now, isCompleted: true, externalLoads: [], durationOverrideSeconds: 3120)
        let result = HomeProgressSnapshot(samples: [sample], now: now)
        #expect(result.elapsedSeconds == 3120)
        #expect(result.timedWorkoutCount == 1)
    }

    @Test func validatesHoursAndMinutesWithoutSilentlyClamping() {
        #expect(SessionDuration.editedSeconds(hours: "1", minutes: "35") == 5700)
        #expect(SessionDuration.editedSeconds(hours: "0", minutes: "52") == 3120)
        #expect(SessionDuration.editedSeconds(hours: "0", minutes: "0") == nil)
        #expect(SessionDuration.editedSeconds(hours: "1", minutes: "60") == nil)
        #expect(SessionDuration.editedSeconds(hours: "-1", minutes: "30") == nil)
        #expect(SessionDuration.editedSeconds(hours: "abc", minutes: "30") == nil)
    }

    @Test func legacyDurationAndMissingTimestampsRemainSupported() {
        let now = Date()
        let start = now.addingTimeInterval(-3600)
        #expect(SessionDuration.seconds(start: start, end: now, override: nil, now: now) == 3600)
        #expect(SessionDuration.seconds(start: start, end: nil, override: nil, now: now) == nil)
        #expect(SessionDuration.seconds(start: start, end: nil, override: 3120, now: now) == 3120)
        #expect(SessionDuration.seconds(start: start, end: now, override: .nan, now: now) == 3600)
    }
}
