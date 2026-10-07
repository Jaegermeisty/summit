# Completion and History duration editing

Implemented 2026-09-19.

End Workout opens a duration review with **Edit time** and **Finish workout**. The elapsed end timestamp is captured when opening the review, so time spent deciding does not inflate duration. Cancel or swipe-dismiss leaves the session unfinished and makes no duration changes. Reopening captures a new end timestamp.

Edit time accepts hours and minutes (at least one minute; minutes 0–59). Finish saves completion and any correction together. Save failures restore the previous completion state and duration, keep the review open and show an error. Accepting an unedited duration retains its original second precision.

Completed sessions reached through History display Duration and an Edit time action. Corrections save without changing the original date, start, completion timestamp or exercise logs. Existing History access gates are unchanged. Legacy sessions with no valid duration can be given one manually.

## Persistence and migration

Adds optional `WorkoutSession.durationOverrideSeconds: Double? = nil`. Existing records fall back to the recorded start/end timestamps. The six-hour timing reset remains supported. Home Total time, comparison calculations and next-workout duration estimates prefer a valid edited duration.

SwiftData infers the additive optional-field migration; there is no backfill or deletion. Before release, verify migration from a backed-up shipped store. The existing DEBUG reset-on-container-failure behavior is unchanged, and UI checks use a temporary in-memory preview.

Provisional timing is now implemented in [the lifecycle follow-up](19-provisional-session-timing.md).

## Verification

Build and all 13 unit tests passed. Simulator checks used disposable in-memory data: a 52-minute session was edited to 1h35m and finished; Home rose from 7h24m to 8h59m. History showed the saved 1h35m and retained the recorded weight/reps. A subsequent History correction saved and displayed 1h20m. Tests cover edited-duration aggregation, legacy timestamp fallback, input validation and persistence of the override alongside unchanged logs/date. [Completion review screenshot](previews/session-duration-review.png).
