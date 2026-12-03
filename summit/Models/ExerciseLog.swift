//
//  ExerciseLog.swift
//  GymTrack
//
//  Created on 2025-10-14
//

import Foundation
import SwiftData

@Model
final class ExerciseLog {
    var id: UUID
    var definition: ExerciseDefinition
    var weight: Double // External weight used in kg
    var usesBodyweight: Bool
    var bodyweightKg: Double
    var bodyweightFactor: Double
    var repsData: Data? // Stored reps for each set
    var notes: String? // Optional notes for this specific session
    var orderIndex: Int // For maintaining exercise order in the workout

    var sessionEntryId: UUID?
    var retainedForHistory: Bool?
    var isRetained: Bool { retainedForHistory == true }
    var sessionPlannedSetCount: Int { isRetained ? recordedSetCount : setCount }
    var sessionVisibleIndices: [Int] { setValues.indices.filter { !isRetained || isSetRecorded($0) } }
    var eligibleForDetailedStrength: Bool { eligibleForLiftingVolume && includesStrengthEstimate && !hasPendingSides && (!usesIndependentRepSetup || !hasSeparateSides || pairedStrengthPerformance != nil) }

    /// nil preserves the original each-side interpretation in existing stores.
    var repCalculationVersion: Int?
    var repEntryModeRaw: String?
    var strengthEstimateEnabled: Bool?
    var sideSetsData: Data?
    var repEntryMode: RepEntryMode {
        get { trackingType == .reps && !usesBodyweight ? (RepEntryMode(rawValue: repEntryModeRaw ?? "") ?? .total) : .total }
        set { repEntryModeRaw = newValue.rawValue }
    }
    var trackingTypeRaw: String?
    var weightBasisRaw: String?
    var distancesData: Data?
    var durationsData: Data?

    var trackingType: ExerciseTrackingType {
        get { ExerciseTrackingType(rawValue: trackingTypeRaw ?? "") ?? .reps }
        set { trackingTypeRaw = newValue.rawValue }
    }
    var weightBasis: ExerciseWeightBasis {
        get { trackingType == .reps && (usesBodyweight || repCalculationVersion != 2) ? .total : (ExerciseWeightBasis(rawValue: weightBasisRaw ?? "") ?? .total) }
        set { weightBasisRaw = newValue.rawValue }
    }
    var distances: [Double] {
        get { distancesData.flatMap { try? JSONDecoder().decode([Double].self, from: $0) } ?? [] }
        set { distancesData = try? JSONEncoder().encode(newValue) }
    }
    var durations: [Int] {
        get { durationsData.flatMap { try? JSONDecoder().decode([Int].self, from: $0) } ?? [] }
        set { durationsData = try? JSONEncoder().encode(newValue) }
    }
    var setValues: [Double] {
        get {
            switch trackingType {
            case .reps: return reps.map(Double.init)
            case .distance: return distances
            case .time: return durations.map(Double.init)
            }
        }
        set {
            guard newValue.allSatisfy({ $0.isFinite && $0 >= 0 && $0 < Double(Int.max) }) else { return }
            switch trackingType {
            case .reps: reps = newValue.map { Int($0) }
            case .distance: distances = newValue
            case .time: durations = newValue.map { Int($0) }
            }
        }
    }
    var setCount: Int { setValues.count }
    var recordedSetCount: Int { setValues.indices.filter(isSetRecorded).count }
    var hasRecordedSets: Bool { recordedSetCount > 0 }
    var recordedValues: [Double] { setValues.filter { $0.isFinite && $0 > 0 } }
    var repAnalyticsMode: RepAnalyticsMode {
        repEntryMode == .eachSide ? (repCalculationVersion == 2 ? .perSide : .legacyEachSide) : .total
    }
    var historyKey: String { normalizedExerciseName + "|" + trackingType.rawValue + repAnalyticsMode.historySuffix }
    var setsSummary: String { setsSummary(unit: .kg) }
    func setsSummary(unit: WeightUnit) -> String {
        sessionVisibleIndices.map { "Set \($0 + 1): " + setSummary(at: $0, unit: unit) }.joined(separator: "  ·  ")
    }
    func performanceSummary(unit: WeightUnit) -> String {
        let load = usesBodyweight && trackingType == .reps
            ? "BW \(unit.format(bodyweightKg)) \(unit.symbol) · external \(unit.format(weight)) \(unit.symbol)"
            : loadSummary(unit: unit)
        let measurements: String
        if hasSeparateSides {
            if sideSets.isEmpty {
                measurements = reps.map { $0 > 0 ? String($0) : "—" }.joined(separator: ", ") + " reps each side"
            } else {
                measurements = reps.indices.map { setSummary(at: $0, unit: unit) }.joined(separator: ", ")
            }
        } else if trackingType == .reps {
            measurements = setValues.map { $0 > 0 ? String(Int($0)) : "—" }.joined(separator: ", ") + " reps"
        } else {
            measurements = setValues.map { $0 > 0 ? trackingType.formatted($0) : "—" }.joined(separator: ", ")
        }
        return load + " · " + measurements
    }

    var sessionId: UUID? // Plain UUID for queries (avoids relationship traversal in predicates)
    var session: WorkoutSession?

    init(
        id: UUID = UUID(),
        definition: ExerciseDefinition,
        weight: Double,
        reps: [Int],
        usesBodyweight: Bool = false,
        bodyweightKg: Double = 0,
        bodyweightFactor: Double = 1.0,
        notes: String? = nil,
        orderIndex: Int = 0,
        session: WorkoutSession? = nil,
        trackingType: ExerciseTrackingType = .reps,
        weightBasis: ExerciseWeightBasis = .total,
        distances: [Double] = [],
        durations: [Int] = [],
        repEntryMode: RepEntryMode = .total,
        strengthEstimateEnabled: Bool? = nil,
        repCalculationVersion: Int? = nil
    ) {
        self.repCalculationVersion = repCalculationVersion
        self.repEntryModeRaw = repEntryMode == .total ? nil : repEntryMode.rawValue
        self.strengthEstimateEnabled = strengthEstimateEnabled
        self.id = id
        self.definition = definition
        self.weight = weight
        self.usesBodyweight = usesBodyweight
        self.bodyweightKg = bodyweightKg
        self.bodyweightFactor = bodyweightFactor
        self.repsData = ExerciseLog.encodeReps(reps)
        self.notes = notes
        self.orderIndex = orderIndex
        self.sessionId = session?.id
        self.session = session
        self.trackingTypeRaw = trackingType.rawValue
        self.weightBasisRaw = weightBasis.rawValue
        self.distancesData = try? JSONEncoder().encode(distances)
        self.durationsData = try? JSONEncoder().encode(durations)
    }

    /// Array of reps for each set (e.g., [8, 7, 6] for 3 sets)
    var reps: [Int] {
        get { ExerciseLog.decodeReps(from: repsData) }
        set { repsData = ExerciseLog.encodeReps(newValue) }
    }

    var exerciseName: String {
        definition.name
    }

    var normalizedExerciseName: String {
        definition.normalizedName
    }

    private static func encodeReps(_ reps: [Int]) -> Data {
        (try? JSONEncoder().encode(reps)) ?? Data()
    }

    private static func decodeReps(from data: Data?) -> [Int] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([Int].self, from: data)) ?? []
    }

    var effectiveLoad: Double {
        if usesBodyweight && trackingType == .reps {
            let total = max(0, bodyweightKg + weight)
            return total * max(0, bodyweightFactor)
        }
        return weight
    }

    /// Calculate the estimated 1RM using the best set (highest reps)
    /// Formula: 1RM = weight × (1 + reps/30)
    var estimatedOneRepMax: Double {
        guard trackingType == .reps, includesStrengthEstimate else { return 0 }
        if hasSeparateSides && usesIndependentRepSetup {
            return pairedStrengthPerformance?.estimate ?? 0
        }
        if hasSeparateSides {
            guard let best = sideStrengthPerformance else { return 0 }
            return best.weight * (1 + Double(best.reps) / 30)
        }
        guard let bestReps = reps.max(), bestReps > 0 else {
            return effectiveLoad
        }
        return effectiveLoad * (1 + Double(bestReps) / 30.0)
    }

    /// Get the best set (highest reps) for this exercise
    var bestSet: (setNumber: Int, reps: Int)? {
        guard trackingType == .reps else { return nil }
        guard let maxReps = reps.max(),
              let index = reps.firstIndex(of: maxReps) else {
            return nil
        }
        return (setNumber: index + 1, reps: maxReps)
    }
}
