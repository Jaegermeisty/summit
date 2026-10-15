#if SUMMIT_SCREENSHOTS && !DEBUG
#error("Screenshot mode must never be enabled in a Release build.")
#endif

#if SUMMIT_SCREENSHOTS
import Foundation
import SwiftData
import SwiftUI

/// Compiled only into the separate screenshots bundle. Never opens default.store.
@MainActor
enum ScreenshotFixture {
    static let version = "training-history-v1"
    static func id(_ value: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", value))!
    }
    static let scenario: String = {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-summit-screenshot-scenario"), args.indices.contains(index + 1) else { return "home" }
        return args[index + 1]
    }()
    static let defaults: UserDefaults = {
        let suite = "com.mathias.summit.screenshots.preferences"
        let value = UserDefaults(suiteName: suite)!
        value.removePersistentDomain(forName: suite)
        value.set("Alex", forKey: "homeDisplayName")
        value.set(3, forKey: "homeWeeklyGoal")
        value.set(WeightUnit.kg.rawValue, forKey: WeightUnit.storageKey)
        return value
    }()
    static let container: ModelContainer = {
        do {
            if scenario.hasPrefix("editing-") { return try makeEditingContainer(recorded: scenario.contains("recorded")) }
            return try scenario.hasPrefix("tracking-") ? makeTrackingContainer() : makeContainer(includeDraft: scenario == "session")
        }
        catch { fatalError("Screenshot fixture failed: \(error)") }
    }()

    static func makeEditingContainer(recorded: Bool) throws -> ModelContainer {
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self,
                             Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let context = container.mainContext
        let plan = WorkoutPlan(id: id(1), name: "Training", isActive: true); context.insert(plan)
        let workout = Workout(id: id(10), name: "Legs", planId: plan.id); context.insert(workout)
        let squat = ExerciseDefinition(name: "Squat"); context.insert(squat)
        context.insert(Exercise(definition: squat, targetWeight: 80, targetRepsMin: 6, targetRepsMax: 8, numberOfSets: 3, notes: "Controlled lowering", workout: workout))
        let upper = Workout(name: "Upper", planId: plan.id); context.insert(upper)
        let chest = ExerciseDefinition(name: "Chest Press"); context.insert(chest)
        context.insert(Exercise(definition: chest, targetWeight: 45, targetRepsMin: 8, targetRepsMax: 12, numberOfSets: 3, workout: upper))
        let date = SummitClock.now.addingTimeInterval(-30 * 86400)
        let previous = WorkoutSession(date: date, isCompleted: true, completedAt: date.addingTimeInterval(1200), workoutTemplateId: upper.id, workoutTemplateName: upper.name, workoutPlanId: plan.id, workoutPlanName: plan.name)
        context.insert(previous); context.insert(ExerciseLog(definition: chest, weight: 60, reps: [10,8,0], session: previous))
        let active = DataHelpers.startSession(for: workout, in: context)
        let logs = DataHelpers.logs(for: active, in: context); active.id = id(9999)
        for log in logs { log.sessionId = active.id }
        if recorded {
            logs.first?.reps = [8,0,0]
            active.timingStartedAt = Date().addingTimeInterval(-600); active.timingStatus = "started"
        }
        try context.save(); return container
    }

    static func makeTrackingContainer() throws -> ModelContainer {
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self,
                             Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let context = container.mainContext
        let plan = WorkoutPlan(id: id(1), name: "Training", isActive: true)
        let workout = Workout(id: id(10), name: "Carry & Hold", planId: plan.id)
        context.insert(plan); context.insert(workout)
        let specs: [(String, ExerciseTrackingType, Double)] = [("Farmer's carry", .distance, 50), ("Plank", .time, 0), ("Pull-Up", .reps, 0)]
        for (index, spec) in specs.enumerated() {
            let definition = ExerciseDefinition(name: spec.0, usesBodyweight: spec.1 == .reps, lastBodyweightKg: 75)
            context.insert(definition)
            context.insert(Exercise(definition: definition, targetWeight: spec.2, targetRepsMin: 6, targetRepsMax: 8,
                                    numberOfSets: 3, notes: index == 0 ? "10 m strip · four lengths per set" : nil, orderIndex: index, workout: workout,
                                    trackingType: spec.1, weightBasis: index == 0 ? .perHand : .total,
                                    targetDistanceMeters: spec.1 == .distance ? 40 : nil, targetDurationSeconds: spec.1 == .time ? 45 : nil))
        }
        let exercises = workout.exercises.sorted { $0.orderIndex < $1.orderIndex }
        for index in 0..<8 {
            let date = SummitClock.now.addingTimeInterval(Double(index - 8) * 86400 * 3)
            let session = WorkoutSession(id: id(index == 7 ? 1069 : 1000 + index), date: date, isCompleted: true,
                                         completedAt: date.addingTimeInterval(1800), workoutTemplateId: workout.id,
                                         workoutTemplateName: workout.name, workoutPlanId: plan.id, workoutPlanName: plan.name)
            context.insert(session)
            for exercise in exercises {
                context.insert(ExerciseLog(definition: exercise.definition, weight: exercise.targetWeight, reps: exercise.trackingType == .reps ? [8, 7, 6] : [],
                                           usesBodyweight: exercise.trackingType == .reps, bodyweightKg: 75, orderIndex: exercise.orderIndex, session: session,
                                           trackingType: exercise.trackingType, weightBasis: exercise.weightBasis,
                                           distances: exercise.trackingType == .distance ? [Double(25 + index * 3), 30, 25] : [],
                                           durations: exercise.trackingType == .time ? [35 + index * 2, 40, 30] : []))
            }
        }
        let active = DataHelpers.startSession(for: workout, in: context)
        let activeLogs = DataHelpers.logs(for: active, in: context)
        active.id = id(9999)
        for log in activeLogs { log.sessionId = active.id }
        try context.save()
        return container
    }

    static func makeContainer(includeDraft: Bool = false) throws -> ModelContainer {
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self,
                             Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        let value = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let context = value.mainContext
        let calendar = SummitClock.calendar
        let now = SummitClock.now
        let plan = WorkoutPlan(id: id(1), name: "3-Day Split", planDescription: "My push, pull, and legs routine", createdAt: now.addingTimeInterval(-180 * 86400), isActive: true)
        context.insert(plan)
        let specs: [[(String, Double, String)]] = [
            [("Bench Press",60,"Pause briefly. Keep every rep controlled."),("Incline Dumbbell Press",22.5,""),("Shoulder Press",30,""),("Lateral Raise",8,""),("Triceps Pushdown",25,"")],
            [("Pull-Up",0,"Full range. Controlled lowering."),("Barbell Row",50,""),("Lat Pulldown",45,""),("Face Pull",15,""),("Biceps Curl",12.5,"")],
            [("Back Squat",80,"Brace before each rep."),("Romanian Deadlift",70,""),("Leg Press",120,""),("Leg Curl",30,""),("Calf Raise",40,"")]
        ]
        var workouts: [Workout] = []
        for (i, name) in ["Push Day","Pull Day","Leg Day"].enumerated() {
            let workout = Workout(id: id(10+i), name: name, orderIndex: i, planId: plan.id)
            context.insert(workout); workouts.append(workout)
            for (j, spec) in specs[i].enumerated() {
                let definition = ExerciseDefinition(id: id(100+i*10+j), name: spec.0, createdAt: plan.createdAt, usesBodyweight: spec.0 == "Pull-Up", bodyweightFactor: 1, lastBodyweightKg: spec.0 == "Pull-Up" ? 75 : 0)
                context.insert(definition)
                context.insert(Exercise(id: id(200+i*10+j), definition: definition, createdAt: plan.createdAt, targetWeight: spec.1, targetRepsMin: j == 0 ? 6 : 8, targetRepsMax: j == 0 ? 8 : 12, numberOfSets: 3, notes: spec.2.isEmpty ? nil : spec.2, orderIndex: j, workout: workout))
            }
        }
        let anchor = calendar.startOfDay(for: now)
        for week in 0..<24 {
            for day in 0..<3 {
                let date = calendar.date(byAdding: .day, value: -(23-week)*7 - (4-day*2), to: anchor)!
                let start = calendar.date(bySettingHour: 8, minute: 10, second: 0, of: date)!
                let duration = Double(45 + (week*3+day)%18) * 60
                let workout = workouts[day]
                let session = WorkoutSession(id: id(1000+week*3+day), date: start, isCompleted: true, completedAt: start.addingTimeInterval(duration), workoutTemplateId: workout.id, workoutTemplateName: workout.name, workoutPlanId: plan.id, workoutPlanName: plan.name)
                session.timingStartedAt = start
                context.insert(session)
                for exercise in workout.exercises.sorted(by: { $0.orderIndex < $1.orderIndex }) {
                    // Only Bench progresses materially; other lifts provide honest flat evidence.
                    let load = exercise.name == "Bench Press" ? 50 + Double(min(4, week/5))*2.5 : (exercise.name == "Leg Press" && week < 20 ? 112.5 : exercise.targetWeight)
                    let reps = exercise.orderIndex == 0 ? [week%4 == 2 && exercise.name == "Bench Press" ? 7 : 8, week%4 == 2 ? 6 : 7, 6] : [10,9,week%3 == 0 ? 8 : 9]
                    context.insert(ExerciseLog(id: id(2000+(week*3+day)*10+exercise.orderIndex), definition: exercise.definition, weight: load, reps: reps, usesBodyweight: exercise.definition.usesBodyweight, bodyweightKg: exercise.definition.usesBodyweight ? 75 : 0, notes: week == 23 && day == 0 && exercise.orderIndex == 0 ? "Steady reps. Keep this weight next session." : nil, orderIndex: exercise.orderIndex, session: session))
                }
            }
        }
        let second = WorkoutPlan(id: id(2), name: "Full Body Express", planDescription: "A shorter routine for busy weeks", createdAt: plan.createdAt.addingTimeInterval(86400), isActive: false)
        context.insert(second)
        context.insert(Workout(id: id(20), name: "Full Body A", orderIndex: 0, planId: second.id))
        if includeDraft {
            let workout = workouts[0]
            let start = now.addingTimeInterval(-20*60)
            let session = WorkoutSession(id: id(9999), date: start, workoutTemplateId: workout.id, workoutTemplateName: workout.name, workoutPlanId: plan.id, workoutPlanName: plan.name)
            session.timingStartedAt = start; session.timingStatus = "started"
            context.insert(session)
            for exercise in workout.exercises.sorted(by: { $0.orderIndex < $1.orderIndex }) {
                context.insert(ExerciseLog(id: id(9000+exercise.orderIndex), definition: exercise.definition, weight: exercise.targetWeight, reps: exercise.orderIndex == 0 ? [8,7,0] : [0,0,0], notes: nil, orderIndex: exercise.orderIndex, session: session))
            }
        }
        try context.save()
        return value
    }
}

/// Routes only to the real production views, inside the isolated container.
struct ScreenshotRootView: View {
    var body: some View {
        Group {
            switch ScreenshotFixture.scenario {
            case "session", "tracking-session", "tracking-session-large", "editing-session", "editing-session-recorded", "editing-session-large":
                NavigationStack { WorkoutSessionView(session: session, workout: workout) }
            case "tracking-create":
                NavigationStack { CreateExerciseView(workout: workout) }
            case "tracking-edit":
                EditExerciseView(exercise: workout.exercises.first { $0.trackingType == .distance }!)
            case "routine", "tracking-routine":
                NavigationStack { WorkoutDetailView(workout: workout) }
            case "plan":
                NavigationStack { WorkoutPlanDetailView(plan: plan) }
            case "overview", "exercise", "plan-progress", "tracking-analytics":
                NavigationStack { AnalyticsView() }
            case "history":
                NavigationStack { HistoryView(showsCloseButton: false) }
            case "history-detail", "tracking-history":
                NavigationStack { HistorySessionDetailView(session: historySession) }
            default:
                ContentView()
            }
        }
        .environment(\.dynamicTypeSize, ScreenshotFixture.scenario.hasSuffix("-large") ? .accessibility3 : .large)
        .accessibilityIdentifier("screenshot-ready-" + ScreenshotFixture.scenario)
    }
    private var context: ModelContext { ScreenshotFixture.container.mainContext }
    private var plan: WorkoutPlan { try! context.fetch(FetchDescriptor<WorkoutPlan>()).first { $0.id == ScreenshotFixture.id(1) }! }
    private var workout: Workout { try! context.fetch(FetchDescriptor<Workout>()).first { $0.id == ScreenshotFixture.id(10) }! }
    private var session: WorkoutSession { try! context.fetch(FetchDescriptor<WorkoutSession>()).first { $0.id == ScreenshotFixture.id(9999) }! }
    private var historySession: WorkoutSession { try! context.fetch(FetchDescriptor<WorkoutSession>()).first { $0.id == ScreenshotFixture.id(1069) }! }
}
#endif
