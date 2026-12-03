import SwiftUI
import SwiftData

struct CreateExerciseView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let workout: Workout

    var body: some View {
        ExerciseSetupForm(title: "New exercise", subtitle: "Set up a movement for \(workout.name).", actionTitle: "Create exercise",
                          onCancel: { dismiss() }) { setup in
            let normalized = setup.normalizedName
            let descriptor = FetchDescriptor<ExerciseDefinition>(predicate: #Predicate { $0.normalizedName == normalized })
            let existing = try context.fetch(descriptor).first
            let definition = existing ?? ExerciseDefinition(name: setup.name)
            if existing == nil { context.insert(definition) }
            let exercises = DataHelpers.exercises(for: workout, in: context)
            let exercise = Exercise(definition: definition, targetWeight: setup.weight, targetRepsMin: setup.repsMin,
                                    targetRepsMax: setup.repsMax, numberOfSets: setup.sets, orderIndex: exercises.count, workout: workout)
            setup.apply(to: exercise); context.insert(exercise)
            do { try context.save(); dismiss() }
            catch { context.delete(exercise); if existing == nil { context.delete(definition) }; throw error }
        }
    }
}

#if DEBUG
#Preview {
    CreateExerciseView(workout: Workout(name: "Push Day", orderIndex: 0)).modelContainer(ModelContainer.preview)
}
#endif
