# Home screen strategy

## Role and anchor decision
Home should answer “What am I training next?” before “How many plans do I own?” Retain ContentView, its navigation stack, History sheet, Settings access, and create-plan route. Redesign ActivePlanCardView as the next-workout focal area, using existing plan/phase rotation behavior.

## Proposed hierarchy
1. Compact Summit heading and current date; explicit accessible History and Settings actions.
2. Compact active-plan panel followed by a next-workout hero: large workout name, exercise count, primary Start Workout. When the selected workout has an unfinished session, use Continue Workout.
3. Text actions: Choose workout and View plan. These must not depend solely on a context menu.
4. Latest session: one lightweight journal row linking into the existing review flow, subject to current entitlement access.
5. Other plans: compact named rows; create action remains easy to find. Archived plans retain a clearly labeled visible section with explicit restore menus in the first implementation; collapsing is deferred.

Do not add a dashboard of workout counts, streaks, PRs, and premium mini-charts. The concept now anchors a compact active-plan panel above the larger next-workout panel. Keep this context panel subordinate through smaller type and tighter padding.

## Layout sketch
```text
Summit                         History  Settings
Tuesday, 15 September

PUSH PULL LEGS · PHASE 1
Push Day
5 exercises
[              Start Workout               ]
Choose workout                         View plan
                  small original alpine landscape in the introductory header

Last session                                History →
Mon 14     Pull Day
           Push Pull Legs

Your plans                                      + Add
Full body                                      →
Travel                                         →
Archived plans (2)                              ▾
```
This is a content hierarchy, not a fixed-height specification. At large text sizes, metadata and actions wrap; the illustration disappears before functional content is compressed.

## State contract
| State | What Home shows | Action |
|---|---|---|
| No plans | One original route-start illustration and concise setup text | Create plan |
| Plans but none active | List of available plans with explicit activation affordance | Choose active plan |
| Active plan with no eligible workouts | Plan name and explanation of missing workout/active-phase content | Add workout or open active phase |
| Workout with no exercises | Honest empty-workout context | Open workout to add exercises; do not imply readiness |
| Ready | Next eligible workout and plan/phase context | Start through existing helper |
| Unfinished selected workout | Same workout with Continue label | Resume same session ID |
| Other unfinished workouts | Proposed compact resume row with saved workout name | Choose intentionally; do not auto-switch active plan |
| Multiple unfinished sessions | Proposed list sorted by recency | User chooses; no deletion or auto-completion |
| Only archived plans | Archived collection and restore explanation | Restore or create |
| Long names / many plans | Wrapping hero, lazy list, scrollable inventory | Preserve full names in detail |

Cross-workout resume discovery is proposed, not already implemented. Resolve eligibility for removed/archived templates before building it. Preserve existing start behavior until that rule is settled.

## Active plan and plan overview
WorkoutPlanDetailView becomes an editorial outline: plan title/description, active status, optional phase selector/list, ordered workout rows, and a consistent overflow menu. PhaseDetailView shows its notes, active state, and workouts without repeating the Home hero. WorkoutDetailView shows ordered exercises with targets and notes. Keep reorder and multiselect toolbars reachable; never place illustration behind selection controls. Copy/paste, move between phases, archive, delete confirmations, and restore stay intact.

## Emotional intent and acceptance
The page should feel ready and welcoming without demanding attendance. Personal plan names carry more personality than generic motivational copy. On a compact phone at default text size the main CTA should be visible without scrolling in the normal ready state. At accessibility sizes allow scrolling rather than truncating instructions. Validate next-workout parity for phased/unphased plans, manual selection, repeat sessions, archived plans, and relaunch.
