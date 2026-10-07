# Old-session timing review

Implemented 2026-09-19, independently of the remaining screen redesign.

- On opening an unfinished session, or returning to its screen from the background, check its timing baseline.
- Only when older than six hours, show a two-choice alert: **Start timing now** / **Keep original start**.
- Age rounds down: 7h59m → 7 hours; 24h → 1 day; 47h59m → 1 day; 48h → 2 days.
- Wording distinguishes untouched sessions from sessions with positive logged reps. Both choices preserve all sets, weights and notes.
- Resetting explicitly saves the new timing baseline. A failed save restores the old value and offers retry.
- No periodic interruption during logging. After a choice, foreground events on the same screen are suppressed for six hours. A fresh navigation into an old session checks again.
- Completed History sessions never prompt.

## Persistence and migration

`WorkoutSession.timingStartedAt: Date? = nil` is an additive optional SwiftData field. Existing rows resolve a nil value to the original `date`, preserving prior behavior. New sessions also begin with that fallback. Choosing Start timing now sets only this field, not the session ID, original date, completion status or logs. Workout counts/calendar attribution continue to use the original session date; duration calculations and workout duration estimates use the timing baseline.

This change relies on SwiftData's inferred migration for an optional field. There is no custom rewrite, backfill or deletion. Validate an upgrade from a backed-up release store before shipping; the existing DEBUG store-reset-on-failure behavior has not been changed. Development UI checks use a separate in-memory preview.

The full provisional-start lifecycle remains separate follow-up work. Completion and History duration editing are now implemented in [the duration editor follow-up](18-session-duration-editor.md).

## Validation

Build and all 10 unit tests passed, including boundary formatting, completed-session exclusion, corrected duration aggregation and save/reload preservation of the session date, reps, weight and notes. Both popup choices were exercised in the simulator using a temporary in-memory session aged 7.5 hours. [Popup preview](previews/session-timing-review.png).
