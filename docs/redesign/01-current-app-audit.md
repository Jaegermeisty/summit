# Current app audit

## Evidence and limitations
This is a source-based UI/UX audit, dated 2026-09-15. The initial audit did not include simulator sessions, production screenshots, user interviews, or an App Store binary comparison. Subsequent Home simulator checks are recorded in document 14; they do not validate the entire original UI or shipped binary. Visual consequences below are design assessments from code plus the user’s report, not measured usability defects.

## Architecture map
| Area | Current implementation | Implication |
|---|---|---|
| Entry | `summit/summitApp.swift` injects shared ModelContainer, ClipboardStore, PurchaseManager | Preserve environment ownership |
| Navigation | `MainTabView.swift`: Home and Analytics; Home owns its NavigationStack | Keep two tabs in first release |
| Home | `ContentView.swift`, including ActivePlanCardView and PlanRowView | Start redesign here; separate next action from plan inventory |
| Plans | WorkoutPlanDetailView, PhaseDetailView, WorkoutDetailView plus create/edit sheets | Keep optional phases and existing management operations |
| Logging | WorkoutSessionView and ExerciseLogRowView | Shared live/history editor; changes affect both |
| History | HistoryView sheet with completed sessions and purchase gating | Retain entry point and pagination behavior |
| Analytics | AnalyticsView, Swift Charts, DataHelpers | Presentation and calculations are colocated; protect outputs |
| Foundation | Theme/Colors.swift; Avenir Next styling in views | Introduce roles incrementally, avoid global blind replacement |
| Storage | Eight registered SwiftData entities; local persistent configuration | Visual redesign requires no schema migration |

## What works
- A clear active-plan model, workout rotation, manual selection, and optional training phases.
- Session reuse for a workout through DataHelpers.startSession, immediate edits, and finish confirmation.
- Session template/plan/phase names are stored for historical context.
- Canonical exercise definitions support global progress across plans.
- Custom notes, reordering, multiselect move/copy/delete, clipboard paste, and archive/restore serve real workflows.
- Chart inspection, exercise pinning, bodyweight load support, unit conversion, and StoreKit purchase restoration already exist.

## Screen findings
| Screen | Observed source pattern | Design weakness / recommendation |
|---|---|---|
| Home | Active plan title, description, count chips, nested Next Up panel, gradient CTA | Plan metadata competes with next action; make workout title and Start the focal point |
| Plan inventory | Rounded charcoal rows, orange side markers, status capsules | Every row has similar emphasis; use typography and separators, reserving fill for active context |
| Live workout | Exercise cards, chips, bodyweight/weight fields, rep fields, top control bar | Decorative layers consume working space; align inputs and previous performance |
| History | Repeated session cards; prominent free-tier upsell | Weak chronological rhythm; group lightweight rows by date and use one restrained upgrade area |
| Analytics | Multiple chart containers, gradient background, repeated section decoration | Charts compete equally; prioritize exercise progress, then plan context |
| Utility | Local styling in settings and create/edit/paywall views | Recoloring root screens alone would leave a fragmented experience |

## Repetition, theme, and hierarchy
Colors.swift defines #1C1C1E, #2C2C2E, and #3A3A3C surfaces, white text, and #FF9500 orange. Home and History add still darker hard-coded gradients and blurred orange circles. Home repeats orange borders, gradient section rules, chips, and shadows. These layers suggest importance even when they are merely containers.

The issue is this implementation’s low surface differentiation and repetitive treatment; dark UI itself is not inherently unusable. A warm redesign must also remove redundant borders and nested panels. It must not leave white labels on newly pale backgrounds. Inspect native bar, sheet, keyboard, and system-appearance behavior together.

Fixed custom font sizes and small metadata labels warrant Dynamic Type testing. Hidden list separators throughout the app remove a useful scanning tool; use purposeful subtle dividers where adjacent records need separation. Emotional character currently comes mostly from orange decoration. Move it toward personal workout names, clear language, and occasional illustration.

## Risks and discrepancies to carry forward
- INSTRUCTIONS.md and Models/README.md contain historical claims. Models/README describes effective load as bodyweight × factor + external; actual ExerciseLog uses `(bodyweight + external) × factor` with clamps. Preserve code results until a separate metric decision.
- Logging has one weight per ExerciseLog, not separate weights for each set, despite some prose suggesting per-set weights.
- Exercise names are live definition references, not immutable historical strings. Do not promise name immutability.
- WorkoutSessionView has a destination-level @Query; project notes identify it as a watchlist risk, not a confirmed defect. Do not refactor it speculatively.
- Home also contains child @Query usage. Avoid multiplying queries while adding sections.
- Save failures are often printed rather than surfaced; a successful-looking finish must not hide failure.
- Analytics cycle membership depends on current templates. Editing a plan can change derived historical series without deleting stored logs.

Before implementation, capture representative screens on devices, compare with the shipped release, and time the existing logging task. Treat these as missing evidence, not reasons to rewrite architecture.
