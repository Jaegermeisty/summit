import Foundation

/// Pure, read-only analytics. All weights enter in kg; presentation converts units.
enum AnalyticsPeriod: String, CaseIterable, Identifiable {
    case month = "30D", quarter = "3M", half = "6M", year = "1Y", all = "All"
    var id: String { rawValue }
    var days: Int? {
        switch self { case .month: 30; case .quarter: 90; case .half: 180; case .year: 365; case .all: nil }
    }
    var caption: String { days.map { "Last \($0) days" } ?? "All recorded history" }
    var menuTitle: String {
        switch self {
        case .month: "30 days"
        case .quarter: "3 months"
        case .half: "6 months"
        case .year: "1 year"
        case .all: "All time"
        }
    }
    func start(now: Date, calendar: Calendar) -> Date {
        days.flatMap { calendar.date(byAdding: .day, value: -$0, to: now) } ?? .distantPast
    }
}

enum AnalyticsMascotState: Equatable {
    case resting, walking, running, winning
}

struct AnalyticsObservation {
    let key: String // normalized name + recorded load convention
    let name: String
    let date: Date
    let estimate: Double
}

struct AnalyticsSessionSample {
    let date: Date
    let completed: Bool
    let volume: Double
    let volumeComplete: Bool
}

struct AnalyticsTrendPoint: Identifiable {
    var id: Date { date }
    let date: Date
    let value: Double
}

struct PlanMetricPoint: Identifiable {
    let id = UUID()
    let date: Date
    let volume: Double
    let strengthScore: Double
    var signature: String = ""
    var contributions: [String: Double] = [:]
    var reliable = false
    var hasStrengthData = true
}

struct AnalyticsPlanSample {
    var id: String = ""
    let name: String
    let points: [PlanMetricPoint]
}

struct AnalyticsInsight: Identifiable {
    enum Kind { case strength, stable, record, volume, frequency, plan }
    let id: String
    let kind: Kind
    let title: String
    let detail: String
    let value: Double
    let unit: String // %, count, sessions/week
    let baseline: Double?
    let latest: Double?
    let points: [AnalyticsTrendPoint]
    let evidence: String
    let rank: Double
    var symbol: String {
        switch kind {
        case .strength, .plan: "chart.line.uptrend.xyaxis"
        case .stable: "equal"
        case .record: "flag.checkered"
        case .volume: "chart.bar.fill"
        case .frequency: "calendar"
        }
    }
}

struct AnalyticsOverview {
    let insights: [AnalyticsInsight]
    let sessions: Int
    let volume: Double?
    let volumeSessionCount: Int
    let perWeek: Double?
    let improved: Int
    let newHighs: Int
    let cycles: Int

    /// A deliberately broad, factual summary for the Analytics mascot. Low
    /// activity takes precedence; stronger states require positive evidence.
    var mascotState: AnalyticsMascotState {
        let recordedRate = perWeek ?? (sessions <= 1 ? 0 : 1)
        if sessions == 0 || recordedRate < 0.5 { return .resting }

        let positivePerformance = insights.filter {
            ($0.kind == .strength || $0.kind == .plan) && $0.value > 0
        }
        if positivePerformance.contains(where: { $0.value >= 5 }) || newHighs >= 2 || improved >= 2 {
            return .winning
        }

        let hasPositiveMovement = insights.contains {
            switch $0.kind {
            case .strength, .plan, .volume, .frequency:
                $0.value > 0
            case .record:
                true
            case .stable:
                false
            }
        }
        if hasPositiveMovement { return .running }
        return .walking
    }

    static func percentage(from: Double, to: Double) -> Double? {
        guard from.isFinite, to.isFinite, from > 0, to >= 0 else { return nil }
        let value = (to / from - 1) * 100
        return value.isFinite ? value : nil
    }

    static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        let mid = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }

    static func comparable(_ points: [PlanMetricPoint]) -> Bool {
        guard let first = points.first, !first.signature.isEmpty else { return false }
        return points.allSatisfy { $0.reliable && $0.signature == first.signature }
    }

    struct Driver: Identifiable {
        var id: String { name }
        let name: String
        let delta: Double
    }

    static func drivers(_ points: [PlanMetricPoint]) -> [Driver] {
        let pair = Array(points.suffix(2))
        guard pair.count == 2, comparable(pair) else { return [] }
        return pair[1].contributions.keys.map { name in
            Driver(name: name, delta: (pair[1].contributions[name] ?? 0) - (pair[0].contributions[name] ?? 0))
        }.filter { abs($0.delta) > 0.05 }.sorted {
            abs($0.delta) == abs($1.delta) ? $0.name < $1.name : abs($0.delta) > abs($1.delta)
        }
    }

    init(observations: [AnalyticsObservation], samples: [AnalyticsSessionSample], plans: [AnalyticsPlanSample],
         period: AnalyticsPeriod, now: Date = .now, calendar: Calendar = .current) {
        let start = period.start(now: now, calendar: calendar)
        let complete = samples.filter { $0.completed && $0.date <= now }
        let current = complete.filter { $0.date >= start }
        sessions = current.count
        let validVolume = current.filter { $0.volume.isFinite && $0.volume >= 0 && $0.volumeComplete }
        volumeSessionCount = validVolume.count
        volume = validVolume.isEmpty ? nil : validVolume.reduce(0) { $0 + $1.volume }
        let rateStart = period.days != nil ? start : (complete.map(\.date).min() ?? now)
        let dayCount = calendar.dateComponents([.day], from: rateStart, to: now).day ?? 0
        perWeek = dayCount >= 7 && !current.isEmpty ? Double(current.count) / (Double(dayCount) / 7) : nil
        cycles = plans.reduce(0) { $0 + $1.points.filter { $0.date >= start && $0.date <= now }.count }
        var candidates: [AnalyticsInsight] = []
        var improvementCount = 0
        var recordCount = 0
        let valid = observations.filter { $0.date <= now && $0.estimate.isFinite && $0.estimate > 0 }
        for (key, group) in Dictionary(grouping: valid, by: \.key).sorted(by: { $0.key < $1.key }) {
            // One observation per day prevents repeated logs from manufacturing evidence.
            let daily = Dictionary(grouping: group, by: { calendar.startOfDay(for: $0.date) }).values.compactMap {
                $0.max { $0.estimate < $1.estimate }
            }.sorted { $0.date < $1.date }
            let recent = daily.filter { $0.date >= start }
            guard let first = recent.first, let last = recent.last else { continue }
            let span = calendar.dateComponents([.day], from: first.date, to: last.date).day ?? 0
            if recent.count >= 6, span >= 21 {
                let before = Self.median(recent.prefix(3).map(\.estimate))
                let after = Self.median(recent.suffix(3).map(\.estimate))
                if let change = Self.percentage(from: before, to: after), abs(change) >= 2 {
                    if change > 0 { improvementCount += 1 }
                    candidates.append(.init(id: "trend-" + key, kind: .strength, title: last.name,
                        detail: "Estimated 1RM · \(span) days", value: change, unit: "%", baseline: before, latest: after,
                        points: recent.map { .init(date: $0.date, value: $0.estimate) },
                        evidence: "Median of first 3 versus last 3 recorded training days in this period. \(recent.count) days of data; estimates use sets of 1–12 reps. Chart shows daily best estimates; endpoints below are medians.",
                        rank: min(abs(change), 40) + 4))
                }
            }
            let four = Array(recent.suffix(4))
            if four.count == 4, let earliest = four.first,
               (calendar.dateComponents([.day], from: earliest.date, to: last.date).day ?? 0) >= 14 {
                let mid = Self.median(four.map(\.estimate))
                let spread = ((four.map(\.estimate).max() ?? mid) - (four.map(\.estimate).min() ?? mid)) / mid * 100
                if spread <= 2 {
                    candidates.append(.init(id: "stable-" + key, kind: .stable, title: last.name,
                        detail: "Estimated 1RM range · last 4 training days", value: spread, unit: "%", baseline: nil, latest: nil,
                        points: four.map { .init(date: $0.date, value: $0.estimate) },
                        evidence: "Highest minus lowest estimate, divided by their median. Four distinct training days spanning at least 14 days, within 2%. This describes recorded estimates, not a diagnosis of a plateau.", rank: 1))
                }
            }
            // A first-ever observation is not a PR. Compare with at least 3 prior days.
            var prior: [Double] = []
            var hasRecord = false
            for point in daily {
                if point.date >= start, prior.count >= 3, let high = prior.max(), point.estimate > high * 1.01 { hasRecord = true }
                prior.append(point.estimate)
            }
            if hasRecord { recordCount += 1 }
        }
        improved = improvementCount
        newHighs = recordCount
        if recordCount > 0 {
            candidates.append(.init(id: "records", kind: .record, title: "New estimated highs", detail: "Exercises with a new estimated 1RM high",
                value: Double(recordCount), unit: "count", baseline: nil, latest: nil, points: [],
                evidence: "An estimate exceeded all earlier recorded days by more than 1%, with at least 3 earlier days. Counts each exercise/load convention once. These are estimated highs, not tested one-rep maximums.", rank: 3))
        }
        if let days = period.days, let previousStart = calendar.date(byAdding: .day, value: -days, to: start) {
            let previous = complete.filter { $0.date >= previousStart && $0.date < start }
            // Require evidence that tracking predates both comparison windows.
            if current.count >= 3, previous.count >= 3, let earliest = complete.map(\.date).min(), earliest <= previousStart {
                if current.allSatisfy({ $0.volumeComplete && $0.volume.isFinite && $0.volume >= 0 }),
                   previous.allSatisfy({ $0.volumeComplete && $0.volume.isFinite && $0.volume >= 0 }),
                   let change = Self.percentage(from: previous.reduce(0) { $0 + $1.volume }, to: current.reduce(0) { $0 + $1.volume }), abs(change) >= 5 {
                    candidates.append(.init(id: "volume", kind: .volume, title: change >= 0 ? "Volume up" : "Volume down", detail: "vs previous \(days) days", value: change, unit: "%", baseline: nil, latest: nil, points: [],
                        evidence: "Total effective load × recorded reps in two adjacent \(days)-day windows. At least 3 completed sessions in each, complete valid volume coverage, and history predating both windows. Changes can reflect workout mix or frequency, not only performance.", rank: min(abs(change) / 4, 12)))
                }
                let rate = Double(current.count) * 7 / Double(days)
                let oldRate = Double(previous.count) * 7 / Double(days)
                if abs(rate - oldRate) >= 0.3 {
                    candidates.append(.init(id: "frequency", kind: .frequency, title: "Training frequency", detail: String(format: "Previously %.1f sessions/week", oldRate), value: rate, unit: "sessions/week", baseline: nil, latest: nil, points: [],
                        evidence: "Completed sessions divided by the full \(days)-day window in weeks. Compared with the immediately preceding window; not a planned-workout adherence measure.", rank: 2))
                }
            }
        }
        for plan in plans {
            let points = Array(plan.points.filter { $0.date >= start && $0.date <= now }.sorted { $0.date < $1.date }.suffix(3))
            if points.count == 3, Self.comparable(points), points[0].strengthScore < points[1].strengthScore,
               points[1].strengthScore < points[2].strengthScore,
               let change = Self.percentage(from: points[0].strengthScore, to: points[2].strengthScore), change >= 2 {
                candidates.append(.init(id: "plan-" + (plan.id.isEmpty ? plan.name : plan.id), kind: .plan, title: plan.name,
                    detail: "Plan Strength Score · last 3 cycles", value: change, unit: "%", baseline: points[0].strengthScore, latest: points[2].strengthScore,
                    points: points.map { .init(date: $0.date, value: $0.strengthScore) },
                    evidence: "Three complete cycles with the same recorded phase, workout/exercise composition, set counts and load conventions. Each score increased. The score is a sum of estimated 1RMs, not a weight you can lift. Historical cycles still use current template membership.", rank: min(change, 40) + 6))
            }
        }
        insights = candidates.sorted { $0.rank == $1.rank ? $0.id < $1.id : $0.rank > $1.rank }
    }
}
