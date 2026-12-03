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
    @State private var showingRepInfo = false
    @State private var showingError = false
    @State private var showingMoreOptions = false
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
                if !suggestions.isEmpty && suggestedName != setup.normalizedName {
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
                if setup.trackingType == .reps {
                    bodyweightFields
                    DisclosureGroup("More options", isExpanded: $showingMoreOptions) {
                        Toggle("Estimate one-rep max", isOn: Binding(get: { setup.strengthEstimateEnabled != false }, set: { setup.strengthEstimateEnabled = $0 ? nil : false }))
                            .tint(HomeTheme.orange).padding(.top, 12)
                        Text("Turn off for partial-rep routines, such as 21s. Your sets and lifting volume are still recorded.")
                            .font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                    }
                    .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary).padding(.horizontal, 6)
                }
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
                setup.repCalculationVersion = suggestion.repCalculationVersion
                setup.repEntryMode = suggestion.repEntryMode; setup.strengthEstimateEnabled = suggestion.strengthEstimateEnabled
                setup.distance = suggestion.distance; setup.duration = suggestion.duration
                setup.repsMin = suggestion.repsMin; setup.repsMax = suggestion.repsMax
                setup.usesBodyweight = suggestion.usesBodyweight; setup.bodyweight = suggestion.bodyweight; setup.bodyweightFactor = suggestion.bodyweightFactor
                lastPerformance = log
            }
            .onChange(of: setup.usesBodyweight) { _, usesBodyweight in
                if usesBodyweight && setup.trackingType == .reps { setup.weightBasis = .total }
            }
            .onChange(of: setup.repsMin) { _, value in if value > setup.repsMax { setup.repsMax = value } }
            .onChange(of: setup.repsMax) { _, value in if value < setup.repsMin { setup.repsMin = value } }
            .alert("Bodyweight factor", isPresented: $showingFactorInfo) { Button("OK", role: .cancel) {} } message: {
                Text("The factor estimates how much of bodyweight plus external weight contributes to the lift. 1.0 uses full bodyweight; push-ups typically use a lower factor.")
            }
            .alert("How do you perform the reps?", isPresented: $showingRepInfo) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Both sides together\nExample: dumbbell chest press. Enter one rep count: 8 presses = 8 reps.\n\nOne side at a time\nExample: split squat or single-arm row. Enter left and right reps; both sides count as one set.\n\nPer dumbbell uses a pair. Enter one dumbbell’s weight; Summit combines both.")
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
                if setup.trackingType == .reps && !setup.usesBodyweight {
                    VStack(alignment: .leading, spacing: 10) {
                        if setup.repCalculationVersion != 2 && setup.sideMode == .eachSide {
                            Text("Earlier setup: weight was entered per working side. Check the weight and rep options before saving; recorded history stays unchanged.")
                                .font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                        }
                        Text("Weight entered as").font(HomeTheme.font(14, weight: "Medium"))
                        if dynamicTypeSize.isAccessibilitySize {
                            weightOption("Total", basis: .total)
                            weightOption("Per dumbbell", basis: .perHand)
                        } else {
                            Picker("Weight entered as", selection: $setup.weightBasis) {
                                Text("Total").tag(ExerciseWeightBasis.total)
                                Text("Per dumbbell").tag(ExerciseWeightBasis.perHand)
                            }.pickerStyle(.segmented)
                        }
                        HStack {
                            Text("Reps recorded").font(HomeTheme.font(14, weight: "Medium"))
                            Button { focus = nil; showingRepInfo = true } label: {
                                Image(systemName: "questionmark.circle").frame(minWidth: 44, minHeight: 44)
                            }.buttonStyle(.plain).foregroundStyle(HomeTheme.secondary)
                                .accessibilityLabel("About recording reps")
                            Spacer()
                        }
                        if dynamicTypeSize.isAccessibilitySize {
                            repOption("Both sides together", mode: .total)
                            repOption("One side at a time", mode: .eachSide)
                        } else {
                            ViewThatFits(in: .horizontal) {
                                repPicker
                                VStack(alignment: .leading, spacing: 8) {
                                    repOption("Both sides together", mode: .total)
                                    repOption("One side at a time", mode: .eachSide)
                                }
                            }
                        }
                    }
                    WorkoutFormDivider()
                }
                targetLayout {
                    Text(setup.usesBodyweight && setup.trackingType == .reps ? "External weight" : (setup.weightBasis == .perHand ? (setup.trackingType == .reps ? "Weight per dumbbell" : "Weight per hand") : "Target weight"))
                    Spacer(minLength: 8)
                    HStack(spacing: 8) {
                        TextField("0", value: weightBinding, format: .number)
                            .keyboardType(.decimalPad).focused($focus, equals: .weight)
                            .multilineTextAlignment(.trailing).frame(width: dynamicTypeSize.isAccessibilitySize ? 150 : 78, height: 44).padding(.horizontal, 10)
                            .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel("Target weight in " + unit.symbol + (setup.weightBasis == .perHand ? (setup.trackingType == .reps ? " per dumbbell" : " per hand") : " total"))
                        Text(unit.symbol).foregroundStyle(HomeTheme.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if setup.weightBasis == .perHand {
                    Text(setup.trackingType == .reps ? "2 × \(unit.format(setup.weight / 2)) \(unit.symbol) · \(unit.format(setup.weight)) \(unit.symbol) total" : setup.weightBasis.label(totalKg: setup.weight, unit: unit)).font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                WorkoutFormDivider()
                if setup.trackingType == .reps {
                    Stepper("Minimum reps\(setup.sideMode == .eachSide ? " each side" : ""): \(setup.repsMin)", value: $setup.repsMin, in: 1...max(30, setup.repsMin))
                    WorkoutFormDivider()
                    Stepper("Maximum reps\(setup.sideMode == .eachSide ? " each side" : ""): \(setup.repsMax)", value: $setup.repsMax, in: 1...max(30, setup.repsMax))
                    WorkoutFormDivider()
                }
                Stepper("Sets: \(setup.sets)", value: $setup.sets, in: 1...max(20, setup.sets))
                    .accessibilityIdentifier("planned-set-count").accessibilityValue(String(setup.sets))
            }
            .font(HomeTheme.font(15, weight: "Medium")).foregroundStyle(HomeTheme.ink)
        }
    }
    private func weightOption(_ title: String, basis: ExerciseWeightBasis) -> some View {
        Button { setup.weightBasis = basis } label: {
            HStack {
                Text(title).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Image(systemName: setup.weightBasis == basis ? "checkmark.circle.fill" : "circle")
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(setup.weightBasis == basis ? HomeTheme.link : HomeTheme.ink)
            .accessibilityAddTraits(setup.weightBasis == basis ? .isSelected : [])
    }
    private var repPicker: some View {
        Picker("Reps recorded", selection: $setup.sideMode) {
            Text("Both sides together").tag(RepEntryMode.total)
            Text("One side at a time").tag(RepEntryMode.eachSide)
        }.pickerStyle(.segmented).fixedSize(horizontal: true, vertical: false)
    }
    private func repOption(_ title: String, mode: RepEntryMode) -> some View {
        Button { setup.sideMode = mode } label: {
            HStack {
                Text(title).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Image(systemName: setup.sideMode == mode ? "checkmark.circle.fill" : "circle")
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(setup.sideMode == mode ? HomeTheme.link : HomeTheme.ink)
            .accessibilityAddTraits(setup.sideMode == mode ? .isSelected : [])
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
        Binding(get: { unit.fromKg(setup.weight / (setup.usesBodyweight && setup.trackingType == .reps ? 1 : setup.weightBasis.multiplier)) },
                set: { setup.weight = unit.toKg($0) * (setup.usesBodyweight && setup.trackingType == .reps ? 1 : setup.weightBasis.multiplier) })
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
        if clean.trackingType == .reps {
            clean.repCalculationVersion = 2
            if clean.usesBodyweight { clean.weightBasis = .total }
        }
        if clean.trackingType != .reps || clean.usesBodyweight { clean.repEntryMode = nil }
        do { focus = nil; try onSubmit(clean) }
        catch { errorMessage = "Your setup wasn't saved. " + error.localizedDescription; showingError = true }
    }
}
