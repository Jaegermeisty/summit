# Summit — Header and Search Results

One concept, adapted for both App Store placements. Matches the current V2 screenshot campaign: Summit orange, cream, heavy headline typography, italic wordmark, contour paths and the original cyan mascot.

## Upload files

- `exports/summit-header.png`: 3840 × 1646, product-page header.
- `exports/summit-search-results.png`: 3840 × 2560, search result.

Both are opaque RGB PNGs with embedded sRGB profiles. Preview JPGs are for review only. These are separate layouts, not automated crops of one universal file. Check Apple’s App Store Connect Preview for placement-specific overlays before submission.

## Sources

- Original, unchanged mascot: `summit/Assets.xcassets/Mascot/MascotRunning.imageset/MascotRunning.png`.
- Actual app UI: Bench Press card cropped from `marketing/app-store/captures/02-session.png`, the same authentic isolated fixture capture used in the existing App Store campaign. Interface text and performance values are unchanged. This is demonstration data in the marketing image; no app data was created or modified.
- Copy: the existing campaign’s “Lift. Log. Go again.”
- Regenerate locally: `python3 marketing/app-store/creative-assets/tooling/render.py` (Pillow and macOS Arial fonts).
- SHA-256 hashes and export dimensions: `exports/manifest.json`.

Official format specifications: https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications

No app code, runtime assets, user databases, or App Store Connect settings were changed. No upload was performed.
