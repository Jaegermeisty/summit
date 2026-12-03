//
//  WorkoutSessionView.swift
//  Summit
//
//  Created on 2026-02-07
//

import SwiftUI
import SwiftData
import UIKit

struct WorkoutSessionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var focusedInput: SessionInput?

    @Bindable var session: WorkoutSession
    let workout: Workout

    @Query private var logs: [ExerciseLog]
    @State private var lastLogsByDefinition: [String: ExerciseLog] = [:]
    @State private var showCompletionToast = false
    @State private var showingDurationReview = false
    @State private var reviewEnd = Date()
    @State private var animatedProgress: Double = 0
    @State private var showingTimingPrompt = false
    @State private var timingPromptMessage = ""
    @State private var timingReviewedAt: Date?
    @State private var showingTimingSaveError = false
    @State private var showingEmptySessionAlert = false
    @State private var showingPendingSidesAlert = false
    @State private var editingExercise: EditingExercise?
    @State private var sessionError: String?
    @State private var discardFailed = false
    private struct EditingExercise: Identifiable {
        let id = UUID()
        let log: ExerciseLog?
        let name: String
    }
    private func setup(for log: ExerciseLog) -> ExerciseSetupDraft? {
        guard !log.isRetained else { return nil }
        return session.currentWorkout?.entries.first { $0.id == log.sessionEntryId }?.setup
    }

    init(session: WorkoutSession, workout: Workout) {
        _session = Bindable(wrappedValue: session)
        self.workout = workout

        let sessionId = session.id
        _logs = Query(
            filter: #Predicate<ExerciseLog> { log in
                log.sessionId == sessionId
            },
            sort: \ExerciseLog.orderIndex,
            order: .forward
        )
    }

    var body: some View {
        ZStack {
            sessionBackground

            List {
                Section {
                    if logs.isEmpty {
                        infoCard {
                            ContentUnavailableView {
                                Label("No Exercises", systemImage: "dumbbell")
                                    .foregroundStyle(HomeTheme.ink)
                            } description: {
                                Text("Add exercises to this workout to start a session")
                                    .foregroundStyle(HomeTheme.secondary)
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    } else {
                        ForEach(logs) { log in
                            ExerciseLogRowView(
                                log: log,
                                lastLog: lastLogsByDefinition[log.historyKey],
                                repRange: setup(for: log)?.targetSummary,
                                exerciseNotes: setup(for: log)?.notes ?? log.notes,
                                focusedInput: $focusedInput,
                                onReplace: session.isCompleted || log.isRetained ? nil : {
                                    focusedInput = nil
                                    editingExercise = EditingExercise(log: log, name: log.exerciseName)
                                }
                            )
                            .frame(maxWidth: 980)
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: log.orderIndex == 0 ? 0 : 8, leading: 14, bottom: 8, trailing: 14))
                        }
                    }
                    if !session.isCompleted {
                        Button {
                            focusedInput = nil
                            editingExercise = EditingExercise(log: nil, name: "")
                        } label: {
                            Label("Add exercise", systemImage: "plus.circle")
                                .font(HomeTheme.font(17, weight: "DemiBold"))
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .foregroundStyle(HomeTheme.link)
                                .background(HomeTheme.peach, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .listRowSeparator(.hidden)
            .listSectionSeparator(.hidden)
            .listRowSeparatorTint(.clear)
            .listSectionSeparatorTint(.clear)
        }
        .preference(key: SessionInputFocusKey.self, value: focusedInput != nil)
        .toolbar(.hidden, for: .navigationBar)
        .environment(\.colorScheme, .light)
        .tint(HomeTheme.link)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focusedInput = nil }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .overlay(alignment: .top) {
            if showCompletionToast {
                CompletionToastView()
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .padding(.top, 8)
            }
        }
        .safeAreaInset(edge: .top) {
            sessionControlBar
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // iOS 26's floating keyboard action must not cover the last visible input.
            if focusedInput != nil { Color.clear.frame(height: 48) }
        }
        .sheet(isPresented: $showingDurationReview) {
            SessionDurationView(session: session, endingAt: reviewEnd) { completedNow in
                showingDurationReview = false
                if completedNow {
                    withAnimation(reduceMotion ? nil : .default) { showCompletionToast = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { dismiss() }
                }
            }
            .environment(\.dynamicTypeSize, dynamicTypeSize)
        }
        .sheet(item: $editingExercise) { request in
            ExerciseSetupForm(title: request.log == nil ? "Add exercise" : "Replace " + request.name,
                              subtitle: session.workoutTemplateName,
                              actionTitle: request.log == nil ? "Add exercise" : "Replace exercise",
                              preservationMessage: request.log?.hasRecordedSets == true ? "Your recorded sets for \(request.name) will stay under Earlier in this session. The replacement starts with blank results." : nil,
                              onCancel: { editingExercise = nil }) { setup in
                try SessionWorkoutEditor.add(setup, to: session, replacing: request.log, in: modelContext)
                editingExercise = nil
                loadLastLogs()
            }
            .environment(\.dynamicTypeSize, dynamicTypeSize)
        }
        .alert("Couldn't update workout", isPresented: Binding(get: { sessionError != nil }, set: { if !$0 { sessionError = nil } })) {
            Button("Try again") { if discardFailed { discardEmptySession() } else { initializeDraft() } }
            Button("Cancel", role: .cancel) { sessionError = nil }
        } message: { Text(sessionError ?? "Please try again.") }
        .alert("Check workout timing", isPresented: $showingTimingPrompt) {
            Button("Start timing now") { restartTiming() }
            Button("Keep original start", role: .cancel) { timingReviewedAt = .now }
        } message: {
            Text(timingPromptMessage)
        }
        .alert("Couldn't update timing", isPresented: $showingTimingSaveError) {
            Button("Try again") { restartTiming() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Your original start time and logged sets have been kept. Please try again.")
        }
        .alert("Some sides are still pending", isPresented: $showingPendingSidesAlert) {
            Button("Keep logging", role: .cancel) { }
            Button("Finish with recorded sides") { showingDurationReview = true }
        } message: { Text("Only the sides you recorded will count. Blank sides will stay marked as pending in history.") }
        .alert("No sets recorded", isPresented: $showingEmptySessionAlert) {
            Button("Keep viewing", role: .cancel) { }
            Button("Discard session", role: .destructive) { discardEmptySession() }
        } message: {
            Text("Record a set to start and save this workout.")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reviewTimingIfNeeded() }
        }
        .onAppear {
            initializeDraft()
            reviewTimingIfNeeded()
            loadLastLogs()
            animatedProgress = progressFraction
        }
        .onDisappear {
            // A sheet or the app becoming inactive is not leaving the workout.
            guard scenePhase == .active, !showingDurationReview, editingExercise == nil, !showCompletionToast else { return }
            do {
                try DataHelpers.discardUnrecordedSession(session, in: modelContext)
            } catch {
                print("Could not discard unrecorded workout: \(error)")
            }
        }
        .onChange(of: progressFraction) { _, newValue in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                animatedProgress = newValue
            }
        }
    }

    private func reviewTimingIfNeeded() {
        let now = SummitClock.now
        // Ask on return, not while actively logging, and never on every foreground event.
        guard !showingTimingPrompt, !showingDurationReview,
              timingReviewedAt.map({ now.timeIntervalSince($0) > SessionTimingReview.threshold }) ?? true,
              let message = SessionTimingReview.message(
                startedAt: session.timingStart, now: now,
                isCompleted: session.isCompleted,
                hasLoggedSets: session.exerciseLogs.contains { $0.hasRecordedSets }
              ) else { return }
        timingPromptMessage = message
        showingTimingPrompt = true
    }

    private func restartTiming() {
        let previous = session.timingStartedAt
        session.timingStartedAt = .now
        do {
            try modelContext.save()
            timingReviewedAt = .now
        } catch {
            session.timingStartedAt = previous
            showingTimingSaveError = true
        }
    }

    private var progressFraction: Double {
        let totalSets = logs.reduce(0) { $0 + $1.sessionPlannedSetCount }
        guard totalSets > 0 else { return 0 }
        let completedSets = logs.reduce(0) { count, log in
            count + log.completedSetCount
        }
        return Double(completedSets) / Double(totalSets)
    }

    private var hasRecordedSets: Bool {
        logs.contains { $0.hasRecordedSets }
    }

    private var sessionControlBar: some View {
        let recorded = logs.reduce(0) { $0 + $1.completedSetCount }
        let total = logs.reduce(0) { $0 + $1.sessionPlannedSetCount }
        let compact = focusedInput != nil || dynamicTypeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button {
                    focusedInput = nil
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(HomeTheme.ink)
                        .frame(width: 48, height: 48)
                        .background(HomeTheme.surface, in: Circle())
                }
                .accessibilityLabel("Back")

                Spacer()

                Button {
                    focusedInput = nil
                    guard session.isCompleted || hasRecordedSets else {
                        showingEmptySessionAlert = true
                        return
                    }
                    reviewEnd = session.isCompleted ? (session.completedAt ?? .now) : .now
                    if !session.isCompleted && logs.contains(where: { $0.hasPendingSides }) { showingPendingSidesAlert = true }
                    else { showingDurationReview = true }
                } label: {
                    Image(systemName: session.isCompleted ? "clock" : "flag")
                        .font(.system(size: 23, weight: .regular))
                        .foregroundStyle(Color(hex: "#E97A00"))
                        .frame(width: 48, height: 48)
                        .background(HomeTheme.surface, in: Circle())
                }
                .accessibilityLabel(session.isCompleted ? "Edit workout duration" : "Finish workout")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)

            if !compact {
                GeometryReader { geometry in
                    let titleWidth = max(0, geometry.size.width * 0.31)
                    let title = SessionTitleLayout.fit(
                        session.workoutTemplateName,
                        width: titleWidth - 4,
                        height: 148
                    )
                    Text(title.lines.joined(separator: "\n"))
                        .font(.custom("HelveticaNeue-Bold", fixedSize: title.fontSize))
                        .lineSpacing(-title.fontSize * 0.25)
                        .foregroundStyle(HomeTheme.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: titleWidth, height: 162, alignment: .leading)
                        .clipped()
                        .position(x: 30 + titleWidth / 2, y: 81)
                        .accessibilityLabel(session.workoutTemplateName)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(height: 162)
            } else {
                Text(session.workoutTemplateName)
                    .font(HomeTheme.font(20, weight: "Bold", relativeTo: .title3))
                    .foregroundStyle(HomeTheme.ink)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .accessibilityAddTraits(.isHeader)
            }

            VStack(spacing: 9) {
                HStack {
                    Text("\(recorded) of \(total) sets")
                    Spacer()
                    Text("\(logs.count) \(logs.count == 1 ? "exercise" : "exercises")")
                }
                .font(HomeTheme.font(15, relativeTo: .subheadline))
                .foregroundStyle(HomeTheme.secondary)

                GeometryReader { geometry in
                    Capsule()
                        .fill(HomeTheme.divider)
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(HomeTheme.orange)
                                .frame(width: max(0, geometry.size.width * animatedProgress))
                        }
                }
                .frame(height: 7)
                .accessibilityElement()
                .accessibilityLabel("Sets recorded")
                .accessibilityValue("\(recorded) of \(total)")

                if session.isCompleted {
                    Text("Duration: " + SessionDuration.label(SessionDuration.seconds(start: session.timingStart, end: session.completedAt, override: session.durationOverrideSeconds)))
                        .font(.subheadline)
                        .foregroundStyle(HomeTheme.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, compact ? 12 : 8)
            .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
        .background {
            HomeCanvas()
                .overlay {
                    if !compact {
                        GeometryReader { geometry in
                            let artworkWidth = min(max(geometry.size.width * 0.72, 270), 320)
                            Image("MascotClimbing")
                                .resizable()
                                .scaledToFit()
                                .frame(width: artworkWidth, height: artworkWidth * 1402 / 1122)
                                .fixedSize()
                                .mask {
                                    LinearGradient(stops: [
                                        .init(color: .white, location: 0),
                                        .init(color: .white, location: 0.84),
                                        .init(color: .clear, location: 0.90)
                                    ], startPoint: .top, endPoint: .bottom)
                                }
                                .position(x: geometry.size.width * 0.59, y: 109)
                                .accessibilityHidden(true)
                                .allowsHitTesting(false)
                        }
                    }
                }
        }
    }

    private var sessionBackground: some View { HomeCanvas() }

    private func infoCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content().padding(20).frame(maxWidth: .infinity).homeRaisedSurface()
    }

    private func discardEmptySession() {
        do { try SessionWorkoutEditor.discard(session, in: modelContext); dismiss() }
        catch { discardFailed = true; sessionError = error.localizedDescription }
    }

    private func initializeDraft() {
        discardFailed = false
        do { try SessionWorkoutEditor.initialize(session, workout: workout, in: modelContext) }
        catch { sessionError = error.localizedDescription }
    }

    private func loadLastLogs() {
        let history = ((try? modelContext.fetch(FetchDescriptor<ExerciseLog>())) ?? [])
            .filter { $0.session?.isCompleted == true && $0.sessionId != session.id && $0.hasRecordedSets }
            .sorted { ($0.session?.date ?? .distantPast) < ($1.session?.date ?? .distantPast) }
        var mapping: [String: ExerciseLog] = [:]
        for log in history { mapping[log.historyKey] = log }
        lastLogsByDefinition = mapping
    }


}

private struct SessionTitleLayout {
    let lines: [String]
    let fontSize: CGFloat

    private struct Piece {
        let text: String
        let separator: String
    }

    static func fit(_ fullName: String, width: CGFloat, height: CGFloat) -> Self {
        // Older saved names can exceed today's input limit. Keep the session header bounded.
        let name = fullName.count > WorkoutNamePolicy.characterLimit
            ? String(fullName.prefix(WorkoutNamePolicy.characterLimit - 1)) + "…"
            : fullName
        let pieces = pieces(in: name)
        for size in stride(from: 76, through: 18, by: -1) {
            let fontSize = CGFloat(size)
            let font = UIFont(name: "HelveticaNeue-Bold", size: fontSize)
                ?? .systemFont(ofSize: fontSize, weight: .heavy)
            guard let lines = lines(for: pieces, width: width, font: font) else { continue }
            let lineHeight = font.lineHeight * CGFloat(lines.count)
                - fontSize * 0.25 * CGFloat(max(lines.count - 1, 0))
            if lineHeight <= height { return Self(lines: lines, fontSize: fontSize) }
        }
        return Self(lines: [name], fontSize: 18)
    }

    private static func pieces(in name: String) -> [Piece] {
        var result: [Piece] = []
        var current = ""
        var separator = ""
        var previous: Character?

        for character in name {
            if character.isWhitespace {
                if !current.isEmpty { result.append(Piece(text: current, separator: separator)) }
                current = ""
                separator = " "
            } else {
                if character.isUppercase, let previous, previous.isLowercase || previous.isNumber,
                   !current.isEmpty {
                    result.append(Piece(text: current, separator: separator))
                    current = ""
                    separator = ""
                }
                current.append(character)
            }
            previous = character
        }
        if !current.isEmpty { result.append(Piece(text: current, separator: separator)) }
        return result
    }

    private static func lines(for pieces: [Piece], width: CGFloat, font: UIFont) -> [String]? {
        var result: [String] = []
        var current = ""

        func measured(_ value: String) -> CGFloat {
            (value as NSString).size(withAttributes: [.font: font]).width
        }

        for piece in pieces {
            let candidate = current + (current.isEmpty ? "" : piece.separator) + piece.text
            if measured(candidate) <= width {
                current = candidate
                continue
            }
            if !current.isEmpty {
                result.append(current)
                current = ""
            }
            if measured(piece.text) <= width {
                current = piece.text
                continue
            }
            // A long single word has no natural break. Wrap it inside the title column.
            guard piece.text.count > 9 else { return nil }
            let characters = Array(piece.text)
            var chunks: [String]?
            for count in 2...characters.count {
                let baseLength = characters.count / count
                let extra = characters.count % count
                var start = 0
                var candidate: [String] = []
                for index in 0..<count {
                    let length = baseLength + (index < extra ? 1 : 0)
                    candidate.append(String(characters[start..<(start + length)]))
                    start += length
                }
                if candidate.allSatisfy({ measured($0) <= width }) {
                    chunks = candidate
                    break
                }
            }
            guard let chunks else { return nil }
            result.append(contentsOf: chunks.dropLast())
            current = chunks.last ?? ""
        }
        if !current.isEmpty { result.append(current) }
        return result.isEmpty ? [""] : result
    }
}

struct ExerciseLogRowView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Bindable var log: ExerciseLog
    let lastLog: ExerciseLog?
    let repRange: String?
    let exerciseNotes: String?
    let onReplace: (() -> Void)?
    var focusedInput: FocusState<SessionInput?>.Binding
    @State private var expanded: Bool
    @State private var showingExerciseHistory = false
    @State private var showingSetSaveError = false
    @State private var editingSideSet: SideSetRequest?
    @State private var pendingRemoval: Int?
    @State private var showingRemoveConfirmation = false
    @State private var removedSet: SessionWorkoutEditor.RemovedSet?
    @State private var setEditError: String?
    private struct SideSetRequest: Identifiable { let index: Int; var id: Int { index } }

    init(log: ExerciseLog, lastLog: ExerciseLog?, repRange: String?, exerciseNotes: String?, focusedInput: FocusState<SessionInput?>.Binding, onReplace: (() -> Void)? = nil) {
        self.log = log
        self.onReplace = onReplace
        self.lastLog = lastLog
        self.repRange = repRange
        self.exerciseNotes = exerciseNotes
        self.focusedInput = focusedInput
        _expanded = State(initialValue: log.orderIndex == 0)
    }

    @AppStorage(WeightUnit.storageKey) private var weightUnitRaw: String = WeightUnit.kg.rawValue

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .kg
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                Button {
                    focusedInput.wrappedValue = nil
                    expanded.toggle()
                } label: {
                HStack(alignment: .top, spacing: 12) {
                Text(String(format: "%02d", log.orderIndex + 1))
                    .font(HomeTheme.font(15, weight: "Medium"))
                    .monospacedDigit()
                    .foregroundStyle(HomeTheme.link)
                    .padding(.top, 4)
                    .overlay(alignment: .bottom) {
                        HomeTheme.orange.frame(width: 18, height: 2).offset(y: 7)
                    }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(log.exerciseName)
                        .font(HomeTheme.font(24, weight: "Bold", relativeTo: .title2))
                        .foregroundStyle(HomeTheme.ink)
                        .accessibilityAddTraits(.isHeader)
                    if let repRange {
                        Text("Target · " + repRange)
                            .font(HomeTheme.font(14, relativeTo: .subheadline))
                            .foregroundStyle(HomeTheme.secondary)
                    }
                }
                Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(log.exerciseName)
                .accessibilityHint(expanded ? "Collapse exercise" : "Expand exercise")
                if let onReplace {
                    Button(action: onReplace) {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(HomeTheme.link)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Replace " + log.exerciseName)
                }
                if expanded {
                    Button {
                        focusedInput.wrappedValue = nil
                        showingExerciseHistory = true
                    } label: {
                        Group {
                            if dynamicTypeSize.isAccessibilitySize || onReplace != nil {
                                Image(systemName: "chart.bar.fill")
                                    .font(.system(size: 20, weight: .semibold))
                                    .frame(width: 48, height: 48)
                            } else {
                                Label("History", systemImage: "chart.bar.fill")
                                    .font(HomeTheme.font(12, weight: "DemiBold", relativeTo: .caption))
                                    .padding(.horizontal, 10)
                                    .frame(minHeight: 44)
                            }
                        }
                        .foregroundStyle(SessionStyle.evergreen)
                        .background(SessionStyle.recordedTint, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(log.exerciseName) history")
                } else {
                    Image(systemName: "chevron.right")
                        .foregroundStyle(HomeTheme.ink)
                        .padding(.top, 8)
                }

            }
            if log.isRetained {
                if log.usesBodyweight {
                    Text("Bodyweight · \(weightUnit.format(log.bodyweightKg)) \(weightUnit.symbol)")
                        .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary)
                }
                Text("Earlier in this session")
                    .font(HomeTheme.font(14, weight: "DemiBold"))
                    .foregroundStyle(HomeTheme.secondary)
            }
            if let lastLog {
                Text("Last time · " + previousPerformance(lastLog))
                    .font(HomeTheme.font(14, relativeTo: .subheadline))
                    .foregroundStyle(HomeTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Last completed workout: " + previousPerformance(lastLog))
            }
            if expanded {
                if let exerciseNotes, !exerciseNotes.isEmpty {
                    Text(exerciseNotes)
                        .font(HomeTheme.font(14, relativeTo: .subheadline))
                        .foregroundStyle(HomeTheme.secondary)
                        .padding(.leading, 12)
                        .overlay(alignment: .leading) { HomeTheme.divider.frame(width: 2) }
                }
                if let notes = log.notes, !notes.isEmpty, notes != exerciseNotes {
                    Label(notes, systemImage: "note.text")
                        .font(HomeTheme.font(14, relativeTo: .subheadline))
                        .foregroundStyle(HomeTheme.secondary)
                }
                if !log.isRetained {
                VStack(spacing: 0) {
                    if log.usesBodyweight {
                        weightEntry("Bodyweight", binding: bodyweightBinding, field: .bodyweight(log.id))
                        HomeTheme.divider.opacity(0.5).frame(height: 0.5).padding(.horizontal, 14)
                    }
                    weightEntry((log.hasSeparateSides && !log.usesIndependentRepSetup) ? "Weight per side" : (log.usesBodyweight ? "External weight" : (log.weightBasis == .perHand ? (log.trackingType == .reps ? "Weight per dumbbell" : "Weight per hand") : "Weight for all sets")), binding: externalWeightBinding, field: .weight(log.id))
                }
                .background(HomeTheme.peach.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
                if log.hasSeparateSides && !log.usesIndependentRepSetup {
                    Text("Enter reps after both sides. Use L/R if they differ.")
                        .font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                }
                if log.weightBasis == .perHand {
                    Text(log.loadSummary(unit: weightUnit))
                        .font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                }

                }
                VStack(spacing: 0) {
                    HStack {
                        Text("SET")
                        Spacer()
                        Text(log.hasSeparateSides ? "REPS / SIDE" : (log.trackingType == .distance ? "METRES" : log.trackingType.title.uppercased()))
                            .frame(width: log.hasSeparateSides ? 148 : (log.trackingType == .time ? 140 : 96))
                    }
                    .font(HomeTheme.font(10, weight: "DemiBold", relativeTo: .caption2))
                    .tracking(1.4)
                    .foregroundStyle(HomeTheme.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    ForEach(log.sessionVisibleIndices, id: \.self) { index in
                        let recorded = log.isSetComplete(index)
                        let setLayout = dynamicTypeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                            : AnyLayout(HStackLayout(spacing: 12))
                        RemovableSetRow(canRemove: !log.isRetained && log.setCount > 1,
                                        label: "Remove \(log.exerciseName), set \(index + 1)",
                                        onRemove: { requestRemoval(index) }) {
                        setLayout {
                            Image(systemName: recorded ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 19, weight: .regular))
                                .foregroundStyle(recorded ? SessionStyle.evergreen : HomeTheme.divider)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                if log.hasSeparateSides && log.usesIndependentRepSetup && !log.isRetained {
                                    Button {
                                        focusedInput.wrappedValue = nil
                                        editingSideSet = SideSetRequest(index: index)
                                    } label: {
                                        Text("Set \(index + 1)").frame(minHeight: 44)
                                    }.buttonStyle(.plain).foregroundStyle(HomeTheme.link)
                                        .accessibilityLabel("Details for \(log.exerciseName), set \(index + 1)")
                                } else {
                                Text("Set \(index + 1)")
                                    .font(HomeTheme.font(16, weight: "DemiBold"))
                                    .foregroundStyle(HomeTheme.ink)
                                }
                                if !log.hasSeparateSides || log.isRetained {
                                Text(log.loadSummary(unit: weightUnit))
                                    .font(HomeTheme.font(12, relativeTo: .caption))
                                    .foregroundStyle(HomeTheme.secondary)
                                    .accessibilityLabel("Exercise-wide external weight, " + log.loadSummary(unit: weightUnit))
                                }
                            }
                            Spacer(minLength: 4)
                            if log.isRetained {
                                Text(log.setSummary(at: index, unit: weightUnit))
                                    .font(HomeTheme.font(20, weight: "DemiBold"))
                                    .foregroundStyle(SessionStyle.evergreen)
                            } else if log.hasSeparateSides && log.usesIndependentRepSetup {
                                HStack(spacing: 8) {
                                    inlineSideEntry(index: index, left: true)
                                    inlineSideEntry(index: index, left: false)
                                }.frame(width: dynamicTypeSize.isAccessibilitySize ? 220 : 148)
                            } else if log.hasSeparateSides {
                                VStack(alignment: .trailing, spacing: 2) {
                                    if log.sideSets[index] != nil {
                                        Button {
                                            focusedInput.wrappedValue = nil; editingSideSet = SideSetRequest(index: index)
                                        } label: {
                                            Text(log.setSummary(at: index, unit: weightUnit))
                                                .font(HomeTheme.font(15, weight: "DemiBold"))
                                                .foregroundStyle(recorded ? SessionStyle.evergreen : HomeTheme.link)
                                                .fixedSize(horizontal: false, vertical: true).frame(minHeight: 44)
                                        }
                                        .buttonStyle(.plain).accessibilityLabel("Edit sides for \(log.exerciseName), set \(index + 1)")
                                    } else {
                                        HStack(spacing: 8) {
                                        setEntry(index: index, recorded: recorded)
                                        Button {
                                            focusedInput.wrappedValue = nil; editingSideSet = SideSetRequest(index: index)
                                        } label: {
                                            Text("L/R").font(HomeTheme.font(12, weight: "DemiBold")).foregroundStyle(HomeTheme.link)
                                                .frame(minWidth: 44, minHeight: 44)
                                                .background(HomeTheme.quietSurface, in: RoundedRectangle(cornerRadius: 9))
                                        }
                                        .buttonStyle(.plain).accessibilityLabel("Different sides for \(log.exerciseName), set \(index + 1)")
                                        }
                                    }
                                }
                            } else { setEntry(index: index, recorded: recorded) }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        }
                        .accessibilityIdentifier("set-row-\(log.exerciseName)-\(index + 1)")
                        if index != log.setCount - 1 {
                            HomeTheme.divider.opacity(0.45).frame(height: 0.5).padding(.horizontal, 16)
                        }
                    }
                }
                .padding(.bottom, 10)
                .background(HomeTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                .shadow(color: Color(hex: "#9F7646").opacity(0.08), radius: 10, y: 5)
                if let removedSet, !log.isRetained {
                    HStack {
                        Text("Removed Set \(removedSet.index + 1)")
                            .font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                        Spacer()
                        Button("Undo") { undoRemoval(removedSet) }
                            .font(HomeTheme.font(14, weight: "DemiBold"))
                            .foregroundStyle(HomeTheme.link).frame(minHeight: 44)
                            .accessibilityLabel("Undo set removal from \(log.exerciseName)")
                    }
                }
                if !log.isRetained {
                Button {
                    do { try SessionWorkoutEditor.addSet(to: log, in: modelContext); removedSet = nil }
                    catch { showingSetSaveError = true }
                } label: {
                    Label("Add Set", systemImage: "plus.circle")
                        .font(HomeTheme.font(16, weight: "DemiBold"))
                        .foregroundStyle(HomeTheme.link)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(HomeTheme.peach.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add set to \(log.exerciseName)")
                }
            }
        }
        .padding(16)
        .homeRaisedSurface()
        .onChange(of: log.definition.id) { _, _ in removedSet = nil }
        .onChange(of: log.trackingType) { _, _ in removedSet = nil }
        .onChange(of: log.repEntryMode) { _, _ in removedSet = nil }
        .onChange(of: log.isRetained) { _, _ in removedSet = nil }
        .task(id: removedSet?.id) {
            guard removedSet != nil else { return }
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { removedSet = nil }
        }
        .alert("Remove recorded set?", isPresented: $showingRemoveConfirmation, presenting: pendingRemoval) { index in
            Button("Remove set", role: .destructive) { removeSet(index); pendingRemoval = nil }
            Button("Keep set", role: .cancel) { pendingRemoval = nil }
        } message: { _ in Text("This removes the recorded results for this set, including any left/right results. You can Undo immediately afterward.") }
        .alert("Couldn't change sets", isPresented: Binding(get: { setEditError != nil }, set: { if !$0 { setEditError = nil } })) {
            Button("OK", role: .cancel) { setEditError = nil }
        } message: { Text(setEditError ?? "Your previous sets and results have been kept. Please try again.") }
        .sheet(item: $editingSideSet) { request in
            SideSetEditor(log: log, index: request.index).environment(\.dynamicTypeSize, dynamicTypeSize)
        }
        .sheet(isPresented: $showingExerciseHistory) {
            NavigationStack {
                List {
                    Section("Last completed workout") {
                        if let lastLog {
                            Text(previousPerformance(lastLog))
                                .foregroundStyle(HomeTheme.ink)
                            if let date = lastLog.session?.date {
                                Text(date, format: .dateTime.day().month().year())
                                    .foregroundStyle(HomeTheme.secondary)
                            }
                        } else {
                            Text("No previous completed workout for this exercise in this workout.")
                        }
                    }
                    NavigationLink("All workout history") { HistoryView(showsCloseButton: false) }
                }
                .scrollContentBackground(.hidden)
                .background(HomeTheme.canvas)
                .navigationTitle(log.exerciseName)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showingExerciseHistory = false } } }
            }
            .tint(HomeTheme.link)
            .environment(\.colorScheme, .light)
        }
        .alert("Couldn't add set", isPresented: $showingSetSaveError) {
            Button("OK", role: .cancel) { }
        } message: { Text("Please try again. Your existing sets are unchanged.") }
        .onChange(of: log.weight) { _, _ in persist() }
        .onChange(of: log.bodyweightKg) { _, _ in persist() }
        .onChange(of: log.setValues) { _, _ in persist() }
    }

    private func inlineSideEntry(index: Int, left: Bool) -> some View {
        let side = left ? log.sideSet(at: index).left : log.sideSet(at: index).right
        return VStack(spacing: 4) {
            Text(left ? "Left" : "Right").font(HomeTheme.font(11, relativeTo: .caption2))
                .foregroundStyle(HomeTheme.secondary)
            if side.notPerformed {
                Button("Skipped") {
                    focusedInput.wrappedValue = nil
                    editingSideSet = SideSetRequest(index: index)
                }.font(HomeTheme.font(12)).frame(minHeight: 44)
                    .accessibilityLabel("\(left ? "Left" : "Right") skipped, edit set details")
            } else {
                measurementEntry(text: inlineSideBinding(index: index, left: left),
                                 field: .sideReps(log.id, index, left),
                                 label: "\(log.exerciseName), set \(index + 1), \(left ? "left" : "right") reps",
                                 recorded: side.recorded)
            }
        }
    }
    private func inlineSideBinding(index: Int, left: Bool) -> Binding<String> {
        Binding(get: {
            let side = left ? log.sideSet(at: index).left : log.sideSet(at: index).right
            return (side.reps ?? 0) > 0 ? String(side.reps!) : ""
        }, set: { text in
            let value: Int?
            if text.isEmpty { value = nil }
            else if let parsed = Int(text), parsed >= 0 { value = parsed }
            else { return }
            let previousReps = log.repsData; let previousSides = log.sideSetsData
            let timing = (log.session?.date, log.session?.timingStartedAt, log.session?.timingStatus)
            var pair = log.sideSet(at: index)
            if left { pair.left.reps = value } else { pair.right.reps = value }
            log.updateSideSet(pair, at: index)
            if pair.hasRecordedWork, let session = log.session { SessionTimingLifecycle.recordFirstSet(in: session) }
            do { try modelContext.save() }
            catch {
                log.repsData = previousReps; log.sideSetsData = previousSides
                if let date = timing.0 { log.session?.date = date }
                log.session?.timingStartedAt = timing.1; log.session?.timingStatus = timing.2
                setEditError = "Your previous results have been kept. Please try entering the reps again."
            }
        })
    }

    private func requestRemoval(_ index: Int) {
        guard !log.isRetained, log.setCount > 1 else { return }
        focusedInput.wrappedValue = nil
        if log.isSetRecorded(index) { pendingRemoval = index; showingRemoveConfirmation = true }
        else { removeSet(index) }
    }
    private func removeSet(_ index: Int) {
        do { removedSet = try SessionWorkoutEditor.removeSet(at: index, from: log, in: modelContext) }
        catch { setEditError = "Your previous sets and results have been kept. Please try removing the set again." }
    }
    private func undoRemoval(_ removed: SessionWorkoutEditor.RemovedSet) {
        do { try SessionWorkoutEditor.restoreSet(removed, to: log, in: modelContext); removedSet = nil }
        catch { setEditError = "Couldn't undo the removal. Your current results have been kept. Please try again." }
    }

    private func weightEntry(_ title: String, binding: Binding<Double>, field: SessionInput) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Text(title)
                .font(HomeTheme.font(14, weight: "Medium", relativeTo: .subheadline))
                .foregroundStyle(HomeTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                TextField("0", value: binding, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(HomeTheme.font(20, weight: "DemiBold", relativeTo: .title3))
                    .monospacedDigit()
                    .foregroundStyle(HomeTheme.ink)
                    .frame(minWidth: 70, maxWidth: 120, minHeight: 44)
                    .padding(.horizontal, 10)
                    .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 9))
                    .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(focusedInput.wrappedValue == field ? HomeTheme.link : SessionStyle.inputBoundary, lineWidth: focusedInput.wrappedValue == field ? 2 : 1) }
                    .focused(focusedInput, equals: field)
                    .accessibilityLabel("\(log.exerciseName), \(title), \(weightUnit.symbol)")
                Text(weightUnit.symbol)
                    .font(HomeTheme.font(14, relativeTo: .subheadline))
                    .foregroundStyle(HomeTheme.secondary)
            }
        }
        .padding(12)
    }

    private func previousPerformance(_ previous: ExerciseLog) -> String {
        previous.performanceSummary(unit: weightUnit)
    }

    @ViewBuilder private func setEntry(index: Int, recorded: Bool) -> some View {
        if log.trackingType == .time {
            HStack(spacing: 8) {
                durationEntry(index: index, minutes: true, recorded: recorded)
                durationEntry(index: index, minutes: false, recorded: recorded)
            }
            .frame(width: dynamicTypeSize.isAccessibilitySize ? 220 : 140)
        } else {
            measurementEntry(text: bindingForSetText(index), field: log.trackingType == .reps ? .reps(log.id, index) : .distance(log.id, index),
                             label: "\(log.exerciseName), set \(index + 1), \(log.trackingType == .distance ? "distance in metres" : (log.hasSeparateSides ? "reps each side" : "reps"))", recorded: recorded)
                .frame(width: dynamicTypeSize.isAccessibilitySize ? 110 : 96)
        }
    }

    private func durationEntry(index: Int, minutes: Bool, recorded: Bool) -> some View {
        VStack(spacing: 3) {
            Text(minutes ? "MIN" : "SEC")
                .font(HomeTheme.font(10, relativeTo: .caption2)).foregroundStyle(HomeTheme.secondary)
            measurementEntry(text: durationText(index: index, minutes: minutes),
                             field: minutes ? .minutes(log.id, index) : .seconds(log.id, index),
                             label: "\(log.exerciseName), set \(index + 1), \(minutes ? "minutes" : "seconds")", recorded: recorded)
        }
    }

    private func measurementEntry(text: Binding<String>, field: SessionInput, label: String, recorded: Bool) -> some View {
        TextField("—", text: text)
            .keyboardType(log.trackingType == .distance ? .decimalPad : .numberPad)
            .multilineTextAlignment(.center)
            .font(HomeTheme.font(20, weight: "DemiBold", relativeTo: .title3))
            .monospacedDigit()
            .foregroundStyle(recorded ? SessionStyle.evergreen : HomeTheme.ink)
            .frame(minHeight: 44)
            .background(recorded ? SessionStyle.recordedTint : Color.white, in: RoundedRectangle(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(focusedInput.wrappedValue == field ? HomeTheme.link : SessionStyle.inputBoundary, lineWidth: focusedInput.wrappedValue == field ? 2 : 1) }
            .focused(focusedInput, equals: field)
            .accessibilityLabel(label)
            .accessibilityHint(recorded ? "Recorded. Edit the value to change this set." : "Enter a positive value to record this set.")
    }

    private func setValue(_ value: Double, at index: Int) {
        guard value.isFinite, value >= 0, value < Double(Int.max) else { return }
        var updated = log.setValues
        guard updated.indices.contains(index) else { return }
        updated[index] = value
        log.setValues = updated
        if value > 0, let session = log.session { SessionTimingLifecycle.recordFirstSet(in: session) }
    }

    private func bindingForSetText(_ index: Int) -> Binding<String> {
        Binding(get: {
            guard log.setValues.indices.contains(index), log.setValues[index] > 0 else { return "" }
            return log.setValues[index].formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
        }, set: { text in
            let trimmed = text.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { setValue(0, at: index); return }
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            guard trimmed.allSatisfy({ $0.isNumber || $0 == "." || $0 == "," }),
                  let number = formatter.number(from: trimmed) else { return }
            setValue(number.doubleValue, at: index)
        })
    }

    private func durationText(index: Int, minutes: Bool) -> Binding<String> {
        Binding(get: {
            guard log.durations.indices.contains(index), log.durations[index] > 0 else { return "" }
            let value = log.durations[index]
            let component = minutes ? value / 60 : value % 60
            let field: SessionInput = minutes ? .minutes(log.id, index) : .seconds(log.id, index)
            return component == 0 && focusedInput.wrappedValue == field ? "" : String(component)
        }, set: { text in
            guard log.durations.indices.contains(index) else { return }
            let value: Int
            if text.isEmpty { value = 0 }
            else if let parsed = Int(text), parsed >= 0 { value = parsed }
            else { return }
            let old = log.durations[index]
            if minutes {
                guard value <= (Int.max - 59) / 60 else { return }
                setValue(Double(value * 60 + old % 60), at: index)
            } else {
                guard value < 60 else { return }
                setValue(Double(old / 60 * 60 + value), at: index)
            }
        })
    }

    private func persist() {
        do {
            try modelContext.save()
        } catch {
            print("Error saving log updates: \(error)")
        }
    }

    private var externalWeightBinding: Binding<Double> {
        Binding(
            get: { weightUnit.fromKg(log.weight / log.weightBasis.multiplier) },
            set: { log.weight = weightUnit.toKg($0) * log.weightBasis.multiplier }
        )
    }

    private var bodyweightBinding: Binding<Double> {
        Binding(
            get: { weightUnit.fromKg(log.bodyweightKg) },
            set: { log.bodyweightKg = weightUnit.toKg($0) }
        )
    }
}

struct CompletionToastView: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(SessionStyle.evergreen)
            Text("Workout saved")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(HomeTheme.ink)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(HomeTheme.surface)
                .shadow(color: .black.opacity(0.15), radius: 8, x: 0, y: 4)
        )
    }
}

#if DEBUG
#Preview {
    let plan = WorkoutPlan(name: "Push Pull Legs")
    let workout = Workout(name: "Push Day", orderIndex: 0, planId: plan.id)
    let benchDefinition = ExerciseDefinition(name: "Bench Press")
    let exercise = Exercise(
        definition: benchDefinition,
        targetWeight: 60.0,
        targetRepsMin: 6,
        targetRepsMax: 8,
        numberOfSets: 3,
        orderIndex: 0,
        workout: workout
    )
    let session = WorkoutSession(
        workoutTemplateId: workout.id,
        workoutTemplateName: workout.name,
        workoutPlanId: plan.id,
        workoutPlanName: plan.name
    )
    let log = ExerciseLog(
        definition: benchDefinition,
        weight: 60,
        reps: [8, 7, 6],
        orderIndex: 0,
        session: session
    )

    _ = exercise
    _ = log

    return NavigationStack {
        WorkoutSessionView(session: session, workout: workout)
            .modelContainer(ModelContainer.preview)
            .environmentObject(PurchaseManager())
    }
}
#endif
