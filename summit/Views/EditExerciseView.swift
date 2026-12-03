import SwiftUI
import SwiftData

struct EditExerciseView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise

    var body: some View {
        ExerciseSetupForm(title: "Edit exercise", subtitle: exercise.workout?.name ?? "Exercise setup", actionTitle: "Save changes",
                          initialSetup: ExerciseSetupDraft(exercise), onCancel: { dismiss() }) { setup in
            let previous = ExerciseSetupDraft(exercise)
            let previousDefinition = exercise.definition
            let overrides = (exercise.usesBodyweightOverride, exercise.bodyweightFactorOverride, exercise.bodyweightKgOverride)
            let raws = (exercise.trackingTypeRaw, exercise.weightBasisRaw, exercise.repEntryModeRaw, exercise.strengthEstimateEnabled, exercise.repCalculationVersion)
            let normalized = setup.normalizedName
            let descriptor = FetchDescriptor<ExerciseDefinition>(predicate: #Predicate { $0.normalizedName == normalized })
            let existing = try context.fetch(descriptor).first
            let definition = existing ?? ExerciseDefinition(name: setup.name)
            if existing == nil { context.insert(definition) }
            exercise.definition = definition; setup.apply(to: exercise)
            do { try context.save(); dismiss() }
            catch {
                exercise.definition = previousDefinition; previous.apply(to: exercise)
                exercise.usesBodyweightOverride = overrides.0; exercise.bodyweightFactorOverride = overrides.1; exercise.bodyweightKgOverride = overrides.2
                exercise.trackingTypeRaw = raws.0; exercise.weightBasisRaw = raws.1
                exercise.repEntryModeRaw = raws.2; exercise.strengthEstimateEnabled = raws.3; exercise.repCalculationVersion = raws.4
                if existing == nil { context.delete(definition) }
                throw error
            }
        }
    }
}
