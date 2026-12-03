import Foundation
import Observation
import AudioKit

/// Plays the drawn loop with **AudioKit's `AppleSequencer`** (Apple's MusicPlayer underneath),
/// which keeps steadier time than a `Timer`.
///
/// How it works:
/// - Every drawn note becomes a MIDI note on the "notes" track. The MIDI channel says which
///   object plays it (channel 0 = first object), the note number says the pitch
///   (60 = as recorded, 62 = two semitones up, …).
/// - A second "clock" track has one note on every step (channel 15, note number = step),
///   so the screen knows where the playhead is.
/// - Both tracks send to a `MIDICallbackInstrument`, whose callback plays the object through
///   `SoundEngine` and updates the playhead.
/// - Safety net: if iOS refuses to create the MIDI receiver (it needs the "audio" background
///   mode), the sequencer would send the notes to Apple's built-in General MIDI synth instead of
///   our objects. In that case the loop runs on a `DispatchSourceTimer` instead.
/// Uses the iOS 17 `@Observable` data model from class (Week 04).
@Observable
final class LoopClock {
    private(set) var playhead = -1
    private(set) var isPlaying = false
    /// Goes up by one each time the loop wraps around (drives a Pow shine on the canvas).
    private(set) var loopCount = 0
    /// Objects that are sounding right now (drives their glow in Play).
    private(set) var activeObjects: Set<UUID> = []

    @ObservationIgnored weak var sound: SoundEngine?
    private let sequencer = AppleSequencer()
    private let receiver = MIDICallbackInstrument(midiInputName: "Object Orchestra Loop")
    @ObservationIgnored private var notesTrack: MusicTrackManager?
    @ObservationIgnored private var clockTrack: MusicTrackManager?
    /// Channel index → object and its sound.
    @ObservationIgnored private var objectIDs: [UUID] = []
    @ObservationIgnored private var soundURLs: [URL?] = []
    @ObservationIgnored private var activeCounts: [UUID: Int] = [:]
    /// Notes per step, used by the fallback timer: (object index, semitones).
    @ObservationIgnored private var notesByStep: [[(channel: Int, semitones: Int)]] =
        Array(repeating: [], count: Orchestra.steps)
    @ObservationIgnored private var fallbackTimer: DispatchSourceTimer?
    @ObservationIgnored private var fallbackStep = 0
    /// True when AudioKit's MIDI receiver exists, so the sequencer can call back into the app.
    private var usesSequencer: Bool { receiver.midiIn != 0 }

    private static let clockChannel: MIDIChannel = 15
    /// The loop is 16 eighth-note steps = 8 beats.
    private static let loopBeats = Double(Orchestra.steps) / 2

    init() {
        notesTrack = sequencer.newTrack("notes")
        clockTrack = sequencer.newTrack("clock")
        if usesSequencer {
            notesTrack?.setMIDIOutput(receiver.midiIn)
            clockTrack?.setMIDIOutput(receiver.midiIn)
            print("LoopClock: using AudioKit AppleSequencer")
        } else {
            print("LoopClock: MIDI receiver unavailable (check the audio background mode); using timer")
        }

        // The callback arrives on a MIDI thread; hop to the main thread before touching state.
        receiver.callback = { [weak self] status, data1, data2 in
            let isNoteOn = (status & 0xF0) == 0x90 && data2 > 0
            guard isNoteOn else { return }
            let channel = status & 0x0F
            DispatchQueue.main.async { self?.handle(channel: channel, note: data1) }
        }
    }

    /// Rebuilds the MIDI tracks from an orchestra's drawings. Safe to call while playing.
    func load(_ orchestra: Orchestra, library: OrchestraLibrary) {
        let wasPlaying = isPlaying
        let position = wasPlaying ? sequencer.currentRelativePosition.beats : 0
        if wasPlaying && usesSequencer { sequencer.stop() }

        objectIDs = orchestra.objects.map(\.id)
        soundURLs = orchestra.objects.map { library.soundURL(for: $0) }

        notesTrack?.clear()
        clockTrack?.clear()

        // Notes: one MIDI note per drawn note; the same object/step/pitch only once.
        var added = Set<String>()
        var byStep: [[(channel: Int, semitones: Int)]] = Array(repeating: [], count: Orchestra.steps)
        for stroke in orchestra.strokes {
            guard let channel = objectIDs.firstIndex(of: stroke.objectID) else { continue }
            for note in stroke.notes {
                let key = "\(channel)-\(note.step)-\(note.pitchIndex)"
                guard !added.contains(key) else { continue }
                added.insert(key)
                if byStep.indices.contains(note.step) {
                    byStep[note.step].append((channel, Orchestra.pentatonic[note.pitchIndex]))
                }
                notesTrack?.add(noteNumber: MIDINoteNumber(SoundEngine.rootNote + Orchestra.pentatonic[note.pitchIndex]),
                                velocity: 100,
                                position: AudioKit.Duration(beats: Double(note.step) * 0.5),
                                duration: AudioKit.Duration(beats: 0.25),
                                channel: MIDIChannel(channel))
            }
        }
        // Clock: a tick on every step.
        for step in 0..<Orchestra.steps {
            clockTrack?.add(noteNumber: MIDINoteNumber(step),
                            velocity: 1,
                            position: AudioKit.Duration(beats: Double(step) * 0.5),
                            duration: AudioKit.Duration(beats: 0.1),
                            channel: Self.clockChannel)
        }

        notesByStep = byStep

        let length = AudioKit.Duration(beats: Self.loopBeats)
        sequencer.setLength(length)
        sequencer.setTempo(Orchestra.bpm)
        sequencer.enableLooping(length)

        if wasPlaying && usesSequencer {
            sequencer.setTime(position)
            sequencer.play()
        }
    }

    func start() {
        guard !isPlaying else { return }
        playhead = -1
        isPlaying = true
        if usesSequencer {
            sequencer.rewind()
            sequencer.play()
        } else {
            startFallbackTimer()
        }
    }

    func stop() {
        sequencer.stop()
        fallbackTimer?.cancel()
        fallbackTimer = nil
        isPlaying = false
        playhead = -1
        activeObjects = []
        activeCounts = [:]
    }

    // MARK: Fallback timer

    private func startFallbackTimer() {
        fallbackStep = 0
        let timer = DispatchSource.makeTimerSource(queue: .main)
        // Repeating at a fixed interval from the start, so the loop doesn't drift.
        timer.schedule(deadline: .now(), repeating: Orchestra.stepDuration, leeway: .milliseconds(1))
        timer.setEventHandler { [weak self] in
            guard let self = self, self.isPlaying else { return }
            let step = self.fallbackStep % Orchestra.steps
            self.fallbackStep += 1
            self.handle(channel: Self.clockChannel, note: MIDINoteNumber(step))
            for note in self.notesByStep[step] {
                self.handle(channel: MIDIByte(note.channel),
                            note: MIDINoteNumber(SoundEngine.rootNote + note.semitones))
            }
        }
        fallbackTimer = timer
        timer.resume()
    }

    // MARK: Events

    private func handle(channel: MIDIByte, note: MIDINoteNumber) {
        guard isPlaying else { return }
        if channel == Self.clockChannel {
            let step = Int(note)
            if step == 0 && playhead >= 0 { loopCount += 1 }
            playhead = step
            return
        }
        let index = Int(channel)
        guard objectIDs.indices.contains(index) else { return }
        sound?.play(url: soundURLs[index], semitones: Int(note) - SoundEngine.rootNote)
        markActive(objectIDs[index])
    }

    /// Lights an object for a moment; overlapping notes keep it lit.
    private func markActive(_ id: UUID) {
        activeCounts[id, default: 0] += 1
        activeObjects.insert(id)
        DispatchQueue.main.asyncAfter(deadline: .now() + Orchestra.stepDuration * 0.9) { [weak self] in
            guard let self = self else { return }
            let remaining = (self.activeCounts[id] ?? 1) - 1
            if remaining <= 0 {
                self.activeCounts[id] = nil
                self.activeObjects.remove(id)
            } else {
                self.activeCounts[id] = remaining
            }
        }
    }
}
