#if SUMMIT_SCREENSHOTS
import Foundation
import SwiftData
import Testing
@testable import summit

struct ScreenshotFixtureTests {
    @MainActor @Test func fixtureUsesRealCalculationsAndCoherentHistory() throws {
        let container = try ScreenshotFixture.makeContainer()
        let context = container.mainContext
        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>())
        #expect(sessions.count == 72)
        #expect(sessions.allSatisfy { $0.isCompleted && $0.completedAt! <= SummitClock.now })
        #expect(sessions.allSatisfy { $0.exerciseLogs.count == 5 })
        #expect(sessions.allSatisfy { $0.exerciseLogs.reduce(0) { $0 + $1.reps.count } == 15 })
        let samples = try AnalyticsDataSource.samples(in: context)
        let overview = AnalyticsOverview(observations: samples.observations, samples: samples.sessions, plans: [], period: .quarter, now: SummitClock.now, calendar: SummitClock.calendar)
        #expect(overview.insights.first?.title == "Bench Press")
        #expect(overview.insights.first?.kind == .strength)
        #expect(overview.insights.first!.value > 5 && overview.insights.first!.value < 15)
        let plan = try context.fetch(FetchDescriptor<WorkoutPlan>()).first { $0.isActive }!
        #expect(AnalyticsDataSource.cycles(for: plan, in: context).count == 24)
        let week = SummitClock.calendar.dateInterval(of: .weekOfYear, for: SummitClock.now)!
        #expect(sessions.filter { week.contains($0.date) }.count == 3)
    }
    @MainActor @Test func rebuildIsDeterministicAndDraftIsSeparate() throws {
        let first = try ScreenshotFixture.makeContainer()
        let second = try ScreenshotFixture.makeContainer(includeDraft: true)
        let a = try first.mainContext.fetch(FetchDescriptor<WorkoutSession>()).sorted { $0.id.uuidString < $1.id.uuidString }
        let b = try second.mainContext.fetch(FetchDescriptor<WorkoutSession>()).filter(\.isCompleted).sorted { $0.id.uuidString < $1.id.uuidString }
        #expect(a.map(\.id) == b.map(\.id))
        #expect(a.map(\.date) == b.map(\.date))
        let draft = try second.mainContext.fetch(FetchDescriptor<WorkoutSession>()).first { !$0.isCompleted }!
        #expect(draft.exerciseLogs.flatMap(\.reps).filter { $0 > 0 }.count == 2)
    }
}
#endif
