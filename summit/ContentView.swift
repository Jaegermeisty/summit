import SwiftUI
import SwiftData

struct ContentView: View {
    var plansOnly = false
    var openAnalytics: () -> Void = {}
    var openWorkouts: () -> Void = {}
    var openHistory: () -> Void = {}
    @AppStorage("homeDisplayName") private var displayName = ""
    @State private var showingHomePreferences = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query(sort: \WorkoutPlan.createdAt, order: .reverse) private var workoutPlans: [WorkoutPlan]
    @Query(sort: \Workout.orderIndex) private var workouts: [Workout]
    @Query(sort: \PlanPhase.orderIndex) private var phases: [PlanPhase]
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    @State private var showingCreatePlan = false
    @State private var showingHistory = false
    @State private var showingSettings = false
    @State private var planToDelete: WorkoutPlan?
    @State private var showingDeleteConfirmation = false
    @State private var sessionToStart: WorkoutSession?

    private var activePlan: WorkoutPlan? {
        workoutPlans.first(where: { $0.isActive && !$0.isArchived })
    }

    private var otherPlans: [WorkoutPlan] {
        workoutPlans.filter { !$0.isActive && !$0.isArchived }
    }

    private var archivedPlans: [WorkoutPlan] {
        workoutPlans.filter { $0.isArchived }
    }

    var body: some View {
        NavigationStack {
            Group {
                if plansOnly { planLibrary } else { homeDashboard }
            }
            .background(HomeCanvas())
            .foregroundStyle(HomeTheme.ink)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(HomeTheme.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(plansOnly ? "Workouts" : "Summit")
                        .font(plansOnly ? HomeTheme.font(24, weight: "Bold", relativeTo: .title) : .custom("AvenirNext-HeavyItalic", size: 29, relativeTo: .title))
                        .foregroundStyle(plansOnly ? HomeTheme.ink : HomeTheme.orange)
                        .accessibilityAddTraits(.isHeader)
                        .fixedSize()
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button(action: openAnalytics) {
                        Image(systemName: "chart.bar.xaxis")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(HomeTheme.ink)
                            .frame(width: 42, height: 42)
                            .background(HomeTheme.peach.opacity(0.5), in: Circle())
                    }
                    .accessibilityLabel("Analytics")
                    Button { showingSettings = true } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(HomeTheme.ink)
                            .frame(width: 42, height: 42)
                            .background(HomeTheme.peach.opacity(0.5), in: Circle())
                    }
                    .accessibilityLabel("Settings")
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .sheet(isPresented: $showingHomePreferences) { NavigationStack { HomePreferencesView() } }
            .sheet(isPresented: $showingCreatePlan) { CreateWorkoutPlanView() }
            .sheet(isPresented: $showingHistory) { NavigationStack { HistoryView() } }
            .sheet(isPresented: $showingSettings) { NavigationStack { SettingsView() } }
            .navigationDestination(item: $sessionToStart) { session in
                if let workout = DataHelpers.workout(with: session.workoutTemplateId, in: modelContext) {
                    WorkoutSessionView(session: session, workout: workout)
                } else {
                    WorkoutSessionView(session: session, workout: Workout(name: session.workoutTemplateName))
                }
            }
            .alert("Delete Workout Plan", isPresented: $showingDeleteConfirmation, presenting: planToDelete) { plan in
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) { deletePlan(plan) }
            } message: { plan in
                Text("Are you sure you want to delete '\(plan.name)'? All workouts and exercises in this plan will be permanently deleted. Exercise history will be kept. This cannot be undone.")
            }
        }
    }

    private var homeDashboard: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 760 && !dynamicTypeSize.isAccessibilitySize
            ScrollView {
                if wide {
                    HStack(alignment: .top, spacing: 24) {
                        VStack(alignment: .leading, spacing: 18) {
                            introduction(wide: true)
                            if let active = activePlan {
                                let planWorkouts = workouts.filter { $0.planId == active.id }
                                let planPhases = phases.filter { $0.planId == active.id }
                                let planSessions = sessions.filter { $0.workoutPlanId == active.id }
                                HomeIPadPlanColumn(
                                    plan: active,
                                    workouts: planWorkouts,
                                    phases: planPhases,
                                    sessions: planSessions,
                                    startSession: { workout in
                                        sessionToStart = DataHelpers.startSession(for: workout, in: modelContext)
                                    }
                                )
                            } else {
                                dashboardPlan
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)

                        VStack(alignment: .leading, spacing: 18) {
                            HomeWeekActivity(sessions: sessions, editGoal: { showingHomePreferences = true })
                                .padding(20)
                                .homeRaisedSurface()
                            HomeRecentProgress(sessions: sessions, openAnalytics: openAnalytics, showsTrend: true)
                            HomeIPadRecentWorkouts(sessions: sessions, openHistory: openHistory)
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 22)
                    .padding(.bottom, 40)
                    .frame(maxWidth: 1260)
                    .frame(maxWidth: .infinity)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        introduction(wide: false)
                        dashboardPlan
                        HomeWeekActivity(sessions: sessions, editGoal: { showingHomePreferences = true })
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                        HomeRecentProgress(sessions: sessions, openAnalytics: openAnalytics)
                    }
                    .frame(maxWidth: 620)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    @ViewBuilder
    private var dashboardPlan: some View {
        if let active = activePlan {
            ActivePlanCardView(
                plan: active,
                workouts: workouts.filter { $0.planId == active.id },
                phases: phases.filter { $0.planId == active.id },
                sessions: sessions.filter { $0.workoutPlanId == active.id },
                changePlan: openWorkouts,
                startSession: { workout in
                    sessionToStart = DataHelpers.startSession(for: workout, in: modelContext)
                }
            )
            .contextMenu {
                Button("Archive", systemImage: "archivebox") { archivePlan(active) }
                Button("Delete Plan", systemImage: "trash", role: .destructive) { confirmDelete(active) }
            }
        } else if workoutPlans.isEmpty {
            emptyStateView
        } else {
            Button(action: openWorkouts) {
                Label("Choose your active plan", systemImage: "dumbbell")
                    .frame(maxWidth: .infinity, minHeight: 58)
            }
            .buttonStyle(.plain)
            .homeRaisedSurface()
        }
    }

    private var planLibrary: some View {
        List {
            if let active = activePlan {
                Section { planRow(active, archived: false) } header: { sectionHeader("Active plan") }
            }
            Section {
                ForEach(otherPlans) { plan in planRow(plan, archived: false) }
                    .onDelete(perform: deleteOtherPlans)
                Button { showingCreatePlan = true } label: {
                    Label("Create plan", systemImage: "plus")
                        .font(HomeTheme.font(15, weight: "DemiBold"))
                        .foregroundStyle(HomeTheme.link)
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                        .padding(.horizontal, 16)
                }
                .buttonStyle(.plain)
                .homeRaisedSurface()
                .homeListRow()
            } header: { sectionHeader("Your plans") }
            if !archivedPlans.isEmpty {
                Section {
                    ForEach(archivedPlans) { plan in planRow(plan, archived: true) }
                        .onDelete(perform: deleteArchivedPlans)
                } header: { sectionHeader("Archived plans") }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 24, for: .scrollContent)
    }

    private func introduction(wide: Bool) -> some View {
        let hour = SummitClock.calendar.component(.hour, from: SummitClock.now)
        let greeting = hour < 12 ? "Good morning," : hour < 18 ? "Good afternoon," : "Good evening,"
        let name = HomeDisplayNamePolicy.normalized(displayName)
        return VStack(alignment: .leading, spacing: 5) {
            Text(greeting)
                .font(HomeTheme.font(18, relativeTo: .title3))
                .foregroundStyle(HomeTheme.secondary)
            Button { showingHomePreferences = true } label: {
                Text(name.isEmpty ? "Welcome" : name)
                    .font(HomeTheme.font(30, weight: "Bold", relativeTo: .largeTitle))
                    .foregroundStyle(HomeTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit your name and weekly goal")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: dynamicTypeSize.isAccessibilitySize ? nil : (wide ? 205 : 134), alignment: .topLeading)
        .background(alignment: .bottomTrailing) {
            if !dynamicTypeSize.isAccessibilitySize {
                GeometryReader { geometry in
                    // Give the PNG its full aspect-ratio height before positioning it.
                    // A height-constrained image shrinks inside its frame and exposes its edges.
                    let artworkWidth = geometry.size.width * 0.72
                    AlpineLandscape()
                        .frame(width: artworkWidth, height: artworkWidth * 0.75)
                        .fixedSize()
                        .position(x: geometry.size.width * 0.66,
                                  y: geometry.size.height * 0.5)
                }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
        }
    }

    private var emptyStateView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Make room for your routine.")
                .font(HomeTheme.font(26, weight: "Bold", relativeTo: .title))
                .fixedSize(horizontal: false, vertical: true)
            Text("Create a plan, add your exercises, and make your first session yours.")
                .font(HomeTheme.font(17))
                .foregroundStyle(HomeTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button { showingCreatePlan = true } label: {
                Label("Create your first plan", systemImage: "plus")
            }
            .buttonStyle(HomePrimaryButtonStyle())
        }
        .padding(20)
        .background(HomeTheme.surface, in: RoundedRectangle(cornerRadius: 24))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(HomeTheme.font(19, weight: "DemiBold", relativeTo: .headline))
            .foregroundStyle(HomeTheme.ink)
            .textCase(nil)
            .padding(.top, 0)
            .accessibilityAddTraits(.isHeader)
    }

    private func planRow(_ plan: WorkoutPlan, archived: Bool) -> some View {
        HStack(spacing: 12) {
            NavigationLink(destination: WorkoutPlanDetailView(plan: plan)) {
                PlanRowView(plan: plan, workoutCount: workouts.filter { $0.planId == plan.id }.count)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Menu {
                if archived {
                    Button("Restore", systemImage: "arrow.uturn.left") { restorePlan(plan) }
                    Button("Restore & Set Active", systemImage: "star") { restoreAndActivatePlan(plan) }
                } else {
                    Button("Set as Active", systemImage: "star") { setActivePlan(plan) }
                    Button("Archive", systemImage: "archivebox") { archivePlan(plan) }
                }
                Button("Delete Plan", systemImage: "trash", role: .destructive) { confirmDelete(plan) }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(HomeTheme.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Actions for \(plan.name)")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .homeRaisedSurface()
        .homeListRow()
        .contextMenu {
            if archived {
                Button("Restore", systemImage: "arrow.uturn.left") { restorePlan(plan) }
                Button("Restore & Set Active", systemImage: "star") { restoreAndActivatePlan(plan) }
            } else {
                Button("Set as Active", systemImage: "star") { setActivePlan(plan) }
                Button("Archive", systemImage: "archivebox") { archivePlan(plan) }
            }
            Button("Delete Plan", systemImage: "trash", role: .destructive) { confirmDelete(plan) }
        }
    }

    private func confirmDelete(_ plan: WorkoutPlan) {
        planToDelete = plan
        showingDeleteConfirmation = true
    }

    private func deleteOtherPlans(at offsets: IndexSet) {
        for index in offsets {
            let plan = otherPlans[index]
            planToDelete = plan
            showingDeleteConfirmation = true
        }
    }

    private func deleteArchivedPlans(at offsets: IndexSet) {
        for index in offsets {
            let plan = archivedPlans[index]
            planToDelete = plan
            showingDeleteConfirmation = true
        }
    }

    private func deletePlan(_ plan: WorkoutPlan) {
        let pid = plan.id
        // Manually cascade: delete workouts and phases for this plan
        let workoutDesc = FetchDescriptor<Workout>(predicate: #Predicate<Workout> { w in w.planId == pid })
        let phaseDesc = FetchDescriptor<PlanPhase>(predicate: #Predicate<PlanPhase> { p in p.planId == pid })
        if let workouts = try? modelContext.fetch(workoutDesc) {
            for w in workouts { modelContext.delete(w) }
        }
        if let phases = try? modelContext.fetch(phaseDesc) {
            for p in phases { modelContext.delete(p) }
        }
        modelContext.delete(plan)
        do {
            try modelContext.save()
        } catch {
            print("Error deleting plan: \(error)")
        }
    }

    private func setActivePlan(_ plan: WorkoutPlan) {
        for p in workoutPlans {
            p.isActive = false
        }
        plan.isArchived = false
        plan.isActive = true

        do {
            try modelContext.save()
        } catch {
            print("Error setting active plan: \(error)")
        }
    }

    private func archivePlan(_ plan: WorkoutPlan) {
        plan.isArchived = true
        plan.isActive = false

        do {
            try modelContext.save()
        } catch {
            print("Error archiving plan: \(error)")
        }
    }

    private func restorePlan(_ plan: WorkoutPlan) {
        plan.isArchived = false

        do {
            try modelContext.save()
        } catch {
            print("Error restoring plan: \(error)")
        }
    }

    private func restoreAndActivatePlan(_ plan: WorkoutPlan) {
        for p in workoutPlans {
            p.isActive = false
        }
        plan.isArchived = false
        plan.isActive = true

        do {
            try modelContext.save()
        } catch {
            print("Error restoring plan: \(error)")
        }
    }
}

struct PlanRowView: View {
    let plan: WorkoutPlan
    let workoutCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.name)
                .font(HomeTheme.font(17, weight: "DemiBold"))
                .foregroundStyle(HomeTheme.ink)
            if let description = plan.planDescription, !description.isEmpty {
                Text(description)
                    .font(HomeTheme.font(15, relativeTo: .subheadline))
                    .foregroundStyle(HomeTheme.secondary)
                    .lineLimit(2)
            }
            Text("\(workoutCount) workout\(workoutCount == 1 ? "" : "s")")
                .font(HomeTheme.font(13, relativeTo: .caption))
                .foregroundStyle(HomeTheme.secondary)
        }
        .padding(.vertical, 8)
    }
}

struct ActivePlanCardView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let plan: WorkoutPlan
    let workouts: [Workout]
    let phases: [PlanPhase]
    let sessions: [WorkoutSession]
    let changePlan: () -> Void
    let startSession: (Workout) -> Void

    private var activePhase: PlanPhase? {
        phases.first(where: { $0.isActive }) ?? phases.first
    }

    private var filteredWorkouts: [Workout] {
        if let phase = activePhase { return workouts.filter { $0.phaseId == phase.id } }
        return workouts
    }

    // Preserve Home's existing phase-aware rotation; unfinished sessions never advance it.
    private var nextWorkout: Workout? {
        let available = filteredWorkouts
        guard !available.isEmpty else { return nil }
        let completed = sessions.filter { $0.isCompleted }
        let relevant = activePhase.map { phase in completed.filter { $0.phaseId == phase.id } } ?? completed
        guard let lastSession = relevant.first,
              let lastIndex = available.firstIndex(where: { $0.id == lastSession.workoutTemplateId }) else {
            return available.first
        }
        return available[(lastIndex + 1) % available.count]
    }

    private func durationEstimate(for workout: Workout) -> Int? {
        let durations = sessions.filter { $0.isCompleted && $0.workoutTemplateId == workout.id }
            .prefix(5)
            .compactMap { SessionDuration.seconds(start: $0.timingStart, end: $0.completedAt, override: $0.durationOverrideSeconds) }
            .filter { $0 >= 60 && $0 <= 6 * 3600 }
            .sorted()
        guard !durations.isEmpty else { return nil }
        return Int((durations[durations.count / 2] / 60).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .rotationEffect(.degrees(-20))
                    .foregroundStyle(HomeTheme.orange)
                    .frame(width: 52, height: 52)
                    .background(HomeTheme.peach, in: Circle())
                    .accessibilityHidden(true)
                NavigationLink(destination: WorkoutPlanDetailView(plan: plan)) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Active Plan")
                            .font(HomeTheme.font(13, relativeTo: .caption))
                            .foregroundStyle(HomeTheme.secondary)
                        Text(plan.name)
                            .font(HomeTheme.font(19, weight: "Bold", relativeTo: .headline))
                            .foregroundStyle(HomeTheme.ink)
                        if let description = plan.planDescription, !description.isEmpty {
                            Text(description)
                                .font(HomeTheme.font(12, relativeTo: .caption))
                                .foregroundStyle(HomeTheme.secondary)
                                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        } else if let phase = activePhase {
                            Text(phase.name).font(HomeTheme.font(12, relativeTo: .caption)).foregroundStyle(HomeTheme.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                Button(action: changePlan) {
                    HStack(spacing: 8) {
                        if !dynamicTypeSize.isAccessibilitySize { Text("Change") }
                        Image(systemName: "chevron.right")
                    }
                    .font(HomeTheme.font(12, relativeTo: .caption))
                    .foregroundStyle(HomeTheme.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Change active plan")
            }
            .padding(14)
            .homeRaisedSurface()

            VStack(alignment: .leading, spacing: 10) {
                if let workout = nextWorkout {
                    let hasActiveSession = sessions.contains { $0.workoutTemplateId == workout.id && !$0.isCompleted }
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(hasActiveSession ? "CONTINUE WORKOUT" : "NEXT WORKOUT")
                                .font(HomeTheme.font(11, weight: "DemiBold", relativeTo: .caption))
                                .tracking(0.6)
                                .foregroundStyle(HomeTheme.link)
                            Text(workout.name)
                                .font(HomeTheme.font(27, weight: "Bold", relativeTo: .title))
                                .foregroundStyle(HomeTheme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        NavigationLink(destination: WorkoutPlanDetailView(plan: plan)) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(HomeTheme.ink)
                                .frame(width: 36, height: 36)
                                .background(HomeTheme.peach.opacity(0.45), in: Circle())
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Choose a different workout")
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 18) { workoutMetadata(workout) }
                        VStack(alignment: .leading, spacing: 8) { workoutMetadata(workout) }
                    }
                    .font(HomeTheme.font(13, relativeTo: .caption))
                    .foregroundStyle(HomeTheme.secondary)
                    if !workout.exercises.isEmpty || hasActiveSession {
                        Button { startSession(workout) } label: {
                            Label(hasActiveSession ? "Continue Workout" : "Start Workout", systemImage: "play.fill")
                        }
                        .buttonStyle(HomePrimaryButtonStyle())
                        .padding(.top, 4)
                    } else {
                        NavigationLink(destination: WorkoutDetailView(workout: workout)) {
                            Label("Add exercises", systemImage: "plus")
                        }
                        .buttonStyle(HomePrimaryButtonStyle())
                    }
                } else {
                    Text("Add your next workout")
                        .font(HomeTheme.font(23, weight: "Bold", relativeTo: .title2))
                    NavigationLink(destination: WorkoutPlanDetailView(plan: plan)) {
                        Label("Set up workouts", systemImage: "plus")
                    }
                    .buttonStyle(HomePrimaryButtonStyle())
                }
            }
            .padding(16)
            .background(alignment: .trailing) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 115))
                    .rotationEffect(.degrees(-28))
                    .foregroundStyle(HomeTheme.peach.opacity(0.38))
                    .padding(.trailing, 12)
                    .accessibilityHidden(true)
            }
            .homeRaisedSurface()
        }
    }

    @ViewBuilder
    private func workoutMetadata(_ workout: Workout) -> some View {
        Label("\(workout.exercises.count) exercise\(workout.exercises.count == 1 ? "" : "s")", systemImage: "dumbbell.fill")
            .fixedSize()
        if let minutes = durationEstimate(for: workout) {
            Label("~\(minutes) min", systemImage: "clock")
                .accessibilityLabel("Estimated elapsed time, \(minutes) minutes, from previous completed sessions")
                .fixedSize()
        } else {
            Label("\(workout.exercises.reduce(0) { $0 + $1.numberOfSets }) sets", systemImage: "list.bullet")
                .fixedSize()
        }
    }
}

private extension View {
    func homeListRow() -> some View {
        self
            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .navigationLinkIndicatorVisibility(.hidden)
    }
}

#if DEBUG
#Preview("Warm Home") {
    ContentView()
        .modelContainer(ModelContainer.preview)
        .environmentObject(PurchaseManager())
        .environmentObject(ClipboardStore())
}
#endif
