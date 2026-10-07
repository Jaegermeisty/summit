# Design system foundation

## Implementation shape
Extend the existing Theme folder with semantic roles and text/control styles as repeated needs emerge. Preserve existing type and file names. Map legacy color names gradually; do not globally swap the background while leaving hard-coded white labels and charcoal gradients behind. Adopt components screen by screen, then complete a whole-app consistency sweep before release.

## Provisional color tokens
These are prototype values, not certified contrast results. Verify actual composited text/control pairs before implementation acceptance.

| Role | Hex | Use |
|---|---|---|
| canvas | #F7F1E8 | Main warm background |
| surface | #FFFBF5 | Hero/panel surface |
| surfaceMuted | #EDE5D7 | Quiet grouping / disabled fill |
| ink | #292C28 | Primary text |
| inkSecondary | #62645D | Supporting text |
| action | #FF781F | Bright orange CTA fill / large decorative accents |
| actionLight | #FFAA4D | Warm start of horizontal CTA gradient |
| onAction | #402511 | Dark warm label on orange; adapted for contrast |
| link | #A44512 | Accessible small orange text, wordmark, actions |
| actionTint | #FBE8D2 | Peach icon well / selected support surface |
| success | #38624D | Recorded/saved state with text/icon |
| destructive | #A13232 | Destructive action/error |
| chartSecondary | #426578 | Supporting series |
| ornament | #C69B4B | Decorative ochre, not small text |
| divider | #DED5C8 | Decorative separation |
| inputBoundary | #80796D | Visible field boundary; test against surface |

Target at least 4.5:1 for body text, 3:1 for large text and essential control boundaries as the design acceptance standard. Check disabled/selected/error states, overlays, and Increase Contrast. Decorative dividers need not carry essential meaning. Never use reduced opacity as the only focus or state indication.

## Typography scale
| Role | Prototype size / weight | Usage |
|---|---|---|
| display | 32 pt bold | Home workout title, sparingly |
| pageTitle | 28 pt semibold | Screen headline |
| sectionTitle | 21 pt semibold | Exercise/section heading |
| body | 17 pt regular | Main copy and controls |
| supporting | 15 pt regular | Context / previous performance |
| caption | 13 pt medium | Dates and nonessential metadata |
| metric | 32 pt semibold, stable digits | Principal analytics value |

Use semantic scaling rather than fixed-size-only .custom calls. Let Dynamic Type expand rows; switch side-by-side fields into stacked arrangements. Do not shrink essential labels below the scale to fit. Use monospaced digits for aligned input/chart values, not all prose.

## Geometry
Spacing: 4, 8, 12, 16, 24, 32, 48 pt. Default horizontal gutter 20 pt on compact phones; adapt to safe area and width. Control interior 12–16 pt; exercise sections 24 pt apart; major editorial sections 32 pt apart. Large screens use a readable centered column or intentional chart expansion, not stretched text.

Radii: 8 pt small status/field details, 18 pt prominent buttons, 24 pt Home panels; 12 pt utility controls. Capsules only for genuine compact tags, not every metadata value. Minimum interactive region 44 × 44 pt; primary action target height about 52 pt, allowed to grow with text.

## Depth and borders
Default no shadow. Floating control/popover may use a restrained ink shadow around 8% opacity, 8 pt blur, 2 pt vertical offset as a prototype value. Use one border or fill to establish a boundary, not border + gradient + shadow together. Input borders must remain visible; separators should be quieter than field boundaries.

## Inputs and buttons
Numeric fields have persistent labels, right-aligned values, visible units, stable width where practical, and clear focus. Bodyweight and external load are separate fields. Error copy sits beside the failed operation; no destructive red for normal workout completion.

Primary: action fill with onAction text, one dominant action per section/viewport. Secondary: ink/action text with subtle boundary or tint. Tertiary: accessible text action. Destructive: explicit label and confirmation, never style-matched to Start. Define pressed, focused, disabled, loading, and error states before adoption. Disable duplicate finish/purchase submissions while an operation is pending.

## Navigation and shared components
Keep native Home/Analytics TabView, navigation stacks, creation sheets, and History sheet. Label icon-only toolbar buttons for accessibility. Keep native back/swipe behavior. Coordinate bar/sheet backgrounds with the warm canvas; Home uses fixed warm surfaces and light navigation/tab bar styling. Legacy screens retain their palette during this incremental development pass. A whole-app appearance sweep remains a release gate; do not globally replace legacy colors or force unrelated dark screens light.

Initial reusable pieces: PrimaryActionButton, LabeledNumericField, SectionHeading, JournalRow, MetricHeader, EmptyState, and an optional WorkoutHero. Names are illustrative; extract only when used. Keep data fetching in existing owners, pass values/actions into visual components, and avoid per-row queries.

## Measured Home contrast pairs
Opaque sRGB calculations for the selected tokens: CTA label #402511 on #FF781F = 5.34:1 and on #FFAA4D = 7.45:1; link #A44512 on canvas = 5.44:1; supporting text on canvas = 5.34:1; primary ink on panel = 13.71:1. These pass the proposed body-text threshold for these pairs. Pressed/disabled compositing and runtime accessibility remain separate checks.
