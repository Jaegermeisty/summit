# Workout reference match — 2026-09-20

The user's new workout screenshot supersedes the open worksheet composition in document 20. Match its mountain-backed progress area, peach Finish action, rounded cream exercise panels, green History action, inset rep table, shared-weight captions and Add Set action. Omit the supplied tip and all motivational heading copy, including “One set at a time” and “Progress builds here”.

The workout-specific `SessionMountain` asset (supplied as `img mountain 2.png`) is rendered proportionally with soft masks behind the progress area. It disappears while editing and at accessibility text sizes to preserve working space. Exercise 1 initially expands; later exercise headers expand on tap. Session data is preserved while collapsing. Bodyweight and external weight remain separate. Per-set weight captions are read-only mirrors of the exercise-wide load, not independent per-set weights.

History shows the existing previous-completed-workout match with a link to the existing History screen. Existing Pro gates remain there; no additional premium records are exposed. Add Set appends a blank rep slot only to the current session log and saves it, without altering the workout template. Save failure restores the prior rep array and displays an error. Progress uses the actual updated set count.

Timing, duration review, unit conversion and existing rep-save behavior remain intact. No persisted schema changes in this pass.

Home continues to use its original `HomeMountain` illustration. The session artwork preserves its proportions and fades at the header viewport edges; no bitmap editing or data migration is required.

## Verification — September 21

- App and isolated fixture preview builds succeeded for iOS Simulator.
- Checked the new illustration and edge fades in the simulator; Home retains its original asset.
- Verified History presents previous performance, Add Set changes 15 total slots to 16 with a blank fourth set, and collapsed Pull-up expands with separate bodyweight/external-weight fields.
- Preview uses an in-memory fixture store, without touching user workout data.
- Screenshot: `previews/workout-reference-match.png`.
