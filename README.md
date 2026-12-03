# Object Orchestra

**Turn everyday objects into instruments.** Photograph an object, record the sound it makes, then play it like a string instrument or draw a melody that loops.

Final project for Mobile App Development Lab (molab, ITP, Fall 2026). See [PRD.md](PRD.md) for the full product requirements.

## How to run

1. Open `ObjectOrchestra.xcodeproj` in **Xcode 27**.
2. Wait for the Swift packages (**AudioKit**, **Pow**) to download (File → Packages → Resolve Package Versions if needed).
3. If Xcode asks to download the **Metal Toolchain**, choose Download & Install (needed for the shaders).
4. Choose your Team under Signing & Capabilities, connect an iPhone and press Run.
5. Allow microphone access the first time you record.

Liquid Glass appears on iOS 26 and later; earlier systems (iOS 17+) get a frosted fallback.

## What's in the app

| Screen | What it does |
|---|---|
| **Play** | Each object is a tinted glass orb on a frosted card with 5 pentatonic note dots. Tap the orb for the original sound, tap or slide across the dots to play a melody. Several fingers at once. |
| **Draw** | Pick an object as a brush and draw. Left → right is time (16 steps), up → down is pitch. Lines snap to the beat and the scale, then loop. |
| **Add an object** | Three steps: photo (camera or library; the object is cut out of its background automatically, with a switch to keep the full photo), name, sound (up to 5 s; silence is trimmed). |
| **Library** | Open, rename, delete orchestras. Changes save automatically. |

## Project structure

```text
ObjectOrchestra/
├── ObjectOrchestraApp.swift      # @main; @Observable models in @State, shared with .environment
├── Models/Orchestra.swift        # Orchestra, SoundObject, Stroke, Note; demo orchestra; music rules
├── Services/
│   ├── OrchestraLibrary.swift    # orchestras, photo/audio files, autosave
│   ├── SaveLoadJSON.swift        # class helper: saveJSON / loadJSON (06-ImageEditDemoJSON)
│   ├── SoundEngine.swift         # AVAudioEngine players + time-pitch (playback), AVAudioRecorder (recording)
│   ├── LoopClock.swift           # AudioKit AppleSequencer that plays the drawn loop
│   └── SubjectLifter.swift       # Vision: cuts the object out of its photo
├── Views/
│   ├── RootView.swift            # opens the Studio; remembers last orchestra with @AppStorage
│   ├── StudioView.swift          # header, Play/Draw glass picker, glass bottom bar
│   ├── PlayView.swift            # lanes, glass orbs, multi-touch strings
│   ├── DrawView.swift            # Canvas drawing and playhead
│   ├── CreateSoundView.swift     # 3-step capture, camera, recording waves
│   ├── LibraryView.swift         # saved orchestras
│   └── Theme.swift               # colours, type, Liquid Glass helpers, grain background
├── Shaders/                      # Inferno Metal shaders (see credits)
└── Resources/                    # demo sounds
```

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

## Credits

**Open-source code**
- [AudioKit](https://github.com/AudioKit/AudioKit) (MIT): `AppleSequencer`, `MIDICallbackInstrument`. Swift Package.
- [Pow](https://github.com/EmergeTools/Pow) by Emerge Tools (MIT): ping, spray, shine and haptic change effects. Swift Package.
- [Inferno](https://github.com/twostraws/Inferno) by Paul Hudson (MIT): `WhiteNoise.metal`, `Shimmer.metal`, `CircleWaveTransformation.metal`, copied into `Shaders/` with their original headers.
- `SaveLoadJSON.swift` from the class example [06-ImageEditDemoJSON](https://github.com/molab-itp/06-ImageEditDemoJSON) by John Henry Thompson.

**Design references**
- Viola the Bird (Google Arts & Culture) for "fixed positions, play by sliding".
- Culet (classmate Olivia Qiu's project, [repo](https://github.com/OliviaQiu779/molab-olivia-live-activity)) for type scale, radii and spacing values.
- Apple's Liquid Glass guidelines.

**AI use** (per the course AI statement)
- ChatGPT: first draft of the PRD and the original starter code.
- Claude (Anthropic): PRD revision, code review and rewrites (audio engine, Play/Draw interaction, Liquid Glass styling, AudioKit and @Observable migration), app icon generation, design mockups. All AI-written code was read, built and tested on device by me; design decisions were mine.
