//
//  AnalyticsView.swift
//  Summit
//
//  Created on 2026-02-08
//

import SwiftUI
import SwiftData
import Charts
import StoreKit

private enum AnalyticsMode: String, CaseIterable, Identifiable {
    case exercise = "Exercise"
    case plan = "Plan"

    var id: String { rawValue }
}

struct AnalyticsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var purchaseManager: PurchaseManager
    @State private var purchaseNotice: PurchaseNotice?
    @Query(sort: \ExerciseDefinition.name, order: .forward) private var definitions: [ExerciseDefinition]
    @Query(
        filter: #Predicate<WorkoutPlan> { plan in
            plan.isArchived == false
        },
        sort: \WorkoutPlan.createdAt,
        order: .reverse
    ) private var plans: [WorkoutPlan]
    @AppStorage(WeightUnit.storageKey) private var weightUnitRaw: String = WeightUnit.kg.rawValue

    @State private var period: AnalyticsPeriod = .quarter
    @State private var snapshotNow = SummitClock.now
    @State private var observations: [AnalyticsObservation] = []
    @State private var sessionSamples: [AnalyticsSessionSample] = []
    @State private var allPlanSamples: [AnalyticsPlanSample] = []
    @State private var overviewError = false
    @State private var mode: AnalyticsMode = .exercise
    @State private var selectedExerciseId: UUID?
    @State private var selectedPlanId: UUID?
    @AppStorage("pinnedExerciseIds") private var pinnedExerciseIdsData: Data = Data()

    @State private var selectedRepMode: RepAnalyticsMode = .total
    @State private var availableRepModes: [RepAnalyticsMode] = [.total]
    @State private var trackingType: ExerciseTrackingType = .reps
    @State private var availableTrackingTypes: [ExerciseTrackingType] = [.reps]
    @State private var measuredSamples: [MeasuredExerciseSample] = []
    @State private var selectedLoad: Double?
    @State private var selectedMeasuredDate: Date?
    @State private var bestRecentPairSummary: String?
    @State private var bestRecentSet: (load: Double, reps: Int, date: Date)?
    @State private var exerciseSeries: [ExerciseMetricPoint] = []
    @State private var planSeries: [PlanMetricPoint] = []
    @State private var showingPlanStrengthInfo = false
    @State private var showingPlanVolumeInfo = false
    @State private var showingExerciseInfo = false
    @State private var showingExercisePicker = false
    @State private var selectedExercisePoint: ExerciseMetricPoint?
    @State private var selectedPlanStrengthPoint: PlanMetricPoint?
    @State private var selectedPlanVolumePoint: PlanMetricPoint?

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .kg
    }

    var body: some View {
        analyticsContent
        .tint(HomeTheme.link)
        .environment(\.colorScheme, .light)
        .purchaseFeedback($purchaseNotice)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear {
            snapshotNow = SummitClock.now
            reloadOverview()
            if selectedExerciseId == nil {
                #if SUMMIT_SCREENSHOTS
                let previewName: String
                switch ScreenshotFixture.scenario {
                case "independent-analytics": previewName = "Bulgarian split squat"
                case "side-analytics": previewName = "Half-kneeling single-arm cable row"
                case "measured-distance": previewName = "Farmer's carry"
                case "measured-time": previewName = "Plank"
                default: previewName = "Bench Press"
                }
                selectedExerciseId = definitions.first { $0.name == previewName }?.id ?? definitions.first?.id
                #else
                selectedExerciseId = definitions.first?.id
                #endif
            }
            if selectedPlanId == nil {
                selectedPlanId = plans.first(where: { $0.isActive })?.id ?? plans.first?.id
            }
            prunePinnedIds(using: definitions)
            reloadExerciseSeries()
            reloadPlanSeries()
        }
        .onChange(of: period) { _, _ in
            selectedExercisePoint = nil
            selectedMeasuredDate = nil
            selectedPlanStrengthPoint = nil
            selectedPlanVolumePoint = nil
            reloadExerciseSeries()
            reloadPlanSeries()
        }
        .onChange(of: purchaseManager.isPro) { _, _ in reloadOverview() }
        .onChange(of: definitions) { _, newDefinitions in
            prunePinnedIds(using: newDefinitions)
            if selectedExerciseId == nil || !newDefinitions.contains(where: { $0.id == selectedExerciseId }) {
                selectedExerciseId = newDefinitions.first?.id
            }
        }
        .onChange(of: plans) { _, newPlans in
            if selectedPlanId == nil || !newPlans.contains(where: { $0.id == selectedPlanId }) {
                selectedPlanId = newPlans.first(where: { $0.isActive })?.id ?? newPlans.first?.id
            }
        }
        .onChange(of: selectedExerciseId) { _, _ in
            trackingType = .reps
            reloadExerciseSeries(resetLoad: true)
        }
        .onChange(of: trackingType) { _, _ in
            selectedMeasuredDate = nil
            reloadExerciseSeries(resetLoad: true)
        }
        .onChange(of: weightUnitRaw) { _, _ in
            selectedExercisePoint = nil
            reloadExerciseSeries()
        }
        .onChange(of: selectedRepMode) { _, _ in
            selectedExercisePoint = nil; reloadExerciseSeries()
        }
        .onChange(of: selectedPlanId) { _, _ in
            reloadPlanSeries()
        }
    }

    private var overview: AnalyticsOverview {
        AnalyticsOverview(observations: observations, samples: sessionSamples, plans: allPlanSamples,
                          period: period, now: snapshotNow, calendar: SummitClock.calendar)
    }

    private var analyticsContent: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 760 && !dynamicTypeSize.isAccessibilitySize
            ScrollView {
                if wide {
                    HStack(alignment: .top, spacing: 24) {
                        analyticsLead(compactColumn: true)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        analyticsExplore(showBothModes: purchaseManager.isPro)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 56)
                    .frame(maxWidth: 1260)
                    .frame(maxWidth: .infinity)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        analyticsLead(compactColumn: false)
                        analyticsExplore(showBothModes: false)
                    }
                    .frame(maxWidth: 800)
                    .padding(.bottom, 40)
                    .frame(maxWidth: .infinity)
                }
            }
            .foregroundStyle(HomeTheme.ink)
            .safeAreaPadding(.top, wide ? 24 : 12)
        }
        .background(analyticsBackground)
    }

    @ViewBuilder
    private func analyticsLead(compactColumn: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            analyticsHeader.padding(.horizontal, 16)
            if purchaseManager.isPro {
                if overviewError {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Couldn’t load your overview.")
                        Button("Try again", action: reloadOverview)
                    }.padding(20)
                } else {
                    AnalyticsOverviewView(overview: overview, period: period, unit: weightUnit, compactColumn: compactColumn)
                        .padding(.horizontal, 16)
                }
            } else {
                proSummaryCard.padding(.horizontal, 16)
            }
        }
    }

    private func analyticsExplore(showBothModes: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if showBothModes {
                Text("Explore your data")
                    .font(HomeTheme.font(22, weight: "DemiBold", relativeTo: .title2))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                exerciseSection
                Text("Plan progress")
                    .font(HomeTheme.font(22, weight: "DemiBold", relativeTo: .title2))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                planSection
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        Text("Explore your data").font(HomeTheme.font(20, weight: "DemiBold", relativeTo: .title2))
                        Spacer(minLength: 0)
                        analyticsModePicker.frame(width: 160)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Explore your data").font(HomeTheme.font(22, weight: "DemiBold", relativeTo: .title2))
                        analyticsModePicker
                    }
                }.padding(.horizontal, 16).padding(.top, 8)
                if mode == .exercise { exerciseSection } else { planSection }
                }
        }
    }

    private var analyticsHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 12) {
                Text("Analytics")
                    .font(HomeTheme.font(32, weight: "Bold", relativeTo: .largeTitle))
                Spacer(minLength: 8)
                periodMenu
            }

            if !overviewError {
                AnalyticsMascotSummary(state: overview.mascotState)
            }
        }
    }

    private var periodMenu: some View {
        Menu {
            ForEach(AnalyticsPeriod.allCases) { choice in
                Button {
                    period = choice
                } label: {
                    if period == choice {
                        Label(choice.menuTitle, systemImage: "checkmark")
                    } else {
                        Text(choice.menuTitle)
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(period.rawValue)
                    .font(HomeTheme.font(13, weight: "DemiBold"))
                    .foregroundStyle(HomeTheme.ink)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(HomeTheme.secondary)
            }
            .padding(.horizontal, 11)
            .frame(minWidth: 72, minHeight: 36)
            .background(HomeTheme.surface.opacity(0.72), in: Capsule())
            .overlay {
                Capsule()
                    .stroke(HomeTheme.divider.opacity(0.75), lineWidth: 0.7)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Analytics period, \(period.menuTitle)")
    }

    private var proSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 26, weight: .medium))
                    .accessibilityHidden(true)
                Text("Analytics with Pro")
                    .font(HomeTheme.font(24, weight: "DemiBold", relativeTo: .title2))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("Estimated 1RM trends, training insights, and plan-cycle comparisons from your recorded workouts.")
                .font(HomeTheme.font(15)).foregroundStyle(HomeTheme.secondary)
            Button { Task { purchaseNotice = await purchaseManager.purchase() } } label: { Text("Unlock Pro") }
                .buttonStyle(HomePrimaryButtonStyle())
                .disabled(purchaseManager.isProcessing)
            HStack {
                Text(purchaseManager.product.map { "\($0.displayPrice) · One-time purchase" } ?? "One-time purchase")
                Spacer()
                Button("Restore") { Task { purchaseNotice = await purchaseManager.restorePurchases() } }.frame(minHeight: 44)
                    .disabled(purchaseManager.isProcessing)
            }.font(HomeTheme.font(12))
        }.padding(20).homeRaisedSurface()
    }

    private func reloadOverview() {
        do {
            let data = try AnalyticsDataSource.samples(in: modelContext)
            observations = data.observations
            sessionSamples = data.sessions
            allPlanSamples = plans.map { .init(id: $0.id.uuidString, name: $0.name, points: AnalyticsDataSource.cycles(for: $0, in: modelContext)) }
            overviewError = false
        } catch { overviewError = true }
    }

    private var exerciseSection: some View {
        let pinnedIds = pinnedExerciseIds

        return VStack(spacing: 16) {
            infoCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Text("Exercise")
                            .font(HomeTheme.font(14))
                            .foregroundStyle(HomeTheme.secondary)
                        Button {
                            showingExerciseInfo = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 10) {
                        Button {
                            showingExercisePicker = true
                        } label: {
                            HStack(spacing: 6) {
                                Text(selectedExerciseName)
                                    .lineLimit(2)
                                    .truncationMode(.tail)
                                    .font(HomeTheme.font(16))
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption)
                            }
                            .foregroundStyle(HomeTheme.ink)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(HomeTheme.quietSurface)
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            togglePinForSelectedExercise()
                        } label: {
                            Image(systemName: isSelectedExercisePinned ? "pin.slash" : "pin")
                                .foregroundStyle(isSelectedExercisePinned ? HomeTheme.secondary : HomeTheme.orange)
                                .padding(8)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(HomeTheme.quietSurface)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(selectedExerciseId == nil)
                        .accessibilityLabel(isSelectedExercisePinned ? "Unpin exercise" : "Pin exercise")
                    }
                }
            }
            .padding(.horizontal, 16)
            if availableTrackingTypes.count > 1 {
                Picker("Tracking type", selection: $trackingType) {
                    ForEach(availableTrackingTypes) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
            }

            if trackingType == .reps && availableRepModes.count > 1 {
                Picker("Logging convention", selection: $selectedRepMode) {
                    ForEach(availableRepModes) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).padding(.horizontal, 16)
            }
            if !purchaseManager.isPro {
                infoCard {
                    lockedChartPlaceholder(message: "Unlock Pro to view exercise analytics.")
                }
                .padding(.horizontal, 16)
            } else if trackingType == .distance {
                DistanceAnalyticsView(samples: measuredSamples, from: period.start(now: snapshotNow, calendar: SummitClock.calendar), through: snapshotNow, unit: weightUnit)
                    .id(selectedExerciseId)
                    .padding(.horizontal, 16)
            } else if trackingType != .reps {
                measuredExerciseSection
                    .padding(.horizontal, 16)
            } else if exerciseSeries.isEmpty {
                infoCard {
                    ContentUnavailableView {
                        Label("No Exercise Data", systemImage: "chart.line.uptrend.xyaxis")
                            .foregroundStyle(HomeTheme.ink)
                    } description: {
                        Text("No recorded observations in this period. Try a longer range or complete a workout.")
                            .foregroundStyle(HomeTheme.secondary)
                    }
                }
                .padding(.horizontal, 16)
            } else {
                infoCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(selectedRepMode == .legacyEachSide ? "Estimated 1RM · best side (\(weightUnit.symbol))" : "Estimated 1RM (\(weightUnit.symbol))").font(HomeTheme.font(18, weight: "DemiBold"))
                        if selectedRepMode == .perSide {
                            Text("One estimate for both sides: average of both sides per complete set, then the best set. Volume includes all recorded reps.")
                                .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
                        } else if selectedRepMode == .legacyEachSide {
                            Text("Earlier records retain their original best-side calculation and are shown separately.")
                                .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
                        }
                        if let summary = bestRecentPairSummary {
                            Text("Best recorded set: " + summary)
                                .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
                        } else if let best = bestRecentSet {
                            Text("Best recorded set: \(weightUnit.format(best.load)) \(weightUnit.symbol) effective load × \(best.reps) reps")
                                .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
                        }
                        if let latest = exerciseSeries.last {
                            Text("Latest: \(weightUnit.format(latest.oneRepMax)) \(weightUnit.symbol)")
                                .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary)
                        }
                    let chartValues = exerciseSeries.map { weightUnit.fromKg($0.oneRepMax) }
                    let chartLow = max(0, (chartValues.min() ?? 0) * 0.9)
                    let chartHigh = max(chartLow + 1, (chartValues.max() ?? 1) * 1.05)
                    Chart(exerciseSeries) { point in
                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("1RM", weightUnit.fromKg(point.oneRepMax))
                        )
                        .foregroundStyle(HomeTheme.orange)

                        PointMark(
                            x: .value("Date", point.date),
                            y: .value("1RM", weightUnit.fromKg(point.oneRepMax))
                        )
                        .foregroundStyle(HomeTheme.orange)

                        if let selected = selectedExercisePoint {
                            RuleMark(x: .value("Date", selected.date))
                                .foregroundStyle(HomeTheme.orange.opacity(0.3))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                            PointMark(
                                x: .value("Date", selected.date),
                                y: .value("1RM", weightUnit.fromKg(selected.oneRepMax))
                            )
                            .symbolSize(60)
                            .foregroundStyle(HomeTheme.orange)
                            .annotation(position: .top, alignment: .leading) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(selected.date, format: .dateTime.month().day())
                                        .font(.caption2)
                                        .foregroundStyle(HomeTheme.secondary)
                                    Text("\(weightUnit.format(selected.oneRepMax)) \(weightUnit.symbol)")
                                        .font(.caption)
                                        .foregroundStyle(HomeTheme.ink)
                                    Text(selected.details).font(.caption2).foregroundStyle(HomeTheme.secondary)
                                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: 220, alignment: .leading)
                                }
                                .padding(6)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(HomeTheme.quietSurface)
                                )
                            }
                        }
                    }
                    .chartYScale(domain: chartLow...chartHigh)
                    .chartXAxis {
                        AxisMarks(values: .automatic) { _ in
                            AxisGridLine()
                                .foregroundStyle(HomeTheme.secondary.opacity(0.2))
                            AxisValueLabel(format: .dateTime.month().day())
                                .foregroundStyle(HomeTheme.secondary)
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { _ in
                            AxisGridLine()
                                .foregroundStyle(HomeTheme.secondary.opacity(0.2))
                            AxisValueLabel()
                                .foregroundStyle(HomeTheme.secondary)
                        }
                    }
                    .chartOverlay { proxy in
                        GeometryReader { geometry in
                            if let plotFrameAnchor = proxy.plotFrame {
                                let plotFrame = geometry[plotFrameAnchor]
                                Rectangle()
                                    .fill(Color.clear)
                                    .contentShape(Rectangle())
                                    .gesture(
                                        DragGesture(minimumDistance: 0)
                                            .onChanged { value in
                                                let x = value.location.x - plotFrame.origin.x
                                                guard x >= 0, x <= plotFrame.size.width else { return }
                                                if let date: Date = proxy.value(atX: x) {
                                                    selectedExercisePoint = nearestExercisePoint(to: date)
                                                }
                                            }
                                            .onEnded { _ in
                                                selectedExercisePoint = nil
                                            }
                                    )
                            }
                        }
                    }
                    .frame(height: 240)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .alert("Exercise Progress", isPresented: $showingExerciseInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Each point is one completed exercise log, not a daily average. Estimated 1RM = effective load × (1 + best reps/30). Bodyweight effective load = max(0, bodyweight + external weight) × factor. Historical zero-rep logs retain the original load fallback in this detailed chart; the insight layer excludes them. Distance charts offer carry volume (total external weight × metres), weight at a fixed distance, and distance at a fixed weight. Carry volume is not a strength or calorie estimate; equal products can have different demands. Time charts show the longest recorded set at the selected weight and period totals. All weights can mix different loads; these measurements are excluded from lifting volume and strength estimates.")
        }
        .sheet(isPresented: $showingExercisePicker) {
            exercisePickerSheet(pinnedIds: pinnedIds)
        }
    }

    private var filteredMeasuredSamples: [MeasuredExerciseSample] {
        MeasuredExerciseSample.matching(measuredSamples, type: trackingType, load: selectedLoad,
                                       from: period.start(now: snapshotNow, calendar: SummitClock.calendar), through: snapshotNow)
    }

    private var measuredExerciseSection: some View {
        let samples = filteredMeasuredSamples
        let loads = Set(measuredSamples.filter { $0.type == trackingType && $0.date <= snapshotNow }.map(\.totalKg)).sorted()
        let selected = selectedMeasuredDate.flatMap { date in samples.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) } }
        return infoCard {
            VStack(alignment: .leading, spacing: 16) {
                Menu {
                    Button("All weights") { selectedLoad = nil; selectedMeasuredDate = nil }
                    ForEach(loads, id: \.self) { load in
                        Button("\(weightUnit.format(load)) \(weightUnit.symbol) total") { selectedLoad = load; selectedMeasuredDate = nil }
                    }
                } label: {
                    Label(selectedLoad.map { "\(weightUnit.format($0)) \(weightUnit.symbol) total" } ?? "All weights", systemImage: "line.3.horizontal.decrease")
                        .font(HomeTheme.font(14, weight: "Medium"))
                        .padding(12).background(HomeTheme.quietSurface, in: RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel("Weight filter")
                if samples.isEmpty {
                    ContentUnavailableView("No \(trackingType.title) Data", systemImage: trackingType.symbol,
                                           description: Text("Record a set at this weight, choose All weights, or try a longer period."))
                } else {
                    Text(trackingType == .distance ? "Longest distance per set" : "Longest timed set")
                        .font(HomeTheme.font(19, weight: "DemiBold", relativeTo: .title3))
                    Text("Total \(trackingType == .distance ? "distance" : "time"): " + trackingType.formatted(samples.reduce(0) { $0 + $1.total }))
                        .font(HomeTheme.font(15, weight: "Medium"))
                    Text(selectedLoad == nil ? "All weights · loads can differ between points" : "Sets at the selected total load · " + period.caption)
                        .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
                    Chart(samples) { sample in
                        LineMark(x: .value("Date", sample.date), y: .value(trackingType.title, sample.longest))
                            .foregroundStyle(HomeTheme.orange)
                        PointMark(x: .value("Date", sample.date), y: .value(trackingType.title, sample.longest))
                            .foregroundStyle(HomeTheme.orange)
                            .accessibilityLabel(sample.date.formatted(date: .abbreviated, time: .omitted))
                            .accessibilityValue(trackingType.formatted(sample.longest) + ", " + sample.basis.label(totalKg: sample.totalKg, unit: weightUnit))
                        if let selected, selected.id == sample.id {
                            RuleMark(x: .value("Date", sample.date)).foregroundStyle(HomeTheme.orange.opacity(0.3))
                                .annotation(position: .top, alignment: .leading) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(sample.date, format: .dateTime.month().day())
                                        Text(trackingType.formatted(sample.longest))
                                        Text(sample.basis.label(totalKg: sample.totalKg, unit: weightUnit))
                                    }
                                    .font(HomeTheme.font(12)).padding(8)
                                    .background(HomeTheme.quietSurface, in: RoundedRectangle(cornerRadius: 8))
                                }
                        }
                    }
                    .chartXSelection(value: $selectedMeasuredDate)
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 3)) { value in
                            AxisGridLine()
                            AxisValueLabel(anchor: .topTrailing) {
                                if let date = value.as(Date.self) {
                                    Text(date, format: .dateTime.month().day()).fixedSize()
                                }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let number = value.as(Double.self) { Text(trackingType.formatted(number)) }
                            }
                        }
                    }
                    .chartYScale(domain: 0...max(1, (samples.map(\.longest).max() ?? 0) * 1.1))
                    .frame(height: 240)
                    Text("Each point is the longest set in one completed exercise log. These sets count towards workout activity; they do not contribute to estimated 1RM or lifting volume.")
                        .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
                }
            }
            .foregroundStyle(HomeTheme.ink)
        }
    }

    private var planSection: some View {
        VStack(spacing: 16) {
            infoCard {
                VStack(alignment: .leading, spacing: 10) {
                    Menu {
                        ForEach(plans) { plan in
                            Button(plan.name) {
                                selectedPlanId = plan.id
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "list.bullet")
                            Text(selectedPlanName)
                                .lineLimit(2)
                                .truncationMode(.tail)
                                .font(HomeTheme.font(16))
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.down")
                                .font(.caption)
                        }
                        .foregroundStyle(HomeTheme.ink)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(HomeTheme.quietSurface)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)

            if !purchaseManager.isPro {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Text("Plan Strength Score (\(weightUnit.symbol))")
                            .font(HomeTheme.font(17, weight: "DemiBold"))
                            .foregroundStyle(HomeTheme.secondary)
                        Button {
                            showingPlanStrengthInfo = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)

                    infoCard {
                        lockedChartPlaceholder(message: "Unlock Pro to view plan strength score.")
                    }
                    .padding(.horizontal, 16)

                    HStack(spacing: 6) {
                        Text("Plan Volume (\(weightUnit.symbol)·reps)")
                            .font(HomeTheme.font(17, weight: "DemiBold"))
                            .foregroundStyle(HomeTheme.secondary)
                        Button {
                            showingPlanVolumeInfo = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)

                    infoCard {
                        lockedChartPlaceholder(message: "Unlock Pro to view plan volume.")
                    }
                    .padding(.horizontal, 16)
                }
            } else if planSeries.isEmpty {
                infoCard {
                    ContentUnavailableView {
                        Label("No Plan Data", systemImage: "chart.bar.xaxis")
                            .foregroundStyle(HomeTheme.ink)
                    } description: {
                        Text("No rep-based full cycles in this period. A cycle needs every workout in the current plan/phase. Distance and time are shown in exercise analytics, not lifting metrics. Try All to see older cycles.")
                            .foregroundStyle(HomeTheme.secondary)
                    }
                }
                .padding(.horizontal, 16)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Text("Plan Strength Score (\(weightUnit.symbol))")
                            .font(HomeTheme.font(17, weight: "DemiBold"))
                            .foregroundStyle(HomeTheme.secondary)
                        Button {
                            showingPlanStrengthInfo = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)

                    infoCard {
                        VStack(alignment: .leading, spacing: 16) {
                            if planStrengthPoints.isEmpty {
                                Text("No strength estimates for these cycles. Recorded lifting volume is shown below.")
                                    .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary)
                            } else {
                                planInterpretation(volume: false)
                                strengthChart
                                planDrivers
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    HStack(spacing: 6) {
                        Text("Plan Volume (\(weightUnit.symbol)·reps)")
                            .font(HomeTheme.font(17, weight: "DemiBold"))
                            .foregroundStyle(HomeTheme.secondary)
                        Button {
                            showingPlanVolumeInfo = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)

                    infoCard {
                        VStack(alignment: .leading, spacing: 16) {
                            planInterpretation(volume: true)
                            volumeChart
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
        .alert("Plan Strength Score", isPresented: $showingPlanStrengthInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("One point per full plan cycle. For each workout in the cycle, we take each exercise’s best set and estimate 1RM (weight × (1 + reps/30)). Only rep exercises with strength estimates enabled contribute. Total and per-dumbbell entry use the same combined load. New per-side records use the average of both side estimates in each complete pair, then the best pair. Earlier each-side records retain their original best-side scale. This is a product score, not a measurement of overall strength; compare cycles with the same exercises and logging conventions.")
        }
        .alert("Plan Volume", isPresented: $showingPlanVolumeInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("One point per full plan cycle. Total volume is the sum of effective load × reps across all sets and exercises in that cycle, shown in kg·reps or lb·reps. Only rep exercises contribute; distance and time are excluded. Each-side sets count the actual work from both sides once. Cable weights are the recorded machine settings. Bodyweight logs retain their recorded bodyweight factor. Cycles use current template membership.")
        }
    }

    private var planStrengthPoints: [PlanMetricPoint] { planSeries.filter(\.hasStrengthData) }

    @ViewBuilder private func planInterpretation(volume: Bool) -> some View {
        if let latest = (volume ? planSeries : planStrengthPoints).last {
            Text("\(weightUnit.format(volume ? latest.volume : latest.strengthScore)) \(weightUnit.symbol)\(volume ? "·reps" : "")")
                .font(HomeTheme.font(26, weight: "DemiBold", relativeTo: .title2))
            let pair = Array((volume ? planSeries : planStrengthPoints).suffix(2))
            if pair.count == 2, AnalyticsOverview.comparable(pair),
               let change = AnalyticsOverview.percentage(from: volume ? pair[0].volume : pair[0].strengthScore,
                                                         to: volume ? pair[1].volume : pair[1].strengthScore) {
                Text(String(format: "%+.1f%% vs previous comparable cycle", change))
                    .font(HomeTheme.font(13, weight: "Medium"))
                    .foregroundStyle(change >= 0 ? SessionStyle.evergreen : HomeTheme.secondary)
            } else {
                Text("\(planSeries.count) completed cycle\(planSeries.count == 1 ? "" : "s") · comparison needs matching cycle composition")
                    .font(HomeTheme.font(12)).foregroundStyle(HomeTheme.secondary)
            }
        }
    }

    @ViewBuilder private var planDrivers: some View {
        let changed = AnalyticsOverview.drivers(planSeries)
        if !changed.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("What changed?").font(HomeTheme.font(17, weight: "DemiBold"))
                    Text("Estimated 1RM contributions vs previous cycle").font(HomeTheme.font(11)).foregroundStyle(HomeTheme.secondary)
                    ForEach(Array(changed.prefix(3))) { driver in
                        let delta = driver.delta
                        HStack {
                            Text(driver.name)
                            Spacer()
                            Text(String(format:"%+.1f %@", weightUnit.fromKg(delta), weightUnit.symbol))
                                .foregroundStyle(delta > 0 ? SessionStyle.evergreen : HomeTheme.secondary)
                        }.font(HomeTheme.font(13))
                        Divider().overlay(HomeTheme.divider)
                    }
                    Text("Contributions are summed when an exercise appears in multiple workouts.")
                        .font(HomeTheme.font(11)).foregroundStyle(HomeTheme.secondary)
                }
        }
    }

    private var pinnedExerciseIds: Set<UUID> {
        guard !pinnedExerciseIdsData.isEmpty else { return [] }
        let decoded = (try? JSONDecoder().decode([UUID].self, from: pinnedExerciseIdsData)) ?? []
        return Set(decoded)
    }

    private var isSelectedExercisePinned: Bool {
        guard let selectedExerciseId else { return false }
        return pinnedExerciseIds.contains(selectedExerciseId)
    }

    private func togglePinForSelectedExercise() {
        guard let selectedExerciseId else { return }
        var ids = pinnedExerciseIds
        if ids.contains(selectedExerciseId) {
            ids.remove(selectedExerciseId)
        } else {
            ids.insert(selectedExerciseId)
        }
        setPinnedExerciseIds(ids)
    }

    private func prunePinnedIds(using definitions: [ExerciseDefinition]) {
        let existing = Set(definitions.map(\.id))
        let filtered = pinnedExerciseIds.intersection(existing)
        if filtered != pinnedExerciseIds {
            setPinnedExerciseIds(filtered)
        }
    }

    private func setPinnedExerciseIds(_ ids: Set<UUID>) {
        pinnedExerciseIdsData = (try? JSONEncoder().encode(Array(ids))) ?? Data()
    }

    private var selectedExerciseName: String {
        guard let selectedExerciseId else { return "Select Exercise" }
        return definitions.first(where: { $0.id == selectedExerciseId })?.name ?? "Select Exercise"
    }

    private var selectedPlanName: String {
        guard let selectedPlanId else { return "Select Plan" }
        return plans.first(where: { $0.id == selectedPlanId })?.name ?? "Select Plan"
    }

    private func exercisePickerSheet(pinnedIds: Set<UUID>) -> some View {
        let pinned = definitions.filter { pinnedIds.contains($0.id) }
        let unpinned = definitions.filter { !pinnedIds.contains($0.id) }

        return NavigationStack {
            ZStack {
                analyticsBackground

                List {
                    if !pinned.isEmpty {
                        Section {
                            ForEach(pinned) { definition in
                                exercisePickerRow(definition, pinned: true)
                            }
                        } header: {
                            sectionHeader(title: "Pinned")
                        }
                    }

                    if !unpinned.isEmpty {
                        Section {
                            ForEach(unpinned) { definition in
                                exercisePickerRow(definition, pinned: false)
                            }
                        } header: {
                            sectionHeader(title: pinned.isEmpty ? "Exercises" : "All Exercises")
                        }
                    }

                    if pinned.isEmpty && unpinned.isEmpty {
                        infoCard {
                            ContentUnavailableView {
                                Label("No Exercises", systemImage: "dumbbell")
                                    .foregroundStyle(HomeTheme.ink)
                            } description: {
                                Text("Add exercises to see them here.")
                                    .foregroundStyle(HomeTheme.secondary)
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Choose Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        showingExercisePicker = false
                    }
                }
            }
        }
    }

    private var strengthChart: some View {
        Chart(planStrengthPoints) { point in
            LineMark(
                x: .value("Date", point.date),
                y: .value("Strength", weightUnit.fromKg(point.strengthScore)),
                series: .value("Calculation and routine", point.signature)
            )
            .foregroundStyle(HomeTheme.orange)
            PointMark(
                x: .value("Date", point.date),
                y: .value("Strength", weightUnit.fromKg(point.strengthScore))
            )
            .foregroundStyle(HomeTheme.orange)

            if let selected = selectedPlanStrengthPoint {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(HomeTheme.orange.opacity(0.3))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                PointMark(
                    x: .value("Date", selected.date),
                    y: .value("Strength", weightUnit.fromKg(selected.strengthScore))
                )
                .symbolSize(60)
                .foregroundStyle(HomeTheme.orange)
                .annotation(position: .top, alignment: .leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(selected.date, format: .dateTime.month().day())
                            .font(.caption2)
                            .foregroundStyle(HomeTheme.secondary)
                        Text("\(weightUnit.format(selected.strengthScore)) \(weightUnit.symbol)")
                            .font(.caption)
                            .foregroundStyle(HomeTheme.ink)
                    }
                    .padding(6)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(HomeTheme.quietSurface)
                    )
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic) { _ in
                AxisGridLine()
                    .foregroundStyle(HomeTheme.secondary.opacity(0.2))
                AxisValueLabel(format: .dateTime.month().day())
                    .foregroundStyle(HomeTheme.secondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                    .foregroundStyle(HomeTheme.secondary.opacity(0.2))
                AxisValueLabel()
                    .foregroundStyle(HomeTheme.secondary)
            }
        }
        .chartYScale(domain: planStrengthDomain)
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if let plotFrameAnchor = proxy.plotFrame {
                    let plotFrame = geometry[plotFrameAnchor]
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let x = value.location.x - plotFrame.origin.x
                                    guard x >= 0, x <= plotFrame.size.width else { return }
                                    if let date: Date = proxy.value(atX: x) {
                                        selectedPlanStrengthPoint = nearestPlanPoint(to: date)
                                    }
                                }
                                .onEnded { _ in
                                    selectedPlanStrengthPoint = nil
                                }
                        )
                }
            }
        }
        .frame(height: 220)
    }

    private var volumeChart: some View {
        Chart(planSeries) { point in
            LineMark(
                x: .value("Date", point.date),
                y: .value("Volume", weightUnit.fromKg(point.volume))
            )
            .foregroundStyle(HomeTheme.orange)
            PointMark(
                x: .value("Date", point.date),
                y: .value("Volume", weightUnit.fromKg(point.volume))
            )
            .foregroundStyle(HomeTheme.orange)

            if let selected = selectedPlanVolumePoint {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(HomeTheme.orange.opacity(0.3))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                PointMark(
                    x: .value("Date", selected.date),
                    y: .value("Volume", weightUnit.fromKg(selected.volume))
                )
                .symbolSize(60)
                .foregroundStyle(HomeTheme.orange)
                .annotation(position: .top, alignment: .leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(selected.date, format: .dateTime.month().day())
                            .font(.caption2)
                            .foregroundStyle(HomeTheme.secondary)
                        Text("\(weightUnit.format(selected.volume)) \(weightUnit.symbol)")
                            .font(.caption)
                            .foregroundStyle(HomeTheme.ink)
                    }
                    .padding(6)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(HomeTheme.quietSurface)
                    )
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic) { _ in
                AxisGridLine()
                    .foregroundStyle(HomeTheme.secondary.opacity(0.2))
                AxisValueLabel(format: .dateTime.month().day())
                    .foregroundStyle(HomeTheme.secondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                    .foregroundStyle(HomeTheme.secondary.opacity(0.2))
                AxisValueLabel()
                    .foregroundStyle(HomeTheme.secondary)
            }
        }
        .chartYScale(domain: planVolumeDomain)
        .chartOverlay { proxy in
            GeometryReader { geometry in
                if let plotFrameAnchor = proxy.plotFrame {
                    let plotFrame = geometry[plotFrameAnchor]
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let x = value.location.x - plotFrame.origin.x
                                    guard x >= 0, x <= plotFrame.size.width else { return }
                                    if let date: Date = proxy.value(atX: x) {
                                        selectedPlanVolumePoint = nearestPlanPoint(to: date)
                                    }
                                }
                                .onEnded { _ in
                                    selectedPlanVolumePoint = nil
                                }
                        )
                }
            }
        }
        .frame(height: 220)
    }

    private var analyticsModePicker: some View {
        HStack(spacing: 8) {
            ForEach(AnalyticsMode.allCases) { option in
                Button {
                    mode = option
                } label: {
                    Text(option.rawValue)
                        .font(HomeTheme.font(14))
                        .fontWeight(mode == option ? .semibold : .regular)
                        .foregroundStyle(mode == option ? Color.white : HomeTheme.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(mode == option ? HomeTheme.orange : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(HomeTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(HomeTheme.orange.opacity(0.12), lineWidth: 1)
                )
        )
    }

    private func exercisePickerRow(_ definition: ExerciseDefinition, pinned: Bool) -> some View {
        Button {
            selectedExerciseId = definition.id
            showingExercisePicker = false
        } label: {
            HStack(spacing: 12) {
                if pinned {
                    Image(systemName: "pin.fill")
                        .foregroundStyle(HomeTheme.orange)
                }
                Text(definition.name)
                    .font(HomeTheme.font(15))
                    .foregroundStyle(HomeTheme.ink)
                Spacer()
                if selectedExerciseId == definition.id {
                    Image(systemName: "checkmark")
                        .foregroundStyle(HomeTheme.orange)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(HomeTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(HomeTheme.orange.opacity(0.12), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var analyticsBackground: some View { HomeCanvas() }

    private func sectionHeader(title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(HomeTheme.font(12))
                .fontWeight(.semibold)
                .foregroundStyle(HomeTheme.secondary)

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [HomeTheme.orange, HomeTheme.orange.opacity(0.3)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 2)
                .cornerRadius(1)
        }
        .padding(.bottom, 4)
    }

    private func infoCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content().padding(16).frame(maxWidth: .infinity, alignment: .leading).homeRaisedSurface()
    }

    private func lockedAnalyticsCard(title: String, message: String, actionTitle: String) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(HomeTheme.orange.opacity(0.12))
                    .frame(width: 48, height: 48)
                Image(systemName: "lock.fill")
                    .foregroundStyle(HomeTheme.orange)
            }

            Text(title)
                .font(HomeTheme.font(18))
                .fontWeight(.semibold)
                .foregroundStyle(HomeTheme.ink)

            Text(message)
                .font(HomeTheme.font(13))
                .foregroundStyle(HomeTheme.secondary)
                .multilineTextAlignment(.center)

            Button(actionTitle) {
                Task { purchaseNotice = await purchaseManager.purchase() }
            }
            .font(HomeTheme.font(14))
            .fontWeight(.semibold)
            .foregroundStyle(HomeTheme.canvas)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(HomeTheme.orange)
            )
            .buttonStyle(.plain)
            .disabled(purchaseManager.isProcessing)
            Button("Restore Purchase") {
                Task { purchaseNotice = await purchaseManager.restorePurchases() }
            }
            .font(HomeTheme.font(12))
            .foregroundStyle(HomeTheme.secondary)
            .disabled(purchaseManager.isProcessing)
        }
        .frame(maxWidth: .infinity)
    }

    private func lockedChartPlaceholder(message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "lock.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(HomeTheme.secondary)
            Text(message)
                .font(HomeTheme.font(13))
                .foregroundStyle(HomeTheme.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }

    private func reloadExerciseSeries(resetLoad: Bool = false) {
        guard let selectedExerciseId,
              let definition = definitions.first(where: { $0.id == selectedExerciseId }) else {
            exerciseSeries = []
            bestRecentSet = nil; bestRecentPairSummary = nil
            return
        }

        let allLogs = DataHelpers.exerciseHistory(for: definition.name, in: modelContext)
        let templates = (try? modelContext.fetch(FetchDescriptor<Exercise>())) ?? []
        let types = Set(allLogs.map(\.trackingType) + templates.filter { $0.normalizedName == definition.normalizedName }.map(\.trackingType))
        availableTrackingTypes = ExerciseTrackingType.allCases.filter { types.contains($0) }
        if availableTrackingTypes.isEmpty { availableTrackingTypes = [.reps] }
        if !availableTrackingTypes.contains(trackingType) { trackingType = availableTrackingTypes[0] }
        measuredSamples = allLogs.compactMap(MeasuredExerciseSample.init)
        if resetLoad || (selectedLoad != nil && !measuredSamples.contains(where: { $0.type == trackingType && $0.totalKg == selectedLoad })) {
            selectedLoad = measuredSamples.filter { $0.type == trackingType && $0.date <= snapshotNow }.max(by: { $0.date < $1.date })?.totalKg
        }
        let repHistory = allLogs.filter { $0.trackingType == .reps && $0.session?.isCompleted == true && $0.hasRecordedSets }
        availableRepModes = RepAnalyticsMode.allCases.filter { value in repHistory.contains { $0.repAnalyticsMode == value } }
        if availableRepModes.isEmpty { availableRepModes = [.total] }
        if resetLoad || !availableRepModes.contains(selectedRepMode) { selectedRepMode = repHistory.last?.repAnalyticsMode ?? .total }
        let logs = allLogs.filter { $0.eligibleForDetailedStrength && $0.repAnalyticsMode == selectedRepMode }
        let eligible = logs.filter { log in
            guard let session = log.session, session.isCompleted,
                  let reps = log.bestSet?.reps, reps > 0 else { return false }
            return session.date >= period.start(now: snapshotNow, calendar: SummitClock.calendar) && session.date <= snapshotNow && log.estimatedOneRepMax.isFinite
        }
        if let best = eligible.max(by: { $0.estimatedOneRepMax < $1.estimatedOneRepMax }), let date = best.session?.date, let reps = best.bestSet?.reps {
            if best.pairedStrengthPerformance != nil {
                bestRecentPairSummary = best.strengthSetSummary(unit: weightUnit)
                bestRecentSet = nil
            } else {
                bestRecentPairSummary = nil
                bestRecentSet = (best.sideStrengthPerformance?.weight ?? best.effectiveLoad, best.hasSeparateSides ? (best.sideStrengthPerformance?.reps ?? reps) : reps, date)
            }
        } else { bestRecentSet = nil; bestRecentPairSummary = nil }
        let points = logs.compactMap { log -> ExerciseMetricPoint? in
            guard let session = log.session, session.isCompleted else { return nil }
            return ExerciseMetricPoint(
                date: session.date,
                oneRepMax: log.estimatedOneRepMax,
                details: log.strengthSetSummary(unit: weightUnit)
            )
        }
        exerciseSeries = points.filter { $0.date >= period.start(now: snapshotNow, calendar: SummitClock.calendar) && $0.date <= snapshotNow }.sorted(by: { $0.date < $1.date })
    }

    private func reloadPlanSeries() {
        guard let selectedPlanId,
              let plan = plans.first(where: { $0.id == selectedPlanId }) else {
            planSeries = []
            return
        }

        planSeries = AnalyticsDataSource.cycles(for: plan, in: modelContext)
            .filter { $0.date >= period.start(now: snapshotNow, calendar: SummitClock.calendar) && $0.date <= snapshotNow }
    }

    private func nearestExercisePoint(to date: Date) -> ExerciseMetricPoint? {
        guard !exerciseSeries.isEmpty else { return nil }
        return exerciseSeries.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        })
    }

    private func nearestPlanPoint(to date: Date) -> PlanMetricPoint? {
        guard !planSeries.isEmpty else { return nil }
        return planSeries.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        })
    }

    private var planStrengthDomain: ClosedRange<Double> {
        let values = planStrengthPoints.map { weightUnit.fromKg($0.strengthScore) }
        guard let minValue = values.min(), let maxValue = values.max() else {
            return 0...1
        }
        return paddedDomain(min: minValue, max: maxValue, floor: 0)
    }

    private var planVolumeDomain: ClosedRange<Double> {
        let values = planSeries.map { weightUnit.fromKg($0.volume) }
        guard let maxValue = values.max() else {
            return 0...1
        }
        let upper = maxValue == 0 ? 1 : maxValue * 1.08
        return 0...upper
    }

    private func paddedDomain(min minValue: Double, max maxValue: Double, floor: Double) -> ClosedRange<Double> {
        if minValue == maxValue {
            let pad = maxValue == 0 ? 1 : maxValue * 0.05
            let lower = Swift.max(0, minValue - pad)
            let upper = maxValue + pad
            return Swift.max(lower, floor)...Swift.max(upper, floor + 1)
        }

        let pad = (maxValue - minValue) * 0.1
        let lower = Swift.max(floor, minValue - pad)
        let upper = maxValue + pad
        return lower...upper
    }
}

private struct AnalyticsMascotSummary: View {
    let state: AnalyticsMascotState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var assetName: String {
        switch state {
        case .resting: "MascotResting"
        case .walking: "MascotWalking"
        case .running: "MascotRunning"
        case .winning: "MascotWinning"
        }
    }

    private var title: String {
        switch state {
        case .resting: "A quieter stretch"
        case .walking: "Holding steady"
        case .running: "Good momentum"
        case .winning: "Strong stretch"
        }
    }

    private var detail: String {
        switch state {
        case .resting: "Less activity is recorded for this period."
        case .walking: "Your recent training is broadly steady."
        case .running: "Recent training is moving in a positive direction."
        case .winning: "Recent records and upward trends stand out."
        }
    }

    private var glowColors: (bloom: Color, inner: Color, middle: Color, outer: Color, ground: Color) {
        switch state {
        case .resting:
            (
                Color(hex: "#AAB5DC").opacity(0.18),
                Color(hex: "#919ED0").opacity(0.54),
                Color(hex: "#C7CDE8").opacity(0.4),
                Color(hex: "#EEF0F8").opacity(0.17),
                Color(hex: "#7884B3").opacity(0.21)
            )
        case .walking:
            (
                Color(hex: "#EFC27D").opacity(0.18),
                Color(hex: "#EDB766").opacity(0.56),
                Color(hex: "#F5D19A").opacity(0.42),
                Color(hex: "#F9EBDD").opacity(0.17),
                Color(hex: "#C6934F").opacity(0.22)
            )
        case .running:
            (
                Color(hex: "#78B5E7").opacity(0.2),
                Color(hex: "#4D9FDB").opacity(0.58),
                Color(hex: "#A2CCEE").opacity(0.42),
                Color(hex: "#E3F0FA").opacity(0.17),
                Color(hex: "#397FB7").opacity(0.22)
            )
        case .winning:
            (
                Color(hex: "#75C992").opacity(0.2),
                Color(hex: "#68C98B").opacity(0.62),
                Color(hex: "#A8DEB9").opacity(0.44),
                Color(hex: "#E7F5EB").opacity(0.18),
                Color(hex: "#559E6D").opacity(0.24)
            )
        }
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        layout {
            ZStack {
                Ellipse()
                    .fill(glowColors.bloom)
                    .frame(width: 186, height: 140)
                    .blur(radius: 20)
                    .offset(x: -4, y: -1)

                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [glowColors.inner, glowColors.middle, glowColors.outer, Color.clear],
                            center: UnitPoint(x: 0.47, y: 0.42),
                            startRadius: 4,
                            endRadius: 96
                        )
                    )
                    .frame(width: 194, height: 154)
                    .offset(x: -3, y: -2)

                Ellipse()
                    .fill(glowColors.ground)
                    .frame(width: 114, height: 24)
                    .blur(radius: 7)
                    .offset(x: -4, y: 56)

                Image(assetName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 148, height: 138)
                    .accessibilityHidden(true)
            }
            .frame(width: 158, height: 142)

            VStack(alignment: .leading, spacing: 5) {
                Text("RECENT FORM")
                    .font(HomeTheme.font(10, weight: "DemiBold", relativeTo: .caption2))
                    .foregroundStyle(HomeTheme.link)
                Text(title)
                    .font(HomeTheme.font(22, weight: "DemiBold", relativeTo: .title2))
                    .foregroundStyle(HomeTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(HomeTheme.font(13, relativeTo: .body))
                    .foregroundStyle(HomeTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Recent form: \(title). \(detail)")
    }
}

private struct ExerciseMetricPoint: Identifiable {
    let id = UUID()
    let date: Date
    let oneRepMax: Double
    let details: String
}


#if DEBUG
#Preview {
    NavigationStack {
        AnalyticsView()
            .modelContainer(ModelContainer.preview)
    }
}
#endif
