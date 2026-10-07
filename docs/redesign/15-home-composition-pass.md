# Home composition redesign

This pass responds to the user's request for a structural redesign after the lighter card-based layouts remained too generic. It supersedes the earlier Home composition recommendations while retaining the cream/orange palette and supplied mountain asset.

## Structural decisions
- **Landscape-led introduction:** the headline spans the available width above the larger mountain illustration. Supporting copy sits on the quiet left side; the illustration fades into the canvas. No containing card. Artwork hides at accessibility text sizes.
- **Plan as context:** remove the plan card and icon tile. A slim vertical rule, small label, plan name, and phase identify the current program in one compact navigable row.
- **One actionable panel:** Next Workout is the only substantial surface near the top. Its header contains the alternative-workout route; its body combines a large workout title, exercise/target-set metadata, an exercise-name preview, and the Start/Continue action. Planned sets are template targets, not recorded session results.
- **Open weekly rhythm:** seven day markers and a session count show actual completed sessions in the current locale/calendar week. Multiple sessions on one day count individually in the total and accessibility value. There is no target denominator, streak, schedule, coaching, or new persisted state. The read-only aggregate does not unlock older History details or premium charts.
- **Lighter navigation:** remove the surrounding rounded dock and selected pill. Keep a fine top boundary, orange selected label/icon, and a short selection indicator. Existing TabView and navigation stacks remain.

## Data boundaries
Workout rotation, plan/phase selection, session start/reuse, model fields, defaults, purchase entitlements, and storage configuration are unchanged. Weekly activity derives from the existing root session query and refreshes with the clock; no migration is needed. The new HomeWeekActivity view owns no store queries or mutations.

## Validation scope
Use the actual project build plus a temporary in-memory preview for visual and interaction checks. For the populated screenshot only, the existing preview session is dated yesterday so the calendar strip contains a real sample observation. This is a disposable fixture change, not a production data edit.

Check the normal and large-text composition, empty-week honesty, both tab routes, and Start/Continue behavior before delivery. This pass does not redesign logging, History, or Analytics content.

## Completed review
The simulator rendering confirms the full-width headline, larger integrated landscape, unboxed plan context, denser workout panel, and open weekly activity strip. Start opens the existing logger. At accessibility-extra-large sizes, artwork hides, content wraps, and the workout header stacks its Choose action to avoid splitting the word. Weekly days expose full date, recorded count, and today status through accessibility. Source-store migration and entitlement behavior are unchanged; no migration is required.

Remaining release checks: compact phones, iPad composition, long custom names, and a complete VoiceOver walkthrough. Screenshots use explicitly disposable in-memory sample data.

Builds passed for the project and in-memory preview. The metadata line also wraps at accessibility sizes. Final preview: [Home composition](previews/home-composition.png).
