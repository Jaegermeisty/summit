import Foundation

extension ExerciseLog {
    var sideSets: [Int: SideSet] {
        get { sideSetsData.flatMap { try? JSONDecoder().decode([Int: SideSet].self, from: $0) } ?? [:] }
        set { sideSetsData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }
    var usesIndependentRepSetup: Bool { repCalculationVersion == 2 && trackingType == .reps }
    var hasSeparateSides: Bool { repEntryMode == .eachSide }
    var includesStrengthEstimate: Bool { strengthEstimateEnabled != false }
    var eligibleForLiftingVolume: Bool { trackingType == .reps && (session?.originalWorkoutData == nil || hasRecordedSets) }
    func sideSet(at index: Int) -> SideSet {
        if let explicit = sideSets[index] { return explicit }
        let value = reps.indices.contains(index) && reps[index] > 0 ? reps[index] : nil
        return SideSet(left: SidePerformance(reps: value), right: SidePerformance(reps: value))
    }
    func isSetRecorded(_ index: Int) -> Bool {
        if hasSeparateSides, let set = sideSets[index] { return set.hasRecordedWork }
        return setValues.indices.contains(index) && setValues[index] > 0
    }
    func isSetComplete(_ index: Int) -> Bool {
        if hasSeparateSides, let set = sideSets[index] { return set.complete }
        return isSetRecorded(index)
    }
    var completedSetCount: Int { setValues.indices.filter(isSetComplete).count }
    var hasPendingSides: Bool { hasSeparateSides && sideSets.values.contains { $0.hasRecordedWork && !$0.complete } }
    /// One contribution per actual side. Never multiply implement count and side count.
    var liftingVolume: Double {
        guard trackingType == .reps else { return 0 }
        return reps.indices.reduce(0.0) { sum, index in
            if hasSeparateSides {
                let set = sideSet(at: index)
                return sum + [set.left, set.right].filter(\.recorded).reduce(0.0) {
                    $0 + ($1.weightKg ?? weight) * Double($1.reps ?? 0)
                }
            }
            return sum + effectiveLoad * Double(reps[index])
        }
    }
    /// Average the two estimates within a complete set, then choose the best set.
    /// Keeping the set index ensures chart details describe the actual selected pair.
    var pairedStrengthPerformance: (index: Int, estimate: Double)? {
        guard hasSeparateSides, usesIndependentRepSetup else { return nil }
        return reps.indices.compactMap { index -> (index: Int, estimate: Double)? in
            let pair = sideSet(at: index)
            guard pair.left.recorded, pair.right.recorded else { return nil }
            let estimates = [pair.left, pair.right].map {
                ($0.weightKg ?? weight) * (1 + Double($0.reps ?? 0) / 30)
            }
            return (index, estimates.reduce(0, +) / 2)
        }.max { $0.estimate < $1.estimate }
    }

    /// Historical entries retain their original best-side calculation.
    var sideStrengthPerformance: (weight: Double, reps: Int)? {
        guard hasSeparateSides, !usesIndependentRepSetup else { return nil }
        let values = reps.indices.flatMap { index -> [SidePerformance] in
            guard isSetComplete(index) else { return [] }
            let set = sideSet(at: index)
            return [set.left, set.right].filter(\.recorded)
        }
        return values.map { (weight: $0.weightKg ?? weight, reps: $0.reps ?? 0) }
            .max { $0.weight * (1 + Double($0.reps) / 30) < $1.weight * (1 + Double($1.reps) / 30) }
    }

    func strengthSetSummary(unit: WeightUnit) -> String {
        if let best = pairedStrengthPerformance {
            return loadSummary(unit: unit) + " · " + setSummary(at: best.index, unit: unit)
        }
        guard let index = bestSet?.setNumber else { return loadSummary(unit: unit) }
        return loadSummary(unit: unit) + " · " + setSummary(at: index - 1, unit: unit)
    }

    func updateSideSet(_ value: SideSet, at index: Int) {
        guard hasSeparateSides, reps.indices.contains(index),
              [value.left, value.right].allSatisfy({ ($0.reps ?? 0) >= 0 && ($0.weightKg ?? weight).isFinite && ($0.weightKg ?? weight) >= 0 }) else { return }
        var sets = sideSets; sets[index] = value; sideSets = sets
        var values = reps
        values[index] = max(value.left.recorded ? (value.left.reps ?? 0) : 0, value.right.recorded ? (value.right.reps ?? 0) : 0)
        reps = values
    }
    func setSummary(at index: Int, unit: WeightUnit = .kg) -> String {
        if hasSeparateSides, let set = sideSets[index] {
            func label(_ side: SidePerformance) -> String {
                if side.notPerformed { return "not performed" }
                guard side.recorded else { return "pending" }
                let load = side.weightKg.map { "\(unit.format($0)) \(unit.symbol) × " } ?? ""
                return load + "\(side.reps ?? 0) reps"
            }
            return "L \(label(set.left)) · R \(label(set.right))"
        }
        let value = setValues.indices.contains(index) ? setValues[index] : 0
        return value > 0 ? trackingType.formatted(value) + (hasSeparateSides ? " each side" : "") : "—"
    }
    func loadSummary(unit: WeightUnit) -> String {
        if hasSeparateSides && !usesIndependentRepSetup { return "\(unit.format(weight)) \(unit.symbol) each side" }
        if usesIndependentRepSetup, weightBasis == .perHand {
            return "2 × \(unit.format(weight / 2)) \(unit.symbol) · \(unit.format(weight)) \(unit.symbol) total"
        }
        return weightBasis.label(totalKg: weight, unit: unit)
    }
}
