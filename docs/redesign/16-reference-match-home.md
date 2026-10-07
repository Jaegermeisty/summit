# Home: reference-matching implementation

Updated 2026-09-16. This is the current Home specification and supersedes the more interpretive layouts in documents 14–15. The user's latest request explicitly makes the supplied screenshot the layout target.

## Delivered composition

1. Orange italic Summit wordmark, circular Analytics and Settings shortcuts.
2. Time-aware greeting and editable first name, motivational quote, supplied mountain PNG at its original aspect ratio, soft edge masks and handwritten alpine signature.
3. Raised cream Active Plan surface with peach dumbbell medallion, description and Change action.
4. Next Workout surface with large title, real exercise count, duration estimate or planned set count, faint dumbbell artwork and orange-gradient Start/Continue action.
5. Seven daily completion rings with an optional personal weekly target.
6. Recent Progress: completed workouts, recorded elapsed time and top external lift, with valid prior-period comparisons and an Analytics shortcut.
7. Encouragement surface and four compact tabs: Home, Workouts, Analytics, History. Plan management moves to Workouts; existing plan, archive, deletion and workout actions remain available.

## Visual rules

- Canvas #FAF4EB with a warm directional wash; surfaces #FFFCF7; ink #1D201D; secondary text #62645D; Summit orange #FF7417; peach #FBE8D2.
- Soft 22-point card corners, fine white edge, restrained warm shadow (9% opacity, 18-point blur, 8-point vertical offset).
- Helvetica Neue typography, bold workout and name hierarchy, italic wordmark. Script is decorative only.
- Full-width white-label orange gradient CTA, 21-point corners, at least 54-point height.
- Compact flat cream navigation with orange selected icon/label; no large floating capsules.
- Layout scrolls on smaller screens; accessibility text reflows metrics vertically and removes decorative hero art. Never shrink all content to force the complete reference onto a shorter device.

## Data, calculations and migration

No persisted SwiftData entities, relationships, IDs, schema, store configuration or session-start logic changed. No migration is required. Two additive UserDefaults keys, `homeDisplayName` (empty) and `homeWeeklyGoal` (0/unset), control optional personalization. Existing users see Welcome and can set their own goal. Neither preference changes workout rotation.

Recent Progress is a read-only summary of sessions started in the trailing 30 calendar days, compared with the preceding 30 days. Only completed sessions are counted. Top lift is the maximum finite positive external weight on a log with positive reps; it is not an estimated 1RM or combined bodyweight load. Stored kg values respect the selected display unit.

Total time sums valid start-to-finish timestamps. It includes rests and background time and is not active exercise duration. Missing, zero, reversed or future completion timestamps are excluded. The explanation available from the Recent Progress heading reports timestamp coverage; a time trend appears only with complete coverage in both periods. Missing baselines produce no trend, not an invented percentage.

Next Workout duration is the median of usable elapsed durations among the latest five completed sessions of that workout (1 minute–6 hours). When unavailable, show the actual planned set count instead. The estimate does not modify records.

The requested Home summary is visible without a purchase. Existing detailed Analytics and historical-session Pro gates remain intact. This is an explicit addition to the older product rule that all statistics were paid; it does not unlock existing paid graphs or older history.

## Verification

Production sources build successfully. Five unit tests pass: four cover new summary boundaries, invalid/missing data and trend coverage; the existing completed-session weight-seeding regression also passes. Visual review uses a disposable simulator and a temporary in-memory preview copy, never the user's workout store. Screenshots contain illustrative sample records and profile preferences, not the user's training data.

Remaining fidelity differences are the supplied standalone illustration versus the reference's landscape, platform font/icon rendering and responsive layout on different screen sizes. Existing detail screens retain their current design; this pass focuses on Home and navigation.

Simulator checks completed: profile name and goal updates; Change → Workouts; History and Analytics access gates; Start → existing logger with seeded prior weight; normal and accessibility text scrolling. Large-text weekday labels switch to initials with full spoken names. Final production rebuild passed after typography/accessibility refinements.

Previews: [Home](previews/home-reference.png), [progress and encouragement](previews/home-reference-progress.png), [large text](previews/home-reference-large-text.png). The encouragement panel requires a short scroll on the reviewed iPhone 17 at standard text size.

### Mountain integration refinement

The artwork now receives an explicit 4:3 frame based on the hero width, rather than being compressed by the short hero height. It fills the upper-right composition and extends behind the Active Plan surface. Horizontal and vertical opacity masks fade inside the PNG's visible right and bottom edges; the left fade protects text contrast. The source PNG is unchanged and retains its proportions. Simulator build and visual review passed. [Updated mountain composition](previews/home-mountain-blend.png).
