//
//  summitTests.swift
//  summitTests
//
//  Created by Mathias Jæger-Pedersen on 14/10/2025.
//

import Testing
import Foundation
import SwiftData
@testable import summit

struct summitTests {

    @MainActor
    @Test func startSessionSeedsWeightFromLastCompletedSession() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let workout = Workout(name: "Push Day")
        let definition = ExerciseDefinition(name: "Bench Press")
        context.insert(workout)
        context.insert(definition)

        let exercise = Exercise(
            definition: definition,
            targetWeight: 60,
            targetRepsMin: 6,
            targetRepsMax: 8,
            numberOfSets: 2
        )
        exercise.workoutId = workout.id

        context.insert(exercise)
        try context.save()

        let firstSession = DataHelpers.startSession(for: workout, in: context)
        let firstLog = try #require(DataHelpers.logs(for: firstSession, in: context).first)
        #expect(firstLog.weight == 60)

        firstLog.weight = 65
        firstLog.reps = [8, 8]
        firstSession.isCompleted = true
        firstSession.completedAt = Date()
        try context.save()

        let nextSession = DataHelpers.startSession(for: workout, in: context)
        let nextLog = try #require(DataHelpers.logs(for: nextSession, in: context).first)
        #expect(nextLog.weight == 65)
    }

    @MainActor
    @Test func restartingTimingPreservesSessionAndLoggedSets() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let workout = Workout(name: "Pull Day")
        let definition = ExerciseDefinition(name: "Row")
        context.insert(workout)
        context.insert(definition)
        let opened = Date().addingTimeInterval(-7 * 3600)
        let session = WorkoutSession(date: opened, workoutTemplateId: workout.id,
                                     workoutTemplateName: workout.name,
                                     workoutPlanId: UUID(), workoutPlanName: "Plan")
        context.insert(session)
        context.insert(ExerciseLog(definition: definition, weight: 60, reps: [8, 0],
                                   notes: "Keep this note", orderIndex: 0, session: session))
        try context.save()
        #expect(session.timingStart == opened)
        let restarted = Date()
        session.timingStartedAt = restarted
        session.durationOverrideSeconds = 3120
        try context.save()

        let reloadedContext = ModelContext(container)
        let saved = try #require(reloadedContext.fetch(FetchDescriptor<WorkoutSession>()).first)
        #expect(saved.date == opened)
        #expect(saved.timingStart == restarted)
        #expect(saved.durationOverrideSeconds == 3120)
        #expect(saved.isCompleted == false)
        let log = try #require(saved.exerciseLogs.first)
        #expect(log.reps == [8, 0])
        #expect(log.weight == 60)
        #expect(log.notes == "Keep this note")
        #expect(DataHelpers.startSession(for: workout, in: context).id == session.id)
    }

    @MainActor
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([
            WorkoutPlan.self,
            Workout.self,
            PlanPhase.self,
            ExerciseDefinition.self,
            Exercise.self,
            WorkoutSession.self,
            ExerciseLog.self,
            BodyWeightLog.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

}
