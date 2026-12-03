import Foundation
import Testing
@testable import summit

@MainActor struct DistanceAnalyticsTests {
    private func sample(weight: Double, distances: [Double], completed: Bool = true, type: ExerciseTrackingType = .distance) -> MeasuredExerciseSample? {
        let session = WorkoutSession(isCompleted: completed, workoutTemplateId: UUID(), workoutTemplateName: "Carries", workoutPlanId: UUID(), workoutPlanName: "")
        let log = ExerciseLog(definition: ExerciseDefinition(name: "Carry"), weight: weight, reps: [], session: session,
                              trackingType: type, weightBasis: .perHand, distances: distances, durations: [60])
        return MeasuredExerciseSample(log)
    }
    @Test func volumeRewardsWeightOrDistanceAndTotalsEverySet() throws {
        let light = try #require(sample(weight: 40, distances: [40,40,0]))
        let heavier = try #require(sample(weight: 50, distances: [40,40]))
        let longer = try #require(sample(weight: 40, distances: [60,40]))
        #expect(DistanceAnalytics.points([light],mode:.volume,distance:nil,load:nil).first?.value == 1600)
        #expect(DistanceAnalytics.points([heavier],mode:.volume,distance:nil,load:nil).first?.value == 2000)
        #expect(DistanceAnalytics.points([longer],mode:.volume,distance:nil,load:nil).first?.value == 2400)
        #expect(DistanceAnalytics.totalVolume([light,heavier,longer]) == 11200)
        #expect(heavier.basis == .perHand) // Canonical 50 kg already combines both hands; never double it.
        #expect(abs(WeightUnit.lb.fromKg(2000) - WeightUnit.lb.fromKg(50) * 40) < 0.000001)
    }
    @Test func weightFilterUsesActualMatchingSetsNotLongestOnly() throws {
        let both = try #require(sample(weight: 60, distances: [60,40,0]))
        let longerOnly = try #require(sample(weight: 80, distances: [60]))
        let points = DistanceAnalytics.points([both,longerOnly],mode:.weight,distance:40,load:nil)
        #expect(points.count == 1 && points.first?.value == 60 && points.first?.distance == 40)
        #expect(DistanceAnalytics.points([both],mode:.weight,distance:50,load:nil).isEmpty)
        let fractional = try #require(sample(weight: 20, distances: [40.5]))
        #expect(DistanceAnalytics.points([fractional],mode:.weight,distance:40.5,load:nil).count == 1)
    }
    @Test func loadFilterAndUnweightedDistanceRemainAvailable() throws {
        let zero = try #require(sample(weight:0,distances:[100,200]))
        let loaded = try #require(sample(weight:60,distances:[40,60]))
        #expect(DistanceAnalytics.points([zero,loaded],mode:.distance,distance:nil,load:60).first?.value == 60)
        #expect(DistanceAnalytics.points([zero],mode:.distance,distance:nil,load:0).first?.value == 200)
        #expect(DistanceAnalytics.points([zero],mode:.volume,distance:nil,load:nil).isEmpty)
        #expect(DistanceAnalytics.points([zero,loaded],mode:.distance,distance:nil,load:nil).count == 2)
    }
    @Test func blanksIncompleteTimeAndInvalidLoadsDoNotCreateCarryObservations() throws {
        #expect(sample(weight:40,distances:[0,0]) == nil)
        #expect(sample(weight:40,distances:[40],completed:false) == nil)
        #expect(sample(weight: -1,distances:[40]) == nil)
        let timed = try #require(sample(weight:40,distances:[],type:.time))
        #expect(DistanceAnalytics.points([timed],mode:.volume,distance:nil,load:nil).isEmpty)
        #expect(DistanceAnalytics.totalVolume([timed]) == 0)
        #expect(timed.longest == 60)
    }
}
