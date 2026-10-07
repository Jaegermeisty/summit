# Mascot artwork

The active 1024 × 1024 opaque app icon is `summit/Assets.xcassets/AppIcon.appiconset/SummitAppIcon.png`.

Mascot poses are organized in `summit/Assets.xcassets/Mascot/` and available in SwiftUI as:

- `Image("MascotResting")`
- `Image("MascotRunning")`
- `Image("MascotWalking")`
- `Image("MascotWinning")`

The supplied PNGs are preserved without image processing. Poses are registered as universal image assets, ready for later UI use. Superseded app icons are deleted after replacement.
