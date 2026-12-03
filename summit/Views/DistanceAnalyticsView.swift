import SwiftUI
import Charts

struct DistanceAnalyticsView: View {
    let samples: [MeasuredExerciseSample]
    let from: Date
    let through: Date
    let unit: WeightUnit
    @State private var mode: DistanceAnalyticsMode = .volume
    @State private var selectedDistance: Double?
    @State private var selectedLoad: Double?
    @State private var selectedDate: Date?
    @State private var showingHelp = false
    @State private var filtersInitialized = false

    private var history: [MeasuredExerciseSample] { samples.filter { $0.type == .distance && $0.date <= through }.sorted { $0.date < $1.date } }
    private var periodSamples: [MeasuredExerciseSample] { MeasuredExerciseSample.matching(samples, type: .distance, load: nil, from: from, through: through) }
    private var weighted: Bool { history.contains { $0.totalKg > 0 } }
    private var activeMode: DistanceAnalyticsMode { weighted ? mode : .distance }
    private var distances: [Double] { Set(history.flatMap(\.measurements)).sorted() }
    private var loads: [Double] { Set(history.map(\.totalKg)).sorted() }
    private var points: [DistanceAnalyticsPoint] { DistanceAnalytics.points(periodSamples, mode: activeMode, distance: selectedDistance, load: selectedLoad) }
    private var title: String { switch activeMode { case .volume: "Best set · carry volume"; case .weight: "Weight at a fixed distance"; case .distance: "Longest distance per set" } }
    private var suffix: String { activeMode == .volume ? unit.symbol + "·m" : (activeMode == .weight ? unit.symbol : "m") }
    private func displayed(_ value: Double) -> Double { activeMode == .distance ? value : unit.fromKg(value) }
    private func formatted(_ value: Double) -> String { displayed(value).formatted(.number.precision(.fractionLength(0...1))) + " " + suffix }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if weighted {
                Picker("Distance progress view", selection: $mode) {
                    ForEach(DistanceAnalyticsMode.allCases) { Text($0.title).tag($0) }
                }.pickerStyle(.segmented)
            }
            filters
            HStack(alignment: .center) {
                Text(title).font(HomeTheme.font(19, weight: "DemiBold", relativeTo: .title3))
                Spacer()
                Button { showingHelp = true } label: { Image(systemName: "questionmark.circle").frame(minWidth: 44, minHeight: 44) }
                    .buttonStyle(.plain).foregroundStyle(HomeTheme.secondary).accessibilityLabel("About distance progress")
            }
            if activeMode == .volume {
                Text("Total carry volume: " + formatted(DistanceAnalytics.totalVolume(periodSamples)))
                    .font(HomeTheme.font(15, weight: "Medium"))
                Text("Total external weight × metres · all recorded sets in this period")
                    .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
            } else if activeMode == .distance {
                let matching = periodSamples.filter { selectedLoad == nil || DistanceAnalytics.matches($0.totalKg, selectedLoad!) }
                Text("Total distance: " + ExerciseTrackingType.distance.formatted(matching.reduce(0) { $0 + $1.total }))
                    .font(HomeTheme.font(15, weight: "Medium"))
                Text(selectedLoad == nil ? "All weights · loads can differ between points" : "Comparing sets at the selected total load")
                    .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
            } else {
                Text("Only sets matching the selected distance · total external weight")
                    .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
            }
            if points.isEmpty {
                ContentUnavailableView("No matching sets", systemImage: "figure.walk", description: Text("Choose another filter or period, or record a matching set."))
            } else {
                if let latest = points.last {
                    Text("Latest: " + formatted(latest.value)).font(HomeTheme.font(16, weight: "DemiBold"))
                    Text(details(latest)).font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                }
                chart
                Text(activeMode == .volume
                     ? "Best single set per completed exercise log. More weight or more metres raises volume. Equal values can involve different demands."
                     : "Each point represents one completed exercise log. These results do not contribute to estimated 1RM or rep-based plan volume.")
                    .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
            }
        }
        .padding(16).homeRaisedSurface().foregroundStyle(HomeTheme.ink)
        .onAppear { initializeFilters() }
        .onChange(of: samples.map(\.id)) { _, _ in initializeFilters() }
        .onChange(of: mode) { _, _ in selectedDate = nil }
        .onChange(of: from) { _, _ in selectedDate = nil }
        .onChange(of: through) { _, _ in selectedDate = nil }
        .alert("Distance progress", isPresented: $showingHelp) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Carry volume uses total external kilograms × metres. The chart shows the best single set; the period total adds every recorded set. It measures loaded carrying, not strength, calories, or mechanical work. Equal scores can involve different demands. Weight compares exact recorded distances; Distance compares loads. Per-hand weights are combined once. Unweighted exercises use distance. These values stay separate from rep-based plan metrics.")
        }
    }
    @ViewBuilder private var filters: some View {
        if activeMode == .weight {
            Menu {
                ForEach(distances, id: \.self) { value in
                    Button(ExerciseTrackingType.distance.formatted(value)) { selectedDistance = value; selectedDate = nil }
                }
            } label: { filterLabel(selectedDistance.map { ExerciseTrackingType.distance.formatted($0) } ?? "Choose distance") }
                .accessibilityLabel("Distance filter")
        } else if activeMode == .distance {
            Menu {
                Button("All weights") { selectedLoad = nil; selectedDate = nil }
                ForEach(loads, id: \.self) { value in
                    Button("\(unit.format(value)) \(unit.symbol) total") { selectedLoad = value; selectedDate = nil }
                }
            } label: { filterLabel(selectedLoad.map { "\(unit.format($0)) \(unit.symbol) total" } ?? "All weights") }
                .accessibilityLabel("Weight filter")
        }
    }
    private func filterLabel(_ text: String) -> some View {
        Label(text, systemImage: "line.3.horizontal.decrease")
            .font(HomeTheme.font(14, weight: "Medium")).padding(12)
            .background(HomeTheme.quietSurface, in: RoundedRectangle(cornerRadius: 12))
    }
    private func initializeFilters() {
        guard !history.isEmpty else { return }
        if selectedDistance == nil || !distances.contains(selectedDistance!) { selectedDistance = history.last?.longest }
        if !filtersInitialized || (selectedLoad != nil && !loads.contains(selectedLoad!)) { selectedLoad = history.last?.totalKg }
        filtersInitialized = true
        selectedDate = nil
    }
    private func details(_ point: DistanceAnalyticsPoint) -> String {
        point.sample.basis.label(totalKg: point.sample.totalKg, unit: unit) + " · " + ExerciseTrackingType.distance.formatted(point.distance)
    }
    private var chart: some View {
        let selected = selectedDate.flatMap { date in points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) } }
        return Chart(points) { point in
            LineMark(x: .value("Date", point.date), y: .value(title, displayed(point.value))).foregroundStyle(HomeTheme.orange)
            PointMark(x: .value("Date", point.date), y: .value(title, displayed(point.value))).foregroundStyle(HomeTheme.orange)
                .accessibilityLabel(point.date.formatted(date: .abbreviated, time: .omitted))
                .accessibilityValue(formatted(point.value) + ", " + details(point))
            if let selected, selected.id == point.id {
                RuleMark(x: .value("Date", point.date)).foregroundStyle(HomeTheme.orange.opacity(0.3))
                    .annotation(position: .top, alignment: .leading) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(point.date, format: .dateTime.month().day())
                            Text(formatted(point.value))
                            Text(details(point))
                        }.font(HomeTheme.font(12)).padding(8).background(HomeTheme.quietSurface, in: RoundedRectangle(cornerRadius: 8))
                    }
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) { value in
            AxisGridLine(); AxisValueLabel(anchor: .topTrailing) { if let date = value.as(Date.self) { Text(date, format: .dateTime.month().day()).fixedSize() } }
        } }
        .chartYAxis { AxisMarks(position: .leading) { value in
            AxisGridLine(); AxisValueLabel { if let number = value.as(Double.self) { Text(number.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))) } }
        } }
        .chartYScale(domain: 0...max(1, (points.map { displayed($0.value) }.max() ?? 0) * 1.2))
        .frame(height: 240)
        .accessibilityLabel(title + " in " + suffix)
    }
}
