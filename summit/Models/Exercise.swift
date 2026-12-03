//
//  Exercise.swift
//  GymTrack
//
//  Created on 2025-10-14
//

import Foundation
import SwiftData

@Model
final class Exercise {
    var id: UUID
    var definition: ExerciseDefinition
    var createdAt: Date
    var targetWeight: Double // Suggested starting weight in kg
    var targetRepsMin: Int // Minimum target reps (e.g., 6 in "6-8 reps")
    var targetRepsMax: Int // Maximum target reps (e.g., 8 in "6-8 reps")
    var numberOfSets: Int
    var notes: String? // Persistent notes like "rest-pause on last set"
    var orderIndex: Int // For ordering exercises within a workout

    // Optional additions preserve legacy stores: absent values mean reps/total.
    var usesBodyweightOverride: Bool?
    var bodyweightFactorOverride: Double?
    var bodyweightKgOverride: Double?
    var usesBodyweight: Bool { trackingType == .reps && (usesBodyweightOverride ?? definition.usesBodyweight) }
    var bodyweightFactor: Double { bodyweightFactorOverride ?? definition.bodyweightFactor }
    var bodyweightKg: Double { bodyweightKgOverride ?? definition.lastBodyweightKg }

    /// nil preserves the original each-side interpretation in existing stores.
    var repCalculationVersion: Int?
    var repEntryModeRaw: String?
    var strengthEstimateEnabled: Bool?
    var repEntryMode: RepEntryMode {
        get { trackingType == .reps && !usesBodyweight ? (RepEntryMode(rawValue: repEntryModeRaw ?? "") ?? .total) : .total }
        set { repEntryModeRaw = newValue.rawValue }
    }
    var trackingTypeRaw: String?
    var weightBasisRaw: String?
    var targetDistanceMeters: Double?
    var targetDurationSeconds: Int?

    var trackingType: ExerciseTrackingType {
        get { ExerciseTrackingType(rawValue: trackingTypeRaw ?? "") ?? .reps }
        set { trackingTypeRaw = newValue.rawValue }
    }
    var weightBasis: ExerciseWeightBasis {
        get { trackingType == .reps && (usesBodyweight || repCalculationVersion != 2) ? .total : (ExerciseWeightBasis(rawValue: weightBasisRaw ?? "") ?? .total) }
        set { weightBasisRaw = newValue.rawValue }
    }
    var repAnalyticsMode: RepAnalyticsMode {
        repEntryMode == .eachSide ? (repCalculationVersion == 2 ? .perSide : .legacyEachSide) : .total
    }
    var historyKey: String { normalizedName + "|" + trackingType.rawValue + repAnalyticsMode.historySuffix }
    var targetSummary: String {
        switch trackingType {
        case .reps: return "\(targetRepsMin)-\(targetRepsMax) reps" + (repEntryMode == .eachSide ? " each side" : "")
        case .distance: return trackingType.formatted(targetDistanceMeters ?? 0)
        case .time: return trackingType.formatted(Double(targetDurationSeconds ?? 0))
        }
    }

    var workoutId: UUID? // Plain UUID for queries (avoids relationship traversal in predicates)
    var workout: Workout?

    init(
        id: UUID = UUID(),
        definition: ExerciseDefinition,
        createdAt: Date = Date(),
        targetWeight: Double,
        targetRepsMin: Int,
        targetRepsMax: Int,
        numberOfSets: Int,
        notes: String? = nil,
        orderIndex: Int = 0,
        workout: Workout? = nil,
        trackingType: ExerciseTrackingType = .reps,
        weightBasis: ExerciseWeightBasis = .total,
        targetDistanceMeters: Double? = nil,
        targetDurationSeconds: Int? = nil,
        usesBodyweight: Bool? = nil,
        bodyweightFactor: Double? = nil,
        bodyweightKg: Double? = nil,
        repEntryMode: RepEntryMode = .total,
        strengthEstimateEnabled: Bool? = nil,
        repCalculationVersion: Int? = nil
    ) {
        self.repCalculationVersion = repCalculationVersion
        self.repEntryModeRaw = repEntryMode == .total ? nil : repEntryMode.rawValue
        self.strengthEstimateEnabled = strengthEstimateEnabled
        self.id = id
        self.definition = definition
        self.createdAt = createdAt
        self.targetWeight = targetWeight
        self.targetRepsMin = targetRepsMin
        self.targetRepsMax = targetRepsMax
        self.numberOfSets = numberOfSets
        self.notes = notes
        self.orderIndex = orderIndex
        self.workoutId = workout?.id
        self.workout = workout
        self.trackingTypeRaw = trackingType.rawValue
        self.weightBasisRaw = weightBasis.rawValue
        self.targetDistanceMeters = targetDistanceMeters
        self.targetDurationSeconds = targetDurationSeconds
        self.usesBodyweightOverride = usesBodyweight
        self.bodyweightFactorOverride = bodyweightFactor
        self.bodyweightKgOverride = bodyweightKg
    }

    var name: String {
        definition.name
    }

    var normalizedName: String {
        definition.normalizedName
    }
}
