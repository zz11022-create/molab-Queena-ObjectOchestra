# Final-project delivery checklist

Updated December 7, 2026. Repository: https://github.com/zz11022-create/molab-Queena-ObjectOchestra

| Teacher requirement | Evidence / status |
|---|---|
| Project documentation | README and current PRD updated; Week 11 PRD archived. |
| All sources | Docs/SOURCES.md consolidates code, sound, image and AI records. Older paper/cover images and cup/paper audio provenance still need confirmation. |
| Lessons learned | Docs/REFLECTION.md provides development-grounded lessons; student personalization pending. |
| Next steps | Current limitations and prioritized future work documented in PRD and reflection. |
| Buildable app | Debug arm64 iOS Simulator build passed December 7 with Xcode 27. An independent checkout of the designated repository also built with a separate DerivedData directory on the same Mac. No claim of a different-machine, Release signing or App Store verification. |
| Testable by another person | Xcode setup and Docs/TESTING.md supplied. Actual peer test and physical-device edge cases pending. |
| Final presentation | Docs/PRESENTATION.md includes timed outline and live-demo sequence. Backup video and presentation rehearsal pending. |
| Wiki update | Docs/WEEK13_WIKI.md prepared. User requested to post the link manually; Wiki untouched. |

## Repeat the model checks

From the repository root:

```sh
swiftc ObjectOrchestra/Models/Orchestra.swift Tests/MusicModelChecks.swift -o /tmp/knickknack-model-checks
/tmp/knickknack-model-checks
```

The checks passed on December 7: snapping, two-bar timing, legacy migration and idempotence, JSON round-trip, continuous pitch, starter compatibility, and four-voice Demo geometry/note alignment. No camera, audio-perception or peer-usability result is implied.

## Build command

```sh
xcodebuild -project ObjectOrchestra.xcodeproj -scheme ObjectOrchestra -sdk iphonesimulator -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The authoring machine has cached dependencies/toolchains. Follow README setup for a new machine and record its results separately.

## Before handing in

- Confirm older asset provenance in SOURCES.md.
- Ask a peer to execute TESTING.md and fill in observations.
- Check background visibility and recording/permission recovery on an iPhone.
- Rehearse and record the demonstration.
- Copy the published repository URL and Week 13 draft to the personal course Wiki.
