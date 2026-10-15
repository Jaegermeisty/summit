import SwiftUI
import SwiftData

/// Shared by plan creation and live-session add/replace. Contains targets, never results.
struct ExerciseSetupForm: View {
    let title: String
    let subtitle: String
    let actionTitle: String
    var preservationMessage: String? = nil
    let onCancel: () -> Void
    let onSubmit: (ExerciseSetupDraft) throws -> Void
    init(title: String, subtitle: String, actionTitle: String, preservationMessage: String? = nil,
         initialSetup: ExerciseSetupDraft = ExerciseSetupDraft(), onCancel: @escaping () -> Void,
         onSubmit: @escaping (ExerciseSetupDraft) throws -> Void) {
        self.title = title; self.subtitle = subtitle; self.actionTitle = actionTitle
        self.preservationMessage = preservationMessage; self.onCancel = onCancel; self.onSubmit = onSubmit
        _setup = State(initialValue: initialSetup)
        _suggestedName = State(initialValue: initialSetup.normalizedName.isEmpty ? nil : initialSetup.normalizedName)
    }
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(WeightUnit.storageKey) private var unitRaw = WeightUnit.kg.rawValue
    @State private var setup = ExerciseSetupDraft()
    @State private var definitions: [ExerciseDefinition] = []
    @State private var suggestedName: String?
    @State private var lastPerformance: ExerciseLog?
    @State private var showingFactorInfo = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @FocusState private var focus: ExerciseFormInput?
    private var unit: WeightUnit { WeightUnit(rawValue: unitRaw) ?? .kg }
    private var suggestions: [ExerciseDefinition] {
        guard !setup.normalizedName.isEmpty else { return [] }
        let prefix = definitions.filter { $0.normalizedName.hasPrefix(setup.normalizedName) }
        return Array((prefix.isEmpty ? definitions.filter { $0.normalizedName.contains(setup.normalizedName) } : prefix).prefix(6))
    }

    var body: some View {
        NavigationStack {
            WorkoutFormPage(title: title, subtitle: subtitle, actionTitle: actionTitle, canSubmit: setup.valid,
                            onCancel: onCancel, onSubmit: submit) {
                if let preservationMessage {
                    WorkoutFormCard(title: "Recorded sets stay saved", helper: preservationMessage) { EmptyView() }
                }
                WorkoutFormCard(title: title.hasPrefix("Replace") ? "With" : "Exercise name", helper: "Search your exercises or name a new movement.") {
                    TextField("Search or name an exercise", text: $setup.name)
                        .textInputAutocapitalization(.words).focused($focus, equals: .name).workoutFormInput()
                        .accessibilityLabel("Exercise name")
                }
                if !suggestions.isEmpty {
                    WorkoutFormCard(title: "Suggestions") {
                        VStack(spacing: 0) {
                            ForEach(suggestions) { definition in
                                Button { applySuggestion(definition.name) } label: {
                                    HStack {
                                        Text(definition.name)
                                        Spacer()
                                        if suggestedName == definition.normalizedName { Image(systemName: "checkmark").foregroundStyle(HomeTheme.link) }
                                    }
                                    .font(HomeTheme.font(15, weight: "Medium"))
                                    .foregroundStyle(HomeTheme.ink).frame(minHeight: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain).accessibilityLabel("Use " + definition.name)
                                if definition.id != suggestions.last?.id { WorkoutFormDivider() }
                            }
                        }
                    }
                }
                if let lastPerformance {
                    WorkoutFormCard(title: "Last time", helper: "Suggestions from a completed workout. Today's results are entered in the session.") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(lastPerformance.performanceSummary(unit: unit))
                                .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.ink)
                            if let date = lastPerformance.session?.date {
                                Text(date, format: .dateTime.day().month().year()).font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                            }
                        }
                    }
                }
                ExerciseTrackingFields(type: $setup.trackingType, basis: $setup.weightBasis, distance: $setup.distance, duration: $setup.duration, focus: $focus)
                targetFields
                if setup.trackingType == .reps { bodyweightFields }
                WorkoutFormCard(title: "Notes", helper: "Optional cues or reminders for this movement.") {
                    TextField("Add exercise notes", text: $setup.notes, axis: .vertical)
                        .lineLimit(3...6).focused($focus, equals: .notes).workoutFormInput(minHeight: 96)
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { focus = nil } }
            }
            .onAppear { definitions = (try? context.fetch(FetchDescriptor<ExerciseDefinition>(sortBy: [SortDescriptor(\.name)]))) ?? [] }
            .onChange(of: setup.name) { _, name in
                let normalized = ExerciseDefinition.normalize(name)
                if normalized != suggestedName, let definition = definitions.first(where: { $0.normalizedName == normalized }) { applySuggestion(definition.name) }
                else if !definitions.contains(where: { $0.normalizedName == normalized }) { suggestedName = nil; lastPerformance = nil }
            }
            .onChange(of: setup.trackingType) { _, type in
                guard suggestedName != nil, lastPerformance?.trackingType != type else { return }
                let (suggestion, log) = SessionWorkoutEditor.suggestion(for: setup.name, trackingType: type, in: context)
                setup.weight = suggestion.weight; setup.weightBasis = suggestion.weightBasis
                setup.distance = suggestion.distance; setup.duration = suggestion.duration
                setup.repsMin = suggestion.repsMin; setup.repsMax = suggestion.repsMax
                setup.usesBodyweight = suggestion.usesBodyweight; setup.bodyweight = suggestion.bodyweight; setup.bodyweightFactor = suggestion.bodyweightFactor
                lastPerformance = log
            }
            .onChange(of: setup.repsMin) { _, value in if value > setup.repsMax { setup.repsMax = value } }
            .onChange(of: setup.repsMax) { _, value in if value < setup.repsMin { setup.repsMin = value } }
            .alert("Bodyweight factor", isPresented: $showingFactorInfo) { Button("OK", role: .cancel) {} } message: {
                Text("The factor estimates how much of bodyweight plus external weight contributes to the lift. 1.0 uses full bodyweight; push-ups typically use a lower factor.")
            }
            .alert("Couldn't save exercise", isPresented: $showingError) { Button("OK", role: .cancel) {} } message: { Text(errorMessage) }
        }
    }

    private var targetLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
    }
    private var targetFields: some View {
        WorkoutFormCard(title: "Targets", helper: "Set the goal for each set. Record actual results in the live workout.") {
            VStack(spacing: 13) {
                targetLayout {
                    Text(setup.trackingType == .reps && setup.usesBodyweight ? "External weight" : (setup.trackingType != .reps && setup.weightBasis == .perHand ? "Weight per hand" : "Target weight"))
                    Spacer(minLength: 8)
                    HStack(spacing: 8) {
                        TextField("0", value: weightBinding, format: .number)
                            .keyboardType(.decimalPad).focused($focus, equals: .weight)
                            .multilineTextAlignment(.trailing).frame(width: dynamicTypeSize.isAccessibilitySize ? 150 : 78, height: 44).padding(.horizontal, 10)
                            .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel("Target weight in " + unit.symbol + (setup.trackingType == .reps ? "" : (setup.weightBasis == .perHand ? " per hand" : " total")))
                        Text(unit.symbol).foregroundStyle(HomeTheme.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if setup.trackingType != .reps && setup.weightBasis == .perHand {
                    Text(setup.weightBasis.label(totalKg: setup.weight, unit: unit)).font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                WorkoutFormDivider()
                if setup.trackingType == .reps {
                    Stepper("Minimum reps: \(setup.repsMin)", value: $setup.repsMin, in: 1...max(30, setup.repsMin))
                    WorkoutFormDivider()
                    Stepper("Maximum reps: \(setup.repsMax)", value: $setup.repsMax, in: 1...max(30, setup.repsMax))
                    WorkoutFormDivider()
                }
                Stepper("Sets: \(setup.sets)", value: $setup.sets, in: 1...max(20, setup.sets))
                    .accessibilityIdentifier("planned-set-count").accessibilityValue(String(setup.sets))
            }
            .font(HomeTheme.font(15, weight: "Medium")).foregroundStyle(HomeTheme.ink)
        }
    }
    private var bodyweightFields: some View {
        WorkoutFormCard(title: "Bodyweight", helper: "Use for pull-ups, push-ups, dips, and similar movements.") {
            VStack(alignment: .leading, spacing: 13) {
                Toggle("Bodyweight exercise", isOn: $setup.usesBodyweight).tint(HomeTheme.orange)
                if setup.usesBodyweight {
                    WorkoutFormDivider()
                    targetLayout {
                        Text("Bodyweight"); Spacer()
                        HStack(spacing: 8) {
                            TextField("0", value: bodyweightBinding, format: .number).keyboardType(.decimalPad)
                                .focused($focus, equals: .bodyweight).multilineTextAlignment(.trailing)
                                .frame(width: dynamicTypeSize.isAccessibilitySize ? 150 : 78, height: 44).workoutFormInput(minHeight: 44)
                                .accessibilityLabel("Bodyweight in " + unit.symbol)
                            Text(unit.symbol).foregroundStyle(HomeTheme.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack {
                        Text("Bodyweight factor")
                        Button { showingFactorInfo = true } label: { Image(systemName: "questionmark.circle") }
                            .accessibilityLabel("About bodyweight factor")
                        Spacer(); Text(String(format: "%.2f", setup.bodyweightFactor))
                    }
                    Slider(value: $setup.bodyweightFactor, in: 0.3...1.2, step: 0.05).tint(HomeTheme.orange)
                }
            }
            .font(HomeTheme.font(15, weight: "Medium")).foregroundStyle(HomeTheme.ink)
        }
    }
    private var weightBinding: Binding<Double> {
        Binding(get: { unit.fromKg(setup.weight / (setup.trackingType == .reps ? 1 : setup.weightBasis.multiplier)) },
                set: { setup.weight = unit.toKg($0) * (setup.trackingType == .reps ? 1 : setup.weightBasis.multiplier) })
    }
    private var bodyweightBinding: Binding<Double> {
        Binding(get: { unit.fromKg(setup.bodyweight) }, set: { setup.bodyweight = unit.toKg($0) })
    }
    private func applySuggestion(_ name: String) {
        focus = nil
        let result = SessionWorkoutEditor.suggestion(for: name, in: context)
        suggestedName = ExerciseDefinition.normalize(name); lastPerformance = result.1; setup = result.0
    }
    private func submit() {
        guard setup.valid else { return }
        var clean = setup
        clean.name = clean.name.trimmingCharacters(in: .whitespacesAndNewlines)
        clean.notes = clean.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.trackingType == .reps { clean.weightBasis = .total }
        do { focus = nil; try onSubmit(clean) }
        catch { errorMessage = "Your setup wasn't saved. " + error.localizedDescription; showingError = true }
    }
}
