import Foundation
import SwiftData
import Testing
@testable import summit

@MainActor
struct ExerciseTrackingTests {
    private func container() throws -> ModelContainer {
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self,
                             Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    }
    private func session(workout: Workout = Workout(name: "Legs"), completed: Bool = false, date: Date = .now) -> WorkoutSession {
        WorkoutSession(date: date, isCompleted: completed, workoutTemplateId: workout.id,
                       workoutTemplateName: workout.name, workoutPlanId: workout.planId ?? UUID(), workoutPlanName: "Plan")
    }

    @Test func absentFieldsKeepLegacyRepsAndBodyweightEstimates() {
        let log = ExerciseLog(definition: ExerciseDefinition(name: "Pull-up"), weight: 5, reps: [8, 6],
                              usesBodyweight: true, bodyweightKg: 75, bodyweightFactor: 0.9)
        log.trackingTypeRaw = nil; log.weightBasisRaw = nil
        #expect(log.trackingType == .reps)
        #expect(log.weightBasis == .total)
        #expect(log.setCount == 2 && log.recordedSetCount == 2)
        #expect(log.effectiveLoad == 72)
        #expect(log.estimatedOneRepMax == 72 * (1 + Double(8)/30))
    }

    @Test func measurementsStaySeparateAndInvalidValuesDoNotReplaceRecordedSets() {
        let log = ExerciseLog(definition: ExerciseDefinition(name: "Carry"), weight: 50, reps: [],
                              trackingType: .distance, weightBasis: .perHand, distances: [12.5, 0])
        #expect(log.setValues == [12.5, 0])
        #expect(log.reps.isEmpty && log.durations.isEmpty)
        #expect(log.recordedSetCount == 1)
        log.setValues = [Double.nan]
        #expect(log.distances == [12.5, 0])
        log.setValues = [-2]
        #expect(log.distances == [12.5, 0])
        #expect(log.estimatedOneRepMax == 0 && log.bestSet == nil)
        #expect(!AnalyticsDataSource.validForInsight(log))
        #expect(log.performanceSummary(unit: .kg).contains("25 kg per hand · 50 kg total"))
        #expect(log.performanceSummary(unit: .lb).contains("55.1 lb per hand"))
    }

    @Test func durationFormattingAndUnweightedSets() {
        let log = ExerciseLog(definition: ExerciseDefinition(name: "Plank"), weight: 0, reps: [],
                              trackingType: .time, durations: [45, 125, 0])
        #expect(log.setValues == [45, 125, 0])
        #expect(log.recordedSetCount == 2)
        #expect(log.setsSummary.contains("2:05"))
        #expect(log.setsSummary.contains("Set 3: —"))
        log.setValues = [0, 0, 0]
        #expect(!log.hasRecordedSets)
    }

    @Test func startSessionSnapshotsTypesUsesMatchingHistoryAndResumes() throws {
        let store = try container(); let context = store.mainContext
        let workout = Workout(name: "Legs"); let definition = ExerciseDefinition(name: "Carry")
        context.insert(workout); context.insert(definition)
        let exercise = Exercise(definition: definition, targetWeight: 50, targetRepsMin: 6, targetRepsMax: 8,
                                numberOfSets: 3, workout: workout, trackingType: .distance, weightBasis: .perHand, targetDistanceMeters: 40)
        context.insert(exercise)
        let previous = session(workout: workout, completed: true, date: .now.addingTimeInterval(-86400))
        context.insert(previous)
        context.insert(ExerciseLog(definition: definition, weight: 200, reps: [8], session: previous))
        context.insert(ExerciseLog(definition: definition, weight: 60, reps: [], session: previous,
                                   trackingType: .distance, weightBasis: .total, distances: [30]))
        try context.save()
        let active = DataHelpers.startSession(for: workout, in: context)
        let log = try #require(DataHelpers.logs(for: active, in: context).first)
        #expect(log.weight == 60 && log.weightBasis == .perHand)
        #expect(log.distances == [0, 0, 0] && log.reps.isEmpty)
        log.distances = [40, 0, 0]
        SessionTimingLifecycle.recordFirstSet(in: active)
        try context.save()
        #expect(DataHelpers.startSession(for: workout, in: context).id == active.id)
        exercise.trackingType = .time; exercise.weightBasis = .total
        #expect(log.trackingType == .distance && log.weightBasis == .perHand)
        #expect(DataHelpers.suggestedTargetWeight(for: definition, trackingType: .reps, in: context) == 200)
        withExtendedLifetime(store) {}
    }

    @Test func timeOnlyWorkoutStartsOnceAndKeepsRecordedValuesOnReopen() throws {
        let store = try container(); let context = store.mainContext
        let workout = Workout(name: "Holds"); context.insert(workout)
        let definition = ExerciseDefinition(name: "Plank"); context.insert(definition)
        context.insert(Exercise(definition: definition, targetWeight: 0, targetRepsMin: 6, targetRepsMax: 8,
                                numberOfSets: 2, workout: workout, trackingType: .time, targetDurationSeconds: 45))
        try context.save()
        let active = DataHelpers.startSession(for: workout, in: context)
        let log = try #require(DataHelpers.logs(for: active, in: context).first)
        #expect(log.durations == [0, 0] && log.reps.isEmpty)
        let first = active.date.addingTimeInterval(60)
        log.durations = [45, 0]
        SessionTimingLifecycle.recordFirstSet(in: active, now: first)
        SessionTimingLifecycle.recordFirstSet(in: active, now: first.addingTimeInterval(30))
        try context.save()
        #expect(active.timingStart == first && active.date == first)
        #expect(DataHelpers.startSession(for: workout, in: context).id == active.id)
        #expect(DataHelpers.logs(for: active, in: context).first?.durations == [45, 0])
        withExtendedLifetime(store) {}
    }

    @Test func cleanupProtectsDistanceAndTimeAndDeletesOnlyEmptyDraft() throws {
        let store = try container(); let context = store.mainContext
        let definition = ExerciseDefinition(name: "Movement"); context.insert(definition)
        for (type, values) in [(ExerciseTrackingType.distance, [20.5]), (.time, [45.0]), (.distance, [0.0])] {
            let draft = session(); context.insert(draft)
            let log = ExerciseLog(definition: definition, weight: 0, reps: [], session: draft, trackingType: type)
            log.setValues = values; context.insert(log)
        }
        try context.save()
        try DataHelpers.discardUnrecordedSessions(in: context)
        #expect(try context.fetch(FetchDescriptor<WorkoutSession>()).count == 2)
        #expect(try context.fetch(FetchDescriptor<ExerciseLog>()).count == 2)
        withExtendedLifetime(store) {}
    }

    @Test func mixedAnalyticsExcludeCarryFromVolumeAndStrength() throws {
        let store = try container(); let context = store.mainContext
        let plan = WorkoutPlan(name: "Plan"); context.insert(plan)
        let workout = Workout(name: "Legs", planId: plan.id); context.insert(workout)
        let completed = session(workout: workout, completed: true); context.insert(completed)
        let squat = ExerciseDefinition(name: "Squat"); let carry = ExerciseDefinition(name: "Carry")
        context.insert(squat); context.insert(carry)
        context.insert(ExerciseLog(definition: squat, weight: 60, reps: [8, 6], session: completed))
        context.insert(ExerciseLog(definition: carry, weight: 50, reps: [], session: completed,
                                   trackingType: .distance, distances: [40, 30]))
        try context.save()
        let data = try AnalyticsDataSource.samples(in: context)
        #expect(data.observations.count == 1)
        #expect(data.sessions.first?.volume == 840)
        #expect(data.sessions.first?.volumeComplete == true)
        let cycles = AnalyticsDataSource.cycles(for: plan, in: context)
        #expect(cycles.count == 1)
        #expect(cycles.first?.volume == 840)
        #expect(cycles.first?.strengthScore == 76)
        #expect(cycles.first?.reliable == true)
        withExtendedLifetime(store) {}
    }

    @Test func carryOnlyAnalyticsRetainActivityWithoutInventingLiftingMetrics() throws {
        let store = try container(); let context = store.mainContext
        let plan = WorkoutPlan(name: "Carry"); context.insert(plan)
        let workout = Workout(name: "Carries", planId: plan.id); context.insert(workout)
        let completed = session(workout: workout, completed: true); context.insert(completed)
        let definition = ExerciseDefinition(name: "Carry"); context.insert(definition)
        context.insert(ExerciseLog(definition: definition, weight: 50, reps: [], session: completed,
                                   trackingType: .distance, distances: [40]))
        try context.save()
        let data = try AnalyticsDataSource.samples(in: context)
        #expect(data.sessions.count == 1 && data.observations.isEmpty)
        #expect(data.sessions.first?.volumeComplete == false)
        #expect(AnalyticsDataSource.cycles(for: plan, in: context).isEmpty)
        withExtendedLifetime(store) {}
    }

    @Test func measuredAnalyticsFilterLoadTypePeriodAndIncompleteSessions() {
        let now = Date()
        let definition = ExerciseDefinition(name: "Carry")
        let completed = session(completed: true, date: now)
        let carry = ExerciseLog(definition: definition, weight: 50, reps: [], session: completed,
                                trackingType: .distance, weightBasis: .perHand, distances: [40, 30, 0])
        let heavier = ExerciseLog(definition: definition, weight: 60, reps: [], session: completed,
                                  trackingType: .distance, distances: [20])
        let hold = ExerciseLog(definition: definition, weight: 50, reps: [], session: completed,
                               trackingType: .time, durations: [45])
        let unfinished = ExerciseLog(definition: definition, weight: 50, reps: [], session: session(),
                                     trackingType: .distance, distances: [100])
        #expect(MeasuredExerciseSample(unfinished) == nil)
        let samples = [carry, heavier, hold].compactMap(MeasuredExerciseSample.init)
        let filtered = MeasuredExerciseSample.matching(samples, type: .distance, load: 50, from: now.addingTimeInterval(-1), through: now)
        #expect(filtered.count == 1)
        #expect(filtered.first?.longest == 40 && filtered.first?.total == 70)
        #expect(MeasuredExerciseSample.matching(samples, type: .distance, load: nil, from: now.addingTimeInterval(-1), through: now).count == 2)
    }

    @Test func clipboardPreservesTrackingSettings() {
        let template = ExerciseTemplate(name: "Carry", targetWeight: 50, targetRepsMin: 6, targetRepsMax: 8,
                                        numberOfSets: 3, notes: "10 m strip", trackingType: .distance,
                                        weightBasis: .perHand, targetDistanceMeters: 40)
        let clipboard = ClipboardStore(); clipboard.setExercises([template])
        #expect(clipboard.exercises.first?.trackingType == .distance)
        #expect(clipboard.exercises.first?.weightBasis == .perHand)
        #expect(clipboard.exercises.first?.targetDistanceMeters == 40)
    }
}
