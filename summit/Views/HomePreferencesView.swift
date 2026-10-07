import SwiftUI

struct HomePreferencesView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("homeDisplayName") private var displayName = ""
    @AppStorage("homeWeeklyGoal") private var weeklyGoal = 0
    @State private var nameDraft = ""
    @State private var weeklyGoalDraft = 0

    var body: some View {
        WorkoutFormPage(
            title: "Personalize Home",
            subtitle: "Make your Home screen feel like yours.",
            actionTitle: "Save changes",
            canSubmit: !nameDraft.isEmpty,
            onCancel: { dismiss() },
            onSubmit: saveChanges
        ) {
            WorkoutFormCard(title: "Your name", helper: "One word, up to 15 characters. Your greeting uses this name.") {
                TextField("First name", text: $nameDraft)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onChange(of: nameDraft) { _, newValue in
                        let normalized = HomeDisplayNamePolicy.normalized(newValue)
                        if normalized != newValue { nameDraft = normalized }
                    }
                    .workoutFormInput()

                Text("\(nameDraft.count)/15")
                    .font(HomeTheme.font(12, relativeTo: .caption))
                    .foregroundStyle(HomeTheme.secondary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            WorkoutFormCard(
                title: "Weekly workout goal",
                helper: "Optional. This only changes the goal on Home; your plan and workout order stay the same."
            ) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(weeklyGoalDraft == 0 ? "No goal" : "\(weeklyGoalDraft) workout\(weeklyGoalDraft == 1 ? "" : "s")")
                            .font(HomeTheme.font(20, weight: "Bold", relativeTo: .title3))
                            .foregroundStyle(HomeTheme.ink)
                            .contentTransition(.numericText())
                        Text("per week")
                            .font(HomeTheme.font(13, relativeTo: .caption))
                            .foregroundStyle(HomeTheme.secondary)
                    }

                    Spacer(minLength: 8)

                    goalButton("minus", enabled: weeklyGoalDraft > 0) {
                        weeklyGoalDraft -= 1
                    }
                    goalButton("plus", enabled: weeklyGoalDraft < 14) {
                        weeklyGoalDraft += 1
                    }
                }
                .padding(14)
                .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .onAppear {
            nameDraft = HomeDisplayNamePolicy.normalized(displayName)
            weeklyGoalDraft = min(max(weeklyGoal, 0), 14)
        }
    }

    private func goalButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(HomeTheme.ink)
                .frame(width: 40, height: 40)
                .background(HomeTheme.surface, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(symbol == "plus" ? "Increase weekly goal" : "Decrease weekly goal")
    }

    private func saveChanges() {
        let name = HomeDisplayNamePolicy.normalized(nameDraft)
        guard !name.isEmpty else { return }
        displayName = name
        weeklyGoal = weeklyGoalDraft
        dismiss()
    }
}
