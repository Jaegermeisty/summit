import Foundation
import SwiftData
import Testing
@testable import summit

@MainActor
struct SessionWorkoutEditorTests {
    enum Failure: Error { case save }
    private func fixture() throws -> (ModelContainer, Workout, WorkoutSession, ExerciseLog) {
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self, Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        let store = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let context = store.mainContext
        let plan = WorkoutPlan(name: "Training"); context.insert(plan)
        let workout = Workout(name: "Legs", planId: plan.id); context.insert(workout)
        let definition = ExerciseDefinition(name: "Squat"); context.insert(definition)
        context.insert(Exercise(definition: definition, targetWeight: 80, targetRepsMin: 6, targetRepsMax: 8, numberOfSets: 3, notes: "Controlled", workout: workout))
        let session = DataHelpers.startSession(for: workout, in: context)
        let log = try #require(DataHelpers.logs(for: session, in: context).first)
        return (store, workout, session, log)
    }
    private func setup(_ name: String, type: ExerciseTrackingType = .reps) -> ExerciseSetupDraft {
        var result = ExerciseSetupDraft(); result.name = name; result.weight = 50; result.sets = 2
        result.trackingType = type; result.distance = 40.5; result.duration = 75
        return result
    }
    @Test func blankReplacementKeepsSlotAndNeverRecordsResults() throws {
        let (store, workout, session, old) = try fixture(); let context = store.mainContext
        let id = old.id; let slot = old.sessionEntryId
        let replacement = try SessionWorkoutEditor.add(setup("Smith Machine Squat"), to: session, replacing: old, in: context)
        #expect(replacement.id == id && replacement.sessionEntryId == slot)
        #expect(replacement.setValues == [0,0] && !replacement.hasRecordedSets)
        #expect(session.timingStartedAt == nil && session.timingStatus == "awaitingFirstRep")
        #expect(DataHelpers.exercises(for: workout, in: context).first?.name == "Squat")
        #expect(session.setupChanges == ["Replaced Squat with Smith Machine Squat (2 sets)."])
    }
    @Test func repeatedRecordedReplacementsKeepResultsOnceAndOnlyFinalChoiceInDraft() throws {
        let (store, _, session, squat) = try fixture(); let context = store.mainContext
        squat.reps = [8,0,0]; squat.weight = 85
        let smith = try SessionWorkoutEditor.add(setup("Smith Machine Squat"), to: session, replacing: squat, in: context)
        smith.reps = [9,0]
        let carry = try SessionWorkoutEditor.add(setup("Farmer’s Carry", type: .distance), to: session, replacing: smith, in: context)
        let logs = DataHelpers.logs(for: session, in: context)
        #expect(logs.count == 3 && squat.isRetained && smith.isRetained && !carry.isRetained)
        #expect(squat.reps == [8,0,0] && squat.weight == 85 && smith.reps == [9,0])
        #expect(squat.sessionVisibleIndices == [0] && smith.sessionVisibleIndices == [0])
        #expect(logs.reduce(0) { $0 + $1.recordedSetCount } == 2)
        #expect(logs.reduce(0) { $0 + $1.sessionPlannedSetCount } == 4)
        #expect(carry.distances == [0,0] && carry.reps.isEmpty)
        #expect(session.currentWorkout?.entries.map(\.setup.name) == ["Farmer’s Carry"])
    }
    @Test func suggestionsUseLatestCompletedRecordedPerformanceAcrossWorkouts() throws {
        let (store, _, _, _) = try fixture(); let context = store.mainContext
        let definition = ExerciseDefinition(name: "Chest Press"); context.insert(definition)
        let other = Workout(name: "Upper"); context.insert(other)
        context.insert(Exercise(definition: definition, targetWeight: 20, targetRepsMin: 10, targetRepsMax: 12, numberOfSets: 4, workout: other))
        for (offset, completed, weight, reps) in [(-300.0,true,60.0,[10,8,0]),(-200.0,true,90.0,[0,0]),(-100.0,false,100.0,[12,12])] {
            let history = WorkoutSession(date: .now.addingTimeInterval(offset), isCompleted: completed, workoutTemplateId: other.id, workoutTemplateName: other.name, workoutPlanId: UUID(), workoutPlanName: "Other")
            context.insert(history); context.insert(ExerciseLog(definition: definition, weight: weight, reps: reps, session: history))
        }
        try context.save()
        let (suggestion,last) = SessionWorkoutEditor.suggestion(for: "Chest Press", in: context)
        #expect(suggestion.weight == 60 && suggestion.sets == 2 && suggestion.repsMin == 10 && suggestion.repsMax == 12)
        #expect(last?.weight == 60)
    }
    @Test func suggestionForRetainedResultsDoesNotBorrowReplacementTargets() throws {
        let (store, _, session, old) = try fixture(); let context = store.mainContext
        old.reps = [8,0,0]
        _ = try SessionWorkoutEditor.add(setup("Smith Squat", type: .time), to: session, replacing: old, in: context)
        try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 600, updateWorkout: false, in: context)
        let (suggestion, last) = SessionWorkoutEditor.suggestion(for: "Squat", in: context)
        #expect(last?.id == old.id && suggestion.repsMin == 6 && suggestion.repsMax == 8 && suggestion.trackingType == .reps)
    }
    @Test func addedSetsPromoteWithoutChangingTargetsOrUsingTodaysResults() throws {
        let (store, workout, session, log) = try fixture(); let context = store.mainContext
        let original = try #require(session.originalWorkout?.entries.first?.setup)
        log.weight = 120; log.reps = [15,12,10]
        #expect(session.setupChanges.isEmpty)
        try SessionWorkoutEditor.addSet(to: log, in: context)
        #expect(session.setupChanges == ["Added one set to Squat."])
        try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 900, updateWorkout: true, in: context)
        let exercise = try #require(DataHelpers.exercises(for: workout, in: context).first)
        #expect(exercise.numberOfSets == 4 && exercise.targetWeight == original.weight)
        #expect(exercise.targetRepsMin == 6 && exercise.targetRepsMax == 8 && exercise.notes == "Controlled")
        #expect(log.weight == 120 && log.reps == [15,12,10,0] && session.isCompleted)
    }
    @Test func sessionOnlyKeepsTemplateAndUpdateUsesAuthoredSetupWithIsolatedBodyweight() throws {
        for promote in [false,true] {
            let (store, workout, session, log) = try fixture(); let context = store.mainContext
            let definition = ExerciseDefinition(name: "Pull-up", usesBodyweight: true, bodyweightFactor: 0.8, lastBodyweightKg: 75); context.insert(definition)
            let other = Workout(name: "Upper"); context.insert(other)
            let otherExercise = Exercise(definition: definition, targetWeight: 0, targetRepsMin: 6, targetRepsMax: 8, numberOfSets: 3, workout: other); context.insert(otherExercise)
            var replacement = setup("Pull-up"); replacement.usesBodyweight = true; replacement.bodyweightFactor = 0.9; replacement.bodyweight = 80; replacement.repsMin = 4; replacement.repsMax = 7
            let added = try SessionWorkoutEditor.add(replacement, to: session, replacing: log, in: context)
            added.reps = [12,11]; added.weight = 65
            try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 100, updateWorkout: promote, in: context)
            let exercise = try #require(DataHelpers.exercises(for: workout, in: context).first)
            #expect(exercise.name == (promote ? "Pull-up" : "Squat"))
            if promote { #expect(exercise.targetWeight == 50 && exercise.targetRepsMin == 4 && exercise.targetRepsMax == 7 && exercise.bodyweightFactor == 0.9) }
            #expect(otherExercise.bodyweightFactor == 0.8 && definition.lastBodyweightKg == 75)
        }
    }
    @Test func revertFinalChoiceRemovesReviewDespiteEarlierResults() throws {
        let (store, _, session, log) = try fixture(); let context = store.mainContext
        let original = try #require(session.originalWorkout?.entries.first?.setup)
        log.reps = [8,0,0]
        let smith = try SessionWorkoutEditor.add(setup("Smith Squat"), to: session, replacing: log, in: context)
        _ = try SessionWorkoutEditor.add(original, to: session, replacing: smith, in: context)
        #expect(session.setupChanges.isEmpty && log.isRetained && log.reps == [8,0,0])
    }
    @Test func saveFailuresRestoreDraftLogsAndTemplateCompletion() throws {
        let (store, workout, session, log) = try fixture(); let context = store.mainContext
        log.reps = [8,0,0]; try context.save()
        let originalData = session.currentWorkoutData
        do { _ = try SessionWorkoutEditor.add(setup("Smith Squat"), to: session, replacing: log, in: context, save: { _ in throw Failure.save }); Issue.record("Expected failure") } catch {}
        #expect(session.currentWorkoutData == originalData && !log.isRetained && log.reps == [8,0,0])
        #expect(DataHelpers.logs(for: session, in: context).count == 1)
        do { try SessionWorkoutEditor.addSet(to: log, in: context, save: { _ in throw Failure.save }); Issue.record("Expected failure") } catch {}
        #expect(log.reps == [8,0,0] && session.currentWorkoutData == originalData)
        let replacement = try SessionWorkoutEditor.add(setup("Smith Squat"), to: session, replacing: log, in: context)
        do { try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 500, updateWorkout: true, in: context, save: { _ in throw Failure.save }); Issue.record("Expected failure") } catch {}
        #expect(!session.isCompleted && session.completedAt == nil && session.durationOverrideSeconds == nil)
        #expect(DataHelpers.exercises(for: workout, in: context).first?.name == "Squat")
        #expect(log.reps == [8,0,0] && replacement.reps == [0,0])
        try context.save()
        #expect(DataHelpers.logs(for: session, in: context).count == 2)
    }
    @Test func conflictsPreventPromotionButAllowCompletion() throws {
        let (store, workout, session, log) = try fixture(); let context = store.mainContext
        _ = try SessionWorkoutEditor.add(setup("Smith Squat"), to: session, replacing: log, in: context)
        workout.name = "New Legs"
        #expect(SessionWorkoutEditor.promotionBlockReason(for: session, in: context) != nil)
        do { try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 500, updateWorkout: true, in: context); Issue.record("Expected conflict") } catch {}
        #expect(!session.isCompleted)
        try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 500, updateWorkout: false, in: context)
        #expect(session.isCompleted && DataHelpers.exercises(for: workout, in: context).first?.name == "Squat")
    }
    @Test func customizedEmptyDraftResumesAndCanBeExplicitlyDiscarded() throws {
        let (store, workout, session, _) = try fixture(); let context = store.mainContext
        let added = try SessionWorkoutEditor.add(setup("Carry", type: .distance), to: session, in: context)
        #expect(!added.hasRecordedSets && !added.eligibleForDetailedStrength)
        #expect(try !DataHelpers.discardUnrecordedSession(session, in: context))
        #expect(DataHelpers.startSession(for: workout, in: context).id == session.id)
        try SessionWorkoutEditor.discard(session, in: context)
        #expect(try context.fetch(FetchDescriptor<WorkoutSession>()).isEmpty)
    }
    @Test func completedHistoryNeverReceivesDraftOrPromotion() throws {
        let (store, workout, session, log) = try fixture(); let context = store.mainContext
        session.isCompleted = true; session.originalWorkoutData = nil; session.currentWorkoutData = nil
        try SessionWorkoutEditor.initialize(session, workout: workout, in: context)
        #expect(session.originalWorkoutData == nil)
        do { _ = try SessionWorkoutEditor.add(setup("Smith Squat"), to: session, replacing: log, in: context); Issue.record("Expected rejection") } catch {}
        try SessionWorkoutEditor.addSet(to: log, in: context)
        try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 800, updateWorkout: true, in: context)
        #expect(session.durationOverrideSeconds == 800 && DataHelpers.exercises(for: workout, in: context).first?.numberOfSets == 3)
    }
    @Test func persistedCustomizedDraftReopensWithMeasurementsAndOriginalTargets() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self, Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        let configuration = ModelConfiguration(schema: schema, url: directory.appendingPathComponent("test.store"))
        func writeDraft() throws -> UUID {
            let store = try ModelContainer(for: schema, configurations: [configuration]); let context = store.mainContext
            let workout = Workout(name: "Legs"); context.insert(workout)
            let definition = ExerciseDefinition(name: "Squat"); context.insert(definition)
            context.insert(Exercise(definition: definition, targetWeight: 80, targetRepsMin: 6, targetRepsMax: 8, numberOfSets: 3, workout: workout))
            let session = DataHelpers.startSession(for: workout, in: context)
            let log = try #require(DataHelpers.logs(for: session, in: context).first); log.reps = [8,0,0]
            var carry = setup("Carry", type: .distance); carry.weightBasis = .perHand
            let replacement = try SessionWorkoutEditor.add(carry, to: session, replacing: log, in: context)
            replacement.distances = [12.5,0]; try SessionWorkoutEditor.addSet(to: replacement, in: context)
            return session.id
        }
        let id = try writeDraft()
        let reopened = try ModelContainer(for: schema, configurations: [configuration]); let context = reopened.mainContext
        let session = try #require(context.fetch(FetchDescriptor<WorkoutSession>()).first { $0.id == id })
        #expect(session.originalWorkout?.entries.first?.setup.name == "Squat")
        #expect(session.currentWorkout?.entries.first?.setup.name == "Carry")
        #expect(session.currentWorkout?.entries.first?.setup.distance == 40.5 && session.currentWorkout?.entries.first?.setup.sets == 3)
        let logs = DataHelpers.logs(for: session, in: context)
        #expect(logs.count == 2 && logs[0].reps == [8,0,0] && logs[0].isRetained)
        #expect(logs[1].distances == [12.5,0,0] && logs[1].weightBasis == .perHand)
    }
    @Test func blankAdditionsProduceNoAnalyticsContributionAndRecordedEarlierSetsCountOnce() throws {
        let (store, workout, session, log) = try fixture(); let context = store.mainContext
        log.reps = [8,0,0]
        var replacement = setup("Smith Squat"); replacement.weight = 40
        let smith = try SessionWorkoutEditor.add(replacement, to: session, replacing: log, in: context); smith.reps = [10,0]
        _ = try SessionWorkoutEditor.add(setup("Bench Press"), to: session, in: context)
        _ = try SessionWorkoutEditor.add(setup("Carry", type: .distance), to: session, in: context)
        try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 500, updateWorkout: false, in: context)
        let samples = try AnalyticsDataSource.samples(in: context)
        #expect(samples.observations.map(\.name).sorted() == ["Smith Squat","Squat"])
        #expect(samples.sessions.first?.volume == 1040.0)
        #expect(samples.sessions.first?.volumeComplete == true)
        let plan = try #require(context.fetch(FetchDescriptor<WorkoutPlan>()).first)
        let points = AnalyticsDataSource.cycles(for: plan, in: context)
        #expect(points.count == 1)
        #expect(points.first?.contributions["Bench Press"] == nil)
        #expect(DataHelpers.exercises(for: workout, in: context).count == 1)
    }
    @Test func legacyInitializationIsOptionalTransactionalAndDoesNotChangeResults() throws {
        let (store, workout, session, log) = try fixture(); let context = store.mainContext
        session.originalWorkoutData = nil; session.currentWorkoutData = nil; log.sessionEntryId = nil
        log.reps = [8,7,0]; try context.save()
        do { try SessionWorkoutEditor.initialize(session, workout: workout, in: context, save: { _ in throw Failure.save }); Issue.record("Expected failure") } catch {}
        #expect(session.originalWorkoutData == nil && log.sessionEntryId == nil && log.reps == [8,7,0])
        try SessionWorkoutEditor.initialize(session, workout: workout, in: context)
        #expect(log.sessionEntryId != nil && session.setupChanges.isEmpty && log.reps == [8,7,0])
        context.delete(workout); try context.save()
        #expect(SessionWorkoutEditor.promotionBlockReason(for: session, in: context)?.contains("deleted") == true)
        try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 500, updateWorkout: false, in: context)
        #expect(session.isCompleted && log.reps == [8,7,0])
    }

    @Test func failedPromotionRestoresExactOptionalTemplateFields() throws {
        let (store, workout, session, log) = try fixture(); let context = store.mainContext
        let exercise = try #require(DataHelpers.exercises(for: workout, in: context).first)
        exercise.notes = ""; exercise.targetDistanceMeters = 5; exercise.targetDurationSeconds = 9
        exercise.trackingTypeRaw = nil; exercise.weightBasisRaw = nil
        exercise.usesBodyweightOverride = nil; exercise.bodyweightFactorOverride = nil; exercise.bodyweightKgOverride = nil
        let snapshot = SessionWorkoutDraft(workout: workout, exercises: [exercise])
        session.originalWorkout = snapshot; session.currentWorkout = snapshot
        log.reps = [8,0,0]; try context.save(); try SessionWorkoutEditor.addSet(to: log, in: context)
        do { try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 500, updateWorkout: true, in: context, save: { _ in throw Failure.save }); Issue.record("Expected failure") } catch {}
        #expect(exercise.notes == "" && exercise.targetDistanceMeters == 5 && exercise.targetDurationSeconds == 9)
        #expect(exercise.trackingTypeRaw == nil && exercise.weightBasisRaw == nil && exercise.usesBodyweightOverride == nil)
        #expect(exercise.bodyweightFactorOverride == nil && exercise.bodyweightKgOverride == nil && exercise.numberOfSets == 3)
        #expect(log.reps == [8,0,0,0] && !session.isCompleted)
    }

}
