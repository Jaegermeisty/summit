# Open questions and decision register

Defaults below keep design work moving. Resolve implementation blockers before dependent work; these questions do not block this planning package.

| Priority / owner | Question | Recommended default / consequence |
|---|---|---|
| P0 Engineering | Which commit, schema, OS targets, and device families are actually live? | Compare release archive with current edited working tree before upgrade testing |
| P0 Engineering | Can we create representative disposable stores and prevent DEBUG destructive recovery in the harness? | Required before any persistence compatibility test |
| P0 Product + Design | Should the first release be warm-light-only or offer an appearance choice? | Design warm light as primary; do not add settings/storage until choice is settled; verify native dark-system surfaces |
| P0 Product | How should Home expose unfinished sessions outside the selected next workout, including removed/archived templates? | Keep existing workout-scoped reuse; prototype explicit selection, no automatic plan changes |
| P0 Engineering | How does shared completed-session editing handle Finish and completion timestamps today? | Preserve history identity/dates; review before modifying the control bar |
| P1 Design | Does current Avenir Next give sufficient identity when hierarchy is improved? | Retain it with scalable semantic styles; compare a system-type variant only if needed |
| P1 Product | Can Home show latest-session context to everyone? Which new summaries remain Pro? | Mirror existing latest-history access; keep premium trends gated |
| P1 Product + Engineering | Should bodyweight formula/documentation discrepancies be corrected later? | Preserve computed results in visual release; separate decision with fixture expectations |
| P1 Engineering | What behavior is intended for duplicate exercise names and order-based template note matching? | Preserve current matching until a focused behavior change is agreed |
| P1 Product | What should strength score comparisons mean after plan composition changes? | Explain current full-cycle sums; defer historical snapshot model |
| P1 Product | Are PR, streak, rest, recovery illustrations intended for actual features? | Reserve artwork vocabulary; ship no new tracking, scores, or coaching |
| P1 Design | Which Home actions fail discovery today: History, manual workout choice, archive, create? | Test with existing users; retain two tabs for first release |
| P1 Engineering | What save errors and navigation/performance issues occur on real devices? | Reproduce and measure; avoid speculative architecture refactors |
| P2 Product | Are history search, chart date ranges, plan comparison, or cloud sync desired later? | Separate backlog items, not redesign prerequisites |
| P2 Product + Design | Is there existing branded art, localization scope, and a release timeline? | Use original minimal art, flexible text layouts; scope schedule after prototype |

## Evidence to collect
- Screenshots/video of the currently shipped app and checked-out build on representative devices.
- A baseline start/log/finish task and an existing-user review of Home hierarchy.
- Release-store/schema samples, archive configuration, and purchase restoration validation.
- Existing support complaints and crash/performance reports if available; none were assumed in this audit.

## Decision log
Accepted from the user brief: preserve data, plan-based product, light/warm direction, Home as anchor, Markdown planning before code, and original subtle Summit identity. Proposed by this package: unchanged schema, existing navigation and entitlement model, cream/ink/sunlit-orange palette (updated from the user’s concept), worksheet logging, journal History, and explanatory charts. These proposed design choices are ready for prototype review; they are not claims of completed implementation.
