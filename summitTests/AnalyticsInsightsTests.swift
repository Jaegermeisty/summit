import Foundation
import SwiftData
import Testing
@testable import summit

struct AnalyticsInsightsTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }
    func date(_ daysAgo: Int) -> Date { now.addingTimeInterval(Double(-daysAgo) * 86400) }
    func observation(_ day: Int, _ value: Double, key: String = "row") -> AnalyticsObservation {
        .init(key: key, name: key, date: date(day), estimate: value)
    }
    func overview(_ values: [AnalyticsObservation] = [], sessions: [AnalyticsSessionSample] = [], plans: [AnalyticsPlanSample] = [], period: AnalyticsPeriod = .month) -> AnalyticsOverview {
        .init(observations: values, samples: sessions, plans: plans, period: period, now: now, calendar: calendar)
    }
    @Test func trendUsesMediansAndDoesNotReactToSingleOutlier() {
        let values = [observation(29,100), observation(25,100), observation(21,100), observation(7,100), observation(4,100), observation(1,300)]
        #expect(!overview(values).insights.contains { $0.kind == .strength })
        let increasing = Array(values.prefix(3)) + [observation(7,108), observation(4,110), observation(1,112)]
        let trend = overview(increasing).insights.first { $0.kind == .strength }
        #expect(abs((trend?.value ?? 0) - 10) < 0.0001)
        #expect(trend?.baseline == 100)
        #expect(trend?.latest == 110)
    }
    @Test func sparseSameDayAndDifferentConventionsDoNotCreateTrend() {
        #expect(!overview((0..<8).map { observation(1, Double(100 + $0)) }).insights.contains { $0.kind == .strength })
        let split = [observation(29,100), observation(25,100), observation(21,100), observation(7,110,key:"body"),observation(4,110,key:"body"),observation(1,110,key:"body")]
        #expect(!overview(split).insights.contains { $0.kind == .strength })
    }
    @Test func invalidAndFutureEstimatesAreIgnored() {
        #expect(overview([observation(-1, 100), observation(1,.nan),observation(2,.infinity),observation(3,0)]).insights.isEmpty)
        #expect(AnalyticsOverview.percentage(from: 0, to: 100) == nil)
        #expect(AnalyticsOverview.percentage(from: .infinity, to: 100) == nil)
    }
    @Test func stableNeedsFourDaysSpanningTwoWeeks() {
        #expect(overview([observation(20,100),observation(15,101),observation(7,100),observation(1,101)]).insights.contains { $0.kind == .stable })
        #expect(!overview([observation(4,100),observation(3,101),observation(2,100),observation(1,101)]).insights.contains { $0.kind == .stable })
    }
    @Test func recordsNeedPriorHistoryAndCountEachExerciseOnce() {
        #expect(overview([observation(2,100), observation(1,110)]).newHighs == 0)
        #expect(overview([observation(60,100),observation(50,100),observation(40,100),observation(10,102),observation(1,105)]).newHighs == 1)
    }
    func sample(_ days: Int, _ volume: Double = 100, valid: Bool = true, complete: Bool = true) -> AnalyticsSessionSample {
        .init(date: date(days), completed: complete, volume: volume, volumeComplete: valid)
    }
    @Test func comparisonsUseDisjointWindowsAndRequireCoverage() {
        let samples = [sample(60), sample(50), sample(40), sample(30,200),sample(20,200),sample(1,200)]
        let result = overview(sessions: samples)
        #expect(result.sessions == 3)
        #expect(result.volume == 600)
        #expect(result.insights.first { $0.kind == .volume }?.value == 100)
        #expect(!overview(sessions: Array(samples.dropFirst())).insights.contains { $0.kind == .volume })
        #expect(!overview(sessions: samples + [sample(2,0,valid:false)]).insights.contains { $0.kind == .volume })
        #expect(!overview(sessions: samples,period:.all).insights.contains { $0.kind == .volume })
    }
    @Test func snapshotExcludesFutureAndIncompleteSessions() {
        let result = overview(sessions: [sample(1),sample(-1),sample(2,complete:false),sample(40)])
        #expect(result.sessions == 1)
        #expect(result.volume == 100)
        #expect(overview().volume == nil)
        #expect(overview(sessions:[sample(1)],period:.all).perWeek == nil)
    }
    @Test func planProgressRequiresComparableAndIncreasingCycles() {
        func points(_ signature: String) -> [PlanMetricPoint] {
            [.init(date:date(20),volume:100,strengthScore:100,signature:"same",reliable:true),
             .init(date:date(10),volume:110,strengthScore:110,signature:"same",reliable:true),
             .init(date:date(1),volume:120,strengthScore:120,signature:signature,reliable:true)]
        }
        #expect(overview(plans:[.init(name:"Plan",points:points("same"))]).insights.contains { $0.kind == .plan })
        #expect(!overview(plans:[.init(name:"Plan",points:points("changed"))]).insights.contains { $0.kind == .plan })
    }
    @Test func driversRankSignedContributionsAndSuppressChangedComposition() {
        let a = PlanMetricPoint(date:date(10),volume:100,strengthScore:200,signature:"same",contributions:["A":100,"B":100],reliable:true)
        let b = PlanMetricPoint(date:date(1),volume:120,strengthScore:205,signature:"same",contributions:["A":110,"B":95],reliable:true)
        let drivers = AnalyticsOverview.drivers([a,b])
        #expect(drivers.map(\.delta) == [10,-5])
        var changed = b
        changed = PlanMetricPoint(date:b.date,volume:b.volume,strengthScore:b.strengthScore,signature:"different",contributions:b.contributions,reliable:true)
        #expect(AnalyticsOverview.drivers([a,changed]).isEmpty)
    }
    @Test func decliningTrendAndFrequencyAreFactual() {
        let falling = [observation(29,110),observation(25,110),observation(21,110),observation(7,100),observation(4,100),observation(1,100)]
        #expect((overview(falling).insights.first { $0.kind == .strength }?.value ?? 0) < 0)
        let samples = [sample(60),sample(50),sample(40),sample(29),sample(25),sample(20),sample(15),sample(10),sample(1)]
        let rate = overview(sessions:samples).insights.first { $0.kind == .frequency }
        #expect(rate?.value == 1.4)
    }
    @Test func periodLengthsAndAllAreExplicit() {
        #expect(AnalyticsPeriod.quarter.days == 90)
        #expect(AnalyticsPeriod.half.days == 180)
        #expect(AnalyticsPeriod.year.days == 365)
        #expect(AnalyticsPeriod.all.start(now:now,calendar:calendar) == .distantPast)
    }

    @Test func mascotStatesFollowActivityAndPositiveEvidence() {
        #expect(overview().mascotState == .resting)

        let steady = (0..<8).map { sample($0 * 3 + 1) }
        #expect(overview(sessions: steady).mascotState == .walking)

        let improving = [observation(29,100), observation(25,100), observation(21,100),
                         observation(7,105), observation(4,106), observation(1,107)]
        #expect(overview(improving, sessions: steady).mascotState == .winning)

        let modest = [observation(29,100), observation(25,100), observation(21,100),
                      observation(7,102), observation(4,103), observation(1,104)]
        #expect(overview(modest, sessions: steady).mascotState == .running)
    }
}

@MainActor
struct AnalyticsDataSourceTests {
    @Test func cycleFormulaKeepsLatestRepeatAndDiscardsIncompleteTail() throws {
        let schema = Schema([WorkoutPlan.self,Workout.self,PlanPhase.self,Exercise.self,ExerciseDefinition.self,WorkoutSession.self,ExerciseLog.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema:schema,isStoredInMemoryOnly:true)])
        let context = container.mainContext
        let plan = WorkoutPlan(name:"Plan")
        let a = Workout(name:"A",planId:plan.id)
        let b = Workout(name:"B",planId:plan.id)
        let def = ExerciseDefinition(name:"Row")
        context.insert(plan); context.insert(a); context.insert(b); context.insert(def)
        func add(_ workout: Workout, _ day: Int, _ load: Double, body: Bool = false) {
            let session = WorkoutSession(date:Date(timeIntervalSince1970:Double(day)*86400),isCompleted:true,workoutTemplateId:workout.id,workoutTemplateName:workout.name,workoutPlanId:plan.id,workoutPlanName:plan.name)
            context.insert(session)
            context.insert(ExerciseLog(definition:def,weight:load,reps:[6,5],usesBodyweight:body,bodyweightKg:70,bodyweightFactor:0.5,session:session))
        }
        add(a,1,50);add(a,2,60);add(b,3,10,body:true);add(a,4,200)
        try context.save()
        let points = AnalyticsDataSource.cycles(for:plan,in:context)
        #expect(points.count == 1)
        #expect(points.first?.strengthScore == 120) // 60*1.2 + ((70+10)*0.5)*1.2
        #expect(points.first?.volume == 1100) // (60 + 40) * (6+5)
        #expect(points.first?.date == Date(timeIntervalSince1970:3*86400))
        #expect(points.first?.reliable == true)
    }
    @Test func insightEligibilityDoesNotChangeLegacyZeroRepFormula() {
        let log = ExerciseLog(definition:ExerciseDefinition(name:"Press"),weight:60,reps:[0,0])
        #expect(log.estimatedOneRepMax == 60)
        #expect(!AnalyticsDataSource.validForInsight(log))
        log.reps = [15]
        #expect(log.estimatedOneRepMax == 90)
        #expect(!AnalyticsDataSource.validForInsight(log))
        log.reps = [8]
        #expect(AnalyticsDataSource.validForInsight(log))
    }
}
