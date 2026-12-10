> Historical Week 11 planning document; not the current implementation specification.

# Object Orchestra
## Product Requirements Document (PRD)

**Version:** 0.2 — Decisions Locked
**Platform:** iOS (iPhone), SwiftUI
**Product Type:** Playful music toy
**Timeline:** 4 weeks (Week 11 – Week 14)
**Status:** Week 11 — starter code exists but has not yet been built or run on a device

**Changes since v0.1:** product identity decided (toy, not tool); separate Home page removed; the 8-step grid is replaced by two modes, **Play** (strings) and **Draw** (draw a melody); visual direction turned into concrete rules; leading-silence trimming added; success metrics now have targets; the roadmap now matches the existing code.

---

# 1. Product Overview

### 1.1 Concept

**Object Orchestra turns everyday objects into instruments you can play right away.**

Users photograph an object, record the sound it makes, and that object joins their orchestra. Each object can then be played like a string instrument, by tapping or sliding across preset notes, or "drawn" into a looping melody on a canvas.

### 1.2 Product Identity

Object Orchestra is a **sound-collecting music toy**, not a music production tool.

This one decision drives the rest of the PRD:

- No tracks, no BPM settings, no editing timelines.
- Every interaction is designed to **always sound good**: notes are snapped to a pentatonic scale and to a steady beat.
- The outcome is a **replayable orchestra**, not an exported song.

### 1.3 Inspiration

- **Viola the Bird** (Google Arts & Culture, David Li): playable positions are already laid out for you, so anyone can tap or drag and get music without any skill.
- **Draw-to-music experiments** (e.g. drawing-based music toys): a line you draw *is* the melody, with time running left to right and pitch running up and down.

Object Orchestra combines both ideas with one twist: **the sounds are the user's own recordings of real objects.**

### 1.4 Core Value

1. **No skill required.** Preset note positions and snapping mean every touch makes music.
2. **Everyday discovery.** Users listen to ordinary objects in a new way.
3. **Play that feels like drawing.** Sliding and drawing replace grids and menus.
4. **Personal.** Every orchestra is made of the user's own objects and sounds.

---

# 2. Problem & Opportunity

### 2.1 User Problems (hypotheses, to be validated in testing)

- **Music tools are intimidating.** Tracks, grids, and BPM assume musical knowledge.
- **Everyday sounds are ignored.** We hear cups, keys, and pages every day but never use them creatively.
- **Creative apps are slow to reward.** Casual users want a satisfying result within seconds.

### 2.2 Opportunity

Start from a real object instead of a blank track:

**Real Object → Sound → Instrument → Melody**

---

# 3. Target Users

**Primary — Creative Explorers:** young people who enjoy music, photography, and playful digital experiences, but don't play an instrument or produce music.

**Secondary — Casual Creators:** people who make short videos or social content and enjoy quirky, personal sounds.

**Out of scope for MVP:** children's music education and workshops (possible future direction).

---

# 4. Goals

### 4.1 Main Goal

A user with no music experience can **turn at least two real objects into instruments and play a melody with them within a few minutes**, without instructions.

### 4.2 Experience Goals

| Goal | Description |
|---|---|
| Instant play | Something playable is on screen the moment the app opens |
| Instant feedback | A tap sounds immediately, with no audible delay |
| Always sounds good | Scale and beat snapping prevent "wrong" notes |
| Discoverable | Sliding and drawing can be understood by trying them, without reading |
| Ownership | Users can save their orchestra and drawn melody and come back to them |

### 4.3 Non-Goals

- Professional editing, multitrack mixing, adjustable tempo
- Exporting audio files or sharing
- Online or multiplayer features, accounts, community
- Cloud AI services

---

# 5. Core Experience

### 5.1 User Journey

**Open → Play the demo → Capture an object → Record → Play → Draw → Save automatically**

1. **Open.** The app opens straight into the Demo Studio. No Home screen, no tutorial, no permission prompts.
2. **Play the demo.** Four real objects are ready. The user taps them and slides across their strings.
3. **Make your own.** Tapping **Make your own** creates a new orchestra and opens the capture flow immediately.
4. **Capture.** The user takes a photo (or picks one from the library) and names the object.
5. **Record.** The user records up to 5 seconds, listens back, and re-records if needed. Silence at the start of the recording is trimmed automatically.
6. **Play.** The object appears in the Studio with its own string of notes.
7. **Draw.** The user switches to Draw, picks an object as a brush, and draws a melody that loops.
8. **Save.** Changes are saved automatically. The orchestra can be reopened from the Library.

### 5.2 First-Time Experience

- The first screen is the Demo Studio. The objects gently float and pulse to invite a tap.
- One subtle hint appears on the first launch only: *"Tap an object. Slide across the dots."* It disappears after the first touch.
- The microphone permission is requested only when the user records for the first time.

**Principle: understanding should come from doing, not from reading.**

---

# 6. Information Architecture

Three screens. There is no separate Home screen.

| Screen | Purpose | Main contents |
|---|---|---|
| **Studio** | Play and compose (the app's main screen) | Object lanes, Play / Draw switch, orchestra name, Library button |
| **Capture** (sheet) | Turn an object into an instrument | Camera / photo library, name, record, preview, add |
| **Library** (sheet) | Manage orchestras | List, open, rename, delete, new orchestra, demo |

### Navigation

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

# 7. Functional Requirements

## 7.1 Studio

The Studio is the heart of the app. An orchestra holds **up to 4 objects**, each shown as a **lane**.

### 7.1.1 Play Mode (default)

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

### 7.1.2 Draw Mode

The lanes collapse and a canvas fills the Studio. The objects move to a **brush palette** along the bottom.

- **Axes:** left to right is time (one loop = **16 steps**, 2 bars at a fixed 90 BPM). Top to bottom is pitch (**the same 5 pentatonic notes**, highest at the top).
- **Drawing:** the user chooses an object as the brush, then draws with a finger. The stroke takes the object's color and a soft, grainy brush texture.
- **Snapping:** the stroke is sampled once per step column. Each sampled column becomes one note at the nearest pitch row. A long line becomes a run of notes; short dashes and dots become sparse rhythms. The original stroke shape is still drawn, so it looks hand-drawn while sounding in time.
- **Playback:** a playhead sweeps left to right and loops. When it crosses a note, that object plays at that pitch, and the stroke glows at that point.
- **Controls:** Play / Stop, Undo last stroke, Clear canvas.
- **Overlaps:** lines may overlap. On each step, every object/pitch pair plays at most once, so overlapping lines never double up.

**MVP fallback (P0):** if pitch shifting is not ready, Draw ignores vertical position and every note plays at the original pitch. The interaction stays the same; only the pitch information is dropped.

### 7.1.3 Visual Feedback

Whenever a sound plays:

- The object scales up slightly (about 1.08×) and bounces back with a spring animation.
- A soft glow blooms behind it in its color.
- The dot or stroke segment that was triggered lights up.
- Light haptic feedback (P1).

All motion respects iOS **Reduce Motion**: the bounce is replaced with a simple glow.

## 7.2 Capture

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

## 7.3 Library

- List orchestras, showing name, object thumbnails, and last-edited date.
- Open, rename, delete (with confirmation), and create a new orchestra.
- The Demo is always pinned at the top. It can be played and drawn on but **not modified permanently**; edits reset when the user leaves. **Make your own** is the way to start building.

## 7.4 Demo Orchestra

- 4 real objects, **photographed and recorded by the designer** (replacing the current synthesized WAVs and emoji), e.g. ceramic mug, keys, glass jar, book.
- Choose objects with distinct timbres: one clear pitched sound, one bright metallic sound, one low thud, and one textured sound.
- Includes a pre-drawn Draw melody, so the demo shows what Draw can do.

## 7.5 Persistence

- Changes save automatically (no Save button).
- The app reopens the last opened orchestra.

---

# 8. Data Model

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

# 9. Visual & Interaction Direction

Based on the five mood-board references: a grainy pastel cat, a soft-focus flower, blurred tulips, a butterfly on a fingertip, and floating apples with sparkles.

### 9.1 What the references share

- **Airbrushed grain.** Gradients are built from fine stippled noise, not smooth digital blends.
- **Soft focus.** Edges dissolve into the background.
- **A single floating subject** on a calm, mostly empty background.
- **Small highlights.** Tiny sparkles and stars, plus a soft glow where light hits.
- **Limited palette per scene:** warm cream paired with one or two cool or warm accents.

### 9.2 Palette (starting values, tune on device)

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

### 9.3 Rules

1. **Grain lives in the background and the glows.** Apply a tiled noise texture at low opacity over the background gradients and glow blooms.
2. **Things you touch stay sharp.** Objects, dots, buttons, and text are never blurred. Blur and grain are atmosphere, never information.
3. **Soft but legible.** Text uses Ink Blue on Cream (meets WCAG AA contrast). Touch targets are at least 44 × 44 pt.
4. **Objects float.** Each object bobs slowly (about 2–3 pt, 3–4 s period, out of phase with the others), with a soft colored shadow-glow beneath.
5. **Sparkles reward actions.** Small star particles appear when an object is added and occasionally when a Draw loop completes. Use them sparingly.
6. **Typography.** Use a rounded system font (SF Pro Rounded) for the UI and a characterful, lightweight display weight for orchestra names. Keep labels to one or two words.

### 9.4 Studio Layout

The Studio uses **structured lanes with a floating feel**. The four lanes give a clear structure and make sliding precise, while the floating objects, grain, and glow make it feel dreamy rather than like a mixing console.

---

# 10. MVP Scope

### P0 — Must Have (stable by Week 13)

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

### P1 — Should Have

| Feature |
|---|
| Pentatonic pitch: 5 dots per string in Play, vertical pitch in Draw |
| Slide-to-play across dots and lanes |
| In-app camera |
| Haptics |
| Subject cutout (Vision) |
| Sparkle particles, glow along strokes during playback |
| Trailing-silence trimming |

### P2 — Future

Export and share a loop as video or audio · adjustable tempo · more scales · more than 4 objects · collaboration · AI suggestions · 3D objects

---

# 11. Technical Approach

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

### Constraints

- Must run on a real iPhone (iOS 17+).
- No login, no network, no external AI services.
- Third-party code: AudioKit (audio, recommended in class) and Pow (effects) as Swift Packages, plus three Inferno shader files. Data flow uses the iOS 17 `@Observable` model taught in class.

### Risks & Mitigations

| Risk | Mitigation |
|---|---|
| Starter code has never been compiled | Build it on day 1 of Week 11 and fix errors first |
| Audio session conflicts between recording and playback | Use one shared engine; set the session category to `.playAndRecord` with `.defaultToSpeaker` |
| Latency or artifacts when retriggering | Use a player-node pool, preloaded buffers, and `startOffset` trimming |
| Pitch shifting sounds bad on some recordings | Limit the range to +9 semitones; test with the demo objects early |
| Loop timing | Handled by AudioKit's `AppleSequencer`; visuals update on the main thread a few ms later |
| Grain and glow hurt frame rate | Render the noise texture once and reuse it; limit glows to the active object |

---

# 12. Positioning & Business Model

### 12.1 Positioning

**A playful music toy that turns everyday objects into instruments anyone can play.**

**References:**
- Koala Sampler and Ableton Note (mic sampling)
- Incredibox and LOOPIMAL (playful composition)
- Viola the Bird (playable without skill)

**Difference:** the instruments are photos of your own real objects, and playing them feels like sliding and drawing, not editing tracks.

**Realistic ambition:** a small, polished indie app with a distinctive visual identity, not a mass-market platform.

### 12.2 Business Models (all three to be explored after the course)

| Model | How it works | Market reference |
|---|---|---|
| **A. Paid app** | One-time purchase at about $2.99–4.99. No account, no ads, works offline. | Incredibox (paid music toy, 2M+ sales across stores) |
| **B. Freemium + in-app purchases** | The core toy (4 objects, Play, Draw) is free. Unlocks are one-time purchases: extra scales, visual themes and brush textures, more than 4 objects, video export. | Koala Sampler ($4.99 + optional upgrades and sound packs) |
| **C. Education & installations** | Custom versions for children's music classes, creative workshops, and museum or gallery installations. | Kids' creative apps; Google Arts & Culture experiments |

Models A and B are mutually exclusive at launch: pick one for the App Store listing (recommended: start with A for simplicity, move to B if downloads are high but conversions are low). Model C runs alongside either.

**What is sold is never the user's sounds.** Since sounds come from the user, paid content is about *ways to play* (scales, modes), *looks* (themes, brushes), and *sharing* (export).

### 12.3 Prerequisites Before Monetizing

1. **Share / export:** export a 10–15 s video of the orchestra playing its loop. This is the main growth channel for a music toy, so it comes before any paywall.
2. **Retention check:** do test users come back after a week?
3. **Willingness to pay:** during usability tests, ask "What would you pay for this?" and record the answers.
4. **Kids' version:** if Model C targets children, it must follow children's-privacy rules (COPPA, App Store Kids Category): no third-party analytics or ads, and a parental gate on purchases.

### 12.4 Risks

- **Novelty fades:** toy apps are often opened a few times and then forgotten. Scales, themes, and sharing are the counter-measures.
- **Easy to copy:** the core mechanic is simple. The moat is the visual identity and the complete "object → instrument" experience.
- **Little sellable content:** unlike Incredibox, there is no studio-made sound content to sell.

---

# 13. Success Metrics & Validation

### 13.1 Targets

| Metric | Target |
|---|---|
| Time to first sound (cold open → first tap with sound) | ≤ 5 s for 5/5 users |
| Creates a first object without help | ≥ 4/5 users |
| Discovers slide-to-play without being told | ≥ 3/5 users |
| Understands Draw (draws something and presses Play) without help | ≥ 3/5 users |
| Adds a second object on their own initiative | ≥ 3/5 users |
| Perceived tap latency ("does it feel instant?") | No user reports a delay |

### 13.2 Test Plan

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

# 14. Roadmap

### Week 11 — Foundation (current week)
- Build the starter project in Xcode, run it on an iPhone, and fix compile errors.
- **Audio spike:** replace `AVAudioPlayer` with `AVAudioEngine`; test retrigger latency and pitch shifting on device.
- Implement leading-silence trimming.
- Photograph and record the 4 real demo objects.
- Remove the Home screen; the app launches into the Studio.

### Week 12 — Functional MVP
- Restructure the Studio into lanes (Play mode, tap only).
- Draw mode P0: canvas, brush palette, snapping, looping playhead, save and load strokes.
- Update the data model (strokes replace steps).
- Visual system v1: palette, grain background, floating objects, glow and bounce.
- **Usability test round 1.**

### Week 13 — Play & Polish
- Fix issues found in testing.
- P1: pentatonic pitch on strings and in Draw, slide-to-play.
- P1: in-app camera, haptics, sparkles; cutout if time allows.

### Week 14 — Final
- Bug fixes, device testing, quick test round 2.
- Final demo orchestra and a recorded demo video as backup.
- Presentation.

---

# 15. Open Questions (minor)

1. **Tempo.** Is 90 BPM right for most object sounds? Try 80–100 during Week 12.
2. **Draw eraser.** Is Undo + Clear enough, or do users want to erase a single stroke? Decide after round 1.
3. **Recording longer sounds.** Should Play cut sounds off when the finger lifts, or let them ring? Default: let them ring.

---

# 16. Definition of Done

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
