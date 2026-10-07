import SwiftUI
import Charts

struct AnalyticsOverviewView: View {
    let overview: AnalyticsOverview
    let period: AnalyticsPeriod
    let unit: WeightUnit
    var compactColumn = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var evidence: AnalyticsInsight?

    private var supporting: [AnalyticsInsight] {
        var kinds: Set<String> = []
        var titles = Set(overview.insights.first.map { [$0.title] } ?? [])
        return Array(overview.insights.dropFirst().filter { insight in
            let kind = String(describing: insight.kind)
            guard !kinds.contains(kind), !titles.contains(insight.title) else { return false }
            kinds.insert(kind)
            titles.insert(insight.title)
            return true
        }.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let lead = overview.insights.first {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("TOP INSIGHT", systemImage: lead.symbol)
                            .font(HomeTheme.font(10, weight: "DemiBold", relativeTo: .caption2))
                            .foregroundStyle(HomeTheme.link)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(HomeTheme.peach, in: Capsule())
                        Spacer()
                        Button { evidence = lead } label: {
                            Image(systemName: "info.circle").frame(width: 44, height: 32)
                        }.accessibilityLabel("How this insight is calculated")
                    }
                    // Keep longer 30-day insight descriptions beside the chart at
                    // standard text sizes; intrinsic text width must not force a tall stack.
                    let layout = dynamicTypeSize.isAccessibilitySize || compactColumn
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                        : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
                    layout {
                        headline(lead).frame(maxWidth: .infinity, alignment: .leading)
                        if !lead.points.isEmpty {
                            insightChart(lead)
                                .frame(maxWidth: .infinity)
                                .frame(height: dynamicTypeSize.isAccessibilitySize ? 170 : 128)
                        }
                    }
                }
                .padding(16).homeRaisedSurface()
                if !supporting.isEmpty {
                    if compactColumn && !dynamicTypeSize.isAccessibilitySize {
                        HStack(alignment: .top, spacing: 8) {
                            ForEach(Array(supporting.prefix(2))) { insight in
                                supportCard(insight)
                            }
                        }
                        if supporting.count > 2 {
                            supportCard(supporting[2])
                        }
                    } else {
                        let layout = dynamicTypeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
                        layout {
                            ForEach(supporting) { insight in
                                supportCard(insight)
                            }
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text(overview.sessions == 0 ? "No completed sessions in this period" : "Not enough comparable data for a trend")
                        .font(HomeTheme.font(22, weight: "DemiBold", relativeTo: .title2))
                        .foregroundStyle(HomeTheme.ink)
                    Text("Exercise trends need at least six recorded training days spanning three weeks. You can still explore individual observations below.")
                        .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary)
                }.padding(.vertical, 12)
            }
            if overview.sessions > 0 { snapshot }
        }
        .sheet(item: $evidence) { insight in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(insight.title).font(HomeTheme.font(24, weight: "Bold"))
                        Text(insight.evidence).font(HomeTheme.font(16))
                        Text("\(period.caption). Recorded training data only; estimates are not tested maximums.")
                            .font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                    }.padding(24)
                }
                .background(HomeCanvas()).navigationTitle("About this insight")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { evidence = nil } } }
            }.environment(\.colorScheme, .light).tint(HomeTheme.link)
        }
    }

    private func value(_ insight: AnalyticsInsight) -> String {
        if insight.unit == "count" { return "\(Int(insight.value))" }
        if insight.unit == "%" {
            return String(format: insight.kind == .stable ? "%.1f%%" : "%+.1f%%", insight.value)
        }
        return String(format: "%.1f / wk", insight.value)
    }

    private func supportCard(_ insight: AnalyticsInsight) -> some View {
        Button { evidence = insight } label: {
            VStack(alignment: .leading, spacing: 7) {
                Image(systemName: insight.symbol)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(HomeTheme.orange)
                    .frame(width: 30, height: 30)
                    .background(HomeTheme.peach, in: RoundedRectangle(cornerRadius: 11))
                Text(insight.title).font(HomeTheme.font(14, weight: "DemiBold"))
                    .foregroundStyle(HomeTheme.ink)
                Text(insight.detail).font(HomeTheme.font(11, relativeTo: .caption))
                    .foregroundStyle(HomeTheme.secondary)
                Text(value(insight)).font(HomeTheme.font(21, weight: "Bold", relativeTo: .title3))
                    .foregroundStyle(SessionStyle.evergreen)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(10)
            .background(HomeTheme.surface.opacity(0.85), in: RoundedRectangle(cornerRadius: 17))
            .overlay { RoundedRectangle(cornerRadius: 17).stroke(HomeTheme.divider.opacity(0.35), lineWidth: 0.5) }
        }.buttonStyle(.plain)
    }

    private func headline(_ insight: AnalyticsInsight) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(insight.title).font(HomeTheme.font(21, weight: "DemiBold", relativeTo: .title2))
                .foregroundStyle(HomeTheme.ink)
            Text(value(insight)).font(HomeTheme.font(34, weight: "Bold", relativeTo: .largeTitle))
                .foregroundStyle(insight.value < 0 ? HomeTheme.ink : SessionStyle.evergreen)
            Text(insight.detail).font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
            if let baseline = insight.baseline, let latest = insight.latest {
                Text("\(unit.format(baseline)) → \(unit.format(latest)) \(unit.symbol)")
                    .font(HomeTheme.font(13, weight: "DemiBold")).foregroundStyle(HomeTheme.ink)
            }
        }
    }

    private func insightChart(_ insight: AnalyticsInsight) -> some View {
        let values = insight.points.map { unit.fromKg($0.value) }
        let low = max(0, (values.min() ?? 0) * 0.9)
        let high = max(low + 1, (values.max() ?? 1) * 1.05)
        return Chart(insight.points) { point in
            AreaMark(x: .value("Date", point.date), yStart: .value("Baseline", low), yEnd: .value("Estimate", unit.fromKg(point.value)))
                .foregroundStyle(LinearGradient(colors: [HomeTheme.orange.opacity(0.22), HomeTheme.orange.opacity(0.01)], startPoint: .top, endPoint: .bottom))
            LineMark(x: .value("Date", point.date), y: .value("Estimate", unit.fromKg(point.value)))
                .foregroundStyle(HomeTheme.orange).lineStyle(StrokeStyle(lineWidth: 2))
            PointMark(x: .value("Date", point.date), y: .value("Estimate", unit.fromKg(point.value)))
                .foregroundStyle(HomeTheme.orange).symbolSize(22)
        }
        .chartYScale(domain: low...high)
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 2)) { _ in
            AxisGridLine().foregroundStyle(HomeTheme.divider.opacity(0.35))
            AxisValueLabel(format: .dateTime.month(.abbreviated).day()).foregroundStyle(HomeTheme.secondary)
        } }
        .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
            AxisGridLine().foregroundStyle(HomeTheme.divider.opacity(0.4))
            AxisValueLabel().foregroundStyle(HomeTheme.secondary)
        } }
        .accessibilityLabel(insight.detail + ", " + unit.symbol)
    }

    private var snapshot: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits {
                HStack { Text("Training Snapshot").font(HomeTheme.font(18, weight: "DemiBold")); Spacer(); Text(period.caption).font(HomeTheme.font(11)).foregroundStyle(HomeTheme.secondary) }
                Text("Training Snapshot · " + period.caption).font(HomeTheme.font(18, weight: "DemiBold"))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: dynamicTypeSize.isAccessibilitySize ? 1 : (compactColumn ? 2 : 4)), alignment: .leading, spacing: 18) {
                metric("Sessions", value: "\(overview.sessions)", symbol: "dumbbell")
                if let rate = overview.perWeek { metric("Per week", value: String(format:"%.1f",rate),symbol:"clock") }
                if let volume = overview.volume { metric("Volume (\(unit.symbol)·reps)", value: unit.fromKg(volume).formatted(.number.notation(.compactName).precision(.fractionLength(0...1))),symbol:"square.stack.3d.up") }
                metric("New estimated highs",value:"\(overview.newHighs)",symbol:"flag.checkered")
            }
            if overview.volume != nil && overview.volumeSessionCount < overview.sessions {
                Text("Volume available for \(overview.volumeSessionCount) of \(overview.sessions) sessions.")
                    .font(HomeTheme.font(11)).foregroundStyle(HomeTheme.secondary)
            }
        }
        .foregroundStyle(HomeTheme.ink).padding(14)
        .background(HomeTheme.surface.opacity(0.85), in: RoundedRectangle(cornerRadius: 18))
    }

    private func metric(_ title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(HomeTheme.actionInk)
            Text(value).font(HomeTheme.font(17, weight: "DemiBold", relativeTo: .title3))
            Text(title).font(HomeTheme.font(11, relativeTo: .caption)).foregroundStyle(HomeTheme.secondary)
        }.accessibilityElement(children: .combine)
    }
}
