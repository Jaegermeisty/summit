//
//  CreateWorkoutView.swift
//  GymTrack
//
//  Created on 2025-10-14
//

import SwiftUI
import SwiftData

struct CreateWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let workoutPlan: WorkoutPlan
    let preselectedPhaseId: UUID?
    @Query private var existingWorkouts: [Workout]
    @Query private var phases: [PlanPhase]

    @State private var workoutName: String = ""
    @State private var workoutNotes: String = ""
    @State private var selectedPhaseId: UUID?

    init(workoutPlan: WorkoutPlan, preselectedPhaseId: UUID? = nil) {
        self.workoutPlan = workoutPlan
        self.preselectedPhaseId = preselectedPhaseId
        let planId = workoutPlan.id
        _existingWorkouts = Query(
            filter: #Predicate<Workout> { workout in
                workout.planId == planId
            }
        )
        _phases = Query(
            filter: #Predicate<PlanPhase> { phase in
                phase.planId == planId
            },
            sort: \PlanPhase.orderIndex,
            order: .forward
        )
    }

    var body: some View {
        WorkoutFormPage(
            title: "New workout",
            subtitle: "Add a training day to \(workoutPlan.name).",
            actionTitle: "Create workout",
            canSubmit: !workoutName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            onCancel: { dismiss() },
            onSubmit: createWorkout
        ) {
            WorkoutFormCard(title: "Workout name", helper: "For example, Push Day or Lower Body.") {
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

            WorkoutFormCard(title: "Notes", helper: "Optional focus, intensity, or reminders for this day.") {
                TextField("Add workout notes", text: $workoutNotes, axis: .vertical)
                    .lineLimit(2...4)
                    .workoutFormInput(minHeight: 82)
            }

            if !phases.isEmpty {
                WorkoutFormCard(title: "Phase", helper: "Each workout belongs to a phase while phases are enabled.") {
                    if isPhaseLocked, let phaseName = selectedPhase?.name {
                        HStack {
                            Text(phaseName)
                            Spacer()
                            Image(systemName: "lock.fill")
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .workoutFormInput()
                    } else {
                        Menu {
                            ForEach(phases) { phase in
                                Button(phase.name) { selectedPhaseId = phase.id }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(selectedPhase?.name ?? "Select phase")
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .workoutFormInput()
                        }
                    }
                }
            }

            WorkoutFormCard(title: "Position in plan", helper: positionFooterText) {
                HStack(spacing: 12) {
                    Image(systemName: "calendar")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(HomeTheme.link)
                        .frame(width: 40, height: 40)
                        .background(HomeTheme.peach, in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Day \(workoutCount + 1)")
                            .font(HomeTheme.font(16, weight: "DemiBold"))
                            .foregroundStyle(HomeTheme.ink)
                        if let phaseName = selectedPhase?.name {
                            Text(phaseName)
                                .font(HomeTheme.font(13, relativeTo: .caption))
                                .foregroundStyle(HomeTheme.secondary)
                        }
                    }
                    Spacer()
                }
            }
        }
        .onAppear {
            if selectedPhaseId == nil {
                if let preselectedPhaseId {
                    selectedPhaseId = preselectedPhaseId
                } else if let activePhase = DataHelpers.activePhase(for: workoutPlan, in: modelContext) {
                    selectedPhaseId = activePhase.id
                }
            }
        }
    }

    private func createWorkout() {
        let trimmedName = WorkoutNamePolicy.limited(workoutName).trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = workoutNotes.trimmingCharacters(in: .whitespaces)
        let phase = selectedPhase

        let newWorkout = Workout(
            name: trimmedName,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes,
            orderIndex: workoutCount,
            planId: workoutPlan.id,
            phaseId: phase?.id
        )

        modelContext.insert(newWorkout)

        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Error saving workout: \(error)")
        }
    }

    private var selectedPhase: PlanPhase? {
        guard !phases.isEmpty else { return nil }
        if let selectedPhaseId {
            return phases.first(where: { $0.id == selectedPhaseId }) ?? phases.first
        }
        return phases.first
    }

    private var workoutCount: Int {
        if let phase = selectedPhase {
            return DataHelpers.workouts(for: workoutPlan, in: modelContext, phase: phase).count
        }
        return existingWorkouts.count
    }

    private var isPhaseLocked: Bool {
        preselectedPhaseId != nil
    }

    private var positionFooterText: String {
        if let phaseName = selectedPhase?.name {
            return "This workout will be added as the next day in \(phaseName)."
        }
        return "This workout will be added as the next day in your plan rotation."
    }
}

#if DEBUG
#Preview {
    CreateWorkoutView(workoutPlan: WorkoutPlan(name: "Push Pull Legs"))
        .modelContainer(ModelContainer.preview)
}
#endif
