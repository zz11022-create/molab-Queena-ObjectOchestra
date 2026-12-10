# Final-prototype audit — December 7, 2026

Reference: final Play / Draw / Library screenshots and the final cascading rules in `orchestra-unified-ui.html`. Values below are logical points, matching CSS pixels at the reference's 390-point width.

## Visual specification

| Item | Reference | Result / correction |
| --- | --- | --- |
| Font family | System sans serif | Native system font; light interface fixed across pages |
| Type hierarchy | 28 / 17 / 16 / 13 / 12 / 11 | Checked title, toolbar, object, secondary, note/nav and micro labels |
| Letter spacing | Title −0.8; toolbar/object −0.3; micro +0.3 | Restored missing toolbar/object tracking and count label size |
| Side gutter | 20 | Shared across three pages |
| Header / Draw toolbar | 44 / 48 high | Shared controls retain minimum 44-point hit areas |
| Tempo | 44 buttons, 52 input, radius 12 | Replaced 36-point buttons; nested zero-gap button group |
| Save / Create | 56 × 44 / 18 horizontal padding | Corrected intrinsic-width discrepancy |
| Octave selector | 4 padding, 44 high buttons | Checked two equal columns |
| Object row | 83 image column, 8 gap, 22/18 padding | Kept; minimum 110 content height and 19.5-point secondary line restored |
| Note controls | 36 circle inside 44 hit area; rise 5 | Checked; row gesture supports multiple touches |
| Separators | 1 | Corrected previous 0.5-point lines |
| Canvas | Radius 26, 1-point pale boundary | Clip matches boundary; 14 gap to 102-high brush region |
| Brush | Maximum width 92, height 90, radius 24 | Selected shift −5 and border retained |
| Draw ink | 2.75, opacity 0.9, yellow/cyan gradients | Kept; narrow glow and moving local halo |
| Navigation | 61 container, 5 padding, 51 buttons | Added missing pale edge and subtle shadow |
| Icons | Lucide, 18 (more 19), outline weight | Replaced approximated paths with official SVG assets; nav stroke 1.6 |
| Album covers | Square, radius 6, column gap 14 | Original draft/demo texture assets retained |
| Add sheet | 67%, radius 30, groups radius 22 | Fixed footer remains separate from scrolling content; mic 80 |

## Interaction corrections

- Added the reference 230-wide canvas menu and working Pitch snap control. Disabling snap retains fractional semitones for live sound, saved notes and loop playback. Existing JSON remains compatible.
- Tooltip follows the drawing location; introductory canvas cue hides during drawing.
- Playback now includes the reference 32-point light sweep and local note halo. Two runtime screenshots confirmed changing beat/scan positions.
- Save / Saved and Draft / Unsaved changes now distinguish edits made after saving. New projects begin as drafts.
- Added Upload audio and Use demo sound to capture. Imported audio is validated as readable and no longer than five seconds; original extension is preserved when saving.
- Restoring the last selected demo is now supported.

## Motion

- Background time starts at 6 and advances at 0.35×, as in the prototype.
- Page palette and playback ripple use the prototype's eased response rather than abrupt changes.
- Ripple formula and highlight order restored from the source shader.
- Reduce Motion pauses background drift and disables ripple; resuming avoids restarting the animation phase.
- Native color-space calibration remains in place. A dynamic shader frame is not expected to be pixel-identical to a screenshot captured at another time.

## Verification and limits

- arm64 iOS Simulator Debug build succeeded.
- Model checks passed: old JSON/migration, snapping, continuous-pitch boundaries and JSON roundtrip, starter integrity.
- Isolated in-memory interaction checks passed: save/edit state, tempo limits, pitch-snap toggling, undo/clear, new/open/delete, restore. No user projects were modified by these checks.
- Inspected runtime screenshots for Play, Draw, Library, settings, capture and playing state.
- Native Simulator is not exposed to the available computer-control tool. These are runtime visual and state-machine checks, not automated tap/drag tests. Live microphone/camera, file-picker selection, multi-finger performance and real-device audio still require device testing.

## Icon source

Official [Lucide repository](https://github.com/lucide-icons/lucide), downloaded December 7, 2026. SVG color is templated and stroke width adjusted for the prototype. Original ISC/Feather MIT notices are preserved in `Licenses/Lucide.txt`.

## Sheet layout correction — 2026-12-07

Replaced the oversized capture sections with a compact photo section, inline name field, and a recording control beside its instruction. Both sheets use a single 0.67 detent and the shared tinted material. The orchestra picker now includes cover thumbnails, current selection, and a full-width creation action immediately below its rows.

Validation: Debug iOS Simulator build succeeded. Installed that build and inspected `add-object.png` and `orchestras.png` on iPhone 17 Pro. The initial capture state shows the mic, audio alternatives, and submit footer without scrolling. The picker shows both albums and its creation action without clipping. Photo-selected, keyboard, and recording gesture states were not manually exercised in this pass.

## Approved component alignment and selection halo — 2026-12-07

Supersedes the compact-form change above: compared with final CSS in orchestra-unified-ui.html (capture rules 390–412 and selected brush rules 209–214). Restored stacked NAME and centered 80 pt microphone, 12 pt section labels, 14 pt group padding, 22 pt group corners, 1 pt borders, 16 pt input and Lucide camera/images icons. Removed the duplicate sheet material and matched its cream-to-blue tint. Native safe-area spacing is adjusted to keep the entire microphone visible at the initial detent; instructions and audio alternatives remain accessible by scrolling the form. The footer stays outside the scrolling form.

User explicitly approved retaining the NEW album-card orchestra picker during this pass; its thumbnails, selection check and full-width creation button are intentionally preserved. Added the prototype's #D7B7C3 50% radial wash with 8 pt blur behind the selected Draw object, inside the existing translucent selection treatment.

Final simulator build succeeded and was installed. Inspected updated add-object.png and draw.png. Gesture interactions, keyboard states and motion fidelity were not manually verified in this pass; this is not a claim of pixel-identical native/browser rendering.

## Capture screenshot follow-up
Matched the newly supplied 04:24/04:25 references: added both empty-selection labels, restored exact idle instruction, hid the idle timer, restored header/group spacing and adjusted placeholder/disabled colors. Added a DEBUG-only scroll-position preview and inspected both top and bottom states after a successful simulator build. Native disabled styling and material compositing still differ from browser raster output; no pixel-identical claim is made.

## Edge-attached panels — 2026-12-07
Replaced native floating sheets for capture and orchestra selection with a shared full-width overlay at 67% screen height. Only the top corners are rounded (30 pt); there is no horizontal or bottom presentation inset. The overlay retains the underlying page position, dismisses on backdrop tap or downward handle drag, and routes capture cancellation/completion through an explicit close callback. System camera/photo import presentations remain unchanged.

Orchestra cards retain the approved design: 22 pt horizontal margins, 12 pt inter-card spacing, 22 pt card radius, 1 pt border, 52 pt artwork, 20/16/12 pt title/name/metadata, 48 pt creation button. Build succeeded; installed and visually inspected both updated screenshots on iPhone 17 Pro, confirming full-width edge contact. Dismiss gestures and keyboard were not manually exercised.
