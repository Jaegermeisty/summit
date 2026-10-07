# Analytics overview and detailed exploration

## September 21 reference

The supplied Analytics image is the composition target: warm canvas; compact orange period control; dominant insight with a real trend chart; smaller supporting insights; a compact four-metric snapshot; Exercise/Plan exploration beneath. Use Summit's existing Helvetica Neue typography. Chart lines and restrained area fills provide visual identity; no mountain assets, decorative slogans or fabricated example values in production.

## Data audit and preservation

Existing sources: completed WorkoutSession records and ExerciseLog scalar session IDs, normalized ExerciseDefinition names, nonarchived plans, their current workout/phase membership. Existing effective load and Epley estimate properties are unchanged. Detailed exercise charts remain one point per completed exercise log, including the historical zero-rep load fallback. Detailed plan charts preserve the original cycle algorithm exactly: repeated workout replaces its earlier entry before cycle closure, incomplete cycles are omitted, phase changes clear partial cycles, date is the latest session in the cycle. All uses the full existing series except future timestamps. No schema or migration.

AnalyticsDataSource adapts models into value samples and retains the cycle calculation; AnalyticsOverview is a pure deterministic rule engine with injected time/calendar. UI only formats and converts kg to the selected unit. Periods are explicitly rolling 30/90/180/365 calendar days ending now; All uses full history. Detail charts and overview filter consistently. Completed sessions only; future records excluded. Pro controls overview and charts; selectors, pins, metric explanations, purchase and restore remain available.

## Insight thresholds

- **Estimated 1RM trend:** same normalized exercise name and recorded load convention (bodyweight flag/factor); positive finite load and best reps 1–12; no negative rep slots. Daily maximum removes same-day duplicates for insights only. Minimum 6 distinct training days spanning 21 days. Compare median first 3 with median last 3. Minimum absolute change 2%; both increases and decreases can surface. Individual chart points are daily maxima; reported endpoints are medians.
- **Stable range:** last 4 qualifying days spanning at least 14 days; (max − min) / median ≤2%. Label as recorded estimated range, never diagnose a physiological plateau.
- **New estimated highs:** observation exceeds every earlier day by >1%, with at least 3 prior days. Count once per exercise/load convention in the selected period. This is a recorded estimate, not a tested maximum; individual highs can be outliers and are never used alone to declare a strength trend.
- **Volume comparison:** adjacent equal-length windows, ≥3 completed sessions each, recorded history reaches the beginning of the earlier window. Every session must have valid recorded volume (all logs finite nonnegative loads/reps and at least one positive rep). Absolute change ≥5%, positive baseline. Explain that changes may reflect workout mix or frequency. Suppress for All.
- **Frequency change:** same windows and history requirement, ≥3 sessions in each; difference ≥0.3 sessions/week. Divide by full window length, not first-to-last-session span. All snapshot rate uses elapsed full days since earliest recorded session and requires ≥7 days.
- **Plan progression:** last 3 completed cycles in range each increase, ≥2% first-to-last. Require identical signatures of phase, workout IDs, normalized exercise names, recorded load conventions and set counts; all logs must meet insight eligibility. Score remains original sum of estimates.
- **Plan interpretation/drivers:** last 2 adjacent cycles must pass the same composition check. Percentage requires positive baseline. Driver deltas are changes in summed estimated 1RM contributions by exercise name; show up to 3 largest absolute changes >0.05 kg, including declines. They explain the score, not causation. Plan Volume compares the same pair.

## Ranking and omissions

Deterministic ranking: exercise trend min(abs(change),40)+4; comparable plan progression min(change,40)+6; volume min(abs(change)/4,12); estimated-high summary 3; frequency 2; stable range 1. Tie-break by stable identifier. Top candidate leads; up to 3 secondary candidates with distinct kinds. Render fewer if evidence is insufficient. No invented chart when the strongest candidate is a count or period comparison. A qualifying smaller trend can outrank an isolated record.

No scheduled/adherence claims: historical goals and planned workout schedules are not stored. No readiness, physiological claims, or milestones added. Snapshot: session count, sessions/week when valid, recorded valid volume, new estimated-high count. Unrecorded volume is omitted, not shown as zero. Volume uses kg·reps / lb·reps; strength scores are summed estimates, not liftable weights. Current template membership can still change recalculated historical cycles, a pre-existing limitation disclosed in metric explanations.

## Limited states and testing

No eligible insight shows a factual data requirement and retains the explorer. No chart observations suggests a longer period. No full cycles explains required workout coverage. Errors retrieving overview data have Retry. Large text stacks the hero and secondary insights; snapshot becomes one column. Chart point inspection is preserved.

Unit tests cover median robustness/outliers, sparse/same-day data, load-convention isolation, invalid/future values, stable-range thresholds, prior-history PR requirements, period boundaries/volume coverage, snapshot exclusions, comparable plan progression, and preserved repeated-workout/bodyweight cycle formulas. Further simulator verification is recorded below after review.

## Verified result

- Actual app build and isolated preview build succeeded on September 21.
- 13 analytics tests passed (11 rule tests, 2 persisted-model/cycle tests).
- Simulator: 90D → 30D changes overview and exercise points; sparse 30D data suppresses the median trend and uses a supported stable-range observation.
- Plan explorer displays original cycle values, comparable-cycle percentages and signed contribution deltas. Strength/volume explanations open correctly.
- Empty store: no zero-filled snapshot or fabricated graph; both explorers remain reachable.
- Free fixture: overview/charts locked, purchase/restore and selectors remain visible. No purchase was made.
- Accessibility Large: hero switches to vertically stacked text/chart, supporting insights and snapshot stack, period controls remain readable.
- Screenshots: `previews/analytics-overview.png`, `analytics-plan.png`, `analytics-empty.png`, `analytics-locked.png`, `analytics-large-text.png`.

All screenshots use clearly isolated in-memory training fixtures and a temporary Pro preview override. Neither seed records nor the entitlement override are in production source. Existing user stores were not opened or modified during simulator review.

Recommended release QA: real StoreKit purchase/restore, VoiceOver chart inspection, device performance with multi-year large histories, and historical template changes. Full-cycle reconstruction still depends on current workout membership because the existing schema has no versioned plan templates. No planned-workout adherence claims are made.

## Modest density refinement

Reduced overview spacing and padding, headline size from 39 to 34 points, and standard hero chart height from 150 to 128 points. Standard text sizes now explicitly use a side-by-side hero so longer 30-day descriptions cannot trigger an unnecessarily tall vertical layout. Accessibility sizes retain a stacked hero and 170-point chart. Supporting tiles and snapshot spacing are slightly tighter. Verified 30D and 3M layouts in the simulator; snapshot and explorer controls are now visible initially on the review device. Preview build passed. Calculations and detail-chart behavior are unchanged. Screenshot: `previews/analytics-compact-30d.png`.

## Mascot summary header

The Analytics title area now uses a compact capsule period menu instead of the full-width segmented control. The redundant subtitle and decorative statistics icon are removed. The title and period control share one short top row. Beneath it, the mascot begins at the left edge and the recent-form copy sits beside it, allowing the artwork to use the full header width instead of being confined to a half-width card. There is no rectangular mascot surface; a soft circular halo supplies separation from the canvas. Accessibility sizes stack the artwork and copy.

The mascot is a broad summary of the selected period, derived from the existing overview evidence rather than a separate score. Fewer than 0.5 recorded sessions per week (or no sessions) uses `MascotResting`. Active periods without supported positive movement use `MascotWalking`. Any supported positive strength, plan, volume, frequency, or estimated-high evidence uses `MascotRunning`. A positive strength/plan change of at least 5%, two or more improved exercises, or two or more new estimated highs uses `MascotWinning`. Low activity takes precedence so a single isolated result does not imply sustained momentum. Adjacent text states the same status in calm factual language; the mascot is never the only signal.

The high-level mascot summary remains visible for free users, while the underlying insight cards, charts, and detailed evidence remain Pro-only. Changing the period updates both the mascot and all existing analytics views; no stored data or calculation formulas change.

The populated simulator review used the existing development seed data and a temporary Pro override. It rendered the Winning state from 19 completed sessions, 11 new estimated highs and supported positive trends. Both temporary hooks were removed after inspection. The first insight and part of Training Snapshot remain visible on the initial iPhone 17 viewport. Screenshot: `previews/analytics-mascot-header.png`.
