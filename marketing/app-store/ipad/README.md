# Summit — iPad App Store campaign

Six portrait iPad creatives adapted from the user's edited iPhone V2 campaign on 4 October 2026.

[Open the editable iPad section in Figma](https://www.figma.com/design/yqOhGc1l4Xzx6ASjoUAnxb?node-id=21-183)

The section **App Store iPad — Art Directed** is on the existing **02 iPhone Final** page, below the iPhone campaign. The separate **iPad Capture Library** section contains full-resolution source captures. The existing iPhone frames were preserved.

| Order | Headline | Frame |
| --- | --- | --- |
| 1 | Lift. Log. Go again. | 21:184 |
| 2 | One set closer. | 21:185 |
| 3 | Progress. With receipts. | 21:186 |
| 4 | Push. Pull. Legs. Repeat. | 21:187 |
| 5 | A stronger bench. | 21:188 |
| 6 | Look back. Lift forward. | 21:189 |

## Adaptation

Each native frame is 2064 × 2752, matching a supported [Apple 13-inch iPad screenshot size](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications). Marketing typography, backgrounds, ascent curves, trails, flags, checkpoints, tablet containers and clipping frames are editable native Figma layers. Actual UI and mascot illustrations are raster assets within those frames. The posters are not flattened inside Figma.

The wider campaign uses authentic iPad two-column home and analytics layouts, an enlarged live Bench Press logging card, iPad plan rows, a routine tablet view, the iPad analytics strength chart and iPad history grid cards. No iPhone UI is used in the iPad product imagery. The user-edited iPhone campaign supplied the current copy, palette and native illustration layers. Removed copy was not reintroduced. The history road reaches the bottom edge and all three checkpoint circles use the same top-left placement relative to their card origins.

## Capture and product integrity

Captured on iPad Pro 13-inch (M4), simulator `5A34943F-A2F0-464A-B7A4-71D9DE80A8E9`, using the existing **Summit Screenshots** scheme, **Screenshots** configuration and `summitUITests/AppStoreCaptureTests`. Nine UI capture tests passed with zero failures in 56.451 seconds. The result bundle was `/tmp/summit-ipad-capture.xcresult`; source attachment provenance is retained in `captures/capture-provenance.json`.

The existing isolated screenshot workflow supplied fictional Alex's deterministic training data: 72 completed workouts, a three-day split and populated analytics. Ordinary production behavior and app source were not changed for this campaign. The screenshots were imported into Figma at their original 2064 × 2752 size; UI crop coordinates are retained as plugin data on crop frames. The strength frame uses the complete unscrolled chart from `03-overview.png`, because the existing exercise-detail capture's iPhone-oriented scroll position cuts off the iPad chart header.

The claim remains **estimated** 1RM, 76 kg from a recorded 60 kg × 8 set. Bench progress is +9.1%, 69.7 → 76 kg over 84 days. The native ascent graphic retains the approved iPhone graphic's plateaus and dips. Frames 3 and 5 retain the Pro/in-app purchase disclosures; history has none. Status bars show 09:41 and the simulator's current calendar date; fixture workout dates remain fixed.

## Outputs and verification

- `exports/`: six ordered, opaque RGB PNGs with embedded sRGB profiles.
- `exports/contact-sheet.png`: six-frame review sheet; not an App Store upload asset.
- `exports/export-manifest.json`: original Figma export paths, dimensions, profiles and SHA-256 hashes.
- `Summit-iPad-App-Store.zip`: six final PNGs, ordered 01–06.
- `review-pass-1/`: initial render retained for comparison.
- `tooling/prepare_exports.py`: validates and packages native Figma exports; it does not render or redesign the campaign.

Reviewed all six exports together, with individual inspection of progress and history. Refinement corrected inherited Figma resize constraints so each vector is scaled once, exposed the full recorded ascent, retained the finish marker behind the runner, and removed the road segment that intersected the history headline. Export validation confirmed six unique frames, exact dimensions and full opacity. No App Store upload was performed.
