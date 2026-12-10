# Knickknack — independent tester guide

## Get access

Use an iPhone with the developer's build installed, or follow the README to run from Xcode. A simulator supports the bundled Demo, but it does not replace physical camera/microphone testing. No TestFlight link is currently documented. For a code handoff, include the full Xcode project, assets, audio and Package.resolved.

## Five-minute core test

1. Open Library and select the built-in Kitchen Beats. Open Draw and press Play. Expect the four-object 108 BPM loop; stop it.
2. Open Play. Tap pitch buttons and switch octaves. Expect audible pitch changes. Try sliding between notes.
3. Create an orchestra. Add an object: take/select a photo, name it, record a short tap/rustle and finish adding it. Expect the image and playable sound.
4. In Draw select that object, draw a short line, play it, then undo. Expect the corresponding notes and removal of the last stroke.
5. Save, switch orchestras, then close/reopen the app and open the saved album in Library. Expect the saved objects and drawing to remain.
6. Open Kitchen Beats and save a copy. Edit the copy; reopen the built-in Demo. Expect the built-in Demo to reset while the saved copy retains its edits.

## Device edge cases

- Deny microphone/camera permission; confirm a usable message and recovery path.
- Open the name keyboard, scroll the form and dismiss it; check footer reachability.
- Cancel photo selection/recording; check the previous project remains intact.
- Background/foreground during playback or recording; check audio and UI recover.
- Check a small screen and larger text; inspect sheet edges and controls.
- Toggle Reduce Motion: background should pause when enabled. With it off, assess whether mist movement is visible without distracting from drawing.
- Check recording sound quality, multi-touch, headphones and silent-mode behavior on a real phone.

## Result record — not yet completed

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
