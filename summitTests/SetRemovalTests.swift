import Foundation
import SwiftData
import Testing
@testable import summit

@MainActor struct SetRemovalTests {
    private func fixture(type: ExerciseTrackingType = .reps) throws -> (ModelContainer, Workout, WorkoutSession, ExerciseLog) {
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self, Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        let store = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let context = store.mainContext
        let workout = Workout(name: "Legs"); context.insert(workout)
        let definition = ExerciseDefinition(name: "Bulgarian split squat"); context.insert(definition)
        context.insert(Exercise(definition: definition, targetWeight: 20, targetRepsMin: 8, targetRepsMax: 12, numberOfSets: 3,
                                workout: workout, trackingType: type, targetDistanceMeters: 40, targetDurationSeconds: 60, repEntryMode: .eachSide))
        let session = DataHelpers.startSession(for: workout, in: context)
        return (store, workout, session, try #require(DataHelpers.logs(for: session, in: context).first))
    }
    @Test func emptyRemovalUndoAndReopeningPreserveTargets() throws {
        let (store, workout, session, log) = try fixture(); let context = store.mainContext
        log.reps = [10,10,0]
        let token = try SessionWorkoutEditor.removeSet(at: 2, from: log, in: context)
        #expect(log.reps == [10,10] && log.completedSetCount == 2)
        #expect(session.setupChanges == ["Removed one set from Bulgarian split squat."])
        #expect(DataHelpers.exercises(for: workout, in: context).first?.numberOfSets == 3)
        let reopened = ModelContext(store)
        let resumed = try #require(reopened.fetch(FetchDescriptor<WorkoutSession>()).first)
        #expect(resumed.currentWorkout?.entries.first?.setup.sets == 2)
        try SessionWorkoutEditor.restoreSet(token, to: log, in: context)
        #expect(log.reps == [10,10,0] && session.setupChanges.isEmpty)
        _ = try SessionWorkoutEditor.removeSet(at: 2, from: log, in: context)
        try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 600, updateWorkout: true, in: context)
        let template = try #require(DataHelpers.exercises(for: workout, in: context).first)
        #expect(template.numberOfSets == 2 && template.targetRepsMin == 8 && template.targetWeight == 20)
    }
    @Test func removingMiddleSetReindexesAndRestoresSidesWithoutOverwritingOtherEdits() throws {
        let (store, _, _, log) = try fixture(); let context = store.mainContext
        log.reps = [10,9,8]
        log.updateSideSet(SideSet(left: SidePerformance(reps: 9), right: SidePerformance(reps: 7, weightKg: 18)), at: 1)
        log.updateSideSet(SideSet(left: SidePerformance(reps: 8), right: SidePerformance(notPerformed: true)), at: 2)
        let sides = log.sideSets
        let token = try SessionWorkoutEditor.removeSet(at: 1, from: log, in: context)
        #expect(log.reps == [10,8] && log.sideSets[1] == sides[2] && log.sideSets[2] == nil)
        log.reps[0] = 11
        try SessionWorkoutEditor.restoreSet(token, to: log, in: context)
        #expect(log.reps == [11,9,8] && log.sideSets == sides)
        #expect(log.liftingVolume == 440 + 180 + 126 + 160)
    }
    @Test func failedRemovalAndUndoRestoreExactState() throws {
        let (store, _, session, log) = try fixture(); let context = store.mainContext
        log.reps = [10,9,0]
        log.updateSideSet(SideSet(left: SidePerformance(reps: 9)), at: 1)
        let original = (log.repsData, log.sideSetsData, session.currentWorkoutData)
        enum Failure: Error { case save }
        do { _ = try SessionWorkoutEditor.removeSet(at: 1, from: log, in: context, save: { _ in throw Failure.save }); Issue.record("Expected failure") } catch {}
        #expect(log.repsData == original.0 && log.sideSetsData == original.1 && session.currentWorkoutData == original.2)
        let token = try SessionWorkoutEditor.removeSet(at: 1, from: log, in: context)
        let removed = (log.repsData, log.sideSetsData, session.currentWorkoutData)
        do { try SessionWorkoutEditor.restoreSet(token, to: log, in: context, save: { _ in throw Failure.save }); Issue.record("Expected failure") } catch {}
        #expect(log.repsData == removed.0 && log.sideSetsData == removed.1 && session.currentWorkoutData == removed.2)
    }
    @Test func allMeasurementsKeepOneSetAndSessionOnlyDoesNotPromote() throws {
        for type in ExerciseTrackingType.allCases {
            let (store, workout, session, log) = try fixture(type: type); let context = store.mainContext
            log.setValues = [10,9,0]
            _ = try SessionWorkoutEditor.removeSet(at: 2, from: log, in: context)
            _ = try SessionWorkoutEditor.removeSet(at: 1, from: log, in: context)
            do { _ = try SessionWorkoutEditor.removeSet(at: 0, from: log, in: context); Issue.record("Cannot remove last set") } catch {}
            #expect(log.setValues == [10])
            #expect(session.setupChanges == ["Removed 2 sets from Bulgarian split squat."])
            try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 600, updateWorkout: false, in: context)
            #expect(DataHelpers.exercises(for: workout, in: context).first?.numberOfSets == 3)
            let before = session.currentWorkoutData
            try SessionWorkoutEditor.addSet(to: log, in: context)
            _ = try SessionWorkoutEditor.removeSet(at: 1, from: log, in: context)
            #expect(session.currentWorkoutData == before) // Historical edits never change the future candidate.
        }
    }
    @Test func customizedBlankDraftSurvivesCleanupAndStaleUndoIsRejected() throws {
        let (store, _, session, log) = try fixture(); let context = store.mainContext
        let token = try SessionWorkoutEditor.removeSet(at: 2, from: log, in: context)
        try DataHelpers.discardUnrecordedSessions(in: context)
        #expect(try context.fetch(FetchDescriptor<WorkoutSession>()).count == 1)
        let previous = log.repEntryMode
        log.repEntryMode = .total
        do { try SessionWorkoutEditor.restoreSet(token, to: log, in: context); Issue.record("Stale convention must not restore") } catch {}
        #expect(log.setCount == 2 && session.setupChanges.count == 1)
        log.repEntryMode = previous
        try SessionWorkoutEditor.restoreSet(token, to: log, in: context)
        #expect(session.setupChanges.isEmpty)
        try DataHelpers.discardUnrecordedSessions(in: context)
        #expect(try context.fetch(FetchDescriptor<WorkoutSession>()).isEmpty)
    }
    @Test func splitSquatLoadIncludesBothDumbbellsForEachWorkingLeg() {
        let log = ExerciseLog(definition: ExerciseDefinition(name: "Bulgarian split squat"), weight: 20, reps: [10], repEntryMode: .eachSide)
        #expect(log.liftingVolume == 400 && log.recordedSetCount == 1)
        log.updateSideSet(SideSet(left: SidePerformance(reps: 9), right: SidePerformance(reps: 10)), at: 0)
        #expect(log.liftingVolume == 380 && log.recordedSetCount == 1)
    }
}
