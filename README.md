# Knickknack

**Turn everyday objects into instruments.** Photograph an object, record its sound, then tap pitches or draw a looping melody.

Final project for Mobile App Development Lab, ITP, Fall 2026. Formerly Object Orchestra; the Xcode target and bundle identifier retain that name to preserve installed data.

## Run the app

1. Open `ObjectOrchestra.xcodeproj` in Xcode 27 on a Mac.
2. Resolve Swift packages: AudioKit 5.7.2 and Pow 1.0.6 (versions pinned in Package.resolved). Initial setup requires internet access.
3. Install the Metal Toolchain if Xcode requests it.
4. For a simulator, select an iPhone simulator and press Run. Demo playback and drawing do not require camera access.
5. For an iPhone, select your own development Team in Signing & Capabilities, connect the phone, enable Developer Mode if prompted, and press Run. Camera and microphone testing requires a physical device.
6. Grant camera/microphone permissions when using those features. Use Photos Library if a camera is unavailable.

Deployment target: iOS 17+. iOS 26+ glass effects have a frosted fallback on earlier systems; the minimum-version experience still needs device testing. No account or backend setup is required. User media and orchestras are stored locally; deleting the app can remove them.

## Current experience

| Screen | Behavior |
|---|---|
| Play | Photographic object cutouts, five pitch buttons per octave, lower/higher octave selection, tap/slide playing and adjustable tempo. |
| Draw | Select an object and draw: horizontal position is time, vertical position is pitch. A loop has 32 sixteenth-note steps across two bars and ten pentatonic pitch positions. Pitch snapping can be changed in the menu. |
| Add an object | Camera/library photo, optional foreground cutout, name, and recorded/imported/demo sound. Record up to five seconds. |
| Library | Album covers, saved orchestras, current orchestra playback, rename/delete actions. Use Save to retain a Demo as an independent album. |

Kitchen Beats includes an original 108 BPM two-bar pattern for cup, keys, book and spoon. It is not a transcription of a commercial song. Opening the built-in Demo resets it; saved copies retain their own edits.

## Submission materials

- [Current product scope](PRD.md)
- [All source credits and provenance gaps](Docs/SOURCES.md)
- [Tester instructions and result sheet](Docs/TESTING.md)
- [Lessons learned and next steps](Docs/REFLECTION.md)
- [Presentation outline and demo script](Docs/PRESENTATION.md)
- [Week 13 Wiki draft](Docs/WEEK13_WIKI.md)
- [Verification and remaining delivery tasks](Docs/DELIVERY.md)

## Implementation

`Models/Orchestra.swift` defines objects, notes and strokes. `Services/` handles local persistence, Vision cutouts, recording, pitch playback and sequencing. `Views/` implements the native SwiftUI screens. `Shaders/` contains the mist/cover effects and attributed Inferno sources. Bundled images are in `Assets.xcassets`; audio is in `Resources`.

## Class material used

| Topic (week) | Class example | Where it's used |
|---|---|---|
| Canvas + TimelineView (3) | 03-Canvas-Explore | Draw canvas; floating objects |
| UIGraphicsImageRenderer (3) | 03-UIGraphics-View | Square-cropping photos |
| @Observable data model (4) | Week 04 notes, 04-Audio-State-Demo (`AudioDJ`) | `OrchestraLibrary`, `SoundEngine`, `LoopClock` |
| Timer (5) | 05-TimerDemo | Recording timer and level meter |
| @AppStorage (5) | 05-AppStorageDemo | First-use hint; last opened orchestra |
| JSON save/load (6) | 06-ImageEditDemoJSON | `SaveLoadJSON.swift`, copied unchanged |
| Recording (6) | 06-Voice-Recorder | `AVAudioRecorder` with a play-and-record session |
| AudioKit (4, 6) | AudioKit Cookbook (recommended in class) | `AppleSequencer` for the Draw loop |
| PhotosPicker (7) | 07-Instafilter | Choosing a photo |
| UIViewControllerRepresentable (7) | 07-PhotoPickBlender | In-app camera |

Beyond class material: object cut-out with Apple's Vision framework (`VNGenerateForegroundInstanceMaskRequest`, iOS 17), multi-touch via `UIViewRepresentable`, Liquid Glass (`glassEffect`, `GlassEffectContainer`), SwiftUI shaders (`colorEffect`, `visualEffect`).


## Verification status

The current Debug arm64 iOS Simulator build passed on December 7, 2026. Model checks cover pitch/time mapping, serialization and Demo coverage. Historical simulator screenshots are in DesignQA; they are development evidence, not a complete current-device acceptance test.

Independent peer testing, a clean checkout on another Mac, physical-device permission/recording checks, and final presentation recording remain pending. Background motion exists in code but its visibility on device is still under review; Reduce Motion intentionally pauses it.

## AI assistance

In line with the course AI policy, this project was made with AI tools. I set the concept, chose the design direction from my own mood boards and references, made the product decisions, and tested the app on my iPhone during development.

| Tool | What it helped with |
|---|---|
| ChatGPT | First draft of the product requirements (PRD). |
| Claude (Anthropic) | PRD revision; Play/Draw interaction and glass visual design; early app-icon concepts; AudioKit integration; debugging silent audio on device (AudioKit sampler file naming, MIDI receiver background-audio permission); Vision subject cut-out; Chinese code comments; App Store readiness review; final presentation slides. |
| OpenAI Codex | Later implementation and redesign, documentation, build verification and model checks. |
| OpenAI image generation | Approved Knickknack logo and the demo object cut-outs. |

I reviewed the suggestions and tried playing, recording and the Draw loop on my own iPhone during development. A full device pass and peer testing are tracked in Docs/TESTING.md, and all sources are listed in Docs/SOURCES.md.
