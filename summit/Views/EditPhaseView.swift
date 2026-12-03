//
//  EditPhaseView.swift
//  Summit
//
//  Created on 2026-02-09
//

import SwiftUI
import SwiftData

struct EditPhaseView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var phase: PlanPhase

    @State private var phaseName: String
    @State private var phaseNotes: String

    init(phase: PlanPhase) {
        _phase = Bindable(wrappedValue: phase)
        _phaseName = State(initialValue: phase.name)
        _phaseNotes = State(initialValue: phase.notes ?? "")
    }

    var body: some View {
        WorkoutFormPage(
            title: "Edit phase",
            subtitle: "Keep this training block up to date.",
            actionTitle: "Save changes",
            canSubmit: !phaseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            onCancel: { dismiss() },
            onSubmit: saveChanges
        ) {
            WorkoutFormCard(title: "Phase name", helper: "This name appears in your plan.") {
                TextField("Name your phase", text: $phaseName)
                    .textInputAutocapitalization(.words)
                    .workoutFormInput()
            }
            WorkoutFormCard(title: "Notes", helper: "Optional details about this training block.") {
                TextField("Add phase notes", text: $phaseNotes, axis: .vertical)
                    .lineLimit(2...4)
                    .workoutFormInput(minHeight: 82)
            }
        }
    }

    private func saveChanges() {
        let trimmedName = phaseName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = phaseNotes.trimmingCharacters(in: .whitespacesAndNewlines)

        phase.name = trimmedName
        phase.notes = trimmedNotes.isEmpty ? nil : trimmedNotes

        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Error saving phase edits: \(error)")
        }
    }
}

#if DEBUG
#Preview {
    EditPhaseView(phase: PlanPhase(name: "Phase 1", orderIndex: 0))
        .modelContainer(ModelContainer.preview)
}
#endif
