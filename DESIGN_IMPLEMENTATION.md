> Development history; later dated audit entries supersede earlier visual descriptions. Current delivery status is in Docs/DELIVERY.md.

# Knickknack visual implementation

The native SwiftUI implementation uses orchestra-unified-ui.html as its visual reference. No website runtime is embedded. Native safe areas and system sheets adapt to the device; this is not a pixel-identical HTML rendering.

- Play: cool pink mist, open instrument rows, natural cutout images, lower/higher octave selector, multi-touch pitch playing.
- Draw: blue-violet mist, 32 sixteenth-note steps across two bars and 10 pentatonic pitches. Thin 2.75-point yellow/cyan/orange/violet strokes with gradient, 90% opacity and narrow glow. Pitch/time ticks are at the canvas edges, with a local guide while drawing. Playback highlights actual notes.
- Library: mint mist and two-column album collection. Each UUID produces a stable procedural grain/water cover. Rename/delete remain available from the visible menu.
- Add object: native frosted sheet starts at 67% height, can expand for keyboard/accessibility; photo, name and sound groups scroll above a pinned submit button. Existing camera, PhotosPicker, Vision cutout and recording validation remain.
- Existing 16-step saves migrate once: beat positions double; original pitch indices stay unchanged. Older line geometry moves into the lower octave. Existing media files are not modified.

## Reused sources

- [Inferno](https://github.com/twostraws/Inferno): existing whiteNoise, shimmer and circleWave sources retain their original headers and license in `ObjectOrchestra/Shaders/LICENSE`. New mist/album shaders in OrchestraTextures.metal are original ports of our prototype, not copied from Inferno.
- [Pow](https://github.com/EmergeTools/Pow), MIT: existing dependency retained for haptic feedback and object interaction effects.
- [AudioKit](https://github.com/AudioKit/AudioKit): existing sequencer/audio integration retained.
- [Class JSON demo](https://github.com/molab-itp/06-ImageEditDemoJSON): existing SaveLoadJSON.swift is retained with attribution. Current adjacent SwiftUIDemo only contains introductory state/layout examples; no additional class code was copied in this update.

The sample cup is an AI-generated photographic cutout from the approved mockup, not a photograph supplied by the user. Keys, book and spoon now use generated photographic cutouts; their recorded sounds and provenance are documented in Licenses/DemoAssets.md. User photos keep their own detail, with restrained saturation and a soft contact shadow.

## Verification

- arm64 iOS Simulator Debug build passed (Xcode 27).
- Tests/MusicModelChecks.swift passed: snapping, loop duration, legacy JSON decoding and migration, idempotence, JSON roundtrip, and demo coverage.
- Play, Draw, Library and Add object launched on iPhone 17 Pro simulator; actual screenshots were inspected. Draw/Library/Add object screenshots are in DesignQA. Fixed the missing orchestra-switch icon and a submit-footer overlap found during inspection.
- Live camera/microphone and true multi-finger performance need physical iPhone verification. Page screenshots use Debug-only launch arguments; gesture interactions were not automated because the computer-use surface could not access Simulator.

Run model checks: `swiftc ObjectOrchestra/Models/Orchestra.swift Tests/MusicModelChecks.swift -o /tmp/orchestra-model-checks` then `/tmp/orchestra-model-checks`.

## Prototype alignment correction

Restored numeric pitch buttons, content-sized instrument rows, bottom transport on Play/Library, a single-row Draw toolbar, compact object palette, shared typography and navigation geometry, background wash, and the 67% capture sheet with a separate pinned footer. Tempo is optional in saved JSON (legacy default 90 BPM) and updates playback. The demo recording data remains unchanged, so its discrete notes appear as dots rather than invented drawn curves.

## Final screenshot reference (December 7)

- Reference: the user's three final Play/Draw/Library screenshots and `orchestra-unified-ui.html`.
- Imported both embedded PNGs verbatim as `reference_cup` and `reference_paper`. The two reference cover PNGs use the prototype's exact 360-pixel algorithm, integer palettes, smooth interpolation and seeded LCG grain for IDs `draft` and `demo`.
- Added the editable Morning table starter once, with the reference's two curves and yellow point. Existing orchestras, photo files and audio files are preserved. Removing the starter does not cause it to be reinstalled. Kitchen Beats remains available.
- Draft/Save state is optional in JSON so old albums still decode. Saving Morning table marks it saved. User-selected existing orchestras are restored normally.
- Matched the section-label minimum content height, transparent Edit control, outline icon weight, selected brush border, photo aspect ratios, initial animation phase/speed, and native safe-area spacing. Shader color output and the Draw wash are calibrated for the native renderer.
- Compiled and inspected all three native pages with the same starter content. Final screenshots are in DesignQA. Dynamic background phase and system status-bar hardware differ from the static browser mockup; no pixel-identical screenshot test is claimed.
- Model checks include starter stroke/object integrity and optional draft-state JSON compatibility.

## Detailed conformance audit

See DesignQA/AUDIT.md for typography, spacing, component geometry, interaction corrections, motion and verification limits. Main icons now use official Lucide SVG assets rather than approximated paths; license is retained in Licenses/Lucide.txt. Optional pitchSnap/continuousSemitones fields preserve old JSON compatibility. Fractional pitches play through the same AudioKit clock events and AVAudioUnitTimePitch voices.
