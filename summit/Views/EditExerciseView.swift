//
//  EditExerciseView.swift
//  summit
//
//  Created on 2025-12-22
//

import SwiftUI
import SwiftData

struct EditExerciseView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let exercise: Exercise
    @Query(sort: \ExerciseDefinition.name, order: .forward) private var definitions: [ExerciseDefinition]
    @AppStorage(WeightUnit.storageKey) private var weightUnitRaw: String = WeightUnit.kg.rawValue

    @State private var exerciseName: String
    @State private var targetWeight: String
    @State private var targetRepsMin: String
    @State private var targetRepsMax: String
    @State private var numberOfSets: String
    @State private var exerciseNotes: String
    @State private var usesBodyweight: Bool
    @State private var bodyweightFactor: Double
    @State private var bodyweightKg: String
    @State private var showingBodyweightInfo = false

    @FocusState private var focusedField: Field?

    enum Field {
        case name, weight, repsMin, repsMax, sets, notes
    }

    init(exercise: Exercise) {
        self.exercise = exercise
        let unit = WeightUnit.current()
        _exerciseName = State(initialValue: exercise.name)
        _targetWeight = State(initialValue: unit.format(exercise.targetWeight))
        _targetRepsMin = State(initialValue: "\(exercise.targetRepsMin)")
        _targetRepsMax = State(initialValue: "\(exercise.targetRepsMax)")
        _numberOfSets = State(initialValue: "\(exercise.numberOfSets)")
        _exerciseNotes = State(initialValue: exercise.notes ?? "")
        _usesBodyweight = State(initialValue: exercise.definition.usesBodyweight)
        _bodyweightFactor = State(initialValue: exercise.definition.bodyweightFactor)
        _bodyweightKg = State(initialValue: exercise.definition.lastBodyweightKg > 0 ? unit.format(exercise.definition.lastBodyweightKg) : "")
    }

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .kg
    }

    private var isFormValid: Bool {
        !exerciseName.trimmingCharacters(in: .whitespaces).isEmpty &&
        Double(targetWeight) != nil &&
        Int(targetRepsMin) != nil &&
        Int(targetRepsMax) != nil &&
        Int(numberOfSets) != nil &&
        (!usesBodyweight || bodyweightKg.isEmpty || Double(bodyweightKg) != nil)
    }

    var body: some View {
        NavigationStack {
            WorkoutFormPage(
                title: "Edit exercise",
                subtitle: "Update the targets for this movement.",
                actionTitle: "Save changes",
                canSubmit: isFormValid,
                onCancel: { dismiss() },
                onSubmit: saveChanges
            ) {
                WorkoutFormCard(title: "Exercise name", helper: "This name appears in your workouts and history.") {
                    TextField("Name your exercise", text: $exerciseName)
                        .textInputAutocapitalization(.words)
                        .focused($focusedField, equals: .name)
                        .workoutFormInput()
                }

                WorkoutFormCard(
                    title: "Targets",
                    helper: usesBodyweight ? "External weight is optional for weighted reps." : "Adjust the goals shown during a session."
                ) {
                    VStack(spacing: 13) {
                        HStack(spacing: 8) {
                            Text(usesBodyweight ? "External weight" : "Target weight")
                            Spacer(minLength: 8)
                            TextField("0", text: $targetWeight)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .focused($focusedField, equals: .weight)
                                .frame(width: 78, height: 44)
                                .padding(.horizontal, 10)
                                .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                            Text(weightUnit.symbol).foregroundStyle(HomeTheme.secondary)
                        }
                        WorkoutFormDivider()
                        HStack(spacing: 10) {
                            targetNumber("Min reps", value: $targetRepsMin, field: .repsMin)
                            targetNumber("Max reps", value: $targetRepsMax, field: .repsMax)
                            targetNumber("Sets", value: $numberOfSets, field: .sets)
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
                                }
                            }

                        if usesBodyweight {
                            WorkoutFormDivider()
                            HStack(spacing: 8) {
                                Text("Bodyweight")
                                Spacer(minLength: 8)
                                TextField("0", text: $bodyweightKg)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 78, height: 44)
                                    .padding(.horizontal, 10)
                                    .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                                Text(weightUnit.symbol).foregroundStyle(HomeTheme.secondary)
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
                    TextField("Add exercise notes", text: $exerciseNotes, axis: .vertical)
                        .lineLimit(2...4)
                        .focused($focusedField, equals: .notes)
                        .workoutFormInput(minHeight: 82)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .keyboard) {
                    Button("Done") { focusedField = nil }
                        .foregroundStyle(HomeTheme.link)
                }
            }
            .alert("Bodyweight factor", isPresented: $showingBodyweightInfo) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The factor estimates how much of the total load (bodyweight + any added weight) contributes to the lift. 1.0 = full bodyweight (pull-ups). 0.70 is a common estimate for push-ups. Adjust if the movement uses less or more of your body.")
            }
        }
    }

    private func targetNumber(_ title: String, value: Binding<String>, field: Field) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(HomeTheme.font(12, relativeTo: .caption))
                .foregroundStyle(HomeTheme.secondary)
            TextField("0", text: value)
                .keyboardType(.numberPad)
                .focused($focusedField, equals: field)
                .workoutFormInput(minHeight: 48)
        }
        .frame(maxWidth: .infinity)
    }

    private func saveChanges() {
        let trimmedName = exerciseName.trimmingCharacters(in: .whitespaces)
        let trimmedNotes = exerciseNotes.trimmingCharacters(in: .whitespaces)

        guard let weightDisplay = Double(targetWeight),
              let repsMin = Int(targetRepsMin),
              let repsMax = Int(targetRepsMax),
              let sets = Int(numberOfSets) else {
            return
        }
        let weight = weightUnit.toKg(weightDisplay)
        let parsedBodyweight = weightUnit.toKg(Double(bodyweightKg) ?? 0)

        let normalized = ExerciseDefinition.normalize(trimmedName)
        let definition: ExerciseDefinition
        if let existing = definitions.first(where: { $0.normalizedName == normalized }) {
            definition = existing
        } else {
            let newDefinition = ExerciseDefinition(name: trimmedName)
            modelContext.insert(newDefinition)
            definition = newDefinition
        }

        if usesBodyweight {
            definition.usesBodyweight = true
            definition.bodyweightFactor = bodyweightFactor
            if parsedBodyweight > 0 {
                definition.lastBodyweightKg = parsedBodyweight
            }
        } else {
            definition.usesBodyweight = false
            definition.bodyweightFactor = 1.0
        }

        exercise.definition = definition
        exercise.targetWeight = weight
        exercise.targetRepsMin = repsMin
        exercise.targetRepsMax = repsMax
        exercise.numberOfSets = sets
        exercise.notes = trimmedNotes.isEmpty ? nil : trimmedNotes

        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Error saving exercise changes: \(error)")
        }
    }
}

#Preview {
    EditExerciseView(exercise: {
        let workout = Workout(name: "Push Day", orderIndex: 0)
        let definition = ExerciseDefinition(name: "Bench Press")
        let exercise = Exercise(
            definition: definition,
            targetWeight: 60.0,
            targetRepsMin: 6,
            targetRepsMax: 8,
            numberOfSets: 3,
            notes: "Pause at bottom",
            orderIndex: 0,
            workout: workout
        )
        return exercise
    }())
    .modelContainer(ModelContainer.preview)
}
