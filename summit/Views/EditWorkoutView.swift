//
//  EditWorkoutView.swift
//  Summit
//
//  Created on 2026-02-09
//

import SwiftUI
import SwiftData

struct EditWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var workout: Workout

    @State private var workoutName: String
    @State private var workoutNotes: String

    init(workout: Workout) {
        _workout = Bindable(wrappedValue: workout)
        _workoutName = State(initialValue: workout.name)
        _workoutNotes = State(initialValue: workout.notes ?? "")
    }

    var body: some View {
        WorkoutFormPage(
            title: "Edit workout",
            subtitle: "Update this day in your plan.",
            actionTitle: "Save changes",
            canSubmit: !workoutName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            onCancel: { dismiss() },
            onSubmit: saveChanges
        ) {
            WorkoutFormCard(title: "Workout name", helper: "This name appears in your plan and live session.") {
                TextField("Name your workout", text: $workoutName)
                    .textInputAutocapitalization(.words)
                    .onChange(of: workoutName) { _, newValue in
                        if newValue.count > WorkoutNamePolicy.characterLimit {
                            workoutName = WorkoutNamePolicy.limited(newValue)
                        }
                    }
                    .workoutFormInput()
                Text("\(workoutName.count)/\(WorkoutNamePolicy.characterLimit)")
                    .font(HomeTheme.font(12, relativeTo: .caption))
                    .foregroundStyle(HomeTheme.secondary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            WorkoutFormCard(title: "Notes", helper: "Optional focus, intensity, or cues for this day.") {
                TextField("Add workout notes", text: $workoutNotes, axis: .vertical)
                    .lineLimit(2...4)
                    .workoutFormInput(minHeight: 82)
            }
        }
    }

    private func saveChanges() {
        // Preserve an older over-limit name when only its notes are edited.
        let trimmedName = workoutName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = workoutNotes.trimmingCharacters(in: .whitespacesAndNewlines)

        workout.name = trimmedName
        workout.notes = trimmedNotes.isEmpty ? nil : trimmedNotes

        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Error saving workout edits: \(error)")
        }
    }
}

#if DEBUG
#Preview {
    EditWorkoutView(workout: Workout(name: "Push Day", notes: "Tempo focus", orderIndex: 0))
        .modelContainer(ModelContainer.preview)
}
#endif
