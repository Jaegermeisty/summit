//
//  DataHelpers.swift
//  GymTrack
//
//  Created on 2025-10-14
//

import Foundation
import SwiftData

/// Helper functions for querying workout data
struct DataHelpers {
    
    /// Find the most recent session for a specific exercise
    static func lastSession(
        for exerciseName: String,
        in context: ModelContext
    ) -> ExerciseLog? {
        let normalizedName = ExerciseDefinition.normalize(exerciseName)

        let descriptor = FetchDescriptor<ExerciseLog>()
        do {
            let logs = try context.fetch(descriptor)
            return logs
                .filter { $0.usesBodyweight && $0.definition.normalizedName == normalizedName }
                .sorted(by: { ($0.session?.date ?? .distantPast) > ($1.session?.date ?? .distantPast) })
                .first
        } catch {
            print("Error fetching last session: \(error)")
            return nil
        }
    }
    
    /// Get all exercise logs for a specific exercise, sorted by date
    static func exerciseHistory(
        for exerciseName: String,
        in context: ModelContext
    ) -> [ExerciseLog] {
        let normalizedName = ExerciseDefinition.normalize(exerciseName)

        let descriptor = FetchDescriptor<ExerciseLog>()
        do {
            let logs = try context.fetch(descriptor)
            return logs
                .filter { $0.definition.normalizedName == normalizedName }
                .sorted(by: { ($0.session?.date ?? .distantPast) < ($1.session?.date ?? .distantPast) })
        } catch {
            print("Error fetching exercise history: \(error)")
            return []
        }
    }
    
    /// Get all unique exercise names that have been logged
    static func allExerciseNames(in context: ModelContext) -> [String] {
        let descriptor = FetchDescriptor<ExerciseDefinition>(
            sortBy: [SortDescriptor(\ExerciseDefinition.name, order: .forward)]
        )
        
        do {
            let definitions = try context.fetch(descriptor)
            return definitions.map { $0.name }
        } catch {
            print("Error fetching exercise names: \(error)")
            return []
        }
    }
    
    /// Get the active workout plan (most recently created active plan)
    static func activeWorkoutPlan(in context: ModelContext) -> WorkoutPlan? {
        let descriptor = FetchDescriptor<WorkoutPlan>(
            predicate: #Predicate<WorkoutPlan> { plan in
                plan.isActive == true && plan.isArchived == false
            },
            sortBy: [SortDescriptor(\WorkoutPlan.createdAt, order: .reverse)]
        )
        
        do {
            let plans = try context.fetch(descriptor)
            return plans.first
        } catch {
            print("Error fetching active workout plan: \(error)")
            return nil
        }
    }
    
    /// Calculate progress percentage between two 1RM values
    static func progressPercentage(from oldMax: Double, to newMax: Double) -> Double {
        guard oldMax > 0 else { return 0 }
        return ((newMax - oldMax) / oldMax) * 100
    }
    
    /// Get the next workout to perform based on the last completed session
    static func nextWorkout(
        in plan: WorkoutPlan,
        context: ModelContext
    ) -> Workout? {
        // Get all sessions and filter manually (simpler and more reliable)
        let descriptor = FetchDescriptor<WorkoutSession>(
            sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)]
        )
        
        do {
            let allSessions = try context.fetch(descriptor)

            let activePhase = activePhase(for: plan, in: context)
            let planSessions = allSessions.filter { session in
                guard session.workoutPlanId == plan.id && session.isCompleted else { return false }
                if let activePhase, let phaseId = session.phaseId {
                    return phaseId == activePhase.id
                }
                return activePhase == nil
            }

            let filteredWorkouts = workouts(for: plan, in: context, phase: activePhase)

            guard let lastSession = planSessions.first else {
                return filteredWorkouts.first
            }
            
            // Find the next workout in the rotation
            let sortedWorkouts = filteredWorkouts
            
            if let lastWorkoutIndex = sortedWorkouts.firstIndex(where: { $0.id == lastSession.workoutTemplateId }) {
                let nextIndex = (lastWorkoutIndex + 1) % sortedWorkouts.count
                return sortedWorkouts[nextIndex]
            }
            
            // Fallback to first workout
            return sortedWorkouts.first
        } catch {
            print("Error finding next workout: \(error)")
            return workouts(for: plan, in: context, phase: activePhase(for: plan, in: context)).first
        }
    }

    /// Fetch the most recent completed session for a workout template
    static func lastCompletedSession(
        for workout: Workout,
        excluding sessionId: UUID? = nil,
        in context: ModelContext
    ) -> WorkoutSession? {
        let workoutId = workout.id
        let descriptor: FetchDescriptor<WorkoutSession>
        if let sessionId {
            descriptor = FetchDescriptor<WorkoutSession>(
                predicate: #Predicate<WorkoutSession> { session in
                    session.workoutTemplateId == workoutId &&
                    session.isCompleted == true &&
                    session.id != sessionId
                },
                sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)]
            )
        } else {
            descriptor = FetchDescriptor<WorkoutSession>(
                predicate: #Predicate<WorkoutSession> { session in
                    session.workoutTemplateId == workoutId && session.isCompleted == true
                },
                sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)]
            )
        }

        do {
            return try context.fetch(descriptor).first
        } catch {
            print("Error fetching last completed session: \(error)")
            return nil
        }
    }

    /// Fetch an active (in-progress) session for a workout template
    static func activeSession(
        for workout: Workout,
        in context: ModelContext
    ) -> WorkoutSession? {
        let workoutId = workout.id
        let descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate<WorkoutSession> { session in
                session.workoutTemplateId == workoutId && session.isCompleted == false
            },
            sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)]
        )

        do {
            return try context.fetch(descriptor).first
        } catch {
            print("Error fetching active session: \(error)")
            return nil
        }
    }

    /// Remove unfinished sessions that never recorded a positive set. This also
    /// cleans up drafts left by an app termination before the logger could close.
    static func discardUnrecordedSessions(in context: ModelContext) throws {
        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate<WorkoutSession> { $0.isCompleted == false }
        ))
        var removed = false
        for session in sessions {
            if try deleteUnrecordedSession(session, in: context) {
                removed = true
            }
        }
        if removed { try context.save() }
    }

    @discardableResult
    static func discardUnrecordedSession(_ session: WorkoutSession, in context: ModelContext) throws -> Bool {
        let removed = try deleteUnrecordedSession(session, in: context)
        if removed { try context.save() }
        return removed
    }

    private static func deleteUnrecordedSession(_ session: WorkoutSession, in context: ModelContext) throws -> Bool {
        guard !session.isCompleted, !session.hasSessionCustomization else { return false }
        let sessionId = session.id
        let logs = try context.fetch(FetchDescriptor<ExerciseLog>(
            predicate: #Predicate<ExerciseLog> { $0.sessionId == sessionId }
        ))
        guard !logs.contains(where: { $0.hasRecordedSets }) else { return false }
        context.delete(session)
        return true
    }

    /// Create or resume a session for the workout template
    static func startSession(
        for workout: Workout,
        in context: ModelContext
    ) -> WorkoutSession {
        do {
            try discardUnrecordedSessions(in: context)
        } catch {
            print("Error removing unrecorded sessions: \(error)")
        }
        if let existing = activeSession(for: workout, in: context) {
            return existing
        }

        // Look up plan name and phase name from plain IDs
        var planName = "Unknown Plan"
        if let pid = workout.planId {
            let desc = FetchDescriptor<WorkoutPlan>(predicate: #Predicate<WorkoutPlan> { p in p.id == pid })
            planName = (try? context.fetch(desc).first?.name) ?? "Unknown Plan"
        }
        var phaseName: String?
        if let phid = workout.phaseId {
            let desc = FetchDescriptor<PlanPhase>(predicate: #Predicate<PlanPhase> { p in p.id == phid })
            phaseName = try? context.fetch(desc).first?.name
        }
        let session = WorkoutSession(
            workoutTemplateId: workout.id,
            workoutTemplateName: workout.name,
            workoutPlanId: workout.planId ?? UUID(),
            workoutPlanName: planName,
            phaseId: workout.phaseId,
            phaseName: phaseName
        )
        session.timingStatus = "awaitingFirstRep"
        context.insert(session)

        let sortedExercises = exercises(for: workout, in: context)
        let lastSessionLogs = lastCompletedSession(for: workout, in: context)
            .map { logs(for: $0, in: context) } ?? []
        var lastLogsByDefinition: [String: ExerciseLog] = [:]
        for log in lastSessionLogs {
            lastLogsByDefinition[log.historyKey] = log
        }

        for (index, exercise) in sortedExercises.enumerated() {
            let emptySets = Array(repeating: 0, count: exercise.numberOfSets)
            let definition = exercise.definition
            let usesBodyweight = exercise.usesBodyweight
            let lastLog = lastLogsByDefinition[exercise.historyKey]
            let startingWeight = lastLog?.weight ?? exercise.targetWeight
            let bodyweightSeed = usesBodyweight
                ? ((lastLog?.bodyweightKg ?? 0) > 0
                    ? (lastLog?.bodyweightKg ?? 0)
                    : (DataHelpers.suggestedBodyweight(for: definition, in: context) ?? exercise.bodyweightKg))
                : 0
            let log = ExerciseLog(
                definition: definition,
                weight: startingWeight,
                reps: exercise.trackingType == .reps ? emptySets : [],
                usesBodyweight: usesBodyweight,
                bodyweightKg: bodyweightSeed,
                bodyweightFactor: exercise.bodyweightFactor,
                orderIndex: index,
                session: session,
                trackingType: exercise.trackingType,
                weightBasis: exercise.weightBasis,
                distances: exercise.trackingType == .distance ? emptySets.map(Double.init) : [],
                durations: exercise.trackingType == .time ? emptySets : [],
                repEntryMode: exercise.repEntryMode, strengthEstimateEnabled: exercise.strengthEstimateEnabled, repCalculationVersion: exercise.repCalculationVersion
            )
            context.insert(log)
        }

        do {
            try SessionWorkoutEditor.initialize(session, workout: workout, in: context, persist: false)
            try context.save()
        } catch {
            print("Error starting session: \(error)")
        }

        return session
    }

    /// Fetch logs for a specific session
    static func logs(
        for session: WorkoutSession,
        in context: ModelContext
    ) -> [ExerciseLog] {
        let sessionId = session.id
        let descriptor = FetchDescriptor<ExerciseLog>(
            predicate: #Predicate<ExerciseLog> { log in
                log.sessionId == sessionId
            },
            sortBy: [SortDescriptor(\ExerciseLog.orderIndex, order: .forward)]
        )

        do {
            return try context.fetch(descriptor)
        } catch {
            print("Error fetching session logs: \(error)")
            return []
        }
    }

    /// Fetch exercises for a workout template
    static func exercises(
        for workout: Workout,
        in context: ModelContext
    ) -> [Exercise] {
        let workoutId = workout.id
        let descriptor = FetchDescriptor<Exercise>(
            predicate: #Predicate<Exercise> { exercise in
                exercise.workoutId == workoutId
            },
            sortBy: [SortDescriptor(\Exercise.orderIndex, order: .forward)]
        )

        do {
            return try context.fetch(descriptor)
        } catch {
            print("Error fetching exercises: \(error)")
            return []
        }
    }

    /// Fetch workouts for a plan
    static func workouts(
        for plan: WorkoutPlan,
        in context: ModelContext
    ) -> [Workout] {
        workouts(for: plan, in: context, phase: nil)
    }

    /// Fetch workouts for a plan and optional phase
    static func workouts(
        for plan: WorkoutPlan,
        in context: ModelContext,
        phase: PlanPhase?
    ) -> [Workout] {
        let planId = plan.id
        let descriptor: FetchDescriptor<Workout>
        if let phaseId = phase?.id {
            descriptor = FetchDescriptor<Workout>(
                predicate: #Predicate<Workout> { workout in
                    workout.planId == planId && workout.phaseId == phaseId
                },
                sortBy: [SortDescriptor(\Workout.orderIndex, order: .forward)]
            )
        } else {
            descriptor = FetchDescriptor<Workout>(
                predicate: #Predicate<Workout> { workout in
                    workout.planId == planId
                },
                sortBy: [SortDescriptor(\Workout.orderIndex, order: .forward)]
            )
        }

        do {
            return try context.fetch(descriptor)
        } catch {
            print("Error fetching workouts: \(error)")
            return []
        }
    }

    /// Fetch phases for a plan
    static func phases(
        for plan: WorkoutPlan,
        in context: ModelContext
    ) -> [PlanPhase] {
        let planId = plan.id
        let descriptor = FetchDescriptor<PlanPhase>(
            predicate: #Predicate<PlanPhase> { phase in
                phase.planId == planId
            },
            sortBy: [SortDescriptor(\PlanPhase.orderIndex, order: .forward)]
        )

        do {
            return try context.fetch(descriptor)
        } catch {
            print("Error fetching phases: \(error)")
            return []
        }
    }

    /// Get the active phase for a plan, if any
    static func activePhase(
        for plan: WorkoutPlan,
        in context: ModelContext
    ) -> PlanPhase? {
        let phases = phases(for: plan, in: context)
        return phases.first(where: { $0.isActive }) ?? phases.first
    }

    /// Fetch completed sessions for a plan
    static func completedSessions(
        for plan: WorkoutPlan,
        in context: ModelContext
    ) -> [WorkoutSession] {
        let planId = plan.id
        let descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate<WorkoutSession> { session in
                session.workoutPlanId == planId && session.isCompleted == true
            },
            sortBy: [SortDescriptor(\WorkoutSession.date, order: .forward)]
        )

        do {
            return try context.fetch(descriptor)
        } catch {
            print("Error fetching completed sessions: \(error)")
            return []
        }
    }

    /// Fetch a workout by id
    static func workout(
        with id: UUID,
        in context: ModelContext
    ) -> Workout? {
        let workoutId = id
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { workout in
                workout.id == workoutId
            }
        )

        do {
            return try context.fetch(descriptor).first
        } catch {
            print("Error fetching workout: \(error)")
            return nil
        }
    }

    /// Get the most recently logged weight for a canonical exercise
    static func lastLoggedWeight(
        for definition: ExerciseDefinition,
        in context: ModelContext
    ) -> Double? {
        let normalizedName = definition.normalizedName

        let descriptor = FetchDescriptor<ExerciseLog>()
        do {
            let logs = try context.fetch(descriptor)
            return logs
                .filter { $0.definition.normalizedName == normalizedName }
                .sorted(by: { ($0.session?.date ?? .distantPast) > ($1.session?.date ?? .distantPast) })
                .first?
                .weight
        } catch {
            print("Error fetching last logged weight: \(error)")
            return nil
        }
    }

    /// Get the most recently created exercise template for a canonical exercise
    static func lastExerciseTemplate(
        for definition: ExerciseDefinition,
        in context: ModelContext
    ) -> Exercise? {
        let normalizedName = definition.normalizedName

        let descriptor = FetchDescriptor<Exercise>()
        do {
            let exercises = try context.fetch(descriptor)
            return exercises
                .filter { $0.definition.normalizedName == normalizedName }
                .sorted(by: { $0.createdAt > $1.createdAt })
                .first
        } catch {
            print("Error fetching last exercise template: \(error)")
            return nil
        }
    }

    /// Suggested starting weight based on last logged data (if any) or last template
    static func suggestedTargetWeight(
        for definition: ExerciseDefinition,
        trackingType: ExerciseTrackingType = .reps,
        repEntryMode: RepEntryMode = .total,
        in context: ModelContext
    ) -> Double? {
        if let log = exerciseHistory(for: definition.name, in: context)
            .last(where: { $0.trackingType == trackingType && $0.repEntryMode == repEntryMode && $0.session?.isCompleted == true && $0.hasRecordedSets }) { return log.weight }
        let templates = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        return templates.filter { $0.normalizedName == definition.normalizedName && $0.trackingType == trackingType && $0.repEntryMode == repEntryMode }
            .max(by: { $0.createdAt < $1.createdAt })?.targetWeight
    }

    /// Get the most recently logged bodyweight for a canonical exercise
    static func lastLoggedBodyweight(
        for definition: ExerciseDefinition,
        in context: ModelContext
    ) -> Double? {
        let normalizedName = definition.normalizedName

        let descriptor = FetchDescriptor<ExerciseLog>()
        do {
            let logs = try context.fetch(descriptor)
            return logs
                .filter { $0.definition.normalizedName == normalizedName }
                .sorted(by: { ($0.session?.date ?? .distantPast) > ($1.session?.date ?? .distantPast) })
                .first?
                .bodyweightKg
        } catch {
            print("Error fetching last logged bodyweight: \(error)")
            return nil
        }
    }

    /// Suggested bodyweight based on last logged data or stored default
    static func suggestedBodyweight(
        for definition: ExerciseDefinition,
        in context: ModelContext
    ) -> Double? {
        if let loggedBodyweight = lastLoggedBodyweight(for: definition, in: context), loggedBodyweight > 0 {
            return loggedBodyweight
        }
        return definition.lastBodyweightKg > 0 ? definition.lastBodyweightKg : nil
    }

    /// Fetch or create a canonical exercise definition by name
    static func definition(
        named name: String,
        in context: ModelContext
    ) -> ExerciseDefinition {
        let normalized = ExerciseDefinition.normalize(name)
        let descriptor = FetchDescriptor<ExerciseDefinition>(
            predicate: #Predicate<ExerciseDefinition> { def in
                def.normalizedName == normalized
            }
        )

        if let existing = try? context.fetch(descriptor).first {
            return existing
        }

        let created = ExerciseDefinition(name: name)
        context.insert(created)
        return created
    }
}
