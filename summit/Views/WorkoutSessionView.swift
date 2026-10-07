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
    @State private var templatesByOrder: [Int: Exercise] = [:]
    @State private var showCompletionToast = false
    @State private var showingDurationReview = false
    @State private var reviewEnd = Date()
    @State private var animatedProgress: Double = 0
    @State private var showingTimingPrompt = false
    @State private var timingPromptMessage = ""
    @State private var timingReviewedAt: Date?
    @State private var showingTimingSaveError = false
    @State private var showingEmptySessionAlert = false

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
                                lastLog: lastLogsByDefinition[log.definition.normalizedName],
                                repRange: templatesByOrder[log.orderIndex].map { "\($0.targetRepsMin)-\($0.targetRepsMax) reps" },
                                exerciseNotes: templatesByOrder[log.orderIndex]?.notes,
                                focusedInput: $focusedInput
                            )
                            .frame(maxWidth: 980)
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: log.orderIndex == 0 ? 0 : 8, leading: 14, bottom: 8, trailing: 14))
                        }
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
        }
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
        .alert("No reps recorded", isPresented: $showingEmptySessionAlert) {
            Button("Keep viewing", role: .cancel) { }
            Button("Close workout") { dismiss() }
        } message: {
            Text("Record a rep to start and save this workout.")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reviewTimingIfNeeded() }
        }
        .onAppear {
            reviewTimingIfNeeded()
            loadLastLogs()
            loadTemplates()
            animatedProgress = progressFraction
        }
        .onDisappear {
            // A sheet or the app becoming inactive is not leaving the workout.
            guard scenePhase == .active, !showingDurationReview, !showCompletionToast else { return }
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
                hasLoggedSets: session.exerciseLogs.contains { $0.reps.contains { $0 > 0 } }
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
        let totalSets = logs.reduce(0) { $0 + $1.reps.count }
        guard totalSets > 0 else { return 0 }
        let completedSets = logs.reduce(0) { count, log in
            count + log.reps.filter { $0 > 0 }.count
        }
        return Double(completedSets) / Double(totalSets)
    }

    private var hasRecordedReps: Bool {
        logs.contains { $0.reps.contains { $0 > 0 } }
    }

    private var sessionControlBar: some View {
        let recorded = logs.reduce(0) { $0 + $1.reps.filter { $0 > 0 }.count }
        let total = logs.reduce(0) { $0 + $1.reps.count }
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
                    guard session.isCompleted || hasRecordedReps else {
                        showingEmptySessionAlert = true
                        return
                    }
                    reviewEnd = session.isCompleted ? (session.completedAt ?? .now) : .now
                    showingDurationReview = true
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
                    let titleWidth = geometry.size.width * 0.31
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
                                .frame(width: geometry.size.width * animatedProgress)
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

    private func loadLastLogs() {
        guard let lastSession = DataHelpers.lastCompletedSession(for: workout, excluding: session.id, in: modelContext) else {
            lastLogsByDefinition = [:]
            return
        }

        let logs = DataHelpers.logs(for: lastSession, in: modelContext)
        var mapping: [String: ExerciseLog] = [:]
        for log in logs {
            mapping[log.definition.normalizedName] = log
        }
        lastLogsByDefinition = mapping
    }

    private func loadTemplates() {
        let exercises = DataHelpers.exercises(for: workout, in: modelContext)
        var mapping: [Int: Exercise] = [:]
        for exercise in exercises {
            mapping[exercise.orderIndex] = exercise
        }
        templatesByOrder = mapping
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
    var focusedInput: FocusState<SessionInput?>.Binding
    @State private var expanded: Bool
    @State private var showingExerciseHistory = false
    @State private var showingSetSaveError = false

    init(log: ExerciseLog, lastLog: ExerciseLog?, repRange: String?, exerciseNotes: String?, focusedInput: FocusState<SessionInput?>.Binding) {
        self.log = log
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
                if expanded {
                    Button {
                        focusedInput.wrappedValue = nil
                        showingExerciseHistory = true
                    } label: {
                        Group {
                            if dynamicTypeSize.isAccessibilitySize {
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
            .contentShape(Rectangle())
            .onTapGesture {
                focusedInput.wrappedValue = nil
                expanded.toggle()
            }
            .accessibilityAction(named: expanded ? "Collapse exercise" : "Expand exercise") { expanded.toggle() }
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
                VStack(spacing: 0) {
                    if log.usesBodyweight {
                        weightEntry("Bodyweight", binding: bodyweightBinding, field: .bodyweight(log.id))
                        HomeTheme.divider.opacity(0.5).frame(height: 0.5).padding(.horizontal, 14)
                    }
                    weightEntry(log.usesBodyweight ? "External weight" : "Weight for all sets", binding: externalWeightBinding, field: .weight(log.id))
                }
                .background(HomeTheme.peach.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))

                VStack(spacing: 0) {
                    HStack {
                        Text("SET")
                        Spacer()
                        Text("REPS")
                            .frame(width: 96)
                    }
                    .font(HomeTheme.font(10, weight: "DemiBold", relativeTo: .caption2))
                    .tracking(1.4)
                    .foregroundStyle(HomeTheme.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    ForEach(log.reps.indices, id: \.self) { index in
                        let recorded = log.reps[index] > 0
                        HStack(spacing: 12) {
                            Image(systemName: recorded ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 19, weight: .regular))
                                .foregroundStyle(recorded ? SessionStyle.evergreen : HomeTheme.divider)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Set \(index + 1)")
                                    .font(HomeTheme.font(16, weight: "DemiBold"))
                                    .foregroundStyle(HomeTheme.ink)
                                Text("\(weightUnit.format(log.weight)) \(weightUnit.symbol)")
                                    .font(HomeTheme.font(12, relativeTo: .caption))
                                    .foregroundStyle(HomeTheme.secondary)
                                    .accessibilityLabel("Exercise-wide external weight, \(weightUnit.format(log.weight)) \(weightUnit.symbol)")
                            }
                            Spacer(minLength: 4)
                            TextField("—", text: bindingForRepText(index))
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.center)
                                .font(HomeTheme.font(20, weight: "DemiBold", relativeTo: .title3))
                                .monospacedDigit()
                                .foregroundStyle(recorded ? SessionStyle.evergreen : HomeTheme.ink)
                                .frame(width: dynamicTypeSize.isAccessibilitySize ? 110 : 96)
                                .frame(minHeight: 44)
                                .background(recorded ? SessionStyle.recordedTint : Color.white, in: RoundedRectangle(cornerRadius: 9))
                                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(focusedInput.wrappedValue == .reps(log.id, index) ? HomeTheme.link : SessionStyle.inputBoundary, lineWidth: focusedInput.wrappedValue == .reps(log.id, index) ? 2 : 1) }
                                .focused(focusedInput, equals: .reps(log.id, index))
                                .accessibilityLabel("\(log.exerciseName), set \(index + 1), reps")
                                .accessibilityHint(recorded ? "Recorded. Edit reps to change this set." : "Enter reps to record this set.")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        if index != log.reps.indices.last {
                            HomeTheme.divider.opacity(0.45).frame(height: 0.5).padding(.horizontal, 16)
                        }
                    }
                }
                .padding(.bottom, 10)
                .background(HomeTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                .shadow(color: Color(hex: "#9F7646").opacity(0.08), radius: 10, y: 5)
                Button {
                    let previous = log.reps
                    log.reps = previous + [0]
                    do { try modelContext.save() }
                    catch { log.reps = previous; showingSetSaveError = true }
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
        .padding(16)
        .homeRaisedSurface()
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
        .onChange(of: log.reps) { _, _ in persist() }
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
        let weight: String
        if previous.usesBodyweight {
            weight = "BW \(weightUnit.format(previous.bodyweightKg)) \(weightUnit.symbol) · external \(weightUnit.format(previous.weight)) \(weightUnit.symbol)"
        } else {
            weight = "\(weightUnit.format(previous.weight)) \(weightUnit.symbol)"
        }
        return weight + " · " + repsSummary(previous.reps)
    }

    private func bindingForRep(_ index: Int) -> Binding<Int> {
        Binding(
            get: {
                guard log.reps.indices.contains(index) else { return 0 }
                return log.reps[index]
            },
            set: { newValue in
                var updated = log.reps
                guard updated.indices.contains(index) else { return }
                updated[index] = newValue
                log.reps = updated
                if newValue > 0, let session = log.session {
                    SessionTimingLifecycle.recordFirstRep(in: session)
                }
            }
        )
    }

    private func bindingForRepText(_ index: Int) -> Binding<String> {
        Binding(
            get: {
                let value = bindingForRep(index).wrappedValue
                return value == 0 ? "" : String(value)
            },
            set: { newValue in
                let trimmedValue = newValue.trimmingCharacters(in: .whitespacesAndNewlines)

                guard !trimmedValue.isEmpty else {
                    bindingForRep(index).wrappedValue = 0
                    return
                }

                let digitsOnly = trimmedValue.filter(\.isNumber)
                if let parsedValue = Int(digitsOnly) {
                    bindingForRep(index).wrappedValue = parsedValue
                }
            }
        )
    }

    private func persist() {
        if log.usesBodyweight, log.bodyweightKg > 0 {
            log.definition.lastBodyweightKg = log.bodyweightKg
        }
        do {
            try modelContext.save()
        } catch {
            print("Error saving log updates: \(error)")
        }
    }

    private func repsSummary(_ reps: [Int]) -> String {
        guard !reps.isEmpty else { return "" }
        return reps.map { String($0) }.joined(separator: ", ") + " reps"
    }

    private var externalWeightBinding: Binding<Double> {
        Binding(
            get: { weightUnit.fromKg(log.weight) },
            set: { log.weight = weightUnit.toKg($0) }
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
