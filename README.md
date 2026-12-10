# Knickknack

**Turn everyday objects into instruments.** Photograph an object, record its sound, then tap pitches or draw a looping melody.

Final project for Mobile App Development Lab, ITP, Fall 2026. Formerly Object Orchestra; the Xcode target and bundle identifier retain that name to preserve installed data.


**Author:** Queena Zheng · **Documentation consolidated:** December 10, 2026

[Public project website](https://knickknack-queena.zz11022.chatgpt.site) · [GitHub repository](https://github.com/zz11022-create/molab-Queena-ObjectOchestra)

This README contains the complete project documentation, including setup, testing, credits, reflection and development history. The public website is a browser prototype and project presentation; the native iPhone app is built from this repository.

## Contents

- [Run the app](#run-the-app)
- [Current experience](#current-experience)
- [Implementation and class material](#implementation)
- [Verification status](#verification-status)
- [AI assistance](#ai-assistance)
- [Product scope](#product-scope)
- [Testing instructions and result record](#testing)
- [Build verification and submission checklist](#delivery)
- [Lessons learned and next steps](#reflection)
- [Sources and attribution](#sources)
- [Demo images and recorded sound sources](#demo-assets)
- [Logo and app identity](#branding)
- [Final presentation and demo plan](#presentation)
- [Week 13 progress, problems, plans and questions](#week13)
- [Visual implementation record](#implementation-history)
- [Detailed design and interaction audit](#design-audit)
- [Original Week 10 proposal](#week10)
- [Historical Week 11 product requirements](#week11)

## App screenshots

Development captures from the native iPhone app; these illustrate the interface and are not a substitute for a completed device test.

| Play | Draw | Library |
|---|---|---|
| ![Play screen](DesignQA/play.png) | ![Draw screen](DesignQA/draw.png) | ![Library screen](DesignQA/library.png) |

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


## Implementation

`ObjectOrchestra/Models/Orchestra.swift` defines objects, notes and strokes. `ObjectOrchestra/Services/` handles local persistence, Vision cutouts, recording, pitch playback and sequencing. `ObjectOrchestra/Views/` implements the native SwiftUI screens. `ObjectOrchestra/Shaders/` contains the mist/cover effects and attributed Inferno sources. Bundled images are in `Assets.xcassets`; audio is in `Resources`.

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

The current Debug iOS Simulator build passed again on December 9, 2026 with Xcode 27, using a separate DerivedData directory. Model checks also passed again on December 9. Model checks cover pitch/time mapping, serialization and Demo coverage. Historical simulator screenshots are in DesignQA; they are development evidence, not a complete current-device acceptance test.

Independent peer testing, a clean checkout on another Mac, physical-device permission/recording checks, and final presentation recording remain pending. Background motion exists in code but its visibility on device is still under review; Reduce Motion intentionally pauses it.

## AI assistance

In line with the course AI policy, this project was made with AI tools. I set the concept, chose the design direction from my own mood boards and references, made the product decisions, and tested the app on my iPhone during development.

| Tool | What it helped with |
|---|---|
| Claude (Anthropic) | Play/Draw interaction and glass visual design; AudioKit integration; debugging silent audio on device (AudioKit sampler file naming, MIDI receiver background-audio permission); Vision subject cut-out; App Store readiness review. |
| OpenAI Codex | Later implementation, build verification and model checks. |

I reviewed the suggestions and tried playing, recording and the Draw loop on my own iPhone during development. A full device pass and peer testing are tracked in [the testing section](#testing), and all sources are listed in [the sources section](#sources).


<a id="product-scope"></a>

## Product scope

Updated December 7, 2026. The [Week 11 proposal](#week11) is preserved as history.

### Purpose and audience

A playful music app for creative explorers who want to turn familiar objects into sounds without learning a full music workstation. Core flow: photograph → record → play pitches → draw a loop → save an orchestra.

### Implemented scope

- Native SwiftUI iPhone app; iOS 17 deployment target.
- Up to four objects per orchestra; camera/library images and foreground isolation.
- Recording up to five seconds, audio import and bundled Demo sounds.
- Two octaves of pentatonic pitches; Play note buttons and slide interaction.
- Draw: two bars, 32 sixteenth-note positions, ten pitch positions; pitch-snap option, undo/clear, playback.
- Adjustable tempo (40–200 BPM), local orchestras and album-style Library.
- Built-in Kitchen Beats with an original 108 BPM pattern, plus Morning table starter.
- Knickknack branding, page-specific mist colors, fine grain, transparent object images and luminous drawing strokes.

### Persistence

User projects and media are local. The built-in Demo resets when opened; Save creates an independent copy. Existing saved copies are not overwritten by new Demo arrangements. There is no cloud account or synchronization.

### Validation targets, not completed results

A new tester should be able to play the Demo, add a real object, draw a loop, save it and reopen it. Record observed results using [the testing section](#testing). Successful compilation does not establish usability, recording quality or performance on every supported device.

### Known limitations and future scope

Background movement needs a physical-device visual pass. Verify keyboard, permission-denied, interruption and smaller-screen states. Cloud sync, audio export and Android distribution are not part of the current submission. Prioritize reliability and testing before these additions.


<a id="testing"></a>

## Testing instructions and result record

### Get access

Use an iPhone with the developer's build installed, or follow the README to run from Xcode. A simulator supports the bundled Demo, but it does not replace physical camera/microphone testing. No TestFlight link is currently documented. For a code handoff, include the full Xcode project, assets, audio and Package.resolved.

### Five-minute core test

1. Open Library and select the built-in Kitchen Beats. Open Draw and press Play. Expect the four-object 108 BPM loop; stop it.
2. Open Play. Tap pitch buttons and switch octaves. Expect audible pitch changes. Try sliding between notes.
3. Create an orchestra. Add an object: take/select a photo, name it, record a short tap/rustle and finish adding it. Expect the image and playable sound.
4. In Draw select that object, draw a short line, play it, then undo. Expect the corresponding notes and removal of the last stroke.
5. Save, switch orchestras, then close/reopen the app and open the saved album in Library. Expect the saved objects and drawing to remain.
6. Open Kitchen Beats and save a copy. Edit the copy; reopen the built-in Demo. Expect the built-in Demo to reset while the saved copy retains its edits.

### Device edge cases

- Deny microphone/camera permission; confirm a usable message and recovery path.
- Open the name keyboard, scroll the form and dismiss it; check footer reachability.
- Cancel photo selection/recording; check the previous project remains intact.
- Background/foreground during playback or recording; check audio and UI recover.
- Check a small screen and larger text; inspect sheet edges and controls.
- Toggle Reduce Motion: background should pause when enabled. With it off, assess whether mist movement is visible without distracting from drawing.
- Check recording sound quality, multi-touch, headphones and silent-mode behavior on a real phone.

### Result record — not yet completed

Tester: ___  Date: ___  Device/iOS: ___  Build/commit: ___

| Task | Pass / fail / not tested | Observation |
|---|---|---|
| Demo playback and stop | Not tested | |
| Pitch/octave/slide | Not tested | |
| Photo + record + add | Not tested | |
| Draw + undo | Not tested | |
| Save + reopen | Not tested | |
| Demo/copy separation | Not tested | |
| Permissions/keyboard/interruption | Not tested | |
| Background visibility/accessibility | Not tested | |

Record what the tester did without coaching, where they hesitated, and the top three fixes. Do not mark a test passed based only on a screenshot or build result.


<a id="delivery"></a>

## Build verification and submission checklist

Updated December 10, 2026. Repository: https://github.com/zz11022-create/molab-Queena-ObjectOchestra

| Teacher requirement | Evidence / status |
|---|---|
| Project documentation | All project documentation is consolidated into this root README; historical proposals are retained below. |
| All sources | [the sources section](#sources) consolidates code, sound, image and AI records. Older paper/cover images and cup/paper audio provenance still need confirmation. |
| Lessons learned | [the reflection section](#reflection) provides development-grounded lessons; student personalization pending. |
| Next steps | Current limitations and prioritized future work documented in PRD and reflection. |
| Buildable app | Debug iOS Simulator build passed again December 9 with Xcode 27 and a separate DerivedData directory. An independent checkout of the designated repository also built with a separate DerivedData directory on the same Mac. No claim of a different-machine, Release signing or App Store verification. |
| Testable by another person | Xcode setup and [the testing section](#testing) supplied. Actual peer test and physical-device edge cases pending. |
| Final presentation | [the presentation section](#presentation) includes timed outline and live-demo sequence. Backup video and presentation rehearsal pending. |
| Wiki update | [the week13 section](#week13) prepared. User requested to post the link manually; Wiki untouched. |

### Repeat the model checks

From the repository root:

```sh
swiftc ObjectOrchestra/Models/Orchestra.swift Tests/MusicModelChecks.swift -o /tmp/knickknack-model-checks
/tmp/knickknack-model-checks
```

The checks passed again on December 9: snapping, two-bar timing, legacy migration and idempotence, JSON round-trip, continuous pitch, starter compatibility, and four-voice Demo geometry/note alignment. No camera, audio-perception or peer-usability result is implied.

### Build command

```sh
xcodebuild -project ObjectOrchestra.xcodeproj -scheme ObjectOrchestra -sdk iphonesimulator -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The authoring machine has cached dependencies/toolchains. Follow README setup for a new machine and record its results separately.

### Before handing in

- Confirm older asset provenance in [the sources section](#sources).
- Ask a peer to execute [the testing section](#testing) and fill in observations.
- Check background visibility and recording/permission recovery on an iPhone.
- Rehearse and record the demonstration.
- Copy the published repository URL and Week 13 draft to the personal course Wiki.


<a id="reflection"></a>

## Lessons learned and next steps

Draft grounded in the development record; the student should personalize it before presenting.

### Lessons from this project

1. **A picture is not an interaction specification.** Translating the approved design into native SwiftUI required checking safe areas, sheet edges, typography, spacing and keyboard states separately. Static mockups did not expose scrolling problems.
2. **Musical timing and visual geometry must agree.** Draw uses normalized coordinates mapped to 32 steps and pentatonic pitches. The Demo checks verify that visible points snap back to the intended notes. Migrating old grids must preserve timing and pitch.
3. **Source material changes the musical result.** Real keys, book and spoon recordings replaced stiff sounds. Short excerpts, natural decay, peak control and edge fades make object samples more suitable for repeated triggering.
4. **Persistence needs explicit boundaries.** Built-in Demo, saved copies and user media must remain distinct. Updating Demo assets should not overwrite user recordings or arrangements.
5. **AI assistance still needs verification.** Generated code and visuals required repeated corrections. A successful build establishes compilation, not complete usability, sound quality or visual fidelity. Provenance and testing limitations must be recorded honestly.

### Remaining work before presentation

Run the peer test; verify capture/permissions and background visibility on a physical phone; complete outstanding asset provenance; record a backup demonstration; publish the correct Wiki entry and source revision.

### Possible next steps

First: improve small-screen/accessibility behavior, audio interruption recovery and background motion after device testing. Later: audio export, sharing and optional cloud backup, followed by broader device testing. These are proposals, not implemented features.

### Student reflection prompts

What was hardest for you personally? Which class concept can you now explain independently? What did a tester do that surprised you? Add your own answers rather than presenting this draft as evidence of experiences not yet recorded.


<a id="sources"></a>

## Sources and attribution

Updated December 7, 2026. Only actual use is listed as implementation; inspiration does not imply copied code.

### Code and frameworks

- AudioKit 5.7.2, MIT: https://github.com/AudioKit/AudioKit — AppleSequencer and MIDI callback integration; Swift Package.
- Pow 1.0.6, MIT: https://github.com/EmergeTools/Pow — interaction effects; Swift Package.
- Inferno, Paul Hudson, MIT: https://github.com/twostraws/Inferno — WhiteNoise, Shimmer and CircleWaveTransformation shader sources; original headers and license in `ObjectOrchestra/Shaders/LICENSE`.
- John Henry Thompson class helper: https://github.com/molab-itp/06-ImageEditDemoJSON — SaveLoadJSON.swift. Other class concepts/examples are mapped in the README; that table does not claim all examples were copied verbatim.
- Lucide icons: https://github.com/lucide-icons/lucide — local license and Feather attribution in `Licenses/Lucide.txt`.
- Apple SwiftUI, UIKit, AVFoundation, PhotosUI and Vision are platform frameworks.
- OrchestraTextures.metal is the project's custom mist/cover implementation, not an Inferno source file.

### Images, sound and music

- Keys/book/spoon cutouts: OpenAI-generated photorealistic images, not documentary photographs. [Details](#demo-assets).
- Keys/book/spoon sounds: Joseph SARDIN / BigSoundBank, CC0 real recordings; exact source URLs and excerpt processing in [recording details](#demo-assets).
- Cup artwork: earlier implementation notes identify an AI-generated cutout from the approved mockup.
- Folded-paper and reference album-cover artwork: present in the project, but exact original generation/source records have not been located. **Student must confirm provenance before claiming the source register is complete.**
- Existing cup sound and preserved paper sound: predate this asset replacement; original creation/source records still need confirmation.
- Approved Knickknack icon: OpenAI image generation, directed and selected through user feedback. [Brand record](#branding).
- Kitchen Beats melody: original pattern authored with Codex assistance, 108 BPM, two bars; no commercial-song melody was copied.
- User-captured photos/recordings belong to their respective creators and are not redistributed as bundled Demo assets.

### Design inspiration

- Viola the Bird, Google Arts & Culture: preset playable positions and sliding interaction.
- Apple Liquid Glass visual language.
- User-supplied moodboards: flowing curves, misty pink/blue, iridescent color and fine grain. Original artist/page links were not supplied; add them if identifiable. Reference screenshots are not proof of permission to redistribute artwork.

### AI disclosure

ChatGPT and Claude contributions are described in earlier project records; this session directly records Codex assistance with Swift implementation, debugging, Demo composition, documentation and checks, and OpenAI image generation for new cutouts/branding. Human feedback selected the visual direction. Independent review/testing is reported only where evidence exists.


<a id="demo-assets"></a>

## Demo images and recorded sound sources

Keys, book and spoon images are AI-generated photorealistic transparent cutouts, created for Knickknack using OpenAI image generation. They are not documentary photographs. Cup artwork is unchanged.

### Recorded sound sources

All three recordings are by Joseph SARDIN / BigSoundBank, published under CC0 (public-domain equivalent), verified on each source page. Commercial use, modification and redistribution are permitted.

- `demo_keys.wav`: [Key placed on wooden table #0087](https://bigsoundbank.com/key-placed-on-wooden-table-s0087.html)
- `demo_book.wav`: [Closed book #1, #1410](https://bigsoundbank.com/closed-book-1-s1410.html)
- `demo_spoon.wav`: [Teaspoon placed on a plate #1194](https://bigsoundbank.com/teaspoon-placed-on-a-plate-s1194.html)

Source downloads: `https://bigsoundbank.com/UPLOAD/mp3/{number}.mp3`.
Converted with Apple afconvert to mono 16-bit PCM WAV; extracted one gesture, removed DC offset, normalized peak to -6 dBFS and applied 3 ms / 55 ms edge fades. No synthetic oscillator layer or reverb was added.

Cup sound remains unchanged. `demo_paper.wav` preserves the previous paper sound: the starter's folded paper formerly shared `demo_book.wav`. The bundled resolver handles old saved projects without modifying user recordings.

### Exact excerpts (seconds)

```json
[
  {
    "asset": "keys",
    "source": "0087",
    "start": 0.12,
    "end": 1.05,
    "peakDBFS": -6,
    "fadeInMs": 3,
    "fadeOutMs": 55
  },
  {
    "asset": "spoon",
    "source": "1194",
    "start": 10.4,
    "end": 11.4,
    "peakDBFS": -6,
    "fadeInMs": 3,
    "fadeOutMs": 55
  },
  {
    "asset": "book",
    "source": "1410",
    "start": 0.34,
    "end": 1.15,
    "peakDBFS": -6,
    "fadeInMs": 3,
    "fadeOutMs": 55
  }
]
```


<a id="branding"></a>

## Logo and app identity

Approved logo: dreamy warm ivory/peach double-k, diffused edges, cool blue/mint/lavender and milky-white background, shared fine grain, no embossing or shadow.

- `Branding/Knickknack/knickknack-logo-approved.png`: unchanged 1254 × 1254 approved artwork, generated with the built-in image generation tool.
- App icon: `ObjectOrchestra/Assets.xcassets/AppIcon.appiconset/AppIcon.png`, resized to 1024 × 1024, opaque PNG.
- Display name and permission copy: Knickknack (Debug and Release).
- Internal target and bundle identifier remain unchanged to preserve installed app identity and data.


<a id="presentation"></a>

## Final presentation and demo plan

Suggested 4–5 minute structure; adjust to the teacher's actual time limit.

| Time | Show | Talking point |
|---|---|---|
| 0:00–0:30 | Name/icon and a cup/keys | Knickknack turns small everyday objects into playable instruments. |
| 0:30–1:00 | Play screen | Start with familiar sounds instead of a professional music interface. |
| 1:00–2:00 | Capture a photo and short sound | The object becomes the instrument; photo and audio stay together. |
| 2:00–3:00 | Draw and play | Horizontal position becomes time, vertical position becomes pitch; show the original Kitchen Beats loop. |
| 3:00–3:30 | Save and Library | Collections become albums; saved copies preserve the user's work. |
| 3:30–4:30 | Implementation and reflection | SwiftUI, Vision, AVFoundation/AudioKit; one concrete challenge, AI/source disclosure, current limitations and next steps. |

### Live demo sequence

Before presenting, charge the phone, verify output volume, pre-grant permissions and prepare a quiet object. Keep Kitchen Beats available as a fallback if recording conditions are poor. Demonstrate: Play → add one object → Draw → Save → Library. Do not delete existing user albums to reset the demo.

### Backup recording — pending

Record the same flow on the actual device and check that the audio is captured. The repository does not yet contain this recording. Avoid showing personal photos or notifications.

### Closing slide content

Sources: AudioKit, Pow, Inferno, Lucide, class JSON helper, Joseph SARDIN/BigSoundBank, and disclosed AI assistance. Link to [the sources section](#sources). State remaining testing/provenance gaps accurately; do not claim App Store release or completed peer testing.


<a id="week13"></a>

## Week 13 progress, problems, plans and questions

Draft for the student to copy to the course Wiki; no Wiki changes are made automatically.

### Progress

- Implemented native Play, Draw, capture and album-style Library screens.
- Renamed the app Knickknack and integrated the approved icon and pastel visual direction.
- Added transparent object imagery and real CC0 keys/book/spoon sounds.
- Added an original four-object, two-bar 108 BPM Demo.
- Verified a local Debug iOS Simulator build and model checks; prepared documentation, credits and a testing guide.

### Problems

Background movement needs a real-device visual check. Independent peer testing and a clean setup on another Mac are pending. Some older image/audio source records still need confirmation. Historical prototype screenshots do not prove every current interaction works.

### Plans

Run the peer test, fix observed issues, complete source provenance, record the demo and prepare the final presentation. Submit a tracked repository revision and verify the instructor can access it.

### Questions

What presentation duration and submission format should we use? Is an installed-device/Xcode handoff sufficient for peer testing, or is a TestFlight build expected?

### Links

Repository: https://github.com/zz11022-create/molab-Queena-ObjectOchestra

Use this root README as the project documentation link.


<a id="implementation-history"></a>

## Visual implementation record

<details>
<summary>Read the full historical record</summary>

Historical material: descriptions below reflect their original development stage. The current scope and verification status above take precedence.

> Development history; later dated audit entries supersede earlier visual descriptions. Current delivery status is in [the delivery section](#delivery).

### Knickknack visual implementation

The native SwiftUI implementation uses orchestra-unified-ui.html as its visual reference. No website runtime is embedded. Native safe areas and system sheets adapt to the device; this is not a pixel-identical HTML rendering.

- Play: cool pink mist, open instrument rows, natural cutout images, lower/higher octave selector, multi-touch pitch playing.
- Draw: blue-violet mist, 32 sixteenth-note steps across two bars and 10 pentatonic pitches. Thin 2.75-point yellow/cyan/orange/violet strokes with gradient, 90% opacity and narrow glow. Pitch/time ticks are at the canvas edges, with a local guide while drawing. Playback highlights actual notes.
- Library: mint mist and two-column album collection. Each UUID produces a stable procedural grain/water cover. Rename/delete remain available from the visible menu.
- Add object: native frosted sheet starts at 67% height, can expand for keyboard/accessibility; photo, name and sound groups scroll above a pinned submit button. Existing camera, PhotosPicker, Vision cutout and recording validation remain.
- Existing 16-step saves migrate once: beat positions double; original pitch indices stay unchanged. Older line geometry moves into the lower octave. Existing media files are not modified.

#### Reused sources

- [Inferno](https://github.com/twostraws/Inferno): existing whiteNoise, shimmer and circleWave sources retain their original headers and license in `ObjectOrchestra/Shaders/LICENSE`. New mist/album shaders in OrchestraTextures.metal are original ports of our prototype, not copied from Inferno.
- [Pow](https://github.com/EmergeTools/Pow), MIT: existing dependency retained for haptic feedback and object interaction effects.
- [AudioKit](https://github.com/AudioKit/AudioKit): existing sequencer/audio integration retained.
- [Class JSON demo](https://github.com/molab-itp/06-ImageEditDemoJSON): existing SaveLoadJSON.swift is retained with attribution. Current adjacent SwiftUIDemo only contains introductory state/layout examples; no additional class code was copied in this update.

The sample cup is an AI-generated photographic cutout from the approved mockup, not a photograph supplied by the user. Keys, book and spoon now use generated photographic cutouts; their recorded sounds and provenance are documented in [the demo assets section](#demo-assets). User photos keep their own detail, with restrained saturation and a soft contact shadow.

#### Verification

- arm64 iOS Simulator Debug build passed (Xcode 27).
- Tests/MusicModelChecks.swift passed: snapping, loop duration, legacy JSON decoding and migration, idempotence, JSON roundtrip, and demo coverage.
- Play, Draw, Library and Add object launched on iPhone 17 Pro simulator; actual screenshots were inspected. Draw/Library/Add object screenshots are in DesignQA. Fixed the missing orchestra-switch icon and a submit-footer overlap found during inspection.
- Live camera/microphone and true multi-finger performance need physical iPhone verification. Page screenshots use Debug-only launch arguments; gesture interactions were not automated because the computer-use surface could not access Simulator.

Run model checks: `swiftc ObjectOrchestra/Models/Orchestra.swift Tests/MusicModelChecks.swift -o /tmp/orchestra-model-checks` then `/tmp/orchestra-model-checks`.

#### Prototype alignment correction

Restored numeric pitch buttons, content-sized instrument rows, bottom transport on Play/Library, a single-row Draw toolbar, compact object palette, shared typography and navigation geometry, background wash, and the 67% capture sheet with a separate pinned footer. Tempo is optional in saved JSON (legacy default 90 BPM) and updates playback. The demo recording data remains unchanged, so its discrete notes appear as dots rather than invented drawn curves.

#### Final screenshot reference (December 7)

- Reference: the user's three final Play/Draw/Library screenshots and `orchestra-unified-ui.html`.
- Imported both embedded PNGs verbatim as `reference_cup` and `reference_paper`. The two reference cover PNGs use the prototype's exact 360-pixel algorithm, integer palettes, smooth interpolation and seeded LCG grain for IDs `draft` and `demo`.
- Added the editable Morning table starter once, with the reference's two curves and yellow point. Existing orchestras, photo files and audio files are preserved. Removing the starter does not cause it to be reinstalled. Kitchen Beats remains available.
- Draft/Save state is optional in JSON so old albums still decode. Saving Morning table marks it saved. User-selected existing orchestras are restored normally.
- Matched the section-label minimum content height, transparent Edit control, outline icon weight, selected brush border, photo aspect ratios, initial animation phase/speed, and native safe-area spacing. Shader color output and the Draw wash are calibrated for the native renderer.
- Compiled and inspected all three native pages with the same starter content. Final screenshots are in DesignQA. Dynamic background phase and system status-bar hardware differ from the static browser mockup; no pixel-identical screenshot test is claimed.
- Model checks include starter stroke/object integrity and optional draft-state JSON compatibility.

#### Detailed conformance audit

See [the design audit section](#design-audit) for typography, spacing, component geometry, interaction corrections, motion and verification limits. Main icons now use official Lucide SVG assets rather than approximated paths; license is retained in Licenses/Lucide.txt. Optional pitchSnap/continuousSemitones fields preserve old JSON compatibility. Fractional pitches play through the same AudioKit clock events and AVAudioUnitTimePitch voices.

</details>


<a id="design-audit"></a>

## Detailed design and interaction audit

<details>
<summary>Read the full historical record</summary>

Historical material: descriptions below reflect their original development stage. The current scope and verification status above take precedence.

### Final-prototype audit — December 7, 2026

Reference: final Play / Draw / Library screenshots and the final cascading rules in `orchestra-unified-ui.html`. Values below are logical points, matching CSS pixels at the reference's 390-point width.

#### Visual specification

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

#### Interaction corrections

- Added the reference 230-wide canvas menu and working Pitch snap control. Disabling snap retains fractional semitones for live sound, saved notes and loop playback. Existing JSON remains compatible.
- Tooltip follows the drawing location; introductory canvas cue hides during drawing.
- Playback now includes the reference 32-point light sweep and local note halo. Two runtime screenshots confirmed changing beat/scan positions.
- Save / Saved and Draft / Unsaved changes now distinguish edits made after saving. New projects begin as drafts.
- Added Upload audio and Use demo sound to capture. Imported audio is validated as readable and no longer than five seconds; original extension is preserved when saving.
- Restoring the last selected demo is now supported.

#### Motion

- Background time starts at 6 and advances at 0.35×, as in the prototype.
- Page palette and playback ripple use the prototype's eased response rather than abrupt changes.
- Ripple formula and highlight order restored from the source shader.
- Reduce Motion pauses background drift and disables ripple; resuming avoids restarting the animation phase.
- Native color-space calibration remains in place. A dynamic shader frame is not expected to be pixel-identical to a screenshot captured at another time.

#### Verification and limits

- arm64 iOS Simulator Debug build succeeded.
- Model checks passed: old JSON/migration, snapping, continuous-pitch boundaries and JSON roundtrip, starter integrity.
- Isolated in-memory interaction checks passed: save/edit state, tempo limits, pitch-snap toggling, undo/clear, new/open/delete, restore. No user projects were modified by these checks.
- Inspected runtime screenshots for Play, Draw, Library, settings, capture and playing state.
- Native Simulator is not exposed to the available computer-control tool. These are runtime visual and state-machine checks, not automated tap/drag tests. Live microphone/camera, file-picker selection, multi-finger performance and real-device audio still require device testing.

#### Icon source

Official [Lucide repository](https://github.com/lucide-icons/lucide), downloaded December 7, 2026. SVG color is templated and stroke width adjusted for the prototype. Original ISC/Feather MIT notices are preserved in `Licenses/Lucide.txt`.

#### Sheet layout correction — 2026-12-07

Replaced the oversized capture sections with a compact photo section, inline name field, and a recording control beside its instruction. Both sheets use a single 0.67 detent and the shared tinted material. The orchestra picker now includes cover thumbnails, current selection, and a full-width creation action immediately below its rows.

Validation: Debug iOS Simulator build succeeded. Installed that build and inspected `add-object.png` and `orchestras.png` on iPhone 17 Pro. The initial capture state shows the mic, audio alternatives, and submit footer without scrolling. The picker shows both albums and its creation action without clipping. Photo-selected, keyboard, and recording gesture states were not manually exercised in this pass.

#### Approved component alignment and selection halo — 2026-12-07

Supersedes the compact-form change above: compared with final CSS in orchestra-unified-ui.html (capture rules 390–412 and selected brush rules 209–214). Restored stacked NAME and centered 80 pt microphone, 12 pt section labels, 14 pt group padding, 22 pt group corners, 1 pt borders, 16 pt input and Lucide camera/images icons. Removed the duplicate sheet material and matched its cream-to-blue tint. Native safe-area spacing is adjusted to keep the entire microphone visible at the initial detent; instructions and audio alternatives remain accessible by scrolling the form. The footer stays outside the scrolling form.

User explicitly approved retaining the NEW album-card orchestra picker during this pass; its thumbnails, selection check and full-width creation button are intentionally preserved. Added the prototype's #D7B7C3 50% radial wash with 8 pt blur behind the selected Draw object, inside the existing translucent selection treatment.

Final simulator build succeeded and was installed. Inspected updated add-object.png and draw.png. Gesture interactions, keyboard states and motion fidelity were not manually verified in this pass; this is not a claim of pixel-identical native/browser rendering.

#### Capture screenshot follow-up
Matched the newly supplied 04:24/04:25 references: added both empty-selection labels, restored exact idle instruction, hid the idle timer, restored header/group spacing and adjusted placeholder/disabled colors. Added a DEBUG-only scroll-position preview and inspected both top and bottom states after a successful simulator build. Native disabled styling and material compositing still differ from browser raster output; no pixel-identical claim is made.

#### Edge-attached panels — 2026-12-07
Replaced native floating sheets for capture and orchestra selection with a shared full-width overlay at 67% screen height. Only the top corners are rounded (30 pt); there is no horizontal or bottom presentation inset. The overlay retains the underlying page position, dismisses on backdrop tap or downward handle drag, and routes capture cancellation/completion through an explicit close callback. System camera/photo import presentations remain unchanged.

Orchestra cards retain the approved design: 22 pt horizontal margins, 12 pt inter-card spacing, 22 pt card radius, 1 pt border, 52 pt artwork, 20/16/12 pt title/name/metadata, 48 pt creation button. Build succeeded; installed and visually inspected both updated screenshots on iPhone 17 Pro, confirming full-width edge contact. Dismiss gestures and keyboard were not manually exercised.

</details>


<a id="week10"></a>

## Original Week 10 proposal

<details>
<summary>Read the full historical record</summary>

Historical material: descriptions below reflect their original development stage. The current scope and verification status above take precedence.

### Project Proposal: Object Orchestra

#### Concept

During this semester, I've been learning how to work with photos, audio, and interactive interfaces in SwiftUI. I started thinking about how I could combine these features to create something more playful.

I was interested in the idea that almost everything around us can make a sound, but we don't usually think of everyday objects as musical instruments.

My idea is to create an iOS app called **Object Orchestra**, where users can turn everyday objects into their own musical instruments by taking photos and recording sounds.

Instead of using traditional instruments, users can make music with things they find around them, like coffee cups, keys, books, or anything else that makes an interesting sound.

#### How It Works

Users start by taking or selecting a photo of an object, then recording a short sound made by that object.

The app turns the photo into an interactive sound pad. Whenever users tap the photo, they hear the sound they recorded.

Users can add multiple objects to create their own little orchestra and experiment with different combinations of sounds.

I also want to explore a simple looping feature that allows users to arrange sounds into short rhythms and play them repeatedly.

Users will be able to save their collections and come back to play with them later.

#### Problem & Opportunity

Music creation can feel intimidating for people who don't know how to play instruments or use music production software.

But making sounds is something everyone can do. Even simple objects around us can produce interesting rhythms and textures.

I think there's an opportunity to make music creation more accessible by connecting it to things people already have around them.

Instead of learning complicated music tools, users can start experimenting immediately with familiar objects.

#### Design Goal

My goal is not to build a professional music production app, but to create a fun and intuitive experience that encourages people to experiment with sound.

I want the interaction to be simple enough that users can understand it without much explanation: take a photo, record a sound, and tap to play.

Through this project, I want to explore how SwiftUI, audio recording, and photography can work together to turn everyday objects into playful digital instruments.

If time allows, I would also like to experiment with simple rhythm loops and visual feedback that responds to the sounds.

#### Plans

**Week 11:** Start coding the app. Test audio recording and playback on my iPhone, and build the basic interface for adding objects.

**Week 12:** Complete the main features, including photo selection, sound recording, and interactive sound pads. Test the first working version with users.

**Week 13:** Improve the app based on feedback. Add local saving and experiment with simple rhythm loops if time allows. Prepare the final presentation.

**Week 14:** Final Presentation.

</details>


<a id="week11"></a>

## Historical Week 11 product requirements

<details>
<summary>Read the full historical record</summary>

Historical material: descriptions below reflect their original development stage. The current scope and verification status above take precedence.

> Historical Week 11 planning document; not the current implementation specification.

### Object Orchestra
#### Product Requirements Document (PRD)

**Version:** 0.2 — Decisions Locked
**Platform:** iOS (iPhone), SwiftUI
**Product Type:** Playful music toy
**Timeline:** 4 weeks (Week 11 – Week 14)
**Status:** Week 11 — starter code exists but has not yet been built or run on a device

**Changes since v0.1:** product identity decided (toy, not tool); separate Home page removed; the 8-step grid is replaced by two modes, **Play** (strings) and **Draw** (draw a melody); visual direction turned into concrete rules; leading-silence trimming added; success metrics now have targets; the roadmap now matches the existing code.

---

### 1. Product Overview

##### 1.1 Concept

**Object Orchestra turns everyday objects into instruments you can play right away.**

Users photograph an object, record the sound it makes, and that object joins their orchestra. Each object can then be played like a string instrument, by tapping or sliding across preset notes, or "drawn" into a looping melody on a canvas.

##### 1.2 Product Identity

Object Orchestra is a **sound-collecting music toy**, not a music production tool.

This one decision drives the rest of the PRD:

- No tracks, no BPM settings, no editing timelines.
- Every interaction is designed to **always sound good**: notes are snapped to a pentatonic scale and to a steady beat.
- The outcome is a **replayable orchestra**, not an exported song.

##### 1.3 Inspiration

- **Viola the Bird** (Google Arts & Culture, David Li): playable positions are already laid out for you, so anyone can tap or drag and get music without any skill.
- **Draw-to-music experiments** (e.g. drawing-based music toys): a line you draw *is* the melody, with time running left to right and pitch running up and down.

Object Orchestra combines both ideas with one twist: **the sounds are the user's own recordings of real objects.**

##### 1.4 Core Value

1. **No skill required.** Preset note positions and snapping mean every touch makes music.
2. **Everyday discovery.** Users listen to ordinary objects in a new way.
3. **Play that feels like drawing.** Sliding and drawing replace grids and menus.
4. **Personal.** Every orchestra is made of the user's own objects and sounds.

---

### 2. Problem & Opportunity

##### 2.1 User Problems (hypotheses, to be validated in testing)

- **Music tools are intimidating.** Tracks, grids, and BPM assume musical knowledge.
- **Everyday sounds are ignored.** We hear cups, keys, and pages every day but never use them creatively.
- **Creative apps are slow to reward.** Casual users want a satisfying result within seconds.

##### 2.2 Opportunity

Start from a real object instead of a blank track:

**Real Object → Sound → Instrument → Melody**

---

### 3. Target Users

**Primary — Creative Explorers:** young people who enjoy music, photography, and playful digital experiences, but don't play an instrument or produce music.

**Secondary — Casual Creators:** people who make short videos or social content and enjoy quirky, personal sounds.

**Out of scope for MVP:** children's music education and workshops (possible future direction).

---

### 4. Goals

##### 4.1 Main Goal

A user with no music experience can **turn at least two real objects into instruments and play a melody with them within a few minutes**, without instructions.

##### 4.2 Experience Goals

| Goal | Description |
|---|---|
| Instant play | Something playable is on screen the moment the app opens |
| Instant feedback | A tap sounds immediately, with no audible delay |
| Always sounds good | Scale and beat snapping prevent "wrong" notes |
| Discoverable | Sliding and drawing can be understood by trying them, without reading |
| Ownership | Users can save their orchestra and drawn melody and come back to them |

##### 4.3 Non-Goals

- Professional editing, multitrack mixing, adjustable tempo
- Exporting audio files or sharing
- Online or multiplayer features, accounts, community
- Cloud AI services

---

### 5. Core Experience

##### 5.1 User Journey

**Open → Play the demo → Capture an object → Record → Play → Draw → Save automatically**

1. **Open.** The app opens straight into the Demo Studio. No Home screen, no tutorial, no permission prompts.
2. **Play the demo.** Four real objects are ready. The user taps them and slides across their strings.
3. **Make your own.** Tapping **Make your own** creates a new orchestra and opens the capture flow immediately.
4. **Capture.** The user takes a photo (or picks one from the library) and names the object.
5. **Record.** The user records up to 5 seconds, listens back, and re-records if needed. Silence at the start of the recording is trimmed automatically.
6. **Play.** The object appears in the Studio with its own string of notes.
7. **Draw.** The user switches to Draw, picks an object as a brush, and draws a melody that loops.
8. **Save.** Changes are saved automatically. The orchestra can be reopened from the Library.

##### 5.2 First-Time Experience

- The first screen is the Demo Studio. The objects gently float and pulse to invite a tap.
- One subtle hint appears on the first launch only: *"Tap an object. Slide across the dots."* It disappears after the first touch.
- The microphone permission is requested only when the user records for the first time.

**Principle: understanding should come from doing, not from reading.**

---

### 6. Information Architecture

Three screens. There is no separate Home screen.

| Screen | Purpose | Main contents |
|---|---|---|
| **Studio** | Play and compose (the app's main screen) | Object lanes, Play / Draw switch, orchestra name, Library button |
| **Capture** (sheet) | Turn an object into an instrument | Camera / photo library, name, record, preview, add |
| **Library** (sheet) | Manage orchestras | List, open, rename, delete, new orchestra, demo |

##### Navigation

```
App launch
└── Studio  (Demo on first launch; afterwards, the last opened orchestra)
    ├── Play / Draw  (mode switch inside the Studio)
    ├── "+" empty lane      → Capture (sheet) → back to Studio
    ├── "Make your own" (demo only) → new orchestra → Capture
    └── Library button      → Library (sheet)
                               ├── Open orchestra → Studio
                               ├── New orchestra  → Studio (empty)
                               └── Demo           → Studio (demo)
```

---

### 7. Functional Requirements

#### 7.1 Studio

The Studio is the heart of the app. An orchestra holds **up to 4 objects**, each shown as a **lane**.

##### 7.1.1 Play Mode (default)

Each lane contains:

- **The object.** The photo (or cutout sticker) and its name, floating on the left.
- **A string.** A soft glowing line with **5 note dots** to the right of the object.

| Action | Result |
|---|---|
| Tap object | Plays the original recording |
| Tap a dot | Plays the recording shifted to that dot's pitch |
| Slide across dots | Plays each dot as the finger passes it, producing a melody |
| Slide across several lanes | Notes from different objects mix freely |
| Long-press object | Rename or delete |

**Pitch rule:** the 5 dots follow a major pentatonic scale relative to the original recording: **0, +2, +4, +7, +9 semitones**. Any order of notes sounds pleasant.

**Responsiveness:** sounds must retrigger rapidly. Tapping the same dot again restarts it, and different dots can overlap (polyphony of at least 8 simultaneous voices).

**Empty lanes** show a dashed outline and a "+" that opens Capture.

##### 7.1.2 Draw Mode

The lanes collapse and a canvas fills the Studio. The objects move to a **brush palette** along the bottom.

- **Axes:** left to right is time (one loop = **16 steps**, 2 bars at a fixed 90 BPM). Top to bottom is pitch (**the same 5 pentatonic notes**, highest at the top).
- **Drawing:** the user chooses an object as the brush, then draws with a finger. The stroke takes the object's color and a soft, grainy brush texture.
- **Snapping:** the stroke is sampled once per step column. Each sampled column becomes one note at the nearest pitch row. A long line becomes a run of notes; short dashes and dots become sparse rhythms. The original stroke shape is still drawn, so it looks hand-drawn while sounding in time.
- **Playback:** a playhead sweeps left to right and loops. When it crosses a note, that object plays at that pitch, and the stroke glows at that point.
- **Controls:** Play / Stop, Undo last stroke, Clear canvas.
- **Overlaps:** lines may overlap. On each step, every object/pitch pair plays at most once, so overlapping lines never double up.

**MVP fallback (P0):** if pitch shifting is not ready, Draw ignores vertical position and every note plays at the original pitch. The interaction stays the same; only the pitch information is dropped.

##### 7.1.3 Visual Feedback

Whenever a sound plays:

- The object scales up slightly (about 1.08×) and bounces back with a spring animation.
- A soft glow blooms behind it in its color.
- The dot or stroke segment that was triggered lights up.
- Light haptic feedback (P1).

All motion respects iOS **Reduce Motion**: the bounce is replaced with a simple glow.

#### 7.2 Capture

**FR-01 Photo**
- Take a photo with the camera (P1) or pick one from the library (P0).
- Show a preview; the photo can be changed.
- Images are center-cropped to a square.
- **Subject cutout (done):** after a photo is chosen, Apple's on-device Vision framework (`VNGenerateForegroundInstanceMaskRequest`, iOS 17+) lifts the object out of its background so it floats like a sticker, saved as a transparent PNG. A switch lets the user keep the full photo instead. If no object is found (or on the Simulator), the app falls back to a circular crop of the full photo.

**FR-02 Name**
- A short name (up to 16 characters), e.g. Cup, Keys, Book.
- If left empty, the default is "Object 1", "Object 2", and so on.

**FR-03 Record**
- Use the iPhone microphone; maximum length 5 seconds.
- Start / Stop / Re-record.
- While recording: a pulsing ring around the record button, a live level meter, and a countdown.

**FR-04 Trim leading silence (P0)**
- When a sound is loaded, find the first sample above a loudness threshold (about −40 dBFS) and cut everything before it.
- Playback always starts at the attack, so a tap sounds immediately. (Trimming happens on load, so nothing extra is stored.)
- Trailing silence after the sound decays is also trimmed.

**FR-05 Preview & Add**
- Play the trimmed recording.
- **Add to orchestra** saves the photo, name, and audio, then returns to the Studio with the new object playing its sound once as a "hello".

**Error handling**
- Microphone denied: show a clear message with an **Open Settings** button.
- The user can't add an object until both a photo and a recording exist.
- Recording too quiet (no sample above the threshold): *"We couldn't hear anything. Try again closer to the mic."*
- A failed save shows an error and does not create the object.
- Cancelling discards temporary files.

#### 7.3 Library

- List orchestras, showing name, object thumbnails, and last-edited date.
- Open, rename, delete (with confirmation), and create a new orchestra.
- The Demo is always pinned at the top. It can be played and drawn on but **not modified permanently**; edits reset when the user leaves. **Make your own** is the way to start building.

#### 7.4 Demo Orchestra

- 4 real objects, **photographed and recorded by the designer** (replacing the current synthesized WAVs and emoji), e.g. ceramic mug, keys, glass jar, book.
- Choose objects with distinct timbres: one clear pitched sound, one bright metallic sound, one low thud, and one textured sound.
- Includes a pre-drawn Draw melody, so the demo shows what Draw can do.

#### 7.5 Persistence

- Changes save automatically (no Save button).
- The app reopens the last opened orchestra.

---

### 8. Data Model

```swift
struct SoundObject: Codable, Identifiable {
    var id: UUID
    var name: String
    var colorIndex: Int          // index into the palette
    var photoFile: String        // in Documents/Media
    var cutoutFile: String?      // P1
    var soundFile: String
    var symbol: String           // fallback icon when there is no photo (demo placeholders)
    var isBundled: Bool          // demo assets
}

struct Note: Codable, Hashable {
    var step: Int                // 0...15
    var pitchIndex: Int          // 0...4 (pentatonic degree)
}

struct Stroke: Codable, Identifiable {
    var id: UUID
    var objectID: UUID
    var points: [CGPoint]        // normalized 0...1, used for redrawing
    var notes: [Note]            // derived by snapping, used for playback
}

struct Orchestra: Codable, Identifiable {
    var id: UUID
    var name: String
    var createdAt: Date
    var updatedAt: Date
    var objects: [SoundObject]   // max 4
    var strokes: [Stroke]
    var isDemo: Bool
}
```

Storage: an orchestra index in `Documents/orchestras.json`, with media files in `Documents/Media/`.

**Migration from the starter code:** `SoundPad.steps: [Bool]` (8 steps) is replaced by `Orchestra.strokes`. `emoji` is removed, since demo objects now use real photos.

---

### 9. Visual & Interaction Direction

Based on the five mood-board references: a grainy pastel cat, a soft-focus flower, blurred tulips, a butterfly on a fingertip, and floating apples with sparkles.

##### 9.1 What the references share

- **Airbrushed grain.** Gradients are built from fine stippled noise, not smooth digital blends.
- **Soft focus.** Edges dissolve into the background.
- **A single floating subject** on a calm, mostly empty background.
- **Small highlights.** Tiny sparkles and stars, plus a soft glow where light hits.
- **Limited palette per scene:** warm cream paired with one or two cool or warm accents.

##### 9.2 Palette (starting values, tune on device)

| Role | Name | Hex |
|---|---|---|
| Background | Warm Cream | `#F6EFE4` |
| Object color 1 | Soft Peach | `#F4C2A1` |
| Object color 2 | Powder Blue | `#A9C8EC` |
| Object color 3 | Lavender | `#C9C3EC` |
| Object color 4 | Blush Pink | `#F2C4CE` |
| Accent / glow | Light Aqua | `#A8DDD6` |
| Text & icons | Ink Blue | `#2E3F7A` |
| Night variant background | Sea Blue | `#3F7FA6` |

##### 9.3 Rules

1. **Grain lives in the background and the glows.** Apply a tiled noise texture at low opacity over the background gradients and glow blooms.
2. **Things you touch stay sharp.** Objects, dots, buttons, and text are never blurred. Blur and grain are atmosphere, never information.
3. **Soft but legible.** Text uses Ink Blue on Cream (meets WCAG AA contrast). Touch targets are at least 44 × 44 pt.
4. **Objects float.** Each object bobs slowly (about 2–3 pt, 3–4 s period, out of phase with the others), with a soft colored shadow-glow beneath.
5. **Sparkles reward actions.** Small star particles appear when an object is added and occasionally when a Draw loop completes. Use them sparingly.
6. **Typography.** Use a rounded system font (SF Pro Rounded) for the UI and a characterful, lightweight display weight for orchestra names. Keep labels to one or two words.

##### 9.4 Studio Layout

The Studio uses **structured lanes with a floating feel**. The four lanes give a clear structure and make sliding precise, while the floating objects, grain, and glow make it feel dreamy rather than like a mixing console.

---

### 10. MVP Scope

##### P0 — Must Have (stable by Week 13)

| Feature |
|---|
| App builds and runs on a real iPhone |
| Opens directly into the Demo Studio, with real photos and recordings |
| Capture: photo library, name, record, preview, add |
| Leading-silence trimming |
| Play mode: tap an object to play its original sound, low latency, rapid retrigger |
| Up to 4 objects per orchestra |
| Draw mode: brush palette, drawing, 16-step snapping, looping playhead (pitch optional) |
| Autosave, Library (open / rename / delete / new) |
| Microphone permission and error states |
| Visual system v1: palette, grain background, floating objects, tap glow and bounce |

##### P1 — Should Have

| Feature |
|---|
| Pentatonic pitch: 5 dots per string in Play, vertical pitch in Draw |
| Slide-to-play across dots and lanes |
| In-app camera |
| Haptics |
| Subject cutout (Vision) |
| Sparkle particles, glow along strokes during playback |
| Trailing-silence trimming |

##### P2 — Future

Export and share a loop as video or audio · adjustable tempo · more scales · more than 4 objects · collaboration · AI suggestions · 3D objects

---

### 11. Technical Approach

| Area | Technology |
|---|---|
| UI, navigation, animation | SwiftUI (`NavigationStack`, sheets, `Canvas`, spring animations) |
| Photos | `PhotosPicker`; camera via `UIImagePickerController` wrapped in `UIViewControllerRepresentable` (P1) |
| Recording | `AVAudioRecorder` with a play-and-record session (as in class example 06-Voice-Recorder) |
| Playback | `AVAudioEngine` voices per object: 4 × `AVAudioPlayerNode` → `AVAudioUnitTimePitch` (pitch shifts by pentatonic semitones without changing length). AudioKit is used for the loop sequencer. |
| Silence trim | Read the file into an `AVAudioPCMBuffer` and scan for the first sample above the threshold |
| Drawing | SwiftUI `DragGesture` + `Canvas`; points stored normalized |
| Loop timing | **AudioKit** `AppleSequencer` (Apple MusicPlayer) with a `MIDICallbackInstrument`; steadier than a `Timer` |
| Cutout (P1) | Vision `VNGenerateForegroundInstanceMaskRequest`, on-device |
| Storage | `Codable` JSON via the class helper `SaveLoadJSON.swift` (06-ImageEditDemoJSON), media files in Documents, last orchestra in `@AppStorage` |
| Haptics & effects | **Pow** (EmergeTools, open source, Swift Package): ping rings and haptics when an object plays, sparkles when one is added, a shine each time the loop wraps |
| Glass UI | **Liquid Glass** (iOS 26 `glassEffect`, `GlassEffectContainer`, `.glass` button styles) for controls; frosted material fallback on iOS 17–25 |
| Shaders | **Inferno** Metal shaders (Paul Hudson, MIT), copied into `Shaders/`: `whiteNoise` (background grain), `shimmer` (loop button while playing), `circleWave` (rings while recording) |

**Why AudioKit instead of `AVAudioPlayer`:** the class's `AVAudioPlayer` can't shift pitch or play many short sounds at once. `AVAudioEngine` player nodes with time-pitch do both, and AudioKit's sequencer (recommended in class) keeps the loop in time.

##### Constraints

- Must run on a real iPhone (iOS 17+).
- No login, no network, no external AI services.
- Third-party code: AudioKit (audio, recommended in class) and Pow (effects) as Swift Packages, plus three Inferno shader files. Data flow uses the iOS 17 `@Observable` model taught in class.

##### Risks & Mitigations

| Risk | Mitigation |
|---|---|
| Starter code has never been compiled | Build it on day 1 of Week 11 and fix errors first |
| Audio session conflicts between recording and playback | Use one shared engine; set the session category to `.playAndRecord` with `.defaultToSpeaker` |
| Latency or artifacts when retriggering | Use a player-node pool, preloaded buffers, and `startOffset` trimming |
| Pitch shifting sounds bad on some recordings | Limit the range to +9 semitones; test with the demo objects early |
| Loop timing | Handled by AudioKit's `AppleSequencer`; visuals update on the main thread a few ms later |
| Grain and glow hurt frame rate | Render the noise texture once and reuse it; limit glows to the active object |

---

### 12. Positioning & Business Model

##### 12.1 Positioning

**A playful music toy that turns everyday objects into instruments anyone can play.**

**References:**
- Koala Sampler and Ableton Note (mic sampling)
- Incredibox and LOOPIMAL (playful composition)
- Viola the Bird (playable without skill)

**Difference:** the instruments are photos of your own real objects, and playing them feels like sliding and drawing, not editing tracks.

**Realistic ambition:** a small, polished indie app with a distinctive visual identity, not a mass-market platform.

##### 12.2 Business Models (all three to be explored after the course)

| Model | How it works | Market reference |
|---|---|---|
| **A. Paid app** | One-time purchase at about $2.99–4.99. No account, no ads, works offline. | Incredibox (paid music toy, 2M+ sales across stores) |
| **B. Freemium + in-app purchases** | The core toy (4 objects, Play, Draw) is free. Unlocks are one-time purchases: extra scales, visual themes and brush textures, more than 4 objects, video export. | Koala Sampler ($4.99 + optional upgrades and sound packs) |
| **C. Education & installations** | Custom versions for children's music classes, creative workshops, and museum or gallery installations. | Kids' creative apps; Google Arts & Culture experiments |

Models A and B are mutually exclusive at launch: pick one for the App Store listing (recommended: start with A for simplicity, move to B if downloads are high but conversions are low). Model C runs alongside either.

**What is sold is never the user's sounds.** Since sounds come from the user, paid content is about *ways to play* (scales, modes), *looks* (themes, brushes), and *sharing* (export).

##### 12.3 Prerequisites Before Monetizing

1. **Share / export:** export a 10–15 s video of the orchestra playing its loop. This is the main growth channel for a music toy, so it comes before any paywall.
2. **Retention check:** do test users come back after a week?
3. **Willingness to pay:** during usability tests, ask "What would you pay for this?" and record the answers.
4. **Kids' version:** if Model C targets children, it must follow children's-privacy rules (COPPA, App Store Kids Category): no third-party analytics or ads, and a parental gate on purchases.

##### 12.4 Risks

- **Novelty fades:** toy apps are often opened a few times and then forgotten. Scales, themes, and sharing are the counter-measures.
- **Easy to copy:** the core mechanic is simple. The moat is the visual identity and the complete "object → instrument" experience.
- **Little sellable content:** unlike Incredibox, there is no studio-made sound content to sell.

---

### 13. Success Metrics & Validation

##### 13.1 Targets

| Metric | Target |
|---|---|
| Time to first sound (cold open → first tap with sound) | ≤ 5 s for 5/5 users |
| Creates a first object without help | ≥ 4/5 users |
| Discovers slide-to-play without being told | ≥ 3/5 users |
| Understands Draw (draws something and presses Play) without help | ≥ 3/5 users |
| Adds a second object on their own initiative | ≥ 3/5 users |
| Perceived tap latency ("does it feel instant?") | No user reports a delay |

##### 13.2 Test Plan

- **Round 1 (end of Week 12):** 5 classmates, P0 build.
- **Round 2 (Week 14, quick check):** 3 users, to verify the fixes.

Tasks, given without any explanation:
1. Open the app and play something.
2. Make your own instrument from an object on the table.
3. Add a second object and play them together.
4. Make a melody that plays by itself.
5. Close the app, reopen it, and find your orchestra.

Record completion, time, points of confusion, and quotes.

---

### 14. Roadmap

##### Week 11 — Foundation (current week)
- Build the starter project in Xcode, run it on an iPhone, and fix compile errors.
- **Audio spike:** replace `AVAudioPlayer` with `AVAudioEngine`; test retrigger latency and pitch shifting on device.
- Implement leading-silence trimming.
- Photograph and record the 4 real demo objects.
- Remove the Home screen; the app launches into the Studio.

##### Week 12 — Functional MVP
- Restructure the Studio into lanes (Play mode, tap only).
- Draw mode P0: canvas, brush palette, snapping, looping playhead, save and load strokes.
- Update the data model (strokes replace steps).
- Visual system v1: palette, grain background, floating objects, glow and bounce.
- **Usability test round 1.**

##### Week 13 — Play & Polish
- Fix issues found in testing.
- P1: pentatonic pitch on strings and in Draw, slide-to-play.
- P1: in-app camera, haptics, sparkles; cutout if time allows.

##### Week 14 — Final
- Bug fixes, device testing, quick test round 2.
- Final demo orchestra and a recorded demo video as backup.
- Presentation.

---

### 15. Open Questions (minor)

1. **Tempo.** Is 90 BPM right for most object sounds? Try 80–100 during Week 12.
2. **Draw eraser.** Is Undo + Clear enough, or do users want to erase a single stroke? Decide after round 1.
3. **Recording longer sounds.** Should Play cut sounds off when the finger lifts, or let them ring? Default: let them ring.

---

### 16. Definition of Done

- [ ] App launches on an iPhone directly into a playable Demo Studio.
- [ ] Demo uses real photos and real recordings.
- [ ] User can photograph or choose an object, name it, record, preview, and add it.
- [ ] Tapping an object plays its sound with no noticeable delay.
- [ ] Up to 4 objects can be played together.
- [ ] User can draw a melody in Draw mode, and it loops in time.
- [ ] Orchestras save automatically and can be reopened from the Library.
- [ ] The visual style follows Section 9 (palette, grain, floating, glow).
- [ ] Tested with 5 real users; key issues fixed.

**MVP goal: a user turns at least two real objects into instruments and plays and draws a melody with them, without instructions.**

---

*The world is full of instruments. You just have to find them.*

</details>
