import Foundation
import Observation
import AVFoundation
import UIKit

/// Records object sounds and plays them back as instruments.
///
/// - Playback uses Apple's `AVAudioEngine`: every sound gets a few voices, each an
///   `AVAudioPlayerNode` feeding an `AVAudioUnitTimePitch`. A tap uses the next voice, so fast
///   taps and several notes at once overlap. Time-pitch changes the pitch without changing the
///   length, so every note keeps the object's character.
///   (The drawn loop is timed by AudioKit's `AppleSequencer`, see LoopClock.swift.)
/// - Recording uses `AVAudioRecorder` with a play-and-record session, as in the class example
///   06-Voice-Recorder.
/// - Before a sound is loaded, the silence around it is cut off and it is raised to full volume.
/// - The class uses the iOS 17 `@Observable` data model (Week 04).
@Observable
final class SoundEngine {
    // MARK: Recording state (observed by the Capture screen)
    private(set) var isRecording = false
    private(set) var previewURL: URL?
    private(set) var secondsRecorded: Double = 0
    /// 0...1 microphone level while recording, for the level meter.
    private(set) var level: Double = 0

    static let maxRecordingSeconds = 5.0

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var recordingURL: URL?
    @ObservationIgnored private var recordingTimer: Timer?

    // MARK: Playback
    @ObservationIgnored private let engine = AVAudioEngine()
    /// A small pool of voices per sound file.
    @ObservationIgnored private var voices: [URL: VoicePool] = [:]
    @ObservationIgnored private var isReady = false
    @ObservationIgnored private var pendingPreloads: [URL] = []
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    /// Activating the audio session can take a moment, so it happens off the main thread.
    private let sessionQueue = DispatchQueue(label: "ObjectOrchestra.audioSession", qos: .userInitiated)

    /// MIDI note that means "as recorded". LoopClock stores each drawn note as
    /// rootNote + semitones in AudioKit's sequencer and turns it back into semitones here.
    static let rootNote = 60
    /// How many copies of one sound can ring at the same time.
    private static let voicesPerSound = 4
    /// Format for decoded sounds.
    private static let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44_100,
                                              channels: 1, interleaved: false)!
    /// Samples quieter than this (about -40 dBFS) count as silence.
    private static let silenceThreshold: Float = 0.01

    init() {
        // Route changes (e.g. headphones) stop the engine; restart it.
        observers.append(NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            guard let self = self, !self.isRecording else { return }
            print("Audio route changed; restarting engine")
            self.startEngineIfNeeded()
        })
        // Coming back to the app: make sure the session is active and the engine runs.
        observers.append(NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.sessionQueue.async {
                try? AVAudioSession.sharedInstance().setActive(true)
                DispatchQueue.main.async { self?.startEngineIfNeeded() }
            }
        })
        // Set up the session first (in the background), then start the engine on the speaker route.
        sessionQueue.async { [weak self] in
            self?.configureSession()
            DispatchQueue.main.async {
                guard let self = self else { return }
                _ = self.engine.mainMixerNode          // creates mixer -> speaker
                self.engine.mainMixerNode.outputVolume = 1
                self.isReady = true
                self.startEngineIfNeeded()
                let waiting = self.pendingPreloads
                self.pendingPreloads = []
                self.preload(waiting)
            }
        }
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default,
                                    options: [.defaultToSpeaker, .allowBluetoothA2DP])
            try session.setPreferredIOBufferDuration(0.005)
            try session.setActive(true)
            print("Audio session ready: \(session.currentRoute.outputs.map(\.portName))")
        } catch {
            print("Audio session error: \(error)")
        }
    }

    private func startEngineIfNeeded() {
        guard isReady, !engine.isRunning else { return }
        do {
            engine.prepare()
            try engine.start()
            print("Audio engine started")
        } catch {
            print("Audio engine failed to start: \(error). Re-activating the audio session.")
            do {
                try AVAudioSession.sharedInstance().setActive(true)
                try engine.start()
                print("Audio engine started on retry")
            } catch {
                print("Audio engine still failed to start: \(error)")
            }
        }
    }

    // MARK: Playback API

    /// Plays a sound. `semitones` raises the pitch (0 = as recorded).
    func play(url: URL?, semitones: Int = 0) {
        guard let url = url else { return }
        guard let pool = pool(for: url) else {
            print("No sound loaded for \(url.lastPathComponent)")
            return
        }
        startEngineIfNeeded()
        guard engine.isRunning else {
            print("Audio engine is not running; can't play \(url.lastPathComponent)")
            return
        }
        pool.play(semitones: semitones)
    }

    /// Loads sounds ahead of time so the first tap has no delay.
    func preload(_ urls: [URL]) {
        guard isReady else {
            pendingPreloads.append(contentsOf: urls)
            return
        }
        for url in urls { _ = pool(for: url) }
    }

    func stopAllPlayback() {
        for pool in voices.values { pool.stop() }
    }

    /// True if the recording contains anything louder than silence.
    func hasAudibleSound(url: URL) -> Bool {
        guard let decoded = decode(url: url), let data = decoded.floatChannelData?[0] else { return false }
        for index in 0..<Int(decoded.frameLength) where abs(data[index]) > Self.silenceThreshold {
            return true
        }
        return false
    }

    /// Returns the voices for a sound, creating them the first time.
    private func pool(for url: URL) -> VoicePool? {
        if let existing = voices[url] { return existing }
        guard isReady, let decoded = decode(url: url) else { return nil }
        let buffer = Self.trimSilence(decoded) ?? decoded
        Self.normalize(buffer)

        var made: [Voice] = []
        for _ in 0..<Self.voicesPerSound {
            let voice = Voice()
            engine.attach(voice.player)
            engine.attach(voice.pitch)
            engine.connect(voice.player, to: voice.pitch, format: buffer.format)
            engine.connect(voice.pitch, to: engine.mainMixerNode, format: buffer.format)
            made.append(voice)
        }
        let pool = VoicePool(voices: made, buffer: buffer)
        voices[url] = pool
        print("Loaded \(url.lastPathComponent): \(String(format: "%.2f", Double(buffer.frameLength) / buffer.format.sampleRate)) s")
        return pool
    }

    private func removeVoices(for url: URL) {
        guard let pool = voices.removeValue(forKey: url) else { return }
        pool.stop()
        for voice in pool.voices {
            engine.detach(voice.player)
            engine.detach(voice.pitch)
        }
    }

    /// Reads an audio file and converts it to mono float.
    private func decode(url: URL) -> AVAudioPCMBuffer? {
        do {
            let file = try AVAudioFile(forReading: url)
            let inputFormat = file.processingFormat
            let frameCount = AVAudioFrameCount(file.length)
            guard frameCount > 0,
                  let raw = AVAudioPCMBuffer(pcmFormat: inputFormat, frameCapacity: frameCount) else { return nil }
            try file.read(into: raw)

            if inputFormat.sampleRate == Self.format.sampleRate,
               inputFormat.channelCount == 1,
               inputFormat.commonFormat == .pcmFormatFloat32,
               !inputFormat.isInterleaved {
                return raw
            }

            guard let converter = AVAudioConverter(from: inputFormat, to: Self.format) else { return nil }
            converter.downmix = true
            let ratio = Self.format.sampleRate / inputFormat.sampleRate
            let capacity = AVAudioFrameCount(Double(raw.frameLength) * ratio) + 4096
            guard let output = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: capacity) else { return nil }

            var didProvideInput = false
            var conversionError: NSError?
            let status = converter.convert(to: output, error: &conversionError) { _, inputStatus in
                if didProvideInput {
                    inputStatus.pointee = .endOfStream
                    return nil
                }
                didProvideInput = true
                inputStatus.pointee = .haveData
                return raw
            }
            if status == .error {
                print("Conversion failed: \(String(describing: conversionError))")
                return nil
            }
            return output
        } catch {
            print("Unable to read \(url.lastPathComponent): \(error)")
            return nil
        }
    }

    /// Cuts the silence before the sound starts and after it fades out.
    /// Returns nil if the whole buffer is silent.
    private static func trimSilence(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let data = buffer.floatChannelData?[0] else { return nil }
        let count = Int(buffer.frameLength)
        var first = -1
        for index in 0..<count where abs(data[index]) > silenceThreshold {
            first = index
            break
        }
        guard first >= 0 else { return nil }
        var last = count - 1
        while last > first && abs(data[last]) < silenceThreshold * 0.5 {
            last -= 1
        }

        let sampleRate = buffer.format.sampleRate
        let start = max(0, first - Int(0.005 * sampleRate))      // keep 5 ms before the attack
        let end = min(count, last + Int(0.08 * sampleRate))      // keep an 80 ms tail
        let length = end - start
        guard length > 0,
              let trimmed = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: AVAudioFrameCount(length)),
              let output = trimmed.floatChannelData?[0] else { return nil }
        trimmed.frameLength = AVAudioFrameCount(length)
        for index in 0..<length {
            output[index] = data[start + index]
        }
        // Short fade-out so the cut never clicks.
        let fade = min(length, Int(0.02 * sampleRate))
        for index in 0..<fade {
            output[length - 1 - index] *= Float(index) / Float(fade)
        }
        return trimmed
    }

    /// Phone recordings are often much quieter than the demo sounds. Raise each sound so its
    /// loudest point is near full volume (at most 30x, so pure noise isn't blown up).
    private static func normalize(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.floatChannelData?[0] else { return }
        let count = Int(buffer.frameLength)
        var peak: Float = 0
        for index in 0..<count { peak = max(peak, abs(data[index])) }
        guard peak > 0 else { return }
        let gain = min(0.9 / peak, 30)
        guard gain > 1.05 else { return }
        for index in 0..<count { data[index] *= gain }
        print("Normalized sound: peak \(peak), gain x\(gain)")
    }

    // MARK: Recording API (AVAudioRecorder, as in class example 06-Voice-Recorder)

    /// The system permission alert appears the first time the user records.
    func requestPermissionAndRecord(completion: @escaping (Bool) -> Void) {
        AVAudioApplication.requestRecordPermission { [weak self] allowed in
            DispatchQueue.main.async {
                guard let self = self, allowed else { completion(false); return }
                do {
                    try self.startRecording()
                    completion(true)
                } catch {
                    print("Recording failed: \(error)")
                    completion(false)
                }
            }
        }
    }

    static var microphoneDenied: Bool {
        AVAudioApplication.shared.recordPermission == .denied
    }

    private func startRecording() throws {
        discardPreview()
        stopAllPlayback()
        // The recorder takes over the audio hardware; pause playback so the two don't clash.
        engine.stop()

        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        let newRecorder = try AVAudioRecorder(url: url, settings: settings)
        newRecorder.isMeteringEnabled = true
        newRecorder.prepareToRecord()
        guard newRecorder.record() else {
            startEngineIfNeeded()
            throw AudioError.couldNotStart
        }
        recorder = newRecorder
        recordingURL = url
        secondsRecorded = 0
        level = 0
        isRecording = true

        recordingTimer?.invalidate()
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self = self, let recorder = self.recorder else { return }
            recorder.updateMeters()
            let decibels = Double(recorder.averagePower(forChannel: 0))   // -160...0
            self.level = max(0, min(1, (decibels + 50) / 50))
            self.secondsRecorded = recorder.currentTime
            if recorder.currentTime >= Self.maxRecordingSeconds { self.stopRecording() }
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        recorder?.stop()
        recorder = nil
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        level = 0
        previewURL = recordingURL
        startEngineIfNeeded()
    }

    /// Deletes the temporary recording (after it was saved, or when the user cancels).
    func discardPreview() {
        stopRecording()
        if let url = previewURL ?? recordingURL {
            removeVoices(for: url)
            try? FileManager.default.removeItem(at: url)
        }
        previewURL = nil
        recordingURL = nil
        secondsRecorded = 0
    }

    enum AudioError: Error { case couldNotStart }
}

/// One player plus its pitch shifter.
private final class Voice {
    let player = AVAudioPlayerNode()
    let pitch = AVAudioUnitTimePitch()
}

/// The voices for one sound. Each tap takes the next voice, round-robin.
private final class VoicePool {
    let voices: [Voice]
    let buffer: AVAudioPCMBuffer
    private var next = 0

    init(voices: [Voice], buffer: AVAudioPCMBuffer) {
        self.voices = voices
        self.buffer = buffer
    }

    func play(semitones: Int) {
        let voice = voices[next]
        next = (next + 1) % voices.count
        voice.pitch.pitch = Float(semitones * 100)    // cents
        voice.player.stop()
        voice.player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        voice.player.play()
    }

    func stop() {
        for voice in voices { voice.player.stop() }
    }
}
