import SwiftUI

/// Shared setup controls keep creation and editing in the same visual language.
struct ExerciseTrackingFields: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var type: ExerciseTrackingType
    @Binding var basis: ExerciseWeightBasis
    @Binding var distance: Double
    @Binding var duration: Int
    var focus: FocusState<ExerciseFormInput?>.Binding

    var body: some View {
        WorkoutFormCard(title: "Track by", helper: "Choose what you record for each set.") {
            VStack(alignment: .leading, spacing: 13) {
                Picker("Track by", selection: $type) {
                    ForEach(ExerciseTrackingType.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if type != .reps {
                    WorkoutFormDivider()
                    Picker("Weight entry", selection: $basis) {
                        ForEach(ExerciseWeightBasis.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Weight entry")
                    Text(basis == .perHand ? "Enter one dumbbell's weight. Total load includes both hands." : "Enter the total external weight. Leave at zero for unweighted sets.")
                        .font(HomeTheme.font(13, relativeTo: .footnote))
                        .foregroundStyle(HomeTheme.secondary)
                    WorkoutFormDivider()
                    if type == .distance {
                        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
                        layout {
                            Text("Distance per set")
                            Spacer(minLength: 8)
                            HStack(spacing: 8) {
                                TextField("0", value: $distance, format: .number)
                                    .keyboardType(.decimalPad)
                                    .focused(focus, equals: .distance)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: dynamicTypeSize.isAccessibilitySize ? 180 : 80)
                                    .workoutFormInput(minHeight: 44)
                                    .accessibilityLabel("Target distance in metres")
                                Text("m").foregroundStyle(HomeTheme.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Time per set")
                            HStack(spacing: 12) {
                                durationField("Minutes", component: .minutes)
                                durationField("Seconds", component: .seconds)
                            }
                        }
                    }
                }
            }
            .font(HomeTheme.font(15, weight: "Medium"))
            .foregroundStyle(HomeTheme.ink)
        }
    }

    private func durationField(_ title: String, component: DurationComponent) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(HomeTheme.font(12, relativeTo: .caption)).foregroundStyle(HomeTheme.secondary)
            TextField("0", value: component.binding(to: $duration), format: .number)
                .keyboardType(.numberPad)
                .focused(focus, equals: component == .minutes ? .minutes : .seconds)
                .workoutFormInput(minHeight: 44)
                .accessibilityLabel("Target duration, " + title.lowercased())
        }
    }
}

enum ExerciseFormInput: Hashable {
    case name, weight, repsMin, repsMax, sets, notes, bodyweight, distance, minutes, seconds
}

enum DurationComponent {
    case minutes, seconds
    func binding(to duration: Binding<Int>) -> Binding<Int> {
        Binding(get: { self == .minutes ? duration.wrappedValue / 60 : duration.wrappedValue % 60 }, set: { value in
            guard value >= 0 else { return }
            if self == .minutes {
                guard value <= (Int.max - 59) / 60 else { return }
                duration.wrappedValue = value * 60 + duration.wrappedValue % 60
            } else {
                guard value < 60 else { return }
                duration.wrappedValue = duration.wrappedValue / 60 * 60 + value
            }
        })
    }
}
