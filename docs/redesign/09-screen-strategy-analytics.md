# Analytics strategy

## Product promise
Make recorded training progress understandable. Premium analytics should explain the user’s own history, with precise labels and useful inspection, rather than invent readiness or training advice. Retain Swift Charts and existing data semantics for the first release.

## Hierarchy
1. Exercise selector with existing pins, followed by one dominant estimated 1RM value and its observation date.
2. Large exercise chart, visible axes, clear selected-point detail, and concise metric explanation.
3. Optional comparison sentence using the same series: “Estimated 1RM: X kg, Y kg above the first observation in this view.” Show endpoints/dates; do not imply causation.
4. Plan selector and phase/cycle context.
5. Plan strength score and volume as quieter supporting plots, with an explanation of full cycles.

Avoid a wall of identical summary cards. Use open metric headings and expansive plots; one highlighted value above the exercise chart can do more than four tiles. Keep existing exercise and plan selectors available within current free-tier behavior; charts and new derived premium summaries must follow entitlement rules.

## Metric truth table
| Metric | Actual current calculation | Display contract |
|---|---|---|
| Exercise estimated 1RM | One point per completed ExerciseLog; best rep count using effectiveLoad × (1 + reps/30); zero-positive-rep fallback is effectiveLoad | Label “Estimated”, date and units; not tested maximum strength |
| Bodyweight effective load | max(0, bodyweightKg + external weight) × max(0, factor) | Explain factor; preserve code formula despite different README prose |
| Plan strength score | Sum of log estimated 1RMs across a completed plan/phase cycle | Sum/index-like score, not a liftable weight; current representation uses weight-unit conversion |
| Plan volume | Sum of effectiveLoad × total reps across the cycle | Label kg·reps or lb·reps so it is not confused with lifted weight |
| Full cycle | Current expected workout IDs all represented; repeated workouts replace earlier entries before cycle closes | Incomplete cycle contributes no point; explain absent data |

Current exercise explanatory copy says “on that day”, but reloadExerciseSeries does not aggregate by day. Keep individual observations and correct descriptive copy; any daily aggregation is a separate behavior decision. Phase changes discard partial cycle accumulation; cycle dates use the latest session date in the cycle. Current template membership can change recalculated historical cycles. Never suggest the score is comparable across arbitrary plan compositions.

## Charts and storytelling
Use the darker orange link role for the primary exercise series, evergreen for plan strength, and slate-blue for volume. Provide text labels and point selection so color is never the only distinction. Use subtle grid lines, restrained strokes, no area gradients that exaggerate scale, and no smoothing that invents intermediate results. Show units and axis ranges; nonzero line-chart domains must be clear. A one-point series gets a visible dot and value, not a fake trend.

Inspection reveals date, selected value, and useful source context without covering the entire plot. Provide a readable list/summary alternative for VoiceOver. If range controls are added later, define calendar boundaries and filter the existing series without changing its metric algorithm. Cache only derived display data with reliable invalidation after log edits; do not add persisted analytics models for styling.

## State design
- No completed logs: explain that completed sessions generate progress.
- One observation: “One recorded observation”; no percentage trend.
- No full cycle: explain that all workouts in the applicable cycle must be represented, rather than showing zero strength.
- Zero baseline: show absolute change only; suppress undefined percentage.
- Long gap or sparse data: use actual dates, no filled-in performance.
- Archived plan: preserve existing plan-selector exclusion. Global exercise aggregation is a separate path; do not assume archive removes exercise history.
- Locked: one clear explanation and purchase route; no fabricated personal chart data beneath a blur.

## Verification
Freeze exerciseSeries and planSeries outputs for representative fixtures before restyling. Compare dates, point counts, values, and units afterward. Include same-day logs, bodyweight/external load, zero reps, repeat workouts, partial cycles, phase transitions, template deletion/reordering, renamed definitions, archive/restore, and historical edits. Formula corrections must ship separately with explicit explanation and tests. Polished charts cannot compensate for silently changed numbers.

## September 21 implementation update

The new reference and explicit overview request supersede the original detail-first hierarchy above. See [Analytics overview and rules](22-analytics-insights.md) for the implemented composition, insight thresholds, preserved cycle calculations, range semantics, and verification. Exercise and Plan exploration remain below the new overview; no schema migration.
