# Summit redesign overview

## Executive summary
Summit: Workout Tracker is a live, local-first strength-training app. Redesign its presentation around **Warm Performance / Alpine Journal**: cream canvas, dark ink, purposeful orange actions, generous typography, precise logging, and small landscape-inspired details. Preserve the product’s plan → optional phase → workout → session structure and users’ records. This is a planning package, not an app rewrite.

Home is the anchor. Its first job is to make the next training action obvious; its second is to make a familiar routine feel personal. Workout logging remains an efficient working surface. History becomes a journal. Analytics becomes a clear explanation of recorded progress.

## Why now
The user reports that the shipped experience feels dark, repetitive, and generic. Source inspection supports a repeated recipe of charcoal gradients, orange glows, rounded cards, pills, and underlined section headings. Changing only the palette would retain this sameness. The redesign needs different information density and visual rhythm for each task.

## Goals
- Put Start or Continue Workout ahead of plan administration on Home.
- Make content readable in bright gyms and comfortable in longer sessions through warm surfaces and strong contrast.
- Preserve logging speed, offline operation, editing, custom content, and purchase entitlements.
- Make analytics understandable through named metrics, dated comparisons, and inspectable evidence.
- Build a small reusable design foundation within the existing SwiftUI structure.
- Deliver a visibly coherent release, including sheets, keyboards, settings, and purchase surfaces.

## Non-goals
No new database, sync, accounts, social layer, coaching, rest timers, exercise library, per-set weight model, or navigation overhaul. No renamed persisted models or rewritten UUID relationships. No automatic cleanup of older records. No copy of Gentler Streak’s mascot or visual language. New streak, PR, and recovery product features are not implied by illustration concepts.

## Success criteria and release gates
| Outcome | Proposed acceptance criterion | Evidence |
|---|---|---|
| Faster orientation | At least 4 of 5 existing-user prototype participants identify next action within 5 seconds | Moderated task test; directional sample, not a population claim |
| Workout efficiency | Start/continue from Home requires one primary action; representative logging tasks take no more steps and no longer than baseline median | Same tasks and devices before/after |
| Preservation | All fixture entity IDs, stored values, relationships, defaults, and accessible entitlements survive upgrade | Release-style upgrade comparison |
| Accessibility | Primary flows work with VoiceOver, large text, Reduce Motion, and strong contrast | Device walkthrough and contrast checks |
| Distinct screen rhythm | Home hero, logging worksheet, journal rows, and chart canvas are recognizable without relying on color | Cross-screen design review |
| Reliability | No unresolved save, resume, navigation-freeze, or upgrade failures | Regression matrix in roadmap |

Targets are proposed gates, not measured results. Existing telemetry and conversion baselines are unknown; do not invent improvements or introduce tracking solely for this redesign.

## Authority and scope
The current user brief supersedes INSTRUCTIONS.md’s old dark-only visual direction. Its model and navigation safeguards still apply. The checked-out project has pre-existing edits; this package describes that working tree, not a verified App Store release tag. The original planning task changed only docs/redesign. The subsequent user request authorizes Home code; see document 14 for its narrow implementation scope.

## Visual anchor update — 2026-09-15
The user’s supplied concept selects cream/ink/sunlit orange, a compact active-plan panel above the next-workout panel, and a small original alpine landscape. This supersedes earlier terracotta-first exploration. See [Concept and Home implementation plan](14-home-implementation-plan.md). Sample names, goals, duration, statistics, and four-tab navigation in the image are not product requirements.
