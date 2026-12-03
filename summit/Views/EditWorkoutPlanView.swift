//
//  EditWorkoutPlanView.swift
//  Summit
//
//  Created on 2026-02-09
//

import SwiftUI
import SwiftData

struct EditWorkoutPlanView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var plan: WorkoutPlan

    @State private var planName: String
    @State private var planDescription: String

    init(plan: WorkoutPlan) {
        _plan = Bindable(wrappedValue: plan)
        _planName = State(initialValue: plan.name)
        _planDescription = State(initialValue: plan.planDescription ?? "")
    }

    var body: some View {
        WorkoutFormPage(
            title: "Edit plan",
            subtitle: "Keep your routine up to date.",
            actionTitle: "Save changes",
            canSubmit: !planName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            onCancel: { dismiss() },
            onSubmit: saveChanges
        ) {
            WorkoutFormCard(title: "Plan name", helper: "This name appears throughout your plan.") {
                TextField("Name your plan", text: $planName)
                    .textInputAutocapitalization(.words)
                    .workoutFormInput()
            }
            WorkoutFormCard(title: "Description", helper: "Optional focus or goal for this plan.") {
                TextField("What is this plan for?", text: $planDescription, axis: .vertical)
                    .lineLimit(3...6)
                    .workoutFormInput(minHeight: 96)
            }
        }
    }

    private func saveChanges() {
        let trimmedName = planName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDescription = planDescription.trimmingCharacters(in: .whitespacesAndNewlines)

        plan.name = trimmedName
        plan.planDescription = trimmedDescription.isEmpty ? nil : trimmedDescription

        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Error saving plan edits: \(error)")
        }
    }
}

#if DEBUG
#Preview {
    EditWorkoutPlanView(plan: WorkoutPlan(name: "Push Pull Legs"))
        .modelContainer(ModelContainer.preview)
}
#endif
