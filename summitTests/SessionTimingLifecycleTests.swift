import Foundation
import SwiftData
import Testing
@testable import summit

@MainActor
struct SessionTimingLifecycleTests {
    private func session() -> WorkoutSession {
        WorkoutSession(date: Date(timeIntervalSince1970: 1_800_000_000), workoutTemplateId: UUID(), workoutTemplateName: "Pull", workoutPlanId: UUID(), workoutPlanName: "Plan")
    }

    private func container() throws -> ModelContainer {
        let schema = Schema([
            WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self,
            Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self
        ])
        return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    }

    @Test func firstPositiveRepStartsTimerAndSetsWorkoutDate() {
        let session = session()
        session.timingStatus = "awaitingFirstRep"
        let firstRepAt = session.date.addingTimeInterval(300)
        SessionTimingLifecycle.recordFirstRep(in: session, now: firstRepAt)
        #expect(session.timingStart == firstRepAt)
        #expect(session.date == firstRepAt)
        #expect(session.timingStatus == "confirmed")

        SessionTimingLifecycle.recordFirstRep(in: session, now: firstRepAt.addingTimeInterval(600))
        #expect(session.timingStart == firstRepAt)
    }

    @Test func legacyAndCompletedSessionsKeepTheirDates() {
        let legacy = session()
        let original = legacy.date
        SessionTimingLifecycle.recordFirstRep(in: legacy, now: original.addingTimeInterval(300))
        #expect(legacy.timingStart == original)

        let completed = session()
        completed.isCompleted = true
        SessionTimingLifecycle.recordFirstRep(in: completed, now: original.addingTimeInterval(300))
        #expect(completed.timingStatus == nil)
        #expect(completed.timingStart == original)
    }

    @Test func leavingAnUnrecordedSessionDeletesItsLogs() throws {
        let container = try container()
        let context = container.mainContext
        let session = session()
        let definition = ExerciseDefinition(name: "Row")
        context.insert(session)
        context.insert(definition)
        context.insert(ExerciseLog(definition: definition, weight: 75, reps: [0, 0], session: session))
        try context.save()

        #expect(try DataHelpers.discardUnrecordedSession(session, in: context))
        #expect(try context.fetch(FetchDescriptor<WorkoutSession>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<ExerciseLog>()).isEmpty)
        withExtendedLifetime(container) { }
    }

    @Test func cleanupKeepsRecordedSessionsAndRemovesAbandonedDrafts() throws {
        let container = try container()
        let context = container.mainContext
        let definition = ExerciseDefinition(name: "Row")
        let recorded = session()
        let draft = session()
        context.insert(definition)
        context.insert(recorded)
        context.insert(draft)
        context.insert(ExerciseLog(definition: definition, weight: 75, reps: [8, 0], session: recorded))
        context.insert(ExerciseLog(definition: definition, weight: 75, reps: [0, 0], session: draft))
        try context.save()

        try DataHelpers.discardUnrecordedSessions(in: context)
        let remaining = try context.fetch(FetchDescriptor<WorkoutSession>())
        #expect(remaining.count == 1)
        #expect(remaining.first?.id == recorded.id)
        #expect(try context.fetch(FetchDescriptor<ExerciseLog>()).count == 1)
        withExtendedLifetime(container) { }
    }
}
