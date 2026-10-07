# Provisional session timing

Implemented 2026-09-20.

An unfinished session has a persisted timing lifecycle:

- **Provisional:** opening time is the tentative baseline. The first positive rep entry confirms that earlier baseline, including time spent doing the first set.
- **Confirmed:** navigation away and later resumption retain the baseline. Clearing a rep after confirmation does not erase the workout's start.
- **Awaiting start:** explicitly leaving the logger with no confirmed or positive logged sets clears the tentative baseline. Reopening sets a fresh baseline and updates the draft's session date to the new opening, keeping weekly/history calendar attribution correct.

Weights, notes, exercises and session identity are preserved. Weight edits alone do not count as a logged set. Existing completed sessions are never changed by this lifecycle.

The view only sends a leave event when it disappears while the app is active and no duration review/completion is underway. Locking the phone and backgrounding do not clear timing. Cancelling a duration review does not clear it either. If the app is terminated without an explicit exit, the persisted baseline remains; the six-hour prompt handles an old ambiguous opening.

## Persistence

Adds nullable `WorkoutSession.timingStatus: String? = nil`. Nil legacy sessions keep their existing baseline when opened; positive logged reps confirm it. An untouched legacy session follows the new exit behavior after opening. The original date is moved only when reopening an explicitly abandoned untouched draft; confirmed sessions and the six-hour timing reset continue preserving their existing dates.

This relies on SwiftData's inferred additive optional-field migration. No backfill or deletion is performed. Verify migration from a backed-up shipped store before release. Development checks use an isolated in-memory preview; the existing DEBUG store-reset fallback is unchanged.

The timing helper rolls back its own timing/date changes if explicit saving fails. First-set confirmation is saved with the existing rep-edit persistence path. The underlying logger's existing save-error handling remains unchanged.

## Verification

Build and all 18 unit tests passed. New tests cover untouched exit/reentry, first-set confirmation preserving opening time, ambiguous legacy/interrupted openings, completed-session exclusion, and persisted recovery with preserved draft weight/notes. Simulator: an untouched sample reported 52 minutes, then after Back and reentry reported less than 1 minute with its 100 kg weight unchanged. Temporary preview data only.
