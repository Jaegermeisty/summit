import SwiftUI
import SwiftData

/// Draft edits stay local until Finish/Save succeeds. Opening this sheet freezes the end time.
struct SessionDurationView: View {
    let session: WorkoutSession
    let endingAt: Date
    let onSaved: (Bool) -> Void
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var hours = "0"
    @State private var minutes = "0"
    @State private var showingSaveError = false
    @FocusState private var focusedField: TimeField?

    private enum TimeField: Hashable {
        case hours, minutes
    }

    private var recordedSeconds: Double? {
        SessionDuration.seconds(start: session.timingStart,
                                end: session.isCompleted ? session.completedAt : endingAt,
                                override: session.durationOverrideSeconds)
    }

    private var editedSeconds: Double? {
        SessionDuration.editedSeconds(hours: hours, minutes: minutes)
    }

    var body: some View {
        NavigationStack {
            WorkoutFormPage(
                title: session.isCompleted ? "Workout time" : "Finish workout",
                subtitle: session.workoutTemplateName,
                actionTitle: session.isCompleted ? "Save time" : "Finish workout",
                canSubmit: !editing || editedSeconds != nil,
                onCancel: { dismiss() },
                onSubmit: save
            ) {
                WorkoutFormCard(
                    title: "Duration",
                    helper: "Includes rests and time with your phone locked. You can adjust it here or later in History."
                ) {
                    HStack(spacing: 14) {
                        Image(systemName: "clock")
                            .font(.system(size: 24, weight: .medium))
                            .foregroundStyle(HomeTheme.link)
                            .frame(width: 52, height: 52)
                            .background(HomeTheme.peach, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        Text(SessionDuration.label(editing ? (editedSeconds ?? recordedSeconds) : recordedSeconds))
                            .font(HomeTheme.font(26, weight: "Bold", relativeTo: .title))
                            .foregroundStyle(HomeTheme.ink)
                            .minimumScaleFactor(0.8)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)

                    if editing {
                        WorkoutFormDivider()
                        HStack(spacing: 12) {
                            timeInput("Hours", text: $hours, field: .hours)
                            timeInput("Minutes", text: $minutes, field: .minutes)
                        }
                        if editedSeconds == nil {
                            Text("Enter at least 1 minute. Minutes must be between 0 and 59.")
                                .font(HomeTheme.font(13, relativeTo: .caption))
                                .foregroundStyle(HomeTheme.link)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Button(action: startEditing) {
                            Label("Edit time", systemImage: "pencil")
                                .font(HomeTheme.font(15, weight: "DemiBold"))
                                .foregroundStyle(HomeTheme.link)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedField = nil }
                }
            }
            .alert("Couldn't save workout", isPresented: $showingSaveError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Your changes weren't saved. Please try again.")
            }
        }
        .environment(\.colorScheme, .light)
    }

    private func timeInput(_ title: String, text: Binding<String>, field: TimeField) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(HomeTheme.font(12, weight: "Bold", relativeTo: .caption))
                .tracking(1.2)
                .foregroundStyle(HomeTheme.secondary)
            TextField("0", text: text)
                .keyboardType(.numberPad)
                .focused($focusedField, equals: field)
                .accessibilityLabel(title)
                .workoutFormInput()
        }
    }

    private func startEditing() {
        let totalMinutes = Int((recordedSeconds ?? 0) / 60)
        hours = String(totalMinutes / 60)
        minutes = String(totalMinutes % 60)
        editing = true
    }

    private func save() {
        let previousDuration = session.durationOverrideSeconds
        let previousCompleted = session.isCompleted
        let previousEnd = session.completedAt
        if editing {
            guard let value = editedSeconds else { return }
            session.durationOverrideSeconds = value
        }
        if !previousCompleted {
            session.isCompleted = true
            session.completedAt = endingAt
        }
        do {
            try modelContext.save()
            onSaved(!previousCompleted)
        } catch {
            session.durationOverrideSeconds = previousDuration
            session.isCompleted = previousCompleted
            session.completedAt = previousEnd
            showingSaveError = true
        }
    }
}
