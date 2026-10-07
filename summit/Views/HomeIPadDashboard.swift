import SwiftUI

/// The wide Home composition uses the same plans and sessions as the compact dashboard.
struct HomeIPadPlanColumn: View {
    let plan: WorkoutPlan
    let workouts: [Workout]
    let phases: [PlanPhase]
    let sessions: [WorkoutSession]
    let startSession: (Workout) -> Void

    private var activePhase: PlanPhase? {
        phases.first(where: { $0.isActive }) ?? phases.first
    }

    private var availableWorkouts: [Workout] {
        let filtered = activePhase.map { phase in workouts.filter { $0.phaseId == phase.id } } ?? workouts
        return filtered.sorted { $0.orderIndex < $1.orderIndex }
    }

    private var nextWorkout: Workout? {
        guard !availableWorkouts.isEmpty else { return nil }
        let completed = sessions.filter { $0.isCompleted && (activePhase == nil || $0.phaseId == activePhase?.id) }
        guard let last = completed.max(by: { $0.date < $1.date }),
              let index = availableWorkouts.firstIndex(where: { $0.id == last.workoutTemplateId }) else {
            return availableWorkouts.first
        }
        return availableWorkouts[(index + 1) % availableWorkouts.count]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            nextWorkoutCard
            yourPlanCard
        }
    }

    private var nextWorkoutCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Next Workout")
                    .font(HomeTheme.font(23, weight: "Bold", relativeTo: .title2))
                    .foregroundStyle(HomeTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink(destination: WorkoutPlanDetailView(plan: plan)) {
                    Image(systemName: "chevron.right")
                        .foregroundStyle(HomeTheme.secondary)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("View plan")
            }

            if let workout = nextWorkout {
                let hasActiveSession = sessions.contains { $0.workoutTemplateId == workout.id && !$0.isCompleted }
                NavigationLink(destination: WorkoutDetailView(workout: workout)) {
                    HStack(spacing: 16) {
                        HomeWorkoutSymbol(index: workout.orderIndex, large: true)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(workout.name)
                                .font(HomeTheme.font(24, weight: "Bold", relativeTo: .title2))
                                .foregroundStyle(HomeTheme.ink)
                                .lineLimit(2)
                            if let notes = workout.notes, !notes.isEmpty {
                                Text(notes).font(HomeTheme.font(16)).foregroundStyle(HomeTheme.secondary).lineLimit(2)
                            } else if let phase = activePhase {
                                Text(phase.name).font(HomeTheme.font(16)).foregroundStyle(HomeTheme.secondary).lineLimit(1)
                            } else {
                                Text("\(workout.exercises.count) exercise\(workout.exercises.count == 1 ? "" : "s")")
                                    .font(HomeTheme.font(16)).foregroundStyle(HomeTheme.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                let exercises = workout.exercises.sorted { $0.orderIndex < $1.orderIndex }
                if exercises.isEmpty {
                    Text("Add exercises to get this workout ready.")
                        .font(HomeTheme.font(15)).foregroundStyle(HomeTheme.secondary)
                        .padding(.vertical, 18)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(exercises.prefix(4))) { exercise in
                            NavigationLink(destination: WorkoutDetailView(workout: workout)) {
                                HStack(spacing: 12) {
                                    Text(exercise.name)
                                        .font(HomeTheme.font(15))
                                        .foregroundStyle(HomeTheme.secondary)
                                        .lineLimit(1)
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(HomeTheme.secondary)
                                }
                                .frame(minHeight: 43)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if exercise.id != exercises.prefix(4).last?.id {
                                Rectangle().fill(HomeTheme.divider.opacity(0.55)).frame(height: 0.5)
                            }
                        }
                    }
                }

                if !exercises.isEmpty || hasActiveSession {
                    Button { startSession(workout) } label: {
                        Label(hasActiveSession ? "Continue Workout" : "Start Workout", systemImage: "play.fill")
                    }
                    .buttonStyle(HomePrimaryButtonStyle())
                } else {
                    NavigationLink(destination: WorkoutDetailView(workout: workout)) {
                        Label("Add exercises", systemImage: "plus")
                    }
                    .buttonStyle(HomePrimaryButtonStyle())
                }
            } else {
                Text("Add a workout to your plan to get started.")
                    .font(HomeTheme.font(15)).foregroundStyle(HomeTheme.secondary)
                NavigationLink(destination: WorkoutPlanDetailView(plan: plan)) {
                    Label("Set up workouts", systemImage: "plus")
                }
                .buttonStyle(HomePrimaryButtonStyle())
            }
        }
        .padding(22)
        .homeRaisedSurface()
    }

    private var yourPlanCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Your Plan")
                    .font(HomeTheme.font(22, weight: "Bold", relativeTo: .title2))
                    .foregroundStyle(HomeTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink(destination: WorkoutPlanDetailView(plan: plan)) {
                    HStack(spacing: 6) {
                        Text("View All")
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .medium))
                    }
                    .font(HomeTheme.font(12))
                    .foregroundStyle(HomeTheme.secondary)
                }
                .buttonStyle(.plain)
            }
            if !plan.name.isEmpty {
                Text(plan.name)
                    .font(HomeTheme.font(13, weight: "Medium"))
                    .foregroundStyle(HomeTheme.link)
            }
            if availableWorkouts.isEmpty {
                Text("Your workouts will appear here as you add them.")
                    .font(HomeTheme.font(15)).foregroundStyle(HomeTheme.secondary)
                    .padding(.vertical, 14)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(availableWorkouts.prefix(3))) { workout in
                        NavigationLink(destination: WorkoutDetailView(workout: workout)) {
                            HStack(spacing: 14) {
                                HomeWorkoutSymbol(index: workout.orderIndex, large: false)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(workout.name)
                                        .font(HomeTheme.font(17, weight: "DemiBold"))
                                        .foregroundStyle(HomeTheme.ink)
                                        .lineLimit(1)
                                    Text(workoutSubtitle(workout))
                                        .font(HomeTheme.font(13))
                                        .foregroundStyle(HomeTheme.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(HomeTheme.secondary)
                            }
                            .frame(minHeight: 66)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if workout.id != availableWorkouts.prefix(3).last?.id {
                            Rectangle().fill(HomeTheme.divider.opacity(0.55)).frame(height: 0.5)
                        }
                    }
                }
            }
        }
        .padding(22)
        .homeRaisedSurface()
    }

    private func workoutSubtitle(_ workout: Workout) -> String {
        if let notes = workout.notes, !notes.isEmpty { return notes }
        return "\(workout.exercises.count) exercise\(workout.exercises.count == 1 ? "" : "s")"
    }
}

private struct HomeWorkoutSymbol: View {
    let index: Int
    let large: Bool

    private var colors: (Color, Color) {
        switch abs(index) % 3 {
        case 1: (Color(hex: "#2D7BBB"), Color(hex: "#E6F2FB"))
        case 2: (Color(hex: "#29865E"), Color(hex: "#E6F4EC"))
        default: (HomeTheme.orange, Color(hex: "#FDEBDD"))
        }
    }

    var body: some View {
        Image(systemName: "dumbbell.fill")
            .font(.system(size: large ? 27 : 21, weight: .medium))
            .foregroundStyle(colors.0)
            .frame(width: large ? 72 : 54, height: large ? 72 : 54)
            .background(colors.1, in: RoundedRectangle(cornerRadius: large ? 17 : 14))
            .accessibilityHidden(true)
    }
}

struct HomeIPadRecentWorkouts: View {
    let sessions: [WorkoutSession]
    let openHistory: () -> Void

    private var recent: [WorkoutSession] {
        Array(sessions.filter(\.isCompleted).sorted { $0.date > $1.date }.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Workouts")
                    .font(HomeTheme.font(22, weight: "Bold", relativeTo: .title2))
                    .foregroundStyle(HomeTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: openHistory) {
                    HStack(spacing: 6) {
                        Text("View All")
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .medium))
                    }
                    .font(HomeTheme.font(12))
                    .foregroundStyle(HomeTheme.secondary)
                }
                .buttonStyle(.plain)
            }
            if recent.isEmpty {
                Text("Your completed workouts will appear here.")
                    .font(HomeTheme.font(15))
                    .foregroundStyle(HomeTheme.secondary)
                    .padding(.vertical, 18)
            } else {
                VStack(spacing: 0) {
                    ForEach(recent) { session in
                        NavigationLink(destination: HistorySessionDetailView(session: session)) {
                            HStack(spacing: 14) {
                                VStack(spacing: 2) {
                                    Text(session.date, format: .dateTime.weekday(.abbreviated))
                                        .font(HomeTheme.font(11))
                                    Text(session.date, format: .dateTime.day())
                                        .font(HomeTheme.font(19, weight: "DemiBold"))
                                }
                                .foregroundStyle(HomeTheme.ink)
                                .frame(width: 54, height: 54)
                                .background(HomeTheme.canvas, in: RoundedRectangle(cornerRadius: 13))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(session.workoutTemplateName)
                                        .font(HomeTheme.font(17, weight: "DemiBold"))
                                        .foregroundStyle(HomeTheme.ink)
                                        .lineLimit(1)
                                    Text([session.workoutPlanName, session.phaseName ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(HomeTheme.font(13))
                                        .foregroundStyle(HomeTheme.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(HomeTheme.secondary)
                            }
                            .frame(minHeight: 68)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if session.id != recent.last?.id {
                            Rectangle().fill(HomeTheme.divider.opacity(0.55)).frame(height: 0.5)
                        }
                    }
                }
            }
        }
        .padding(22)
        .homeRaisedSurface()
    }
}
