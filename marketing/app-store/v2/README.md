# Summit — App Store V2

Six redesigned iPhone creatives, exported from native Figma frames on 4 October 2026. V1 remains available for comparison.

[Open the V2 section in Figma](https://www.figma.com/design/yqOhGc1l4Xzx6ASjoUAnxb?node-id=18-29)

The section is **App Store V2 — Art Directed**, on **02 iPhone Final**. Each frame is 1320 × 2868. Marketing typography, contours, trails, checkpoints, flags, backgrounds and phone framing are native editable layers. Actual app UI and existing mascot illustrations remain raster assets inside editable masks/compositions; the six posters are not flattened in Figma.

| Order | Headline | Visual idea | Figma node |
| --- | --- | --- | --- |
| 1 | Lift. Log. Go again. | Oversized running mascot, cropped tilted phone, ascent trail and app-derived completion checkpoint | 18:30 |
| 2 | One set closer. | Rope climb and enlarged authentic logging UI with completed sets | 18:51 |
| 3 | Progress. With receipts. | Recorded chart becomes an ascent; authentic analytics supplies the evidence | 18:73 |
| 4 | Push. Pull. Legs. Repeat. | Routine cards become ascending steps; cropped device supports exercise targets | 18:93 |
| 5 | A stronger bench. | Dark achievement poster, oversized estimated 1RM and authentic exercise chart | 18:115 |
| 6 | Look back. Lift forward. | Recorded workout cards form a trail through training history | 18:133 |

## Truthful product content

The existing authentic captures and isolated screenshot fixtures were reused. V2 changes are confined to marketing artifacts and export tooling; app code, normal production behavior and the screenshot infrastructure were not changed during this redesign.

The bench claim is **estimated** 1RM: 76 kg, derived from a recorded 60 kg × 8 set. Progress is +9.1%, 69.7 → 76 kg over 84 days. The expanded graphic retains recorded plateaus and dips and ends at the last recorded point. The history total is 72 fixture workouts. Pro disclosures are small secondary footers on frames 3 and 5. History is available without Pro; frame 6 has no Pro disclosure.

## Review and delivery

Reviewed all six compositions together and individually. The refinement pass moved workout checkpoints away from the climbing character, removed redundant closing copy and routine numbering, corrected the graph endpoint and tightened metric/unit placement. First-pass exports remain in `review-pass-1`.

- `exports/`: six final opaque RGB PNGs with sRGB profiles.
- `exports/contact-sheet.png`: campaign review sheet, not an App Store upload image.
- `exports/export-manifest.json`: dimensions, native Figma source filenames and SHA-256 hashes.
- `Summit-iPhone-App-Store-V2.zip`: six final PNGs in display order.
- `tooling/prepare_exports.py`: validates and packages native Figma exports; it does not render replacement poster designs.

Native typography, vectors, shapes, phone containers, image fills and masks remain editable. No V1 frame or shared V1 component was replaced. Exports have been visually checked and validated at 1320 × 2868; no App Store upload was performed.

## Focused V2 refinement

Applied directly to the same V2 frames, preserving campaign order, copy, typography, palette and other compositions:

1. Removed all five weight-plate layers from the hero. Replaced them with the home UI's orange filled completion circle, cream checkmark and outer ring, enlarged to approximately the same area and cropped at the lower-left edge. Native nodes: `19:173`, `19:174`, `19:175`. Source UI: `Summit/Views/HomeWeekActivity.swift`.
2. Removed the extra green checkpoint string (`18:155`) entirely. The rope-climbing mascot and real completed-set controls remain.
3. Moved the existing finish marker (`18:86`) behind the mascot (`18:85`) and shifted its two vector children 45 px left. The mascot overlaps the flag and pole while the orange flag remains visible.
4. Removed only the history disclosure (`18:154`); the analytics and strength disclosures remain. No replacement footer was added.

Previous V2 exports are preserved in `before-focused-refinement/`. The updated six-frame contact sheet was inspected together; frames 4 and 5 were also checked against the previous exports for identical image pixels.
