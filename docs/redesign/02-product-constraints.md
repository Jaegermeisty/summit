# Product constraints

## Flows that must remain intact
| Flow | Contract to preserve |
|---|---|
| First use | Empty app → create personal plan → add workout → add exercises → start; no seeded library |
| Train | Active plan/phase → next workout or manual choice → create/resume same session → edit → finish |
| Return mid-workout | Saved weight/bodyweight/reps remain available after backgrounding and relaunch |
| Organize | Create/edit names and notes; reorder; multiselect move/copy/delete; clipboard paste |
| Plan lifecycle | Activate one plan, select phase, archive, restore, restore and activate |
| Review | Open History from Home, open completed record, edit it, preserve older saved sessions |
| Progress | Global exercise selection/pins; plan selection; inspect estimated 1RM, strength, volume |
| Utility | kg/lb preference; Pro status; purchase/restore; support/privacy links |

Do not create a workout session just by displaying a Home hero. Continue must resolve an existing saved session. Existing startSession reuse is scoped to the workout template; a global resume affordance is a proposed presentation enhancement requiring clear rules for multiple unfinished sessions.

## Model boundaries
Plans, phases, and workouts use UUID links; child exercise and log records combine scalar IDs with relationships. Retain all IDs, orderIndex values, canonical names, notes, archive/active flags, dates, completion state, load values, and repsData. A design component receives existing data rather than owning a second copy of persisted state.

Weights are stored in kilograms and converted at input/display boundaries by WeightUnit. One weight belongs to each logged exercise; only reps vary per set. No UI may suggest independent per-set weight editing unless that feature receives a separate approved data design.

## Compatibility
The working project sets iOS deployment target 26.0 and device family `1,2,7`. Confirm the release configuration and actual supported destinations before implementation; do not change target settings as part of styling. Design for compact phones and wider layouts without presuming phone-only distribution.

Keep existing app identity, bundle configuration, StoreKit product `com.mathias.summit`, and restoration behavior. Do not reset settings when onboarding existing users into the new appearance. Offline logging remains fundamental. Cloud sync and backup restore are not established shipped features.

## Entitlement boundary
Free users retain unlimited recorded data but History exposes the latest completed session; Pro starts with five and loads five more. Analytics selectors/inspection affordances have existing free/locked behavior, with charts gated. Preserve actual entitlement checks, not merely screenshots of locked states. Home must not expose new premium trends to free users accidentally. Do not delete older records on entitlement changes.

## Technical constraints
Follow INSTRUCTIONS.md’s scalar-ID predicates and conservative detail-view fetch patterns. Keep navigation and environment injection stable. Reuse existing view names, models, helpers, and Swift Charts. Add a few shared styles in Theme and reusable view components only when justified; no wholesale architecture or view-model layer is required.

Global UITableView appearance disables separators and backgrounds. New journal rows need an intentional divider strategy that works with this override. Audit hard-coded colors, material fills, tint, and native presentation across screens. Keep interactive controls independent of decorative art and chart animations.

## Scope conflict resolution
The brief replaces the old dark-only design rule. Its illustration request can include conceptual rest, recovery, and streak assets, but does not authorize new coaching, readiness scoring, or gamification. Define those assets as reserved until actual product use is agreed.
