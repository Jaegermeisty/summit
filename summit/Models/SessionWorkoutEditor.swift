import Foundation
import SwiftData

@MainActor
enum SessionWorkoutEditor {
    enum EditingError: LocalizedError {
        case completed, invalidSetup, damagedDraft, missingEntry, conflictingWorkout
        var errorDescription: String? {
            switch self {
            case .completed: return "This workout is already completed."
            case .invalidSetup: return "Enter an exercise name and valid targets before saving."
            case .damagedDraft: return "Couldn't read this session's setup. Your recorded results have been kept."
            case .missingEntry: return "This exercise is no longer available to replace."
            case .conflictingWorkout: return "The saved workout changed. Finish with Only this session to keep both versions."
            }
        }
    }
    typealias Save = @MainActor (ModelContext) throws -> Void

    static func initialize(_ session: WorkoutSession, workout: Workout, in context: ModelContext, persist: Bool = true, save: Save = { try $0.save() }) throws {
        guard !session.isCompleted else { return }
        if session.originalWorkout != nil && session.currentWorkout != nil { return }
        guard session.originalWorkoutData == nil && session.currentWorkoutData == nil else { throw EditingError.damagedDraft }
        let logs = DataHelpers.logs(for: session, in: context)
        let backups = logs.map(LogBackup.init)
        let original = SessionWorkoutDraft(workout: workout, exercises: DataHelpers.exercises(for: workout, in: context))
        var current = original
        var matched = Set<UUID>()
        for log in logs {
            let match = current.entries.first { entry in
                !matched.contains(entry.id) && entry.setup.normalizedName == log.normalizedExerciseName && entry.setup.trackingType == log.trackingType
            }
            if let match {
                matched.insert(match.id); log.sessionEntryId = match.id
                if let index = current.entries.firstIndex(where: { $0.id == match.id }) { current.entries[index].setup.sets = log.setCount }
            } else {
                log.retainedForHistory = true
            }
        }
        session.originalWorkout = original; session.currentWorkout = current
        if persist {
            do { try save(context) }
            catch {
                session.originalWorkoutData = nil; session.currentWorkoutData = nil
                backups.forEach { $0.restore() }; throw error
            }
        }
    }

    static func suggestion(for name: String, trackingType: ExerciseTrackingType? = nil, in context: ModelContext) -> (ExerciseSetupDraft, ExerciseLog?) {
        let normalized = ExerciseDefinition.normalize(name)
        let history = DataHelpers.exerciseHistory(for: name, in: context)
        let last = history.last { $0.session?.isCompleted == true && $0.hasRecordedSets && (trackingType == nil || $0.trackingType == trackingType) }
        let exercises = ((try? context.fetch(FetchDescriptor<Exercise>())) ?? []).filter {
            $0.normalizedName == normalized && (trackingType == nil || $0.trackingType == trackingType)
        }.sorted { $0.createdAt > $1.createdAt }
        let type = trackingType ?? last?.trackingType ?? exercises.first?.trackingType ?? .reps
        let template = exercises.first { $0.trackingType == type }
        var setup = template.map(ExerciseSetupDraft.init) ?? ExerciseSetupDraft()
        setup.name = name; setup.trackingType = type
        if let last {
            // A saved draft captures authored targets independently from the recorded measurements.
            let snapshots = [last.session?.currentWorkout, last.session?.originalWorkout].compactMap { $0 }
            if let entry = snapshots.flatMap(\.entries).first(where: { $0.id == last.sessionEntryId && $0.setup.normalizedName == normalized && $0.setup.trackingType == type }) { setup = entry.setup }
            setup.name = name; setup.trackingType = type; setup.weight = last.weight
            setup.repCalculationVersion = last.repCalculationVersion
            setup.sets = last.recordedSetCount; setup.weightBasis = last.weightBasis
            setup.repEntryMode = last.repEntryMode == .total ? nil : last.repEntryMode; setup.strengthEstimateEnabled = last.strengthEstimateEnabled
            setup.usesBodyweight = last.usesBodyweight; setup.bodyweight = last.bodyweightKg; setup.bodyweightFactor = last.bodyweightFactor
        } else if template == nil {
            if let definition = ((try? context.fetch(FetchDescriptor<ExerciseDefinition>())) ?? []).first(where: { $0.normalizedName == normalized }) {
                setup.usesBodyweight = type == .reps && definition.usesBodyweight
                setup.bodyweightFactor = definition.bodyweightFactor
                setup.bodyweight = definition.lastBodyweightKg
            }
        }
        return (setup, last)
    }

    @discardableResult static func add(_ setup: ExerciseSetupDraft, to session: WorkoutSession, replacing old: ExerciseLog? = nil,
                                      in context: ModelContext, save: Save = { try $0.save() }) throws -> ExerciseLog {
        guard !session.isCompleted else { throw EditingError.completed }
        guard setup.valid else { throw EditingError.invalidSetup }
        guard var draft = session.currentWorkout, session.originalWorkout != nil else { throw EditingError.damagedDraft }
        let originalData = session.currentWorkoutData
        let existingLogs = DataHelpers.logs(for: session, in: context)
        let backups = existingLogs.map(LogBackup.init)
        let (definition, newDefinition) = try resolve(setup.name, in: context)
        let entryId: UUID
        let sourceId: UUID?
        let entryIndex: Int
        if let old {
            guard old.sessionId == session.id, !old.isRetained, let id = old.sessionEntryId,
                  let index = draft.entries.firstIndex(where: { $0.id == id }) else {
                if newDefinition { context.delete(definition) }; throw EditingError.missingEntry
            }
            entryId = id; sourceId = draft.entries[index].sourceExerciseId; entryIndex = index
        } else { entryId = UUID(); sourceId = nil; entryIndex = draft.entries.count }
        let entry = SessionWorkoutDraft.Entry(id: entryId, sourceExerciseId: sourceId, setup: setup)
        if entryIndex == draft.entries.count { draft.entries.append(entry) } else { draft.entries[entryIndex] = entry }
        session.currentWorkout = draft
        let log: ExerciseLog
        let inserted: Bool
        if let old, !old.hasRecordedSets {
            log = old; inserted = false
            configure(log, from: setup, definition: definition)
        } else {
            let order = old.map { $0.orderIndex + 1 } ?? (existingLogs.count)
            if let old {
                old.retainedForHistory = true
                existingLogs.filter { $0.orderIndex >= order }.forEach { $0.orderIndex += 1 }
            }
            log = setup.makeLog(definition: definition, session: session, order: order)
            context.insert(log); inserted = true
        }
        log.sessionEntryId = entryId; log.retainedForHistory = false
        do { try save(context); return log }
        catch {
            session.currentWorkoutData = originalData
            backups.forEach { $0.restore() }
            if inserted { context.delete(log) }
            if newDefinition { context.delete(definition) }
            throw error
        }
    }

    static func addSet(to log: ExerciseLog, in context: ModelContext, save: Save = { try $0.save() }) throws {
        guard !log.isRetained else { throw EditingError.missingEntry }
        let previousValues = log.setValues
        let backup = LogBackup(log)
        let previousData = log.session?.currentWorkoutData
        log.setValues = previousValues + [0]
        if let session = log.session, !session.isCompleted {
            guard var draft = session.currentWorkout, let id = log.sessionEntryId,
                  let index = draft.entries.firstIndex(where: { $0.id == id }) else {
                backup.restore(); throw EditingError.damagedDraft
            }
            draft.entries[index].setup.sets = log.setCount; session.currentWorkout = draft
        }
        do { try save(context) }
        catch { backup.restore(); log.session?.currentWorkoutData = previousData; throw error }
    }

    struct RemovedSet: Identifiable {
        let id = UUID()
        let logId: UUID
        let definitionId: UUID
        let trackingType: ExerciseTrackingType
        let mode: RepEntryMode
        let index: Int
        let value: Double
        let sides: SideSet?
        let remainingCount: Int
    }

    /// Keep measurements and their optional left/right details aligned when indices shift.
    @discardableResult static func removeSet(at index: Int, from log: ExerciseLog, in context: ModelContext,
                                             save: Save = { try $0.save() }) throws -> RemovedSet {
        guard !log.isRetained, log.setCount > 1, log.setValues.indices.contains(index) else { throw EditingError.missingEntry }
        let removed = RemovedSet(logId: log.id, definitionId: log.definition.id, trackingType: log.trackingType, mode: log.repEntryMode, index: index, value: log.setValues[index], sides: log.sideSets[index], remainingCount: log.setCount - 1)
        try mutateSets(of: log, in: context, save: save) {
            var values = log.setValues; values.remove(at: index); log.setValues = values
            log.sideSets = Dictionary(uniqueKeysWithValues: log.sideSets.compactMap { key, value in
                key == index ? nil : (key > index ? key - 1 : key, value)
            })
        }
        return removed
    }

    static func restoreSet(_ removed: RemovedSet, to log: ExerciseLog, in context: ModelContext,
                           save: Save = { try $0.save() }) throws {
        guard !log.isRetained, log.id == removed.logId, log.definition.id == removed.definitionId,
              log.trackingType == removed.trackingType, log.repEntryMode == removed.mode, log.setCount == removed.remainingCount,
              removed.index <= log.setCount else { throw EditingError.missingEntry }
        try mutateSets(of: log, in: context, save: save) {
            var values = log.setValues; values.insert(removed.value, at: removed.index); log.setValues = values
            var sides = Dictionary(uniqueKeysWithValues: log.sideSets.map { key, value in
                (key >= removed.index ? key + 1 : key, value)
            })
            sides[removed.index] = removed.sides; log.sideSets = sides
        }
    }

    private static func mutateSets(of log: ExerciseLog, in context: ModelContext, save: Save, mutation: () -> Void) throws {
        let backup = LogBackup(log)
        let previousDraft = log.session?.currentWorkoutData
        do {
            mutation()
            if let session = log.session, !session.isCompleted {
                guard var draft = session.currentWorkout, let id = log.sessionEntryId,
                      let index = draft.entries.firstIndex(where: { $0.id == id }) else { throw EditingError.damagedDraft }
                draft.entries[index].setup.sets = log.setCount; session.currentWorkout = draft
            }
            try save(context)
        } catch {
            backup.restore(); log.session?.currentWorkoutData = previousDraft; throw error
        }
    }

    static func promotionBlockReason(for session: WorkoutSession, in context: ModelContext) -> String? {
        guard let original = session.originalWorkout else { return "The original setup is unavailable." }
        guard let workout = DataHelpers.workout(with: session.workoutTemplateId, in: context) else {
            return "The saved workout was deleted. Your session can still be saved."
        }
        let now = SessionWorkoutDraft(workout: workout, exercises: DataHelpers.exercises(for: workout, in: context))
        return now == original ? nil : "The saved workout was edited since you started. Keep these changes only in this session."
    }

    static func finish(_ session: WorkoutSession, endingAt: Date, duration: Double?, updateWorkout: Bool,
                       in context: ModelContext, save: Save = { try $0.save() }) throws {
        let previous = (session.isCompleted, session.completedAt, session.durationOverrideSeconds)
        var backups: [ExerciseBackup] = []
        var insertedExercises: [Exercise] = []
        var insertedDefinitions: [ExerciseDefinition] = []
        do {
            if updateWorkout && !session.isCompleted {
                guard !session.setupChanges.isEmpty, promotionBlockReason(for: session, in: context) == nil,
                      let draft = session.currentWorkout, let original = session.originalWorkout,
                      let workout = DataHelpers.workout(with: session.workoutTemplateId, in: context) else { throw EditingError.conflictingWorkout }
                let existing = DataHelpers.exercises(for: workout, in: context)
                backups = existing.map(ExerciseBackup.init)
                for (order, entry) in draft.entries.enumerated() {
                    let setup = draft.promotionSetup(for: entry, original: original)
                    let (definition, created) = try resolve(setup.name, in: context)
                    if created { insertedDefinitions.append(definition) }
                    let exercise: Exercise
                    if let source = entry.sourceExerciseId, let found = existing.first(where: { $0.id == source }) { exercise = found }
                    else {
                        exercise = Exercise(id: entry.id, definition: definition, targetWeight: setup.weight, targetRepsMin: setup.repsMin,
                                            targetRepsMax: setup.repsMax, numberOfSets: setup.sets, orderIndex: order, workout: workout)
                        context.insert(exercise); insertedExercises.append(exercise)
                    }
                    exercise.definition = definition; exercise.orderIndex = order; setup.apply(to: exercise)
                }
            }
            session.durationOverrideSeconds = duration
            if !session.isCompleted { session.isCompleted = true; session.completedAt = endingAt }
            try save(context)
        } catch {
            session.isCompleted = previous.0; session.completedAt = previous.1; session.durationOverrideSeconds = previous.2
            backups.forEach { $0.restore() }
            insertedExercises.forEach { context.delete($0) }; insertedDefinitions.forEach { context.delete($0) }
            throw error
        }
    }

    static func discard(_ session: WorkoutSession, in context: ModelContext) throws {
        // Clearing the draft permits the existing reversible cleanup, which never deletes recorded work.
        guard !session.isCompleted, !DataHelpers.logs(for: session, in: context).contains(where: { $0.hasRecordedSets }) else { return }
        let original = session.originalWorkoutData; let current = session.currentWorkoutData
        session.originalWorkoutData = nil; session.currentWorkoutData = nil
        do { _ = try DataHelpers.discardUnrecordedSession(session, in: context) }
        catch { context.rollback(); session.originalWorkoutData = original; session.currentWorkoutData = current; throw error }
    }

    private static func resolve(_ name: String, in context: ModelContext) throws -> (ExerciseDefinition, Bool) {
        let normalized = ExerciseDefinition.normalize(name)
        let descriptor = FetchDescriptor<ExerciseDefinition>(predicate: #Predicate { $0.normalizedName == normalized })
        if let existing = try context.fetch(descriptor).first { return (existing, false) }
        let definition = ExerciseDefinition(name: name); context.insert(definition); return (definition, true)
    }
    private static func configure(_ log: ExerciseLog, from setup: ExerciseSetupDraft, definition: ExerciseDefinition) {
        log.repCalculationVersion = setup.repCalculationVersion
        log.sideSetsData = nil; log.repEntryMode = setup.sideMode; log.strengthEstimateEnabled = setup.strengthEstimateEnabled
        log.definition = definition; log.trackingType = setup.trackingType; log.weightBasis = setup.weightBasis
        log.weight = setup.weight; log.usesBodyweight = setup.trackingType == .reps && setup.usesBodyweight
        log.bodyweightKg = setup.bodyweight; log.bodyweightFactor = setup.bodyweightFactor
        log.notes = setup.notes.isEmpty ? nil : setup.notes
        log.reps = []; log.distances = []; log.durations = []
        log.setValues = Array(repeating: 0, count: setup.sets)
    }
    private struct LogBackup {
        let log: ExerciseLog
        let definition: ExerciseDefinition
        let weight: Double, bodyweight: Double, factor: Double
        let usesBodyweight: Bool
        let reps: Data?, distances: Data?, durations: Data?
        let notes: String?, type: String?, basis: String?
        let entry: UUID?, retained: Bool?, order: Int
        let version: Int?
        let sideData: Data?, sideMode: String?, strengthEnabled: Bool?
        init(_ log: ExerciseLog) {
            version = log.repCalculationVersion
            sideData = log.sideSetsData; sideMode = log.repEntryModeRaw; strengthEnabled = log.strengthEstimateEnabled
            self.log = log; definition = log.definition; weight = log.weight; bodyweight = log.bodyweightKg; factor = log.bodyweightFactor
            usesBodyweight = log.usesBodyweight; reps = log.repsData; distances = log.distancesData; durations = log.durationsData
            notes = log.notes; type = log.trackingTypeRaw; basis = log.weightBasisRaw
            entry = log.sessionEntryId; retained = log.retainedForHistory; order = log.orderIndex
        }
        func restore() {
            log.repCalculationVersion = version
            log.sideSetsData = sideData; log.repEntryModeRaw = sideMode; log.strengthEstimateEnabled = strengthEnabled
            log.definition = definition; log.weight = weight; log.bodyweightKg = bodyweight; log.bodyweightFactor = factor
            log.usesBodyweight = usesBodyweight; log.repsData = reps; log.distancesData = distances; log.durationsData = durations
            log.notes = notes; log.trackingTypeRaw = type; log.weightBasisRaw = basis
            log.sessionEntryId = entry; log.retainedForHistory = retained; log.orderIndex = order
        }
    }
    private struct ExerciseBackup {
        let exercise: Exercise, definition: ExerciseDefinition, setup: ExerciseSetupDraft, order: Int
        let bodyweight: Double?, factor: Double?, usesBodyweight: Bool?, type: String?, basis: String?
        let distance: Double?, duration: Int?, notes: String?
        let sideMode: String?, strengthEnabled: Bool?
        init(_ exercise: Exercise) {
            sideMode = exercise.repEntryModeRaw; strengthEnabled = exercise.strengthEstimateEnabled
            self.exercise = exercise; definition = exercise.definition; setup = ExerciseSetupDraft(exercise); order = exercise.orderIndex
            bodyweight = exercise.bodyweightKgOverride; factor = exercise.bodyweightFactorOverride; usesBodyweight = exercise.usesBodyweightOverride
            type = exercise.trackingTypeRaw; basis = exercise.weightBasisRaw
            distance = exercise.targetDistanceMeters; duration = exercise.targetDurationSeconds; notes = exercise.notes
        }
        func restore() {
            exercise.definition = definition; setup.apply(to: exercise); exercise.orderIndex = order
            exercise.bodyweightKgOverride = bodyweight; exercise.bodyweightFactorOverride = factor; exercise.usesBodyweightOverride = usesBodyweight
            exercise.trackingTypeRaw = type; exercise.weightBasisRaw = basis
            exercise.targetDistanceMeters = distance; exercise.targetDurationSeconds = duration; exercise.notes = notes
            exercise.repEntryModeRaw = sideMode; exercise.strengthEstimateEnabled = strengthEnabled
        }
    }
}
