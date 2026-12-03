import SwiftUI
import SwiftData

/// Opening this sheet is inspection. Only explicit edits alter the recorded sides.
struct SideSetEditor: View {
    let log: ExerciseLog
    let index: Int
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(WeightUnit.storageKey) private var unitRaw = WeightUnit.kg.rawValue
    @State private var draft: SideSet
    @State private var saveError = false
    @State private var weightText: [String: String] = [:]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var focus: String?
    init(log: ExerciseLog, index: Int) {
        self.log = log; self.index = index
        _draft = State(initialValue: log.sideSet(at: index))
    }
    private var unit: WeightUnit { WeightUnit(rawValue: unitRaw) ?? .kg }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(log.exerciseName).font(HomeTheme.font(22, weight: "Bold"))
                    Text("Record what each side did. A blank side stays pending; mark it not performed if you intentionally skipped it.")
                        .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary)
                    sideCard("Left", path: \.left)
                    sideCard("Right", path: \.right)
                }
                .frame(maxWidth: 620).padding(20).frame(maxWidth: .infinity)
            }
            .background(HomeCanvas())
            .navigationTitle("Set \(index + 1) · Sides")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { focus = nil; dismiss() } }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done typing") { focus = nil } }
            }
            .onChange(of: draft) { _, _ in save() }
            .alert("Couldn't save sides", isPresented: $saveError) {
                Button("Try again") { save() }
                Button("Keep editing", role: .cancel) { }
            } message: { Text("Your previous results are safe. Please try again.") }
        }
        .tint(HomeTheme.link).environment(\.colorScheme, .light)
    }
    private func sideCard(_ title: String, path: WritableKeyPath<SideSet, SidePerformance>) -> some View {
        WorkoutFormCard(title: title) {
            Toggle("Not performed", isOn: Binding(get: { draft[keyPath: path].notPerformed }, set: { draft[keyPath: path].notPerformed = $0 }))
                .tint(HomeTheme.orange).accessibilityLabel(title + " not performed")
            if !draft[keyPath: path].notPerformed {
                let inputLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(spacing: 12))
                inputLayout {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(log.weightBasis == .perHand ? "Per dumbbell (\(unit.symbol))" : "Weight (\(unit.symbol))").font(HomeTheme.font(13))
                        TextField(unit.format(log.weight / log.weightBasis.multiplier), text: Binding(get: { weightText[title] ?? unit.format((draft[keyPath: path].weightKg ?? log.weight) / log.weightBasis.multiplier) }, set: { text in
                            weightText[title] = text
                            if text.isEmpty { draft[keyPath: path].weightKg = nil }
                            else if let value = Double(text.replacingOccurrences(of: ",", with: ".")), value.isFinite, value >= 0 { draft[keyPath: path].weightKg = unit.toKg(value) * log.weightBasis.multiplier }
                        }))
                        .keyboardType(.decimalPad).focused($focus, equals: title + "weight").workoutFormInput()
                        .accessibilityLabel(title + " weight in " + unit.symbol)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Reps").font(HomeTheme.font(13))
                        TextField("—", text: Binding(get: { draft[keyPath: path].reps.map(String.init) ?? "" }, set: { text in
                            if text.isEmpty { draft[keyPath: path].reps = nil }
                            else if let value = Int(text), value >= 0 { draft[keyPath: path].reps = value }
                        }))
                        .keyboardType(.numberPad).focused($focus, equals: title + "reps").workoutFormInput()
                        .accessibilityLabel(title + " reps")
                    }
                }
                Text(draft[keyPath: path].recorded ? "Recorded" : "Pending")
                    .font(HomeTheme.font(13)).foregroundStyle(draft[keyPath: path].recorded ? SessionStyle.evergreen : HomeTheme.secondary)
            }
        }
    }
    private func save() {
        let previousReps = log.repsData; let previousSides = log.sideSetsData
        let previousTiming = (log.session?.date, log.session?.timingStartedAt, log.session?.timingStatus)
        log.updateSideSet(draft, at: index)
        if draft.hasRecordedWork, let session = log.session { SessionTimingLifecycle.recordFirstSet(in: session) }
        do { try context.save() }
        catch {
            log.repsData = previousReps; log.sideSetsData = previousSides
            if let date = previousTiming.0 { log.session?.date = date }
            log.session?.timingStartedAt = previousTiming.1; log.session?.timingStatus = previousTiming.2
            saveError = true
        }
    }
}
