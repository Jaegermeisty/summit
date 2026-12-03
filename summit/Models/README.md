# Summit Data Model & App Overview

This folder contains the SwiftData model used by the **Summit** app, plus helper utilities for querying and previews.

## Product Vision (Target Behavior)

Summit is a simple, fast workout tracker built around **plans** and an **active plan**. The intended core flow is:

App Store name: **Summit: Workout Tracker**
In‑app purchase (non‑consumable) Product ID: **com.mathias.summit**

1. Create a workout plan
2. Add workouts (days) to the plan
3. Add exercises to each workout
4. Start a workout session
5. Log sets/reps/weight

The app should make it effortless to train from the **active plan**:
- On launch, the home screen should surface the **next workout** based on the last completed session, with a clear **Start Workout** CTA.
- Users can still manually pick a different workout if they want to skip or change the order.
- Analytics should support **global exercise history** across all plans (e.g., Bench Press progress continues even after switching plans).
- During a workout, show **last performance for this specific workout day** (same exercise template), not global history.
- Plans can optionally be split into **phases (blocks)** with a single active phase used for the next-workout rotation.

## Current Implementation (What Exists Today)

- SwiftData models for plans, phases, workouts, exercises, sessions, logs, and body weight.
- Shared and preview model containers with sample data.
- SeedData utilities exist for dev/screenshot seeding, but auto-seeding is disabled. App starts empty in all builds.
- Canonical exercise catalog with case-insensitive matching and suggestions.
- Auto-fill target weight from last known template/log (when creating exercises).
- Active plan card on Home with "Start Workout".
- Session flow with per-set logging, exercise notes, and last performance per workout/day.
- History list with edit capability (free: last 3 sessions; Pro: last 5 + load more).
- Session completion toast on finish.
- Phases (blocks) for plans, with active phase selection and phase-aware next workout.
- Plan archive + restore (archived plans hidden from Home and Analytics).
- Tab bar navigation (Home + Analytics tabs).
- Analytics screen:
  - Exercise progress (estimated 1RM) over time with chart inspection
  - Exercise pinning in the analytics selector
  - Plan strength score and volume over time (per plan cycle), auto-scaled charts + inspection
  - Free users can browse selectors/tooltips with locked cards; Pro unlocks charts
- Bodyweight support:
  - Mark exercises as bodyweight with an adjustable factor (e.g., push-ups default 0.70)
  - Per-session bodyweight entry with optional external weight
  - Analytics/plan scores use effective load (bodyweight × factor + external)
- StoreKit 2 paywall that gates Analytics + full History (free saves sessions but only shows the latest 3)
- StoreKit config file works locally; sandbox auth on simulator can be flaky (validate on device/TestFlight before release)
- Disable StoreKit configuration (set to None) before archiving or uploading to App Store Connect
- Settings screen with unit toggle (kg/lb), Pro status, support, and privacy links
- Launch screen + app icon configured (use actual assets for release)
- Editing:
  - Rename plan + edit description
  - Rename workout + edit notes
  - Rename phase + edit notes
  - Edit exercises (name, weights, reps, sets, notes)
- Multi-select + reorder:
  - Reorder workouts and exercises via drag in edit mode
  - Multi-select workouts/exercises to move, copy, or delete (enter selection from the `…` menu; selection bar sits above the tab bar)
  - Move workouts between phases
  - Move exercises between workouts
- Clipboard:
  - Copy workouts (with exercises) and paste into plans/phases
  - Copy exercises and paste into workouts
  - Copy all workouts/exercises from the menu

## Planned / In-Scope Next Steps

These are **intended features**, not yet implemented:

- Plan comparison view (later release)
- Exercise search/filter improvements in Analytics
- Long-term migration strategy (SwiftData schema changes)
- Optional iCloud sync (CloudKit) for multi-device access
- App Store release prep / production polish

## MVP Roadmap (Checklist)

Foundation
- [x] Core SwiftData models + relationships
- [x] Shared + preview model containers
- [x] Plan list + create plan UI
- [x] Plan detail + create workout UI
- [x] Add exercise creation UI
- [x] Add exercise editing UI
- [x] Active plan selection (single active plan)
- [x] Home screen next-workout card + "Start Workout" CTA
- [x] Plan phases (blocks) + active phase selection
- [x] Tab bar navigation (Home + Analytics)

Logging
- [x] Start/continue workout session flow
- [x] Per-set logging UI (weight + reps)
- [x] Show last performance for the **same workout/day** (exercise template) to guide weight selection
- [x] Persist session progress during app background/close
- [x] Show exercise notes during active workout sessions
- [x] Gate full history behind Pro (free shows only the latest session)
- [x] History list with edit capability (free last 3 sessions, Pro last 5 + load more)
- [x] Session completed toast
- [x] Delete confirmations for workouts, phases, and exercises (exercise history kept)

Analytics (Pro)
- [x] Exercise history graph (per exercise)
- [x] Global exercise history across all plans (same exercise name aggregates)
- [x] Plan-level progress graph (strength score + volume, per full plan cycle)
- [ ] Plan comparison view

Monetization
- [x] One-time purchase paywall gating history + analytics (StoreKit 2 wired)

## Next Up (Prioritized)

1. App Store assets + release prep (icon, launch screen, screenshots, metadata).
2. Optional iCloud sync (CloudKit) for multi-device access.
3. Plan comparison view (later release).
4. Exercise search/filter improvements in Analytics.
5. Long-term migration strategy (SwiftData schema changes).
6. Final UI polish pass after assets are in (small spacing/color tweaks).

## Model Files

### Core Models
- `WorkoutPlan.swift` -- top-level program container (includes `isActive`, `isArchived`)
- `PlanPhase.swift` -- phase/block within a plan (includes `isActive`, linked via `planId`)
- `Workout.swift` -- workout day within a plan (linked via `planId`, optionally `phaseId`)
- `ExerciseDefinition.swift` -- includes bodyweight settings (`usesBodyweight`, `bodyweightFactor`, `lastBodyweightKg`)
- `Exercise.swift` -- exercise template within a workout (has `workoutId` for queries + `@Relationship` for cascade delete)
- `WorkoutSession.swift` -- workout instance that can be in progress or completed
- `ExerciseLog.swift` -- logged exercise data (external weight + bodyweight fields + reps per set, reps stored as encoded data, has `sessionId` for queries + `@Relationship` for cascade delete)
- `BodyWeightLog.swift` -- body weight tracking over time

### Utilities
- `ModelContainer+Extensions.swift` -- shared + preview SwiftData containers
- `DataHelpers.swift` -- helper queries (active plan, next workout, history)

## Data Model Relationships

```
WorkoutPlan
   +-- (many) PlanPhase     [linked by PlanPhase.planId]
   +-- (many) Workout       [linked by Workout.planId]
                                  +-- Workout.phaseId -> PlanPhase (optional)
                                  +-- (many) Exercise [@Relationship + Exercise.workoutId]
                                        +-- ExerciseDefinition

WorkoutSession --references--> Workout (by template ID)
    +-- (many) ExerciseLog [@Relationship + ExerciseLog.sessionId]
          +-- ExerciseDefinition

BodyWeightLog (independent)
```

**IMPORTANT:** WorkoutPlan, PlanPhase, and Workout are linked by plain UUID fields (NOT `@Relationship`). This is intentional -- see "SwiftData Known Issues" in INSTRUCTIONS.md. Exercise and ExerciseLog have both a plain UUID field (for query predicates) AND a `@Relationship` (for cascade delete).

## Storage

The app currently uses **local SwiftData persistence** via `ModelContainer.shared` (not in-memory). There is no iCloud sync configured yet.

## iCloud Sync Plan (Future)

### Desired Behavior
- If iCloud is enabled, data syncs across devices (iPhone + iPad) automatically.
- If the app is deleted and reinstalled later, data restores from iCloud.
- If iCloud is disabled or the user is signed out, the app falls back to local-only storage.
- iCloud can be toggled in iOS Settings; the app should reflect current sync status.
- In-app Settings should show an **iCloud Sync** row with status (On/Off/Unavailable) and a shortcut to open iOS Settings for the app.

### Implementation Outline
1. **Enable iCloud + CloudKit capability** in the Xcode target, and set a CloudKit container ID.
2. **Update SwiftData configuration** in `ModelContainer+Extensions.swift` to use a CloudKit-backed configuration (private database).
3. **Migration path for existing users**:
   - On first launch after enabling iCloud, open the local container and read all models.
   - Write them into the new iCloud-backed container (one-time copy).
   - Mark migration complete (UserDefaults flag) so it only happens once.
4. **Fallback when iCloud is unavailable**:
   - If `FileManager.default.ubiquityIdentityToken` is `nil`, use local configuration.
   - If iCloud becomes available later, offer a one-time “Enable iCloud Sync” prompt or do a silent migration.
5. **QA**:
   - Test with two devices on same Apple ID.
   - Test uninstall/reinstall restore.
   - Test with iCloud turned off (local-only, no crashes).

### Conflict / Merge Policy (When iCloud is Enabled Later)
- **Case A: Local empty, iCloud has data** → auto-download from iCloud.
- **Case B: Local has data, iCloud empty** → auto-upload local to iCloud.
- **Case C: Local has data, iCloud has data** → show a one-time choice:
  - **Merge (recommended)**: union of both datasets by UUID (keep both).
  - **Replace local with iCloud**: discard local, use iCloud only.
  - **Keep local only**: do nothing; continue local-only and do not upload (iCloud remains untouched).
- **Case D: No Apple ID / iCloud off** → keep local only; app is empty on fresh install until iCloud is enabled.

### Notes
- This is a schema change and needs a stable migration plan to avoid data loss.
- CloudKit adds sync latency; UI should not assume instant updates.

## Notes

- All IDs are UUIDs for future compatibility.
- `WorkoutSession` stores template IDs and names to preserve history if templates change.
- `ExerciseDefinition` provides a canonical, case-insensitive exercise identity (global history across plans).
- `ExerciseLog` references `ExerciseDefinition` for consistent analytics across plans.
- `normalizedName` is used to match exercises ignoring case and extra whitespace.
- `orderIndex` fields maintain stable ordering for workouts and exercises.
- Archived plans are excluded from Home and Analytics.
- **Never use relationship traversal in `#Predicate`** (e.g., `$0.workout?.id`). Always use plain UUID fields (e.g., `$0.workoutId`). See INSTRUCTIONS.md for details.
- **Avoid `@Query` in views pushed by NavigationLink.** Use `FetchDescriptor` + `.onAppear` instead. See INSTRUCTIONS.md for details.

## Exercise tracking measurements

Each exercise template chooses Reps, Distance, or Time. Session logs snapshot the tracking type and weight basis; later template edits do not reinterpret historical measurements. Legacy optional fields fall back to Reps and total weight without rewriting reps data.

Distance/time external loads are stored as total kilograms. Their per-hand entry divides the total by two for display and multiplies the entered load by two for storage. Rep exercises default to the legacy total-load convention. Optional `repEntryModeRaw = eachSide` stores kilograms for one side and reps per side; one set includes both sides. Its lifting volume sums both sides exactly once, while estimated 1RM uses the best recorded side without doubling. Optional side-set JSON stores unequal reps/load overrides and explicitly skipped sides; pending sides do not complete a pair. Mode and estimate settings are snapshotted in logs and setup drafts, copied with templates, and separated in history/analytics. Legacy nil fields keep the original calculations. Distance arrays contain metres; duration arrays contain whole seconds. Reps retain their existing storage and bodyweight calculations. `setCount`, `recordedSetCount`, and `hasRecordedSets` are the shared source for progress, history totals, draft cleanup, and completion. A positive measurement starts workout timing once; targets and weight alone do not record a set.

Weighted distance analytics default to carry volume: the best single-set total external kg × metres per completed log, with a separate period total across all sets. Weight mode filters exact recorded distances (including non-longest sets); Distance mode filters total load, defaulting to the latest recorded load. Unweighted exercises default to distance. The projection retains per-set measurements; kg·m converts to lb·m by converting only load. Carry volume is not a strength, calorie, or mechanical-work estimate. Time analytics retain longest sets and period totals filtered by total load by default. These sessions contribute to activity and frequency, while lifting volume, estimated 1RM, and plan strength use rep logs only. Copy/paste includes tracking type, weight basis, and measurement targets.

`ExerciseTrackingTests` covers the data and analytics behavior. `ExerciseTrackingUITests` runs under the Summit Screenshots scheme against a separate in-memory fixture. `scripts/verify_store_upgrade.py --baseline <shipped-commit>` verifies synthetic legacy-store migration and reopening without accessing a user's database.

## Live exercise changes

`ExerciseSetupDraft` is shared planned setup, with no result measurements. Sessions persist original and current `SessionWorkoutDraft` snapshots. Each active log has a stable entry identifier; replacing a recorded log retains it for history and creates a blank active log in the same draft slot. Planned-set totals include only recorded earlier sets plus active planned sets.

`SessionWorkoutEditor` saves each draft/log mutation together and restores the previous state after a failed save. Customized empty sessions survive cleanup and resume. Finishing can keep changes in the session or promote final choices and planned set counts, after checking that the saved workout still matches the original snapshot. Actual results never become targets. Template-local bodyweight overrides avoid altering other workouts; absent overrides use legacy definition values.

`SessionWorkoutEditorTests` verifies replacements, historical suggestions, resume/reopen, rollback, promotion conflicts, target preservation, and analytics attribution. `SessionWorkoutEditingUITests` exercises the production views using the isolated screenshots bundle.

Set removal in the session logger keeps at least one active set, confirms removal of recorded work, and offers an eight-second Undo. Removal and restoration shift optional side-set indices alongside the selected measurement array and update the session draft in the same save. Failed saves restore the exact prior arrays and draft. Finish summaries compare final planned counts with the original snapshot; blank fields alone never reduce targets. Historical editing never promotes counts into a saved workout.

Each-side rep logging applies to the working arm or leg. Enter the load moved by that side. A Bulgarian split squat holding two 10 kg dumbbells uses 20 kg for each working leg; 10 reps per leg are one displayed set and 400 kg·reps of external-load volume. This does not infer a bodyweight factor.


### Independent weight and rep entry

New rep setups store `repCalculationVersion = 2`. Weight basis (total or one of two dumbbells) is independent from rep mode (together or left/right). Stored kilograms always describe the combined external load moved in one repetition. Per-dumbbell display divides by two; toggling the entry basis preserves that canonical load. Bodyweight and measured distance/time conventions remain unchanged.

Together: 2 × 18 kg × 8 reps = 288 kg·reps, estimated 1RM 45.6 kg. Per side: that same pair of dumbbells × L 8 / R 5 = 468 kg·reps; a unified strength estimate averages the two side estimates in each fully performed pair, then the best pair. Never add left/right reps for 1RM or take sides from different sets. Missing/skipped sides contribute actual volume but no complete-pair strength estimate. A cycle containing incomplete new side strength data is not shown as a complete plan-strength observation.

Optional version fields preserve existing stores and Codable drafts. Historical nil-version each-side logs keep their original weight meaning, best-side estimates and history key; new per-side observations use a separate history/analytics key. Together total/per-dumbbell entries share keys, calculations and plan signatures. Copy, paste, suggestions, session snapshots and rollback carry the version. Existing earlier each-side setups show a review note when edited; equipment is never guessed from an exercise name. Confirming the setup opts future logs into version 2; completed and resumed historical entries are not rewritten.

`IndependentRepSetupTests` covers basis equivalence, per-side volume/strength, incomplete pairs, stored legacy meaning, Codable fallback, persistence, suggestions and plan consistency. `IndependentRepSetupUITests` uses only the separate in-memory Screenshots configuration.
