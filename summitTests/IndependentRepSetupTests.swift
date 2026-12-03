import Foundation
import SwiftData
import Testing
@testable import summit

@MainActor struct IndependentRepSetupTests {
    private func makeLog(_ mode: RepEntryMode = .total, basis: ExerciseWeightBasis = .total, weight: Double = 36, reps: [Int] = [8]) -> ExerciseLog {
        ExerciseLog(definition: ExerciseDefinition(name: "Example"), weight: weight, reps: reps,
                    weightBasis: basis, repEntryMode: mode, repCalculationVersion: 2)
    }
    private func store() throws -> ModelContainer {
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self, Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    }
    @Test func equivalentDumbbellAndTotalEntriesShareAnalytics() {
        let total = makeLog()
        let pair = makeLog(basis: .perHand)
        #expect(total.historyKey == pair.historyKey)
        #expect(total.liftingVolume == 288 && pair.liftingVolume == 288)
        #expect(abs(total.estimatedOneRepMax - 45.6) < 0.0001)
        #expect(total.estimatedOneRepMax == pair.estimatedOneRepMax)
        #expect(pair.loadSummary(unit: .kg) == "2 × 18 kg · 36 kg total")
        #expect(pair.weightBasis == .perHand && pair.weight / pair.weightBasis.multiplier == 18)
        #expect(abs(WeightUnit.lb.toKg(WeightUnit.lb.fromKg(pair.weight / 2)) * 2 - 36) < 0.0001)
    }
    @Test func splitSquatUsesBothDumbbellsAndActualSideReps() {
        let squat = makeLog(.eachSide, basis: .perHand, reps: [0])
        squat.updateSideSet(SideSet(left: .init(reps: 5), right: .init(reps: 8)), at: 0)
        #expect(squat.liftingVolume == 468)
        #expect(abs(squat.estimatedOneRepMax - 43.8) < 0.0001)
        #expect(squat.completedSetCount == 1 && squat.recordedSetCount == 1)
        #expect(squat.performanceSummary(unit: .kg).contains("L 5 reps · R 8 reps"))
        #expect(squat.repAnalyticsMode == .perSide)
        let total = makeLog(.eachSide, reps: [0])
        total.updateSideSet(squat.sideSet(at: 0), at: 0)
        #expect(total.historyKey == squat.historyKey && total.liftingVolume == squat.liftingVolume && total.estimatedOneRepMax == squat.estimatedOneRepMax)
    }
    @Test func bestPairNeverCombinesDifferentSetsOrAddsSideReps() {
        let value = makeLog(.eachSide, reps: [0,0])
        value.updateSideSet(SideSet(left: .init(reps: 12), right: .init(reps: 5)), at: 0)
        value.updateSideSet(SideSet(left: .init(reps: 7), right: .init(reps: 11)), at: 1)
        #expect(abs(value.estimatedOneRepMax - 46.8) < 0.0001) // Average of 7 and 11 in the second pair, not best sides across different sets.
        #expect(value.liftingVolume == 1260)
    }
    @Test func pendingAndSkippedSidesDoNotCreateStrengthEstimates() {
        let value = makeLog(.eachSide, weight: 25, reps: [0])
        value.updateSideSet(SideSet(left: .init(reps: 8)), at: 0)
        #expect(value.recordedSetCount == 1 && value.completedSetCount == 0)
        #expect(value.liftingVolume == 200 && !value.eligibleForDetailedStrength)
        var pair = value.sideSet(at: 0); pair.right.notPerformed = true
        value.updateSideSet(pair, at: 0)
        #expect(value.completedSetCount == 1 && !value.eligibleForDetailedStrength)
        #expect(value.estimatedOneRepMax == 0 && value.liftingVolume == 200)
        pair.right.notPerformed = false; pair.right.reps = 7
        value.updateSideSet(pair, at: 0)
        #expect(value.eligibleForDetailedStrength)
        pair.left.reps = nil; value.updateSideSet(pair, at: 0)
        #expect(value.completedSetCount == 0 && value.liftingVolume == 175)
    }
    @Test func historicalEachSideMeaningRemainsUnchanged() throws {
        let old = ExerciseLog(definition: ExerciseDefinition(name: "Row"), weight: 18, reps: [8], repEntryMode: .eachSide)
        #expect(old.repCalculationVersion == nil && old.repAnalyticsMode == .legacyEachSide)
        #expect(old.liftingVolume == 288 && abs(old.estimatedOneRepMax - 22.8) < 0.0001)
        var draft = ExerciseSetupDraft(); draft.name = "Row"
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(draft)) as? [String: Any])
        json.removeValue(forKey: "repCalculationVersion")
        let decoded = try JSONDecoder().decode(ExerciseSetupDraft.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.repCalculationVersion == nil)
        #expect(old.historyKey != makeLog(.eachSide).historyKey)
    }
    @Test func setupPersistenceSuggestionsAndPlanUseSameCanonicalLoad() throws {
        let container = try store(); let context = container.mainContext
        let plan = WorkoutPlan(name: "Plan"); context.insert(plan)
        let workout = Workout(name: "Push", planId: plan.id); context.insert(workout)
        let definition = ExerciseDefinition(name: "Press"); context.insert(definition)
        var setup = ExerciseSetupDraft(); setup.name = "Press"; setup.weight = 36; setup.weightBasis = .perHand
        let template = Exercise(definition: definition, targetWeight: 0, targetRepsMin: 6, targetRepsMax: 8, numberOfSets: 3, workout: workout)
        setup.apply(to: template); context.insert(template)
        let session = DataHelpers.startSession(for: workout, in: context)
        let log = try #require(DataHelpers.logs(for: session, in: context).first)
        #expect(log.weight == 36 && log.weightBasis == .perHand && log.repCalculationVersion == 2 && log.reps == [0,0,0])
        log.reps = [8,0,0]
        try SessionWorkoutEditor.finish(session, endingAt: .now, duration: 600, updateWorkout: false, in: context)
        let cycle = try #require(AnalyticsDataSource.cycles(for: plan, in: context).first)
        #expect(cycle.volume == log.liftingVolume && cycle.strengthScore == log.estimatedOneRepMax)
        let suggested = SessionWorkoutEditor.suggestion(for: "Press", in: context).0
        #expect(suggested.weight == 36 && suggested.weightBasis == .perHand && suggested.repCalculationVersion == 2)
        let reopened = ModelContext(container)
        let saved = try #require(reopened.fetch(FetchDescriptor<ExerciseLog>()).first)
        #expect(saved.weightBasis == .perHand && saved.repCalculationVersion == 2 && saved.estimatedOneRepMax == log.estimatedOneRepMax)
    }
    @Test func planStrengthAndVolumeMatchAcrossBasesAndDoNotHidePendingSides() throws {
        let container = try store(); let context = container.mainContext
        let plan = WorkoutPlan(name: "Plan"); context.insert(plan)
        let workout = Workout(name: "Mixed", planId: plan.id); context.insert(workout)
        let press = ExerciseDefinition(name: "Press"); let squat = ExerciseDefinition(name: "Split squat")
        context.insert(press); context.insert(squat)
        for index in 0..<3 {
            let date = Date().addingTimeInterval(Double(index - 3) * 86400)
            let session = WorkoutSession(date: date, isCompleted: true, workoutTemplateId: workout.id,
                                         workoutTemplateName: workout.name, workoutPlanId: plan.id, workoutPlanName: plan.name)
            context.insert(session)
            let basis: ExerciseWeightBasis = index == 0 ? .perHand : .total
            context.insert(ExerciseLog(definition: press, weight: 36, reps: [8], session: session,
                                       weightBasis: basis, repCalculationVersion: 2))
            let legs = ExerciseLog(definition: squat, weight: 36, reps: [0], session: session,
                                   weightBasis: basis, repEntryMode: .eachSide, repCalculationVersion: 2)
            legs.updateSideSet(SideSet(left: .init(reps: 8), right: .init(reps: index == 2 ? nil : 7)), at: 0)
            context.insert(legs)
        }
        try context.save()
        let cycles = AnalyticsDataSource.cycles(for: plan, in: context)
        #expect(cycles.count == 3)
        #expect(abs(cycles[0].strengthScore - 90.6) < 0.0001 && cycles[0].volume == 828)
        #expect(cycles[0].strengthScore == cycles[1].strengthScore && cycles[0].volume == cycles[1].volume)
        #expect(cycles[0].signature == cycles[1].signature && AnalyticsOverview.comparable(Array(cycles.prefix(2))))
        #expect(cycles[2].volume == 576 && !cycles[2].hasStrengthData && !cycles[2].reliable)
    }

    @Test func averageUsesActualSideEstimatesIncludingDifferentLoads() {
        let value = makeLog(.eachSide, reps: [0])
        value.updateSideSet(SideSet(left: .init(reps: 8, weightKg: 20), right: .init(reps: 5, weightKg: 36)), at: 0)
        let expected = (20.0 * (1 + 8.0 / 30) + 36.0 * (1 + 5.0 / 30)) / 2
        #expect(abs(value.estimatedOneRepMax - expected) < 0.0001)
        #expect(value.liftingVolume == 340)
        #expect(value.strengthSetSummary(unit: .kg).contains("L 20 kg × 8 reps · R 36 kg × 5 reps"))
    }

}
