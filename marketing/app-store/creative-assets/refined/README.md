# Summit — Placement-focused revisions

The earlier orange and mint concepts remain unchanged. This pair responds to problems observed in Firefox’s actual App Store Connect device previews: cropped branding, navigation overlap, redundant labels, and unreadable analytics details.

## Upload PNGs

- `exports/summit-refined-header.png` — 3840 × 1646. A short “One set closer.” headline and original running mascot, grouped centrally. Top corners are left clear for navigation; the outside edges contain only expendable background artwork. No logo or miniature interface.
- `exports/summit-refined-search-results.png` — 3840 × 2560. “Log your lifts.” and a large, straight authentic Bench Press card. No repeated app name, category label, paid analytics or tiny footnote.

Opaque RGB, embedded sRGB profiles, checksums in `exports/manifest.json`. JPGs are review files, not upload assets. Both upload PNGs are packaged in `Summit-Refined-Header-and-Search.zip`.

## Verification and limits

Inspected both complete exports and `exports/phone-scale-review.jpg`, a deliberately labelled approximate local crop/scale study based on the previously observed Firefox preview. The study is not an Apple-generated screenshot and does not guarantee every device crop. Final App Store Connect preview validation is still required after upload. No upload, asset replacement or listing change was performed.

## Source fidelity

Original unchanged `MascotRunning.png` and authentic isolated screenshot `marketing/app-store/captures/02-session.png`, reusing its Bench Press card pixels (including recorded 60 kg × 8 and × 7 sets) from the current marketing campaign. No new interface was invented. The contour trails are decorative, not performance charts.

Regenerate with `python3 marketing/app-store/creative-assets/tooling/render_refined.py` (Pillow and macOS Arial fonts). No app code, assets or customer data was changed.
