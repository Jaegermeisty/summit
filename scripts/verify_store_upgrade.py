#!/usr/bin/env python3
"""Compare a synthetic persistent store from a Git revision with today's models.

Uses disposable files only; never opens an installed app's database. This is a
model-level SwiftData check, not a substitute for the shipped binary upgrade.
Run: python3 scripts/verify_store_upgrade.py --baseline <shipped-commit>
"""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

MODELS = ["WorkoutPlan", "Workout", "PlanPhase", "ExerciseDefinition", "Exercise", "WorkoutSession", "ExerciseLog", "BodyWeightLog"]
HARNESS = r"""
import Foundation
import SwiftData

func id(_ n: Int) -> UUID { UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", n))! }
func nullable(_ value: Any?) -> Any { value ?? NSNull() }
func rows<T>(_ values: [T], _ map: (T) -> [String: Any]) -> [[String: Any]] {
    values.map(map).sorted { ($0["id"] as! String) < ($1["id"] as! String) }
}
@main @MainActor struct StoreAudit {
    static func main() throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let schema = Schema([WorkoutPlan.self, Workout.self, PlanPhase.self, ExerciseDefinition.self,
                             Exercise.self, WorkoutSession.self, ExerciseLog.self, BodyWeightLog.self])
        let config = ModelConfiguration("default", schema: schema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext
        if CommandLine.arguments[2] == "create" {
            let date = Date(timeIntervalSince1970: 1_700_000_000)
            let plan = WorkoutPlan(id: id(1), name: "My actual routine", planDescription: "Personal notes æøå", createdAt: date, isActive: true)
            let archived = WorkoutPlan(id: id(2), name: "Archived routine", createdAt: date, isActive: false, isArchived: true)
            let phase = PlanPhase(id: id(3), name: "Strength phase", orderIndex: 2, createdAt: date, isActive: true, notes: "Keep phase notes", planId: plan.id)
            let orphan = PlanPhase(id: id(4), name: "Legacy unlinked phase", createdAt: date)
            let workout = Workout(id: id(5), name: "An existing workout name longer than thirty characters", notes: "Workout notes", orderIndex: 3, planId: plan.id, phaseId: phase.id)
            let archivedWorkout = Workout(id: id(6), name: "Old workout", planId: archived.id)
            let bench = ExerciseDefinition(id: id(7), name: "Bench Press", createdAt: date)
            let pullup = ExerciseDefinition(id: id(8), name: "Pull-Up", createdAt: date, usesBodyweight: true, bodyweightFactor: 0.9, lastBodyweightKg: 76.5)
            for item in [plan, archived] { context.insert(item) }
            for item in [phase, orphan] { context.insert(item) }
            for item in [workout, archivedWorkout] { context.insert(item) }
            for item in [bench, pullup] { context.insert(item) }
            context.insert(Exercise(id: id(9), definition: bench, createdAt: date, targetWeight: 62.5, targetRepsMin: 6, targetRepsMax: 8, numberOfSets: 3, notes: "Pause at bottom", orderIndex: 0, workout: workout))
            context.insert(Exercise(id: id(10), definition: pullup, createdAt: date, targetWeight: 5, targetRepsMin: 5, targetRepsMax: 10, numberOfSets: 2, orderIndex: 1, workout: workout))
            let completed = WorkoutSession(id: id(11), date: date, isCompleted: true, completedAt: date.addingTimeInterval(3120), workoutTemplateId: workout.id, workoutTemplateName: "Historical name", workoutPlanId: plan.id, workoutPlanName: "Historical plan", phaseId: phase.id, phaseName: "Historical phase")
            let draft = WorkoutSession(id: id(12), date: date.addingTimeInterval(86400), workoutTemplateId: workout.id, workoutTemplateName: workout.name, workoutPlanId: plan.id, workoutPlanName: plan.name)
            let deletedTemplate = WorkoutSession(id: id(13), date: date.addingTimeInterval(-86400), isCompleted: true, completedAt: date.addingTimeInterval(-84000), workoutTemplateId: id(99), workoutTemplateName: "Deleted workout", workoutPlanId: archived.id, workoutPlanName: archived.name)
            for item in [completed, draft, deletedTemplate] { context.insert(item) }
            context.insert(ExerciseLog(id: id(14), definition: bench, weight: 62.5, reps: [8, 7, 6], notes: "Real session note", orderIndex: 0, session: completed))
            context.insert(ExerciseLog(id: id(15), definition: pullup, weight: 5, reps: [7, 5], usesBodyweight: true, bodyweightKg: 76.5, bodyweightFactor: 0.9, orderIndex: 1, session: completed))
            context.insert(ExerciseLog(id: id(16), definition: bench, weight: 65, reps: [8, 0, 0], notes: "Incomplete session", session: draft))
            context.insert(ExerciseLog(id: id(17), definition: bench, weight: 55, reps: [10, 9], session: deletedTemplate))
            context.insert(BodyWeightLog(id: id(18), date: date, weight: 76.5, notes: "Morning"))
            #if AUDIT_TRACKING_FIXTURE
            let carry = ExerciseDefinition(id: id(20), name: "Farmer's carry", createdAt: date)
            let hold = ExerciseDefinition(id: id(21), name: "Plank", createdAt: date)
            context.insert(carry); context.insert(hold)
            let carryTemplate = Exercise(id: id(22), definition: carry, createdAt: date, targetWeight: 50,
                targetRepsMin: 6, targetRepsMax: 8, numberOfSets: 3, orderIndex: 2, workout: workout,
                trackingType: .distance, weightBasis: .perHand, targetDistanceMeters: 40)
            let timeTemplate = Exercise(id: id(23), definition: hold, createdAt: date, targetWeight: 0,
                targetRepsMin: 6, targetRepsMax: 8, numberOfSets: 3, orderIndex: 3, workout: workout,
                trackingType: .time, targetDurationSeconds: 60)
            context.insert(carryTemplate); context.insert(timeTemplate)
            let carryLog = ExerciseLog(id: id(24), definition: carry, weight: 50, reps: [], session: completed,
                trackingType: .distance, weightBasis: .perHand, distances: [40, 42.5, 0])
            carryLog.sessionEntryId = carryTemplate.id; carryLog.retainedForHistory = false
            context.insert(carryLog)
            context.insert(ExerciseLog(id: id(25), definition: hold, weight: 0, reps: [], session: completed,
                trackingType: .time, durations: [60, 75, 0]))
            let authored = SessionWorkoutDraft(workout: workout, exercises: try context.fetch(FetchDescriptor<Exercise>()).filter { $0.workoutId == workout.id })
            draft.originalWorkout = authored
            var customized = authored
            customized.entries[0].setup.notes = "Changed during an older session"
            draft.currentWorkout = customized
            draft.timingStartedAt = date.addingTimeInterval(86500); draft.timingStatus = "started"
            let activeLog = try context.fetch(FetchDescriptor<ExerciseLog>()).first { $0.id == id(16) }!
            activeLog.sessionEntryId = id(9); activeLog.retainedForHistory = false
            #endif
            try context.save()
        }
        let plans = try context.fetch(FetchDescriptor<WorkoutPlan>())
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let phases = try context.fetch(FetchDescriptor<PlanPhase>())
        let definitions = try context.fetch(FetchDescriptor<ExerciseDefinition>())
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>())
        let logs = try context.fetch(FetchDescriptor<ExerciseLog>())
        let bodyweights = try context.fetch(FetchDescriptor<BodyWeightLog>())
        #if AUDIT_CURRENT
        for exercise in exercises {
            precondition(exercise.usesBodyweightOverride == nil && exercise.bodyweightFactorOverride == nil && exercise.bodyweightKgOverride == nil, "Legacy bodyweight overrides must remain absent")
            #if !AUDIT_TRACKING_FIXTURE
            precondition(exercise.trackingType == .reps && exercise.weightBasis == .total, "Legacy templates must retain reps/total")
            precondition(exercise.targetDistanceMeters == nil && exercise.targetDurationSeconds == nil, "Do not invent legacy targets")
            #endif
            precondition(exercise.repCalculationVersion == nil && exercise.repEntryModeRaw == nil && exercise.strengthEstimateEnabled == nil, "Do not invent historical side modes")
        }
        for log in logs {
            precondition(log.repCalculationVersion == nil && log.repEntryModeRaw == nil && log.sideSetsData == nil && log.strengthEstimateEnabled == nil, "Legacy side conventions must stay absent")
            #if !AUDIT_TRACKING_FIXTURE
            precondition(log.sessionEntryId == nil && log.retainedForHistory == nil, "Legacy log metadata must remain absent")
            precondition(log.trackingType == .reps && log.weightBasis == .total, "Legacy history must retain reps/total")
            #endif
            #if AUDIT_LEGACY_TRACKING
            precondition(log.distancesData == nil && log.durationsData == nil, "Legacy measurement data must remain absent")
            #endif
        }
        for session in sessions {
            #if AUDIT_TRACKING_FIXTURE
            if session.id == id(12) {
                precondition(session.originalWorkout != nil && session.currentWorkout != nil, "Old draft JSON must decode")
                precondition(session.currentWorkout!.entries.allSatisfy { $0.setup.sideMode == .total && $0.setup.strengthEstimateEnabled == nil }, "Missing optional draft fields must default safely")
                precondition(session.setupChanges == ["Updated Bench Press setup."], "Historical customization changed")
                continue
            }
            #endif
            precondition(session.originalWorkoutData == nil && session.currentWorkoutData == nil, "Historical sessions must not acquire drafts")
            precondition(session.timingStartedAt == nil && session.durationOverrideSeconds == nil && session.timingStatus == nil, "Legacy timing must stay unknown")
            precondition(session.timingStart == session.date, "Legacy timing fallback changed")
        }
        #endif
        var snapshot: [String: Any] = [
            "plans": rows(plans) { ["id": $0.id.uuidString, "name": $0.name, "description": nullable($0.planDescription), "createdAt": $0.createdAt.timeIntervalSince1970, "active": $0.isActive, "archived": $0.isArchived] },
            "workouts": rows(workouts) { ["id": $0.id.uuidString, "name": $0.name, "notes": nullable($0.notes), "order": $0.orderIndex, "planId": nullable($0.planId?.uuidString), "phaseId": nullable($0.phaseId?.uuidString), "exercises": $0.exercises.map { $0.id.uuidString }.sorted()] },
            "phases": rows(phases) { ["id": $0.id.uuidString, "name": $0.name, "notes": nullable($0.notes), "order": $0.orderIndex, "createdAt": $0.createdAt.timeIntervalSince1970, "active": $0.isActive, "planId": nullable($0.planId?.uuidString)] },
            "definitions": rows(definitions) { ["id": $0.id.uuidString, "name": $0.name, "normalizedName": $0.normalizedName, "createdAt": $0.createdAt.timeIntervalSince1970, "bodyweight": $0.usesBodyweight, "factor": $0.bodyweightFactor, "lastBodyweight": $0.lastBodyweightKg] },
            "exercises": rows(exercises) { ["id": $0.id.uuidString, "definitionId": $0.definition.id.uuidString, "createdAt": $0.createdAt.timeIntervalSince1970, "weight": $0.targetWeight, "repsMin": $0.targetRepsMin, "repsMax": $0.targetRepsMax, "sets": $0.numberOfSets, "notes": nullable($0.notes), "order": $0.orderIndex, "workoutId": nullable($0.workoutId?.uuidString), "relationship": nullable($0.workout?.id.uuidString)] },
            "sessions": rows(sessions) { ["id": $0.id.uuidString, "date": $0.date.timeIntervalSince1970, "completed": $0.isCompleted, "completedAt": nullable($0.completedAt?.timeIntervalSince1970), "workoutId": $0.workoutTemplateId.uuidString, "workoutName": $0.workoutTemplateName, "planId": $0.workoutPlanId.uuidString, "planName": $0.workoutPlanName, "phaseId": nullable($0.phaseId?.uuidString), "phaseName": nullable($0.phaseName), "logs": $0.exerciseLogs.map { $0.id.uuidString }.sorted()] },
            "logs": rows(logs) { ["id": $0.id.uuidString, "definitionId": $0.definition.id.uuidString, "weight": $0.weight, "bodyweight": $0.usesBodyweight, "bodyweightKg": $0.bodyweightKg, "factor": $0.bodyweightFactor, "repsBytes": nullable($0.repsData?.base64EncodedString()), "notes": nullable($0.notes), "order": $0.orderIndex, "sessionId": nullable($0.sessionId?.uuidString), "relationship": nullable($0.session?.id.uuidString), "effectiveLoad": $0.effectiveLoad, "estimatedOneRepMax": $0.estimatedOneRepMax] },
            "bodyweights": rows(bodyweights) { ["id": $0.id.uuidString, "date": $0.date.timeIntervalSince1970, "weight": $0.weight, "notes": nullable($0.notes)] }
        ]
        #if AUDIT_TRACKING_FIXTURE
        snapshot["trackingExercises"] = rows(exercises) { ["id": $0.id.uuidString, "type": nullable($0.trackingTypeRaw), "basis": nullable($0.weightBasisRaw), "distance": nullable($0.targetDistanceMeters), "duration": nullable($0.targetDurationSeconds)] }
        snapshot["trackingLogs"] = rows(logs) { ["id": $0.id.uuidString, "type": nullable($0.trackingTypeRaw), "basis": nullable($0.weightBasisRaw), "distanceBytes": nullable($0.distancesData?.base64EncodedString()), "durationBytes": nullable($0.durationsData?.base64EncodedString()), "entry": nullable($0.sessionEntryId?.uuidString), "retained": nullable($0.retainedForHistory)] }
        snapshot["savedDrafts"] = rows(sessions) { ["id": $0.id.uuidString, "original": nullable($0.originalWorkoutData?.base64EncodedString()), "current": nullable($0.currentWorkoutData?.base64EncodedString()), "start": nullable($0.timingStartedAt?.timeIntervalSince1970), "status": nullable($0.timingStatus), "duration": nullable($0.durationOverrideSeconds)] }
        #endif
        let data = try JSONSerialization.data(withJSONObject: snapshot, options: [.sortedKeys])
        print(String(decoding: data, as: UTF8.self))
    }
}
"""

def run(*args):
    return subprocess.check_output(args, text=True).strip()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", default="HEAD")
    parser.add_argument("--tracking-fixture", action="store_true", help="Include distance/time records and an older customized session draft (baseline must support them)")
    parser.add_argument("--simulator", help="Booted arm64 iOS 26 simulator UUID (otherwise runs on macOS)")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    revision = run("git", "-C", str(root), "rev-parse", args.baseline)
    sdk = run("xcrun", "--sdk", "iphonesimulator" if args.simulator else "macosx", "--show-sdk-path")
    def execute(binary, store, action):
        prefix = ["xcrun", "simctl", "spawn", args.simulator] if args.simulator else []
        return json.loads(run(*prefix, str(binary), str(store), action))
    with tempfile.TemporaryDirectory(prefix="summit-store-upgrade-") as temporary:
        directory = Path(temporary)
        store = directory / "default.store"
        snapshots = []
        baseline_has_tracking = "trackingTypeRaw" in run("git", "-C", str(root), "show", f"{revision}:summit/Models/ExerciseLog.swift")
        baseline_has_editing = "originalWorkoutData" in run("git", "-C", str(root), "show", f"{revision}:summit/Models/WorkoutSession.swift")
        baseline_has_sides = "repEntryModeRaw" in run("git", "-C", str(root), "show", f"{revision}:summit/Models/ExerciseLog.swift")
        if args.tracking_fixture and not (baseline_has_tracking and baseline_has_editing):
            parser.error("--tracking-fixture needs a baseline with tracking and session drafts")
        for name, current in [("legacy", False), ("current", True)]:
            sources = directory / name
            sources.mkdir()
            for model in MODELS:
                relative = f"summit/Models/{model}.swift"
                content = (root / relative).read_text() if current else run("git", "-C", str(root), "show", f"{revision}:{relative}")
                (sources / f"{model}.swift").write_text(content)
            needs_tracking = current or baseline_has_tracking
            for support in ["WeightUnit"] + (["ExerciseTracking"] if needs_tracking else []) + (["ExerciseSetupDraft", "SessionWorkoutDraft"] if current or baseline_has_editing else []) + (["RepTracking", "ExerciseLog+SideTracking"] if current or baseline_has_sides else []):
                relative = f"summit/Models/{support}.swift"
                content = (root / relative).read_text() if current or support == "WeightUnit" else run("git", "-C", str(root), "show", f"{revision}:{relative}")
                (sources / f"{support}.swift").write_text(content)
            (sources / "StoreAudit.swift").write_text(HARNESS)
            binary = directory / f"{name}-audit"
            command = ["xcrun", "swiftc", "-sdk", sdk, "-module-name", "summit", "-swift-version", "5", "-parse-as-library", "-O", "-module-cache-path", str(directory / "module-cache")]
            if args.tracking_fixture:
                command += ["-D", "AUDIT_TRACKING_FIXTURE"]
            if args.simulator:
                command += ["-target", "arm64-apple-ios26.0-simulator"]
            if current:
                command += ["-D", "AUDIT_CURRENT"]
                if not baseline_has_tracking:
                    command += ["-D", "AUDIT_LEGACY_TRACKING"]
            subprocess.run(command + [str(p) for p in sorted(sources.glob("*.swift"))] + ["-o", str(binary)], check=True)
            snapshots.append(execute(binary, store, "read" if current else "create"))
            if current:
                assert execute(binary, store, "read") == snapshots[0], "Reopening changed legacy values"
        if snapshots[0] != snapshots[1]:
            raise AssertionError("Upgrade changed persisted records or derived load estimates")
        print(f"PASS: {revision} -> current models; every stored field, ID, relationship, reps byte, and load estimate preserved on migration and reopen.")
        print("Counts: " + json.dumps({key: len(value) for key, value in snapshots[1].items()}, sort_keys=True))
        print(("Distance/time bytes, saved draft bytes, timing and legacy draft decoding preserved. " if args.tracking_fixture else "New timing fields remained nil; legacy dates retained. ") + "Synthetic disposable " + ("iOS simulator" if args.simulator else "macOS") + " store only.")

if __name__ == "__main__":
    main()
