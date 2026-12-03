import Foundation
import SwiftData

/// Adapts persisted records to read-only analytics; no schema changes or writes.
@MainActor
enum AnalyticsDataSource {
    static func validForInsight(_ log: ExerciseLog) -> Bool {
        guard log.eligibleForDetailedStrength else { return false }
        if log.hasSeparateSides && log.usesIndependentRepSetup {
            guard let best = log.pairedStrengthPerformance, best.estimate.isFinite else { return false }
            let pair = log.sideSet(at: best.index)
            return [pair.left, pair.right].allSatisfy {
                (1...12).contains($0.reps ?? 0) && ($0.weightKg ?? log.weight).isFinite && ($0.weightKg ?? log.weight) > 0
            }
        }
        if log.hasSeparateSides {
            guard let side = log.sideStrengthPerformance, (1...12).contains(side.reps), side.weight.isFinite, side.weight > 0 else { return false }
            return log.estimatedOneRepMax.isFinite
        }
        guard let reps = log.reps.max(), (1...12).contains(reps),
              log.reps.allSatisfy({ $0 >= 0 }), log.effectiveLoad.isFinite, log.effectiveLoad > 0 else { return false }
        return log.estimatedOneRepMax.isFinite
    }

    static func samples(in context: ModelContext) throws -> (observations: [AnalyticsObservation], sessions: [AnalyticsSessionSample]) {
        let sessions = try context.fetch(FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.isCompleted == true }))
        let logs = try context.fetch(FetchDescriptor<ExerciseLog>())
        let bySession = Dictionary(grouping: logs, by: \.sessionId)
        var observations: [AnalyticsObservation] = []
        var samples: [AnalyticsSessionSample] = []
        for session in sessions {
            let records = bySession[session.id] ?? []
            let repRecords = records.filter { $0.eligibleForLiftingVolume }
            let validVolume = repRecords.filter { $0.effectiveLoad.isFinite && $0.effectiveLoad >= 0 && $0.reps.allSatisfy { $0 >= 0 } && $0.reps.contains { $0 > 0 } }
            let volume = validVolume.reduce(0.0) { $0 + $1.liftingVolume }
            samples.append(.init(date: session.date, completed: true, volume: volume,
                volumeComplete: !repRecords.isEmpty && validVolume.count == repRecords.count && volume.isFinite))
            for log in records where validForInsight(log) {
                let key = "\(log.normalizedExerciseName)|\(log.usesBodyweight)|\(log.usesBodyweight ? log.bodyweightFactor : 1)" + log.repAnalyticsMode.historySuffix
                observations.append(.init(key: key, name: log.exerciseName, date: session.date, estimate: log.estimatedOneRepMax))
            }
        }
        return (observations, samples)
    }

    // Original cycle algorithm: same current-template membership, phase boundaries,
    // latest repeated workout, best-set estimates and effective-load volume.
    static func cycles(for plan: WorkoutPlan, in modelContext: ModelContext) -> [PlanMetricPoint] {
        let sessions = DataHelpers.completedSessions(for: plan, in: modelContext)
            .sorted(by: { $0.date < $1.date })
        let phases = DataHelpers.phases(for: plan, in: modelContext)
        var phasesById: [UUID: PlanPhase] = [:]
        for phase in phases {
            phasesById[phase.id] = phase
        }

        var points: [PlanMetricPoint] = []
        var currentPhaseKey: String?
        var expectedWorkoutIds: Set<UUID> = []
        var cycleSessionsByWorkout: [UUID: WorkoutSession] = [:]

        func workoutIdsForPhaseKey(_ phaseKey: String?) -> Set<UUID> {
            if let phaseKey, let phaseId = UUID(uuidString: phaseKey),
               let phase = phasesById[phaseId] {
                let workouts = DataHelpers.workouts(for: plan, in: modelContext, phase: phase)
                return Set(workouts.map(\.id))
            }
            let workouts = DataHelpers.workouts(for: plan, in: modelContext, phase: nil)
            return Set(workouts.map(\.id))
        }

        func closeCycleIfComplete() {
            guard !expectedWorkoutIds.isEmpty,
                  cycleSessionsByWorkout.count == expectedWorkoutIds.count else { return }

            let cycleSessions = expectedWorkoutIds.compactMap { cycleSessionsByWorkout[$0] }
            let allLogsBySession = Dictionary(uniqueKeysWithValues: cycleSessions.map { ($0.id, DataHelpers.logs(for: $0, in: modelContext)) })
            let repLogsBySession = allLogsBySession.mapValues { $0.filter { $0.eligibleForLiftingVolume } }
            guard repLogsBySession.values.contains(where: { !$0.isEmpty }) else {
                cycleSessionsByWorkout.removeAll()
                return
            }
            let strengthScore = cycleSessions.reduce(0.0) { total, session in
                let logs = repLogsBySession[session.id] ?? []
                return total + logs.reduce(0.0) { partial, log in
                    partial + (log.eligibleForDetailedStrength ? log.estimatedOneRepMax : 0)
                }
            }
            let volume = cycleSessions.reduce(0.0) { total, session in
                let logs = repLogsBySession[session.id] ?? []
                return total + logs.reduce(0.0) { partial, log in
                    partial + log.liftingVolume
                }
            }
            let cycleDate = cycleSessions.map(\.date).max() ?? Date()
            var composition: [String] = []
            var contributions: [String: Double] = [:]
            var reliable = true
            for session in cycleSessions {
                let logs = repLogsBySession[session.id] ?? []
                if allLogsBySession[session.id]?.isEmpty == true { reliable = false }
                for log in logs {
                    composition.append("\(session.phaseId?.uuidString ?? "none")|\(session.workoutTemplateId)|\(log.normalizedExerciseName)|\(log.usesBodyweight)|\(log.bodyweightFactor)|\(log.reps.count)" + log.repAnalyticsMode.historySuffix + (log.includesStrengthEstimate ? "" : "|noEstimate"))
                    contributions[log.exerciseName, default: 0] += log.eligibleForDetailedStrength ? log.estimatedOneRepMax : 0
                    if !validForInsight(log) { reliable = false }
                }
            }
            points.append(PlanMetricPoint(date: cycleDate, volume: volume, strengthScore: strengthScore,
                signature: composition.sorted().joined(separator: ";"), contributions: contributions, reliable: reliable,
                hasStrengthData: repLogsBySession.values.flatMap { $0 }.contains { $0.eligibleForDetailedStrength }
                    && !repLogsBySession.values.flatMap { $0 }.contains {
                        $0.usesIndependentRepSetup && $0.hasSeparateSides && $0.includesStrengthEstimate
                            && $0.hasRecordedSets && !$0.eligibleForDetailedStrength
                    }))
            cycleSessionsByWorkout.removeAll()
        }

        for session in sessions {
            let phaseKey = session.phaseId?.uuidString
            if expectedWorkoutIds.isEmpty {
                currentPhaseKey = phaseKey
                expectedWorkoutIds = workoutIdsForPhaseKey(phaseKey)
            } else if currentPhaseKey != phaseKey {
                // Phase changed: close only if complete, otherwise discard in-progress cycle.
                closeCycleIfComplete()
                cycleSessionsByWorkout.removeAll()
                currentPhaseKey = phaseKey
                expectedWorkoutIds = workoutIdsForPhaseKey(phaseKey)
            }

            guard !expectedWorkoutIds.isEmpty else { continue }
            guard expectedWorkoutIds.contains(session.workoutTemplateId) else { continue }

            // If a workout repeats before the cycle completes, use the latest session.
            cycleSessionsByWorkout[session.workoutTemplateId] = session

            closeCycleIfComplete()
        }

        return points.sorted(by: { $0.date < $1.date })
    }

}
