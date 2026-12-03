//
//  CreateWorkoutPlanView.swift
//  GymTrack
//
//  Created on 2025-10-14
//

import SwiftUI
import SwiftData

struct CreateWorkoutPlanView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var planName: String = ""
    @State private var planDescription: String = ""
    
    var body: some View {
        WorkoutFormPage(
            title: "New plan",
            subtitle: "Give your training routine a home.",
            actionTitle: "Create plan",
            canSubmit: !planName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            onCancel: { dismiss() },
            onSubmit: createPlan
        ) {
            WorkoutFormCard(title: "Plan name", helper: "For example, Push Pull Legs or Full Body.") {
                TextField("Name your plan", text: $planName)
                    .textInputAutocapitalization(.words)
                    .workoutFormInput()
            }

            WorkoutFormCard(title: "Description", helper: "Optional. Add a focus or goal for this plan.") {
                TextField("What is this plan for?", text: $planDescription, axis: .vertical)
                    .lineLimit(3...6)
                    .workoutFormInput(minHeight: 96)
            }

            Label("You can add workouts after creating your plan.", systemImage: "arrow.turn.down.right")
                .font(HomeTheme.font(13, relativeTo: .caption))
                .foregroundStyle(HomeTheme.secondary)
                .padding(.horizontal, 4)
        }
    }
    
    private func createPlan() {
        let trimmedName = planName.trimmingCharacters(in: .whitespaces)
        let trimmedDescription = planDescription.trimmingCharacters(in: .whitespaces)
        let hasActivePlan = DataHelpers.activeWorkoutPlan(in: modelContext) != nil
        let newPlan = WorkoutPlan(
            name: trimmedName,
            planDescription: trimmedDescription.isEmpty ? nil : trimmedDescription,
            isActive: !hasActivePlan
        )

        modelContext.insert(newPlan)

        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Error saving plan: \(error)")
        }
    }
}

#if DEBUG
#Preview {
    CreateWorkoutPlanView()
        .modelContainer(ModelContainer.preview)
}
#endif
