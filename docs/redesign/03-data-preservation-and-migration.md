# Data preservation and migration

Update 2026-10-04: the automatic Debug store reset described in the original audit below has now been removed. Three optional session timing properties have since been added and tested against the last committed schema. See [the current release data audit](23-release-data-audit.md) for results and the remaining shipped-binary upgrade check.

## Default decision: no schema change
All proposed core screen designs can read existing records. Keep the production schema, container configuration, store identity, UUIDs, and encodings unchanged for the visual release. A redesign is not justification for exporting/reimporting user data or recreating model types.

## Persisted inventory
Source of truth for this audit: ModelContainer+Extensions.swift and the individual model files under summit/Models.

| Entity | Stored data to preserve | Links / caveats |
|---|---|---|
| WorkoutPlan | id, name, planDescription, createdAt, isActive, isArchived | Workouts/phases link through scalar IDs; deletion handled manually |
| PlanPhase | id, name, orderIndex, createdAt, isActive, notes, planId | Optional plan ID; do not discard legacy unlinked rows |
| Workout | id, name, notes, orderIndex, planId, phaseId | Exercise relationship cascades on workout deletion |
| ExerciseDefinition | id, name, normalizedName, createdAt, usesBodyweight, bodyweightFactor, lastBodyweightKg | Shared by templates/logs; normalization is identity-sensitive |
| Exercise | id, definition, createdAt, targetWeight, targetRepsMin/Max, numberOfSets, notes, orderIndex, workoutId, workout | Scalar/relationship link consistency matters |
| WorkoutSession | id, date, isCompleted, completedAt, workoutTemplateId/Name, workoutPlanId/Name, phaseId/Name | Snapshot context survives removed templates; cascade owns logs |
| ExerciseLog | id, definition, weight, usesBodyweight, bodyweightKg, bodyweightFactor, repsData, notes, orderIndex, sessionId, session | repsData is optional JSON-encoded integer array; preserve original bytes |
| BodyWeightLog | id, date, weight, notes | Registered independent entity even if not prominent in current UI |

Item.swift exists but Item is not registered in the inspected shared schema. Do not add it, remove historical stores, or assume it was never shipped without release evidence.

Other state: UserDefaults `weightUnit` stores kg/lb; `pinnedExerciseIds` stores Data used by Analytics. Preserve bytes and referenced UUIDs. ClipboardStore holds in-memory templates; it is not a durable user archive. Pro is determined through PurchaseManager/StoreKit, not a new SwiftData entity. Preview data uses an in-memory container and is not production migration input.

## Storage assumptions and hazards
The shared configuration is named `default`, persistent, with no explicit URL passed to ModelConfiguration. The helper constructs Application Support/default.store for its reset path; verify the actual resolved configuration URL on a disposable install before backup tooling relies on it. No explicit VersionedSchema or SchemaMigrationPlan is wired in this container. The repository describes local storage and future iCloud; do not equate that future outline with a tested migration implementation.

**Critical:** On container-open failure, DEBUG calls destroyStore, deleting the store and -shm/-wal sidecars, then recreates it. Release calls fatalError instead. Never run an irreplaceable store through this DEBUG path. Before upgrade testing, use disposable copies and a separate safety change that prevents destructive recovery in the test harness. A release failure is not a data-deletion path, but it still blocks users and must fail the rollout gate.

## What stays unchanged
Palette, type, layout, icons, chart styling, hierarchy, date grouping, and existing-metric summaries need no persisted change. Derive summaries from logs; avoid persisting duplicate counts or decorative progress. Preserve incomplete sessions as incomplete. Keep historical snapshot names and shared definitions as they are. Do not normalize names again or prune orphan records during a visual upgrade.

Actual bodyweight effective load is `max(0, bodyweightKg + weight) * max(0, bodyweightFactor)`; non-bodyweight load is weight. Estimated 1RM uses the best rep count and returns effective load when no positive reps exist. Do not silently change these formulas or the zero-rep behavior while improving labels.

## Potential later changes, explicitly deferred
| Request | Schema implication | Decision |
|---|---|---|
| Remember appearance choice | Optional new defaults key with explicit default | Only if appearance option is approved |
| Independent per-set weights/completion | New persisted set representation and semantic migration | Separate feature; do not infer historical weights or checkmarks |
| Immutable exercise names in history | Snapshot field with provenance limitations | Separate decision; original names may be unrecoverable |
| Historical plan-cycle membership | New snapshot/version approach | Separate analytics project; do not fabricate old membership |
| iCloud | Configuration, compatibility, identity/conflict strategy | Separate project; no one-time flag-only copy strategy |

## Conditional migration procedure
If a later feature genuinely requires schema changes:
1. Identify each supported shipped schema from release commits/archives, not just this checkout. Freeze representative stores and defaults from those versions using synthetic or consented data.
2. Establish explicit versioned schemas and a migration plan only after proving transition from those unversioned stores on disposable copies. Do not assume adding version metadata is automatically safe.
3. Prefer additive optional/defaulted properties; define conversion for every field and relationship. Preserve source UUIDs, units, snapshots, ordering, and unknown legacy data. No delete/reinsert convenience migration.
4. Capture a consistent recoverable store snapshot with the writer closed or a tested database-safe backup method. Copying only a live database file can omit sidecar data. Verify restore before mutation.
5. Validate counts, IDs, values, relationships, reps bytes, defaults, and derived metric baselines. Count equality alone is insufficient. Track anomalous source records without auto-repairing them.
6. Test interrupted/retried upgrades. Mark completion only after successful persistence and verification; never use a defaults flag as proof that records copied successfully.
7. On failure, retain the original store and provide a recoverable error path. Never silently create an empty replacement store. Do not promise downgrade compatibility for a migrated store.

## Safe rollout rules
Require zero unexplained record/value changes in an unchanged-schema upgrade. Exercise create, edit, background, relaunch, resume, finish, history edit, and purchase restore after upgrade. Verify deleted-template history and archived-plan data. Use a release-style build with the same application identity in a controlled test environment. Test failure paths with disposable stores only.

Stage the UI through internal builds, TestFlight, then a phased release. Stop on any data-loss report, duplicate resumed session, inaccessible store, or saved-value regression. With unchanged schema, prepare a forward hotfix restoring prior presentation; do not instruct users to uninstall. A migration-bearing future release needs a separately tested recovery strategy.
