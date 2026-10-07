//
//  CreateExerciseView.swift
//  Summit
//
//  Created on 2026-02-07
//

import SwiftUI
import SwiftData

struct CreateExerciseView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ExerciseDefinition.name, order: .forward) private var definitions: [ExerciseDefinition]
    @Query private var existingExercises: [Exercise]
    @AppStorage(WeightUnit.storageKey) private var weightUnitRaw: String = WeightUnit.kg.rawValue

    let workout: Workout

    @State private var exerciseName: String = ""
    @State private var selectedDefinition: ExerciseDefinition?
    @State private var targetWeight: Double = 0
    @State private var targetRepsMin: Int = 6
    @State private var targetRepsMax: Int = 8
    @State private var numberOfSets: Int = 3
    @State private var notes: String = ""
    @State private var usesBodyweight: Bool = false
    @State private var bodyweightFactor: Double = 1.0
    @State private var bodyweightKg: Double = 0
    @State private var showingBodyweightInfo = false

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .kg
    }

    private var normalizedName: String {
        ExerciseDefinition.normalize(exerciseName)
    }

    private var suggestions: [ExerciseDefinition] {
        let query = normalizedName
        guard !query.isEmpty else { return [] }

        let prefixMatches = definitions.filter { $0.normalizedName.hasPrefix(query) }
        if !prefixMatches.isEmpty {
            return Array(prefixMatches.prefix(6))
        }

        let containsMatches = definitions.filter { $0.normalizedName.contains(query) }
        return Array(containsMatches.prefix(6))
    }

    private var canSave: Bool {
        let trimmedName = exerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedName.isEmpty && targetRepsMin > 0 && targetRepsMax >= targetRepsMin && numberOfSets > 0
    }

    init(workout: Workout) {
        self.workout = workout
        let workoutId = workout.id
        _existingExercises = Query(
            filter: #Predicate<Exercise> { exercise in
                exercise.workoutId == workoutId
            }
        )
    }

    var body: some View {
        WorkoutFormPage(
            title: "New exercise",
            subtitle: "Set up a movement for \(workout.name).",
            actionTitle: "Create exercise",
            canSubmit: canSave,
            onCancel: { dismiss() },
            onSubmit: createExercise
        ) {
            WorkoutFormCard(title: "Exercise name", helper: "Start typing to reuse an exercise you've logged before.") {
                TextField("Name your exercise", text: $exerciseName)
                    .textInputAutocapitalization(.words)
                    .workoutFormInput()
            }

            if !suggestions.isEmpty {
                WorkoutFormCard(title: "Suggestions") {
                    VStack(spacing: 0) {
                        ForEach(suggestions, id: \.id) { definition in
                            Button {
                                applyDefinition(definition)
                            } label: {
                                HStack {
                                    Text(definition.name)
                                        .foregroundStyle(HomeTheme.ink)
                                    Spacer()
                                    if selectedDefinition?.id == definition.id {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(HomeTheme.link)
                                    }
                                }
                                .font(HomeTheme.font(15, weight: "Medium"))
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if definition.id != suggestions.last?.id {
                                WorkoutFormDivider()
                            }
                        }
                    }
                }
            }

            WorkoutFormCard(
                title: "Targets",
                helper: usesBodyweight ? "Add external weight only if this is a weighted movement." : "These are the goals you'll see during a session."
            ) {
                VStack(spacing: 13) {
                    HStack(spacing: 8) {
                        Text(usesBodyweight ? "External weight" : "Target weight")
                        Spacer(minLength: 8)
                        TextField("0", value: targetWeightBinding, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 78, height: 44)
                            .padding(.horizontal, 10)
                            .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                        Text(weightUnit.symbol)
                            .foregroundStyle(HomeTheme.secondary)
                    }
                    WorkoutFormDivider()
                    Stepper(value: $targetRepsMin, in: 1...30) {
                        HStack {
                            Text("Minimum reps")
                            Spacer()
                            Text("\(targetRepsMin)").foregroundStyle(HomeTheme.secondary)
                        }
                    }
                    WorkoutFormDivider()
                    Stepper(value: $targetRepsMax, in: 1...30) {
                        HStack {
                            Text("Maximum reps")
                            Spacer()
                            Text("\(targetRepsMax)").foregroundStyle(HomeTheme.secondary)
                        }
                    }
                    WorkoutFormDivider()
                    Stepper(value: $numberOfSets, in: 1...20) {
                        HStack {
                            Text("Sets")
                            Spacer()
                            Text("\(numberOfSets)").foregroundStyle(HomeTheme.secondary)
                        }
                    }
                }
                .font(HomeTheme.font(15, weight: "Medium"))
                .foregroundStyle(HomeTheme.ink)
            }

            WorkoutFormCard(title: "Bodyweight", helper: "Use for pull-ups, push-ups, dips, and similar movements.") {
                VStack(alignment: .leading, spacing: 13) {
                    Toggle("Bodyweight exercise", isOn: $usesBodyweight)
                        .font(HomeTheme.font(15, weight: "Medium"))
                        .tint(HomeTheme.orange)
                        .onChange(of: usesBodyweight) { _, newValue in
                            if newValue {
                                bodyweightFactor = ExerciseDefinition.defaultBodyweightFactor(for: exerciseName)
                                autofillBodyweightIfNeeded(from: selectedDefinition)
                            }
                        }

                    if usesBodyweight {
                        WorkoutFormDivider()
                        HStack(spacing: 8) {
                            Text("Bodyweight")
                            Spacer(minLength: 8)
                            TextField("0", value: bodyweightBinding, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 78, height: 44)
                                .padding(.horizontal, 10)
                                .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                            Text(weightUnit.symbol)
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .font(HomeTheme.font(15, weight: "Medium"))
                        WorkoutFormDivider()
                        HStack(spacing: 8) {
                            Text("Bodyweight factor")
                            Button { showingBodyweightInfo = true } label: {
                                Image(systemName: "questionmark.circle")
                                    .foregroundStyle(HomeTheme.link)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("About bodyweight factor")
                            Spacer()
                            Text(String(format: "%.2f", bodyweightFactor))
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .font(HomeTheme.font(14, weight: "Medium"))
                        Slider(value: $bodyweightFactor, in: 0.3...1.2, step: 0.05)
                            .tint(HomeTheme.orange)
                    }
                }
                .foregroundStyle(HomeTheme.ink)
            }

            WorkoutFormCard(title: "Notes", helper: "Optional cues or reminders for this movement.") {
                TextField("Add exercise notes", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
                    .workoutFormInput(minHeight: 96)
            }
        }
        .onChange(of: exerciseName) { _, _ in
                let normalized = normalizedName
                if let match = definitions.first(where: { $0.normalizedName == normalized }) {
                    if selectedDefinition?.id != match.id {
                        selectedDefinition = match
                        usesBodyweight = match.usesBodyweight
                        bodyweightFactor = match.bodyweightFactor
                        bodyweightKg = match.lastBodyweightKg
                    }
                    autofillWeightIfNeeded(from: match)
                    autofillBodyweightIfNeeded(from: match)
                } else if let selectedDefinition, selectedDefinition.normalizedName != normalized {
                    self.selectedDefinition = nil
                    usesBodyweight = false
                    bodyweightFactor = ExerciseDefinition.defaultBodyweightFactor(for: exerciseName)
                }
        }
        .onChange(of: targetRepsMin) { _, newValue in
                if newValue > targetRepsMax {
                    targetRepsMax = newValue
                }
        }
        .onChange(of: targetRepsMax) { _, newValue in
                if newValue < targetRepsMin {
                    targetRepsMin = newValue
                }
        }
        .alert("Bodyweight factor", isPresented: $showingBodyweightInfo) {
                Button("OK", role: .cancel) {}
        } message: {
                Text("The factor estimates how much of the total load (bodyweight + any added weight) contributes to the lift. 1.0 = full bodyweight (pull-ups). 0.70 is a common estimate for push-ups. Adjust if the movement uses less or more of your body.")
        }
    }

    private func createExercise() {
        let trimmedName = exerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let definition = resolveDefinition(for: trimmedName)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if usesBodyweight {
            definition.usesBodyweight = true
            definition.bodyweightFactor = bodyweightFactor
            if bodyweightKg > 0 {
                definition.lastBodyweightKg = bodyweightKg
            }
        } else {
            definition.usesBodyweight = false
            definition.bodyweightFactor = 1.0
        }

        let newExercise = Exercise(
            definition: definition,
            targetWeight: targetWeight,
            targetRepsMin: targetRepsMin,
            targetRepsMax: targetRepsMax,
            numberOfSets: numberOfSets,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes,
            orderIndex: existingExercises.count,
            workout: workout
        )

        modelContext.insert(newExercise)

        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Error saving exercise: \(error)")
        }
    }

    private func resolveDefinition(for name: String) -> ExerciseDefinition {
        let normalized = ExerciseDefinition.normalize(name)

        if let selectedDefinition, selectedDefinition.normalizedName == normalized {
            return selectedDefinition
        }

        if let existing = definitions.first(where: { $0.normalizedName == normalized }) {
            return existing
        }

        let definition = ExerciseDefinition(name: name)
        modelContext.insert(definition)
        return definition
    }

    private func applyDefinition(_ definition: ExerciseDefinition) {
        selectedDefinition = definition
        exerciseName = definition.name
        autofillWeightIfNeeded(from: definition)
        autofillBodyweightIfNeeded(from: definition)
    }

    private func autofillWeightIfNeeded(from definition: ExerciseDefinition) {
        guard targetWeight == 0 else { return }
        if let suggestedWeight = DataHelpers.suggestedTargetWeight(for: definition, in: modelContext) {
            targetWeight = suggestedWeight
        }
    }

    private func autofillBodyweightIfNeeded(from definition: ExerciseDefinition?) {
        guard usesBodyweight else { return }
        guard bodyweightKg == 0, let definition else { return }
        if let suggested = DataHelpers.suggestedBodyweight(for: definition, in: modelContext) {
            bodyweightKg = suggested
        }
    }

    private var targetWeightBinding: Binding<Double> {
        Binding(
            get: { weightUnit.fromKg(targetWeight) },
            set: { targetWeight = weightUnit.toKg($0) }
        )
    }

    private var bodyweightBinding: Binding<Double> {
        Binding(
            get: { weightUnit.fromKg(bodyweightKg) },
            set: { bodyweightKg = weightUnit.toKg($0) }
        )
    }
}

#Preview {
    CreateExerciseView(workout: Workout(name: "Push Day", orderIndex: 0))
        .modelContainer(ModelContainer.preview)
}
