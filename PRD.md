# Knickknack — current product scope

Updated December 7, 2026. The [Week 11 proposal](Docs/PRD_WEEK11_ARCHIVE.md) is preserved as history.

## Purpose and audience

A playful music app for creative explorers who want to turn familiar objects into sounds without learning a full music workstation. Core flow: photograph → record → play pitches → draw a loop → save an orchestra.

## Implemented scope

- Native SwiftUI iPhone app; iOS 17 deployment target.
- Up to four objects per orchestra; camera/library images and foreground isolation.
- Recording up to five seconds, audio import and bundled Demo sounds.
- Two octaves of pentatonic pitches; Play note buttons and slide interaction.
- Draw: two bars, 32 sixteenth-note positions, ten pitch positions; pitch-snap option, undo/clear, playback.
- Adjustable tempo (40–200 BPM), local orchestras and album-style Library.
- Built-in Kitchen Beats with an original 108 BPM pattern, plus Morning table starter.
- Knickknack branding, page-specific mist colors, fine grain, transparent object images and luminous drawing strokes.

## Persistence

User projects and media are local. The built-in Demo resets when opened; Save creates an independent copy. Existing saved copies are not overwritten by new Demo arrangements. There is no cloud account or synchronization.

## Validation targets, not completed results

A new tester should be able to play the Demo, add a real object, draw a loop, save it and reopen it. Record observed results using Docs/TESTING.md. Successful compilation does not establish usability, recording quality or performance on every supported device.

## Known limitations and future scope

Background movement needs a physical-device visual pass. Verify keyboard, permission-denied, interruption and smaller-screen states. Cloud sync, audio export and Android distribution are not part of the current submission. Prioritize reliability and testing before these additions.
