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
        do { return try makeContainer(includeDraft: scenario == "session") }
        catch { fatalError("Screenshot fixture failed: \(error)") }
    }()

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
            case "session":
                NavigationStack { WorkoutSessionView(session: session, workout: workout) }
            case "routine":
                NavigationStack { WorkoutDetailView(workout: workout) }
            case "plan":
                NavigationStack { WorkoutPlanDetailView(plan: plan) }
            case "overview", "exercise", "plan-progress":
                NavigationStack { AnalyticsView() }
            case "history":
                NavigationStack { HistoryView(showsCloseButton: false) }
            case "history-detail":
                NavigationStack { HistorySessionDetailView(session: historySession) }
            default:
                ContentView()
            }
        }
        .accessibilityIdentifier("screenshot-ready-" + ScreenshotFixture.scenario)
    }
    private var context: ModelContext { ScreenshotFixture.container.mainContext }
    private var plan: WorkoutPlan { try! context.fetch(FetchDescriptor<WorkoutPlan>()).first { $0.id == ScreenshotFixture.id(1) }! }
    private var workout: Workout { try! context.fetch(FetchDescriptor<Workout>()).first { $0.id == ScreenshotFixture.id(10) }! }
    private var session: WorkoutSession { try! context.fetch(FetchDescriptor<WorkoutSession>()).first { $0.id == ScreenshotFixture.id(9999) }! }
    private var historySession: WorkoutSession { try! context.fetch(FetchDescriptor<WorkoutSession>()).first { $0.id == ScreenshotFixture.id(1069) }! }
}
#endif
