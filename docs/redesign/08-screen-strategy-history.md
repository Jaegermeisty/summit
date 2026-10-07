# History strategy

## Direction
Make History read like a personal training journal. Keep its Home entry point and sheet/navigation behavior initially; changing it into a third tab would broaden scope without evidence. HistoryView remains the source of completed records, ordered by session.date descending.

## Journal layout
Use month/year section headings, a compact date column, and open rows separated by subtle rules. The workout snapshot name is primary; plan/phase snapshot context is secondary. A short set/exercise summary may use existing logs, but omit it when unavailable instead of showing misleading zeros. Avoid introducing duration as a headline: date and completedAt do not reliably represent uninterrupted training time.

```text
September 2026
15 Tue    Push Day                         →
          Push Pull Legs · Phase 1
          5 exercises
────────────────────────────────────────────
12 Sat    Pull Day                         →
          Push Pull Legs · Phase 1
```
Use locale-aware dates and explicit year when needed. Multiple sessions on one day remain separate records; do not collapse or deduplicate them. At large text sizes move the date above the title. A continuous decorative trail is optional and must not be mistaken for a streak or adherence score.

## Interaction and permissions
Tapping a row opens the existing session editor. Use stored snapshot context when a template/plan no longer exists; do not require re-creating a template. Preserve edit access and refresh summaries after edits. Keep deletions, if offered by existing flows, distinct from archive and protected by accurate confirmation.

Free: display latest completed session and one compact “Full history with Pro” area with purchase/restore. Older records remain stored. Pro: preserve initial five and Show more increments of five; date groups must work across pagination boundaries without duplicate headings or skipped records. Do not silently use visual grouping to grant older-session access or hide the latest free entry. Free empty state should lead back to training, without making purchase a prerequisite.

## States and usefulness
Empty: “Your completed workouts will appear here” plus return-to-training action and small journal illustration. One entry: no empty month scaffolding. Large history: lightweight rows, stable identity, and bounded visible work. Long names wrap. Deleted/archived plan records remain reviewable according to existing access rules. Search/filter can be a later enhancement; it is not needed for the first visual release.

## Acceptance
Compare session IDs and ordering before/after, test 0/1/5/6/many records, multiple same-day entries, year boundaries, timezone changes, free/Pro transitions, restored purchase, edited values, and missing templates. Confirm pagination is presentation only: no records are discarded. VoiceOver should read date, workout, context, and action as one useful row, not announce decorative timeline segments.

## Implemented September 21, 2026

History is now a dedicated tab and uses the warm Home palette. Month/year groups and open rows replace repeated dark cards; a date column, stored plan/phase context, recorded-set count, and optional elapsed duration provide the summary. Duration follows the newer session-timing work (documents 18–19), superseding the initial caution above; unavailable values are omitted from rows and explicitly marked in details.

Rows now open a completed-session summary, with the existing logger available through Edit workout. The summary shows actual rep slots, shared external load, separate bodyweight, stored notes, and direct duration editing. This deliberately replaces immediate entry into the live-style editor while retaining edit access and missing-template fallback.

Free access remains latest completed session only, with a compact purchase/restore area. Pro retains five-row pagination. The empty tab links to Workouts. Analytics' existing shared upsell is unchanged. No schema or data migration.

### Verification

Simulator checks with isolated in-memory fixtures: latest-session free layout; full-history preview with five records; Show more reveals ten records across September/August without repeating headers; detail navigation; duration edit from 40 to 45 minutes updates the summary; Edit workout opens the existing populated logger. Pro was simulated only in the temporary preview project, not the app source. Screenshots: `previews/history-journal.png` and `previews/history-session-detail.png`.

Remaining release QA: real StoreKit purchase/restore, VoiceOver walkthrough, largest accessibility sizes, empty/missing-template fixtures, same-day and year-boundary fixtures. No new data model or calculation logic introduced.
