# Implementation roadmap

## Sequence and release gates
| Phase | Work | Exit gate |
|---|---|---|
| 0 — Baseline and safety | Identify shipped release/schema; capture screens and timed flows; create disposable upgrade fixtures; isolate DEBUG reset hazard | Known baseline and reproducible preservation checks |
| 1 — Home design prototype | Render one warm Home direction with ready, resume, empty, archived, and long-name states; companion logging fragment | Product/design review confirms hierarchy and visual foundation |
| 2 — Foundation + Home | Implement approved roles/components in Theme and ContentView; preserve helpers/navigation | Home usability and rotation/resume parity pass |
| 3 — Plan and utility coherence | Restyle plan/phase/workout outlines, creation/edit sheets, settings, paywall, bars | All management and entitlement paths remain reachable |
| 4 — Logging | Apply aligned worksheet, keyboard/focus treatment, clear save/finish states to shared session editor | Timing, persistence, relaunch, history-edit gates pass |
| 5 — History | Add chronological grouping and lightweight rows; retain gates and pagination | Identical accessible sessions, edit paths, and ordering |
| 6 — Analytics | Improve hierarchy/labels/plots without changing calculation outputs | Fixture series equality, inspection, and entitlement checks |
| 7 — Release polish | Illustration, accessibility, device layouts, native surfaces, performance, App Store assets | Coherent end-to-end build and release-style upgrade pass |

Home is first because it establishes identity. Validate a logging fragment during prototype review so a visually attractive direction also works for dense inputs. Ship a coherent app after the screen phases, not a production build with half-dark sheets. Keep intermediate changes reviewable and small.

## Implementation boundaries
Retain model files and names. Separate visual work from behavior fixes with explicit regression evidence. Do not take over existing working-tree edits to DataHelpers, WorkoutSessionView, project settings, or tests. Coordinate those changes before implementation starts. No dependency upgrades, deployment-target changes, or schema reorganization are required for this plan.

## Test plan
| Layer | Cases | Required evidence |
|---|---|---|
| Data upgrade | Empty, mature history, phased/unphased, archived, missing templates, incomplete logs, bodyweight | Before/after IDs, values, links, reps bytes, defaults |
| Core workflows | Create, reorder, move, copy/paste, delete confirmation, archive/restore, manual selection | Real interaction walkthrough; no missing action |
| Session | Start/resume, same-workout last performance, notes, decimal/zero input, background/kill/relaunch, finish | Stored values and no duplicate session |
| History | Free latest, Pro 5/+5, same-day records, deleted template, edits | Correct records and refresh behavior |
| Analytics | Frozen series fixtures, partial/full cycles, repeated workout, phase transition, units | Equal dates/counts/values; readable labels |
| StoreKit | Existing purchase, restore, pending/failure/offline states, locked surfaces | Device/TestFlight validation with current product ID |
| Accessibility | VoiceOver, large text, Reduce Motion, Increase Contrast, keyboard reachability | Manual device checklist and measured color pairs |
| Performance | Long plan/history/log lists and repeated navigation | Compare baseline responsiveness; investigate regressions |

The inspected unit test covers seeding weight from the previous completed session with an in-memory container. It does not prove disk upgrades, full UI behavior, or migration safety. Extend tests around genuine behavior risks when implementation begins; the original docs-only task did not require a build. The subsequent Home code pass was built and the existing unit test passed; see document 14. Existing UI-test files need coverage review before counting them as evidence.

## Risk ownership
Engineering owns store safety, calculation parity, save/resume behavior, and navigation stability. Design owns hierarchy, input clarity, typography, accessibility specification, and illustrations. Product owns entitlement placement, appearance options, new summary access, and any proposed cross-workout resume behavior. One person may hold multiple roles, but each unresolved decision needs an owner.

Highest risks are DEBUG store recreation during testing, live/history editor reuse, hidden white-on-light styling, accidentally altered metrics, newly multiplied queries, and lost plan-management controls. Pair each with the corresponding gate above. Do not opportunistically fix suspected query issues without a reproduced failure or justified scope.

## Rollout
Use disposable internal fixtures first, then TestFlight users with established histories and both entitlements. Use localized StoreKit display prices; verify release archive configuration does not use the local StoreKit test configuration. Update screenshots/support descriptions to match the actual UI and retain app identity.

Use a phased public rollout and review crash/save/resume/store-open reports before expanding. Pause on any confirmed data loss, unrecoverable open error, or incorrect saved values. Prepare a forward hotfix using the unchanged schema; never recommend uninstall/reinstall as recovery. Do not claim remote UI rollback exists unless it has been implemented. Collect feedback through existing support routes; new analytics instrumentation requires its own decision.

## Current next step
The user supplied the anchor concept and authorized Home implementation. Review the first Home code pass on representative states, then validate a logging section before spreading the foundation. See [Home implementation plan](14-home-implementation-plan.md) for scope and verification status.
