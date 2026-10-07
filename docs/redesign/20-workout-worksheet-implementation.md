# Workout logging: warm training worksheet

Implemented 2026-09-20, following 04 Design principles, 07 Live workout strategy, 10 Design system and the newer Home reference-match palette (16).

## Composition and rationale

Home is an illustrated overview; logging is a working page. Both share cream, ink, orange and typography, but not identical cards.

- A stable raised control strip carries a small route symbol, session context, textual set progress and Finish. It remains visible during scrolling.
- Exercise numbers with short orange rules establish order. Large exercise titles sit directly on the canvas, outside panels.
- Target ranges, an inset note rule and plain Last time lines each have a different role. There are no repeated metadata pills.
- A peach weight-entry band makes the exercise-wide load distinct from individual set reps. Bodyweight and external weight remain separate.
- Set tables are warm-white raised paper surfaces with fine internal rules. Recorded reps have evergreen checks/tint; blank fields remain visibly editable. Checks are derived from positive reps, never independent completion toggles.
- Focus uses a darker orange border. Every numeric field has a 44-point minimum height and an exercise/set/unit accessibility label. A keyboard Done action releases focus; bottom navigation is hidden during session input to protect editing space.
- Navigation stays cream across tabs so a completed session opened from History does not acquire a dark navigation strip. Other screen bodies retain their current styling pending their own passes.
- Weight fields stack at accessibility sizes; rows have a 680-point readable maximum width. Progress animation respects Reduce Motion. Decorative landscape artwork is kept on Home.

## Preserved behavior

No model or migration change in this visual pass. Existing per-exercise kg storage, selected-unit conversion, numeric bindings, rep persistence, provisional timing, six-hour review, completion duration review and History correction remain in place. Original matching rules for Last time and order-index template notes are unchanged. Existing stored log notes are now also visible when distinct from template notes.

The display uses Home's latest cream/ink/peach palette plus evergreen #38624D, recorded tint #E8EFE6 and input boundary #80796D. Depth comes from surface contrast and restrained warm shadows on the control strip/set tables. Exercise headings and supporting text remain on open canvas.

## Scope and review

This implements the shared live/completed WorkoutSessionView, not the plan editor, workout template editor, History list or Analytics redesigns. The existing immediate-save failure behavior of individual log edits still prints errors; a full save-failure recovery pass is separate. No claim is made that the full release acceptance matrix in document 07 has been completed.

## Verified in this pass

Production build and all 18 existing regression tests passed before the final accessibility-only header adjustment; the final preview build also passed. Simulator review checked blank and recorded rep states, immediate progress updates, focused-field contrast, keyboard Done, tab-bar hiding and floating-toolbar clearance. Accessibility-extra-large text uses a compact header and stacked load fields, with scrollable set rows. Separate bodyweight/external-weight fields were reviewed with sample data. Final screenshots use an isolated in-memory fixture, not user records. Full locale/VoiceOver traversal, smallest-device timing comparisons and the remaining release matrix still need device QA.

Final review also verified a recorded set remains saved after navigating Back and reopening the session. The accessibility header now omits the decorative sentence to preserve working space. [Normal preview](previews/workout-worksheet.png) · [Large text](previews/workout-worksheet-large-text.png).
