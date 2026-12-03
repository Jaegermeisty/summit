import Foundation
import SwiftData
import Testing
@testable import summit

@MainActor struct SideTrackingTests {
    private func log(_ weight: Double = 25, _ reps: [Int] = [12,0,0]) -> ExerciseLog {
        ExerciseLog(definition: ExerciseDefinition(name: "Single-arm row"), weight: weight, reps: reps, repEntryMode: .eachSide)
    }
    @Test func pairedVolumeUsesOneMultiplierAndStrengthStaysPerSide() {
        let cable = log()
        #expect(cable.liftingVolume == 600)
        #expect(cable.estimatedOneRepMax == 35)
        #expect(cable.recordedSetCount == 1 && cable.completedSetCount == 1)
        let dumbbell = log(10,[12]); #expect(dumbbell.liftingVolume == 240)
        let bench = log(20,[10]); #expect(bench.liftingVolume == 400)
        let reverse = log(4,[12]); #expect(reverse.liftingVolume == 96)
        #expect(cable.performanceSummary(unit: .kg).contains("25 kg each side"))
        #expect(cable.performanceSummary(unit: .lb).contains("55.1 lb each side"))
    }
    @Test func legacyAndSharedStackRemainUnchanged() {
        let facePull = ExerciseLog(definition: ExerciseDefinition(name: "Face pull"), weight: 25, reps: [12])
        #expect(facePull.repEntryMode == .total && facePull.liftingVolume == 300)
        #expect(facePull.historyKey == "face pull|reps")
        #expect(log().historyKey != facePull.historyKey)
        #expect(log().repEntryModeRaw == "eachSide")
        facePull.repEntryModeRaw = nil
        #expect(facePull.estimatedOneRepMax == 35)
    }
    @Test func viewingSideDetailsDoesNotMutatePairedRecord() {
        let value = log(); let original = value.repsData
        let sides = value.sideSet(at: 0)
        #expect(sides.left.reps == 12 && sides.right.reps == 12)
        #expect(value.sideSetsData == nil && value.repsData == original && value.liftingVolume == 600)
    }
    @Test func unequalSidesAndOverridesUseActualContributions() {
        let value = log()
        value.updateSideSet(SideSet(left: SidePerformance(reps: 12), right: SidePerformance(reps: 10)), at: 0)
        #expect(value.liftingVolume == 550 && value.recordedSetCount == 1 && value.completedSetCount == 1)
        #expect(value.estimatedOneRepMax == 35 && value.setSummary(at: 0).contains("R 10 reps"))
        value.updateSideSet(SideSet(left: SidePerformance(reps: 10, weightKg: 20), right: SidePerformance(reps: 8, weightKg: 18)), at: 0)
        #expect(value.liftingVolume == 344)
        #expect(value.setsSummary(unit: .lb).contains("44.1 lb"))
        #expect(value.sideStrengthPerformance?.weight == 20)
        value.weight = 40 // Explicit overrides keep their meaning.
        #expect(value.liftingVolume == 344)
    }
    @Test func pendingSidesRemainRecordedWorkButNotCompletedPairs() {
        let value = log(25,[0,0,0])
        value.updateSideSet(SideSet(left: SidePerformance(reps: 12)), at: 0)
        #expect(value.hasRecordedSets && value.recordedSetCount == 1 && value.completedSetCount == 0)
        #expect(value.hasPendingSides && value.liftingVolume == 300 && !value.eligibleForDetailedStrength)
        var sides = value.sideSet(at: 0); sides.right.notPerformed = true
        value.updateSideSet(sides,at: 0)
        #expect(value.completedSetCount == 1 && !value.hasPendingSides && value.liftingVolume == 300)
        sides.left.reps = nil; value.updateSideSet(sides,at: 0)
        #expect(!value.hasRecordedSets && value.liftingVolume == 0)
    }
    @Test func bodyweightAndDistanceKeepExistingSemantics() {
        let pull = ExerciseLog(definition: ExerciseDefinition(name: "Pull-up"), weight: 0,reps:[8],usesBodyweight:true,bodyweightKg:80,repEntryMode:.eachSide)
        #expect(pull.repEntryMode == .total && pull.liftingVolume == 640)
        #expect(pull.sideStrengthPerformance == nil)
        let carry = ExerciseLog(definition: ExerciseDefinition(name: "Carry"), weight: 50, reps: [], trackingType: .distance, weightBasis: .perHand, distances: [40], repEntryMode: .eachSide)
        #expect(carry.repEntryMode == .total && carry.liftingVolume == 0)
        #expect(carry.performanceSummary(unit: .kg).contains("25 kg per hand"))
    }
    @Test func partialRepProtocolCanExcludeEstimatesWithoutLosingVolume() {
        let value = ExerciseLog(definition: ExerciseDefinition(name: "21s"),weight:20,reps:[21],strengthEstimateEnabled:false)
        #expect(value.estimatedOneRepMax == 0 && !value.eligibleForDetailedStrength)
        #expect(value.eligibleForLiftingVolume && value.liftingVolume == 420 && !AnalyticsDataSource.validForInsight(value))
    }
    @Test func oldDraftJSONDefaultsAndCopiesPreserveConvention() throws {
        var setup = ExerciseSetupDraft(); setup.name = "Wrist curl"; setup.weight = 10
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(setup)) as? [String:Any])
        json.removeValue(forKey: "repEntryMode"); json.removeValue(forKey:"strengthEstimateEnabled")
        let legacy = try JSONDecoder().decode(ExerciseSetupDraft.self,from:JSONSerialization.data(withJSONObject:json))
        #expect(legacy.sideMode == .total)
        setup.sideMode = .eachSide; setup.strengthEstimateEnabled = false
        let copy = try JSONDecoder().decode(ExerciseSetupDraft.self,from:JSONEncoder().encode(setup))
        #expect(copy.sideMode == .eachSide && copy.strengthEstimateEnabled == false && !copy.sameConfiguration(as:legacy))
    }
    @Test func persistenceSuggestionPromotionAndRollbackCarrySideMeaning() throws {
        let schema = Schema([WorkoutPlan.self,Workout.self,PlanPhase.self,ExerciseDefinition.self,Exercise.self,WorkoutSession.self,ExerciseLog.self,BodyWeightLog.self])
        let store = try ModelContainer(for:schema,configurations:[ModelConfiguration(schema:schema,isStoredInMemoryOnly:true)])
        let context=store.mainContext
        let workout=Workout(name:"Pull"); context.insert(workout)
        let definition=ExerciseDefinition(name:"Row"); context.insert(definition)
        let template=Exercise(definition:definition,targetWeight:25,targetRepsMin:10,targetRepsMax:15,numberOfSets:3,workout:workout,repEntryMode:.eachSide)
        context.insert(template)
        let session=DataHelpers.startSession(for:workout,in:context)
        let entry=try #require(DataHelpers.logs(for:session,in:context).first)
        #expect(entry.repEntryMode == .eachSide && entry.reps == [0,0,0])
        entry.reps=[12,0,0]
        entry.updateSideSet(SideSet(left:SidePerformance(reps:12),right:SidePerformance(reps:10)),at:0)
        let sides=entry.sideSetsData; let mode=entry.repEntryModeRaw
        enum Failure:Error { case save }
        var replacement=ExerciseSetupDraft(); replacement.name="Other row"
        do { _=try SessionWorkoutEditor.add(replacement,to:session,replacing:entry,in:context,save:{_ in throw Failure.save}); Issue.record("Expected failure") } catch {}
        #expect(entry.sideSetsData == sides && entry.repEntryModeRaw == mode && entry.liftingVolume == 550)
        try SessionWorkoutEditor.addSet(to:entry,in:context)
        try SessionWorkoutEditor.finish(session,endingAt:.now,duration:600,updateWorkout:true,in:context)
        #expect(template.repEntryMode == .eachSide && template.numberOfSets == 4)
        let suggested=SessionWorkoutEditor.suggestion(for:"Row",in:context).0
        #expect(suggested.sideMode == .eachSide && suggested.weight == 25 && suggested.sets == 1)
        let data=try AnalyticsDataSource.samples(in:context)
        #expect(data.sessions.first?.volume == 550.0)
        let reopened=ModelContext(store)
        let saved=try #require(reopened.fetch(FetchDescriptor<ExerciseLog>()).first)
        #expect(saved.repEntryMode == .eachSide && saved.sideSetsData == sides && saved.liftingVolume == 550)
    }
    @Test func analyticsAndSuggestionsSeparateConventionsAndExcludeUnfinishedWork() throws {
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self, Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        let store = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let context = store.mainContext
        let plan = WorkoutPlan(name: "Plan"); context.insert(plan)
        let workout = Workout(name: "Pull", planId: plan.id); context.insert(workout)
        let definition = ExerciseDefinition(name: "Row"); context.insert(definition)
        let completed = WorkoutSession(isCompleted: true, workoutTemplateId: workout.id, workoutTemplateName: workout.name, workoutPlanId: plan.id, workoutPlanName: plan.name)
        context.insert(completed)
        context.insert(ExerciseLog(definition: definition, weight: 50, reps: [12], session: completed))
        context.insert(ExerciseLog(definition: definition, weight: 25, reps: [12], session: completed, repEntryMode: .eachSide))
        let unfinished = WorkoutSession(date: .now.addingTimeInterval(60), workoutTemplateId: workout.id, workoutTemplateName: workout.name, workoutPlanId: plan.id, workoutPlanName: plan.name)
        context.insert(unfinished)
        context.insert(ExerciseLog(definition: definition, weight: 90, reps: [12], session: unfinished, repEntryMode: .eachSide))
        try context.save()
        let data = try AnalyticsDataSource.samples(in: context)
        #expect(data.observations.count == 2 && Set(data.observations.map(\.key)).count == 2)
        #expect(data.sessions.count == 1 && data.sessions.first?.volume == 1200)
        #expect(DataHelpers.suggestedTargetWeight(for: definition, in: context) == 50)
        #expect(DataHelpers.suggestedTargetWeight(for: definition, repEntryMode: .eachSide, in: context) == 25)
        let cycles = AnalyticsDataSource.cycles(for: plan, in: context)
        #expect(cycles.first?.strengthScore == 105 && cycles.first?.volume == 1200)
        let logs = DataHelpers.logs(for: completed, in: context)
        logs.forEach { $0.strengthEstimateEnabled = false }
        try context.save()
        let volumeOnly = AnalyticsDataSource.cycles(for: plan, in: context)
        #expect(volumeOnly.first?.volume == 1200 && volumeOnly.first?.hasStrengthData == false)
    }

}
