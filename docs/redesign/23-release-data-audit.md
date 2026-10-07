# Release data audit — 2026-10-04

## Result
The normal Release configuration does not seed demo records. Screenshot data remains available only through the separate Screenshots build, which uses bundle ID `com.mathias.summit.screenshots`, an in-memory store, and its own preferences suite. Production keeps `com.mathias.summit` and the existing persistent `default` configuration. Analytics reads saved logs; it does not populate history with example values.

Changes made during this audit:
- Wrap the unused older `SeedData` generator in `#if DEBUG`; it has no normal-app callers.
- Reject `SUMMIT_SCREENSHOTS` without `DEBUG` at compile time.
- Remove automatic database deletion/recreation on a Debug container-open failure. All normal builds now preserve the store on failure. The existing fatal error remains; a failure still needs diagnosis rather than an empty replacement database.

No user database was reset or cleaned. Previously generated records on development devices are local data, not resources uploaded in the app. Do not remove records from customer stores by plan name or guessed IDs: genuine records can share those names. Xcode preview data remains in memory and has no normal-launch path.

## Checks completed
- Normal Release simulator build succeeded.
- All 30 existing `summitTests` tests passed on iOS simulator (zero failures), including session preservation and analytics formula checks.
- Release app bundle has the production bundle ID and contains no `.store`, `.sqlite`, or `.db` resources.
- Release binary contains no `SeedData`, `ScreenshotFixture`, or `ScreenshotRootView` symbols.
- Fresh installation on disposable simulator `Summit Release Audit`: all eight entity tables contain zero records after launch, including when screenshot arguments are supplied. Normal dashboard shows zero workouts and unrecorded time/load.
- `python3 scripts/verify_store_upgrade.py --baseline 37495ed3299c067ddac0fe4b0c883e836de95936`: passed on macOS.
- The same command with `--simulator 4D85C0E6-B061-425A-8816-3751FE135315`: passed on iOS 26 simulator.

The upgrade script creates disposable stores from the actual historical model source, then opens them using current model source in a separate executable. It compares every historical persisted property, IDs, relationships, reps bytes, effective load and estimated 1RM, and reopens the migrated store. Coverage includes active and archived plans, phases including an unlinked phase, a long existing workout name, weighted and bodyweight exercises, complete and incomplete sessions, and history referencing a deleted workout. New optional timing fields remain nil; legacy dates retain their fallback meaning. Expected counts: 2 plans, 2 phases, 2 workouts, 2 definitions, 2 exercises, 3 sessions, 4 logs, 1 bodyweight log.

## Exact shipping baseline and remaining release gate
Read-only inspection of App Store Connect showed version **1.4 (build 7)**, Ready for Distribution, production bundle ID `com.mathias.summit`, and minimum iOS 26.0. Local project version/build match, but App Store Connect does not establish which Git commit produced that binary. No local Xcode archives were present in the default archive folder.

The model test baseline is the last committed source (`37495ed`), not a proven copy of the shipped binary. Before publishing, install the candidate through TestFlight over App Store 1.4 without uninstalling. Verify real plans, archived plans, phases, exercise settings, recorded reps/weights, history, units/pins, in-progress session resume, and Pro entitlement/restore. Relaunch and complete a new workout. Test iPhone and iPad using disposable test accounts/data or backed-up consenting data.

The project still has marketing version 1.4 and build 7. Choose the next version/build before upload; this audit does not publish, archive, or change release numbering. A successful model test does not by itself certify the complete shipped-binary update path or every older app version.
