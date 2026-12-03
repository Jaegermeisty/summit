import Foundation

struct SessionWorkoutDraft: Codable, Equatable {
    struct Entry: Codable, Equatable, Identifiable {
        var id: UUID
        var sourceExerciseId: UUID?
        var setup: ExerciseSetupDraft
    }
    var workoutId: UUID
    var workoutName: String
    var workoutNotes: String?
    var entries: [Entry]

    init(workout: Workout, exercises: [Exercise]) {
        workoutId = workout.id; workoutName = workout.name; workoutNotes = workout.notes
        entries = exercises.sorted { $0.orderIndex < $1.orderIndex }.map { Entry(id: $0.id, sourceExerciseId: $0.id, setup: ExerciseSetupDraft($0)) }
    }
    func changes(from original: Self) -> [String] {
        let old = Dictionary(uniqueKeysWithValues: original.entries.map { ($0.id, $0.setup) })
        return entries.flatMap { entry -> [String] in
            guard let previous = old[entry.id] else { return ["Added \(entry.setup.name)."] }
            if previous.normalizedName != entry.setup.normalizedName {
                return ["Replaced \(previous.name) with \(entry.setup.name) (\(entry.setup.sets) sets)."]
            }
            var changes: [String] = []
            if !entry.setup.sameConfiguration(as: previous) { changes.append("Updated \(entry.setup.name) setup.") }
            let difference = entry.setup.sets - previous.sets
            if difference > 0 { changes.append("Added \(difference == 1 ? "one set" : "\(difference) sets") to \(entry.setup.name).") }
            if difference < 0 { changes.append("Removed \(difference == -1 ? "one set" : "\(-difference) sets") from \(entry.setup.name).") }
            return changes
        }
    }
    /// Unchanged slots keep their saved targets, even if today's log or a same-name
    /// replacement uses a different weight. Only deliberate set-count changes apply.
    func promotionSetup(for entry: Entry, original: Self) -> ExerciseSetupDraft {
        guard let previous = original.entries.first(where: { $0.id == entry.id }),
              entry.setup.sameConfiguration(as: previous.setup) else { return entry.setup }
        var result = previous.setup; result.sets = entry.setup.sets
        return result
    }
}
