# Concept anchor and Home implementation plan

## Reference and authority
User-provided image: `ChatGPT Image Sep 15, 2026, 01_56_15 PM.png`, supplied 2026-09-15. Reviewed visually alongside the existing redesign package. This is the accepted visual anchor for Summit 2.0, not a final pixel-perfect design. Text in the image is sample content, not an instruction to add features. The user explicitly authorized beginning Home code in this turn.

## Extracted design system
| Concept cue | Summit implementation rule |
|---|---|
| Warm cream canvas | #F7F1E8 base, #FFFBF5 panels; no full-screen pure white |
| Energetic orange | #FFAA4D → #FF781F primary fill; darker #A44512 for small labels and wordmark |
| Strong dark typography | #292C28 headings, #62645D supporting text; retain scalable Avenir Next |
| Soft active-plan container | Compact 24 pt rounded surface; peach 48 pt icon well, plan/phase context, chevron |
| Larger workout container | 30 pt bold workout name, metadata, broad 18 pt radius CTA; no card nested inside card |
| Air between sections | 20 pt horizontal gutters; 16–20 pt panel padding; 16 pt panel separation |
| Circular utility icons | Native toolbar controls and SF Symbols; accessible labels and 44 pt hit regions |
| Welcoming illustrated header | Small original vector mountain/sun/trail vignette, separate from text; hide at accessibility sizes |
| Grounded navigation | Retain two native tabs, warm Home bar, orange selection; History remains a sheet |
| Quiet supporting content | Latest completed session row, then open plan inventory; no dense metric tile dashboard |

Colors are deliberate adaptations, not sampled claims. The mockup’s white-on-bright-orange CTA is adapted to dark warm text for contrast. Its mountain painting is interpreted as simpler code-native art in the first pass. Final illustration fidelity may evolve without changing the layout or data model.

## Deliberate exclusions
- No “John”: no existing first-name/profile field. Use date and a neutral welcome instead.
- No “3 / 4 workouts”: no weekly target model. No streak tracking or inferred training schedule.
- No “~45 min”, total time, top-lift percentage, or generic recent-progress tiles: semantics and entitlement need separate decisions.
- No new Workouts or History tabs, duplicated Analytics toolbar shortcut, handwritten slogan, or copied artwork.
- No new session/model/analytics schema. No migration is needed for this pass; preservation rules in document 03 remain mandatory.

## Practical implementation sequence
1. Add HomeTheme in the existing Theme folder: warm colors, scalable fonts, reusable primary button, and decorative AlpineLandscape.
2. Replace Home’s glow/card treatment with a compact illustrated introduction, active-plan panel, next-workout panel, latest-session row, and open plan rows.
3. Keep the existing navigation destinations, sheets, plan mutations, delete confirmations, archive/restore, and startSession helper. Keep next-workout rotation unchanged.
4. Feed Home’s presentation components from root queries; remove child row queries rather than adding observers for each new piece of metadata.
5. Label the selected next workout Continue when an unfinished session exists for it. Preserve helper reuse; do not choose a different unfinished workout automatically.
6. For a truly empty workout route to Add exercises; if an unfinished session exists, keep Continue reachable even if the template now has no exercises.
7. Add explicit plan action menus while preserving swipe-delete and context actions. Keep create-plan access visible.
8. Compile and inspect Home, then run representative interaction checks on disposable data. Never use a real store in the DEBUG reset path.

## Scope of this first code pass
Files: `summit/ContentView.swift`, `summit/Theme/HomeTheme.swift`, and Home’s native bar styling. Models, DataHelpers, session editor, StoreKit, defaults, and project settings are not changed by this work. Legacy screens remain visually dark until their scheduled passes; this is an incremental development state, not a release-ready cross-app redesign.

Home’s active plan and next workout remain based on the existing phase-aware order. Last session reads the newest completed record and opens the existing History sheet, preserving free/latest access. Active-plan archive/delete remains in the existing context menu; other/archived plans gain explicit menus. Cross-workout resume discovery, weekly activity, and premium summaries are deferred.

## Verification checklist
- Build the iOS simulator target with no signing and report actual result.
- Inspect an empty install and a representative populated Home on disposable simulator data where available.
- Check large text hides optional art and wraps names/actions; check system dark-mode bar treatment.
- Confirm Start/Continue route, no render-time session creation, manual workout choice, active-phase rotation, create, archive/restore/delete, History and Settings remain reachable.
- Measure primary color pairs; do not call contrast or accessibility fully verified from code inspection alone.
- Confirm no persistence or pre-existing edited files were modified by this implementation.

Runtime verification results are recorded below when available. Full upgrade, purchase, device, and accessibility matrix remains a release gate in document 12.

## Initial validation
- Simulator builds succeeded, including the final Home implementation. The existing unit test passed (1 passed, 0 failed) on iPhone 17 / iOS 26.0. This test covers last-completed-session weight seeding, not full migration coverage.
- Primary opaque text pairs were calculated at 5.34:1 or higher; see document 10.
- Visual verification uses a disposable simulator and a temporary copy whose app entry injects the existing in-memory ModelContainer.preview. This does not seed or modify the production app or a user store.

## Visual and interaction checks completed
- Reviewed populated Home with existing preview data and empty Home from a disposable install.
- Corrected the iOS 26 toolbar wordmark collapsing to an ellipsis and duplicate automatic navigation indicators found in the first runtime review.
- Verified Start opens the existing live logger, returning changes the selected workout to Continue, and Choose a different workout opens the existing plan/phase navigation.
- Inspected accessibility-extra-large text: illustration hides, names and CTA wrap, and Start/manual selection remain reachable by scrolling.
- Inspected system dark appearance: Home stays cream with readable light navigation/tab surfaces.
- Saved [ready Home](previews/home-ready.png) and [large-text controls](previews/home-large-text.png). These are simulator screenshots of the in-memory preview, not production user records.
- Native tab selection and existing destination tint remain unchanged. Home-specific palette and bar styling do not replace the legacy global colors.

## Remaining release checks
Full VoiceOver interaction, compact-phone/iPad layouts, long-name/many-plan fixtures, archive/restore/delete interactions, persistent relaunch recovery, purchase restoration, and actual shipped-store upgrades remain to be tested before release. No claim of production data migration validation is made. The rest of the app still needs its planned visual passes.

## Illustration and polish pass
The user supplied `home page image.png` as an illustration asset, not a screen design. Its identical PNG is now packaged as HomeMountain in the asset catalog. Home displays it with scaledToFit and a short bottom-edge fade; the source pixels and aspect ratio are unchanged. This replaces the earlier code-drawn placeholder. The artwork remains decorative and hides at accessibility text sizes.

The date now introduces a tighter text-and-landscape composition. Active Plan uses a quieter warm surface, smaller icon well and 18 pt corners; Next Workout retains the large title, brighter cream surface, 24 pt corners, fine border and a 5.5% ink shadow. Button corners tighten to 16 pt. Section gaps and secondary link/chevron sizing are reduced.

The prior compact system tab capsule is replaced with a wider two-item control in a safe-area inset. The underlying TabView, selection state, and independent NavigationStacks remain intact. Selection uses orange text plus peach fill and the accessibility selected trait. Analytics keeps its existing dark content and receives matching dark navigation colors. No workout selection, session creation, storage, model, or entitlement logic changes are part of this pass.

The temporary preview continues to use only in-memory sample records. Simulator checks and the final screenshot are recorded after rendering.

### Polish validation results
- Actual project and in-memory preview both build successfully for iOS Simulator.
- Visually reviewed the final supplied illustration and spacing at normal text size. The original and packaged PNG hashes match.
- Verified switching Home → Analytics → Home, opening Start Workout, and switching tabs while a live session remains open. The original session destination is preserved.
- At accessibility-extra-large size the artwork hides, content wraps, and tab icons stack above their labels. Fixed an observed Analytics label wrap in the initial custom bar.
- Final [Home screenshot](previews/home-polished.png) and [accessible navigation screenshot](previews/home-polished-large-text.png) are available. The disposable simulator is left showing populated Home with sample data.
- No model, persistence, purchase, or workout-selection changes were made. Existing unrelated working-tree edits were preserved.

Further visual QA before release: smallest supported phone and iPad proportions, unusually long user-created names, and a full VoiceOver pass. The surrounding legacy screens still need their separately planned design passes; they were not redesigned here.
