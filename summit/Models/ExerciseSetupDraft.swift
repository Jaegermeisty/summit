import Foundation

/// Planned setup only. Results live exclusively in ExerciseLog.
struct ExerciseSetupDraft: Codable, Equatable {
    var repCalculationVersion: Int? = 2
    var repEntryMode: RepEntryMode? = nil
    var strengthEstimateEnabled: Bool? = nil
    var sideMode: RepEntryMode {
        get { trackingType == .reps && !usesBodyweight ? (repEntryMode ?? .total) : .total }
        set { repEntryMode = newValue == .total ? nil : newValue }
    }
    var name = ""
    var weight: Double = 0
    var sets = 3
    var repsMin = 6
    var repsMax = 8
    var trackingType: ExerciseTrackingType = .reps
    var weightBasis: ExerciseWeightBasis = .total
    var distance: Double = 0
    var duration: Int = 0
    var usesBodyweight = false
    var bodyweight: Double = 0
    var bodyweightFactor: Double = 1
    var notes = ""

    init() {}
    init(_ exercise: Exercise) {
        repCalculationVersion = exercise.repCalculationVersion
        repEntryMode = exercise.repEntryMode == .total ? nil : exercise.repEntryMode
        strengthEstimateEnabled = exercise.strengthEstimateEnabled
        name = exercise.name; weight = exercise.targetWeight; sets = exercise.numberOfSets
        repsMin = exercise.targetRepsMin; repsMax = exercise.targetRepsMax
        trackingType = exercise.trackingType; weightBasis = exercise.weightBasis
        distance = exercise.targetDistanceMeters ?? 0; duration = exercise.targetDurationSeconds ?? 0
        usesBodyweight = exercise.usesBodyweight; bodyweight = exercise.bodyweightKg
        bodyweightFactor = exercise.bodyweightFactor; notes = exercise.notes ?? ""
    }
    var normalizedName: String { ExerciseDefinition.normalize(name) }
    var valid: Bool {
        let targetValid = trackingType == .reps ? repsMin > 0 && repsMax >= repsMin
            : (trackingType == .distance ? distance.isFinite && distance > 0 : duration > 0)
        return !normalizedName.isEmpty && sets > 0 && weight.isFinite && weight >= 0 && distance.isFinite && bodyweight.isFinite && bodyweightFactor.isFinite && targetValid
            && (!usesBodyweight || trackingType != .reps || (bodyweight.isFinite && bodyweight >= 0 && bodyweightFactor.isFinite && bodyweightFactor > 0))
    }
    var targetSummary: String {
        switch trackingType {
        case .reps: return "\(repsMin)-\(repsMax) reps" + (sideMode == .eachSide ? " each side" : "")
        case .distance: return trackingType.formatted(distance)
        case .time: return trackingType.formatted(Double(duration))
        }
    }
    /// Actual load edits are not template edits. A same-name replacement with only a
    /// different suggested load must not prompt to rewrite someone's usual targets.
    func sameConfiguration(as other: Self) -> Bool {
        normalizedName == other.normalizedName && trackingType == other.trackingType
            && (sideMode != .eachSide || repCalculationVersion == other.repCalculationVersion)
            && sideMode == other.sideMode && (strengthEstimateEnabled != false) == (other.strengthEstimateEnabled != false)
            && weightBasis == other.weightBasis && usesBodyweight == other.usesBodyweight
            && bodyweightFactor == other.bodyweightFactor && repsMin == other.repsMin && repsMax == other.repsMax
            && distance == other.distance && duration == other.duration && notes == other.notes
    }
    func makeLog(definition: ExerciseDefinition, session: WorkoutSession, order: Int) -> ExerciseLog {
        let log = ExerciseLog(definition: definition, weight: weight, reps: trackingType == .reps ? Array(repeating: 0, count: sets) : [],
                              usesBodyweight: trackingType == .reps && usesBodyweight, bodyweightKg: bodyweight,
                              bodyweightFactor: bodyweightFactor, notes: notes.isEmpty ? nil : notes,
                              orderIndex: order, session: session, trackingType: trackingType, weightBasis: weightBasis,
                              distances: trackingType == .distance ? Array(repeating: 0, count: sets) : [],
                              durations: trackingType == .time ? Array(repeating: 0, count: sets) : [],
                              repEntryMode: sideMode, strengthEstimateEnabled: strengthEstimateEnabled, repCalculationVersion: repCalculationVersion)
        return log
    }
    func apply(to exercise: Exercise) {
        exercise.repCalculationVersion = repCalculationVersion
        exercise.repEntryMode = sideMode; exercise.strengthEstimateEnabled = strengthEstimateEnabled
        exercise.targetWeight = weight; exercise.numberOfSets = sets
        exercise.targetRepsMin = repsMin; exercise.targetRepsMax = repsMax
        exercise.trackingType = trackingType; exercise.weightBasis = weightBasis
        exercise.targetDistanceMeters = trackingType == .distance ? distance : nil
        exercise.targetDurationSeconds = trackingType == .time ? duration : nil
        exercise.usesBodyweightOverride = trackingType == .reps && usesBodyweight
        exercise.bodyweightFactorOverride = bodyweightFactor; exercise.bodyweightKgOverride = bodyweight
        exercise.notes = notes.isEmpty ? nil : notes
    }
}
