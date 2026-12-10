# Lessons learned and next steps

Draft grounded in the development record; the student should personalize it before presenting.

## Lessons from this project

1. **A picture is not an interaction specification.** Translating the approved design into native SwiftUI required checking safe areas, sheet edges, typography, spacing and keyboard states separately. Static mockups did not expose scrolling problems.
2. **Musical timing and visual geometry must agree.** Draw uses normalized coordinates mapped to 32 steps and pentatonic pitches. The Demo checks verify that visible points snap back to the intended notes. Migrating old grids must preserve timing and pitch.
3. **Source material changes the musical result.** Real keys, book and spoon recordings replaced stiff sounds. Short excerpts, natural decay, peak control and edge fades make object samples more suitable for repeated triggering.
4. **Persistence needs explicit boundaries.** Built-in Demo, saved copies and user media must remain distinct. Updating Demo assets should not overwrite user recordings or arrangements.
5. **AI assistance still needs verification.** Generated code and visuals required repeated corrections. A successful build establishes compilation, not complete usability, sound quality or visual fidelity. Provenance and testing limitations must be recorded honestly.

## Remaining work before presentation

Run the peer test; verify capture/permissions and background visibility on a physical phone; complete outstanding asset provenance; record a backup demonstration; publish the correct Wiki entry and source revision.

## Possible next steps

First: improve small-screen/accessibility behavior, audio interruption recovery and background motion after device testing. Later: audio export, sharing and optional cloud backup, followed by broader device testing. These are proposals, not implemented features.

## Student reflection prompts

What was hardest for you personally? Which class concept can you now explain independently? What did a tester do that surprised you? Add your own answers rather than presenting this draft as evidence of experiences not yet recorded.
