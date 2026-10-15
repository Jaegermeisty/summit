import SwiftUI

struct HomeRecentProgress: View {
    let sessions: [WorkoutSession]
    let openAnalytics: () -> Void
    var showsTrend = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(WeightUnit.storageKey) private var unitRaw = WeightUnit.kg.rawValue
    @State private var showingExplanation = false

    private var snapshot: HomeProgressSnapshot {
        HomeProgressSnapshot(samples: sessions.map { session in
            .init(date: session.date, completedAt: session.completedAt, isCompleted: session.isCompleted,
                  externalLoads: session.exerciseLogs.filter { $0.trackingType == .reps && $0.hasRecordedSets }.map(\.weight),
                  timingStartedAt: session.timingStartedAt, durationOverrideSeconds: session.durationOverrideSeconds)
        }, now: SummitClock.now, calendar: SummitClock.calendar)
    }

    var body: some View {
        let data = snapshot
        let unit = WeightUnit(rawValue: unitRaw) ?? .kg
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button { showingExplanation = true } label: {
                    Text("Recent Progress")
                        .font(HomeTheme.font(17, weight: "DemiBold", relativeTo: .headline))
                        .foregroundStyle(HomeTheme.ink)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Explains how progress is calculated")
                Spacer(minLength: 8)
                Button(action: openAnalytics) {
                    HStack(spacing: 6) {
                        Text("View All")
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .medium))
                    }
                    .font(HomeTheme.font(12, relativeTo: .caption))
                    .foregroundStyle(HomeTheme.secondary)
                }
                .buttonStyle(.plain)
                .frame(minHeight: 32)
            }
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
            layout {
                metric(value: "\(data.workoutCount)", title: "Workouts", detail: "Last 30 days", symbol: "chart.bar.fill", color: Color(hex: "#338665"), tint: Color(hex: "#E6F0E4"))
                if !dynamicTypeSize.isAccessibilitySize { divider }
                metric(value: duration(data.elapsedSeconds), title: "Total time", detail: data.elapsedSeconds == nil ? "Not recorded" : "Elapsed time", symbol: "clock", color: Color(hex: "#B26A08"), tint: Color(hex: "#FFF0D9"), change: data.timeChange)
                if !dynamicTypeSize.isAccessibilitySize { divider }
                metric(value: data.topLiftKg.map { "\(unit.format($0)) \(unit.symbol)" } ?? "—", title: "Top lift", detail: "External load", symbol: "dumbbell.fill", color: Color(hex: "#C6603B"), tint: Color(hex: "#FBE5D8"), change: data.liftChange)
            }
            if showsTrend {
                activityTrend
                    .padding(.top, 8)
            }
        }
        .padding(16)
        .homeRaisedSurface()
        .alert("About Recent Progress", isPresented: $showingExplanation) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("The last 30 days are compared with the preceding 30 days. Total time uses your edited duration when provided, otherwise elapsed time between starting and finishing, including breaks and background time; it is not active training time. \(data.timedWorkoutCount) of \(data.workoutCount) sessions have recorded or edited durations. Top lift is the highest recorded external weight with positive reps, not estimated 1RM or bodyweight. Missing values show a dash. Trends appear only with a usable previous baseline; time trends require durations for every session in both periods.")
        }
    }

    private var divider: some View {
        Rectangle().fill(HomeTheme.divider.opacity(0.45)).frame(width: 0.5, height: 78)
    }

    private var activityTrend: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let days = (0..<14).compactMap { calendar.date(byAdding: .day, value: $0 - 13, to: today) }
        let counts = days.map { day in
            sessions.filter { $0.isCompleted && calendar.isDate($0.date, inSameDayAs: day) }.count
        }
        let maximum = max(counts.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Workouts per day")
                Spacer()
                Text("Last 14 days")
            }
            .font(HomeTheme.font(11, weight: "Medium", relativeTo: .caption2))
            .foregroundStyle(HomeTheme.secondary)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    RoundedRectangle(cornerRadius: 5)
                        .fill(counts[index] > 0 ? HomeTheme.orange.opacity(index >= 10 ? 0.9 : 0.62) : HomeTheme.peach)
                        .frame(maxWidth: .infinity)
                        .frame(height: counts[index] > 0 ? max(15, CGFloat(counts[index]) / CGFloat(maximum) * 68) : 8)
                        .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).month().day()))
                        .accessibilityValue("\(counts[index]) completed workout\(counts[index] == 1 ? "" : "s")")
                }
            }
            .frame(height: 68, alignment: .bottom)
        }
    }

    private func metric(value: String, title: String, detail: String, symbol: String, color: Color, tint: Color, change: Double? = nil) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 25, height: 32)
                .background(tint, in: Capsule())
            VStack(alignment: .leading, spacing: 5) {
                Text(value)
                    .font(HomeTheme.font(16, weight: "Bold", relativeTo: .headline))
                    .foregroundStyle(HomeTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(title).font(HomeTheme.font(12, relativeTo: .caption)).foregroundStyle(HomeTheme.secondary)
                if let change {
                    Label("\(change, specifier: "%+.0f")%", systemImage: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(HomeTheme.font(11, relativeTo: .caption2))
                        .foregroundStyle(change >= 0 ? Color(hex: "#338665") : HomeTheme.secondary)
                } else {
                    Text(detail).font(HomeTheme.font(10, relativeTo: .caption2)).foregroundStyle(HomeTheme.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func duration(_ seconds: TimeInterval?) -> String {
        guard let seconds else { return "—" }
        let minutes = Int(seconds / 60)
        if minutes == 0 { return "<1m" }
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }
}
