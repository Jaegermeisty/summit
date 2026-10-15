import Foundation

/// A workout begins when its first positive set is recorded.
enum SessionTimingLifecycle {
    static func recordFirstRep(in session: WorkoutSession, now: Date = .now) {
        recordFirstSet(in: session, now: now)
    }

    static func recordFirstSet(in session: WorkoutSession, now: Date = .now) {
        guard !session.isCompleted, session.timingStatus != "confirmed" else { return }

        // Newly opened sessions, including drafts made by an older app version,
        // use the first recorded set as both their workout day and timer start.
        if session.timingStatus == "awaitingFirstRep"
            || session.timingStatus == "awaitingStart"
            || session.timingStatus == "provisional" {
            session.date = now
            session.timingStartedAt = now
        }
        // A nil status belongs to a legacy session with a historical date.
        session.timingStatus = "confirmed"
    }
}
