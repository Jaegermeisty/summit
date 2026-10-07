# Live workout strategy

## Role
A training worksheet: clear enough to glance at between sets, predictable enough to operate one-handed. Retain WorkoutSessionView and its shared use from History. Visual treatment changes; session identity and save behavior remain fundamental.

## Layout and components
- Compact title with workout name and explicit live/completed context.
- Stable control area with textual progress and Finish workout; keep it visible without covering inputs or keyboard. Prototype the current top placement first.
- Exercise heading and target rep range, followed by template notes when present.
- “Last time” line showing weight and rep sequence from the same workout’s last completed session.
- One clearly labeled weight field per exercise. Bodyweight exercises show Bodyweight and External weight distinctly, with unit labels.
- Aligned set rows: set number, rep input, and a derived recorded indicator. Minimum touch area 44 × 44 pt; avoid tiny floating stepper controls.
- Session notes remain available wherever existing data/flows support them; do not discard stored ExerciseLog.notes because a new visual omits a field.

```text
Bench Press                          6–8 reps
Pause at bottom
Last time: 65 kg · 8, 8, 7 reps
Weight for this exercise       [65       ] kg
Set 1                          [8        ] reps
Set 2                          [8        ] reps
Set 3                          [0        ] reps
```
There is no independent weight per set in the current schema. Label the scope rather than drawing a misleading per-set weight grid. Existing progress counts rep values greater than zero; a checkmark cannot become a separately persisted completion toggle in this redesign.

## Input behavior
Maintain immediate saving of valid committed values. Use appropriate numeric keyboards and an accessible Done action. Preserve decimal weight and locale handling, kg/lb conversion, and editing zero/blank values without accidental overwrites. Focus and scroll position must survive neighboring updates. Never auto-advance focus while the user is still typing. Make the focused field high contrast and distinguish it from read-only previous performance.

Last-time matching currently uses normalized exercise name within the previous session for the same workout, while target notes/ranges are mapped by orderIndex. Duplicate exercise names and reordered templates are known cases to test; do not claim perfect template matching or silently change matching rules during styling.

## Alive, without interruption
Use a subtle evergreen recorded state plus text/icon, a thin progress line, and a short saved confirmation. No animated mountain ascent while entering reps. Reserve a tiny route-complete illustration for successful finish; omit it under Reduce Motion if it creates movement. Do not replay live-workout celebration when a user simply edits history.

## Finish, exit, and failures
Keep confirmation for ending a workout and the ability to edit it later. Exiting before finishing must retain incomplete progress. Only show “Workout saved” after a successful save. A persistence failure should remain on screen with retry and no false completion claim; current code prints errors, so improved failure presentation is a scoped reliability follow-up, not something this package has implemented.

Completed-session editing must keep original session date/identity and not inadvertently overwrite completion timestamps through a reused Finish action. Audit existing behavior before altering the shared control bar. Missing templates must still allow viewing/editing surviving logs through the existing History fallback.

## Acceptance tasks
Run a full workout with notes, bodyweight plus external load, decimal weights, kg/lb changes, blank/zero reps, partial completion, background/relaunch, and finish. Compare taps/time to baseline. Repeat through History on a session whose template was deleted. Verify stored values and session count, not just the on-screen toast. Test keyboard occlusion, VoiceOver labels including exercise/set/unit, large text stacking, and input responsiveness on the smallest supported device.

## Implementation

See [Warm workout worksheet](20-workout-worksheet-implementation.md) for the delivered composition, scope and validation. Completion now uses the duration-review sheet described in document 18.
