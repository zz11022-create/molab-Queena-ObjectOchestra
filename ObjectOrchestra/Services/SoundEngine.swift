import Foundation
import Observation
import AVFoundation
import UIKit

/// 录制物品的声音，并把它们当作乐器播放。
///
/// - 播放用苹果的 `AVAudioEngine`：每个声音有几个声部，每个声部是一个
///   `AVAudioPlayerNode` 接一个 `AVAudioUnitTimePitch`。每点一下用下一个声部，
///   所以快速连点、同时发多个音都能叠在一起。TimePitch 只改音高不改
///   长度，每个音都保留物品原本的音色。
///   （画好的循环由 AudioKit 的 `AppleSequencer` 计时，见 LoopClock.swift。）
/// - 录音用 `AVAudioRecorder` 配合 play-and-record 音频会话，和课上示例
///   06-Voice-Recorder 一样。
/// - 声音载入前会先切掉前后的静音，再把音量提到接近满格。
/// - 这个类使用 iOS 17 的 `@Observable` 数据模型（第 4 周）。
@Observable
final class SoundEngine {
    // MARK: 录音状态（添加物品页面会观察这些值）
    private(set) var isRecording = false
    private(set) var previewURL: URL?
    private(set) var secondsRecorded: Double = 0
    /// 录音时麦克风的音量，0...1，用于音量指示。
    private(set) var level: Double = 0

    static let maxRecordingSeconds = 5.0

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var recordingURL: URL?
    @ObservationIgnored private var recordingTimer: Timer?

    // MARK: 播放
    @ObservationIgnored private let engine = AVAudioEngine()
    /// 每个声音文件对应一小组声部。
    @ObservationIgnored private var voices: [URL: VoicePool] = [:]
    @ObservationIgnored private var isReady = false
    @ObservationIgnored private var pendingPreloads: [URL] = []
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    /// 激活音频会话可能要花一点时间，所以放在主线程之外执行。
    private let sessionQueue = DispatchQueue(label: "ObjectOrchestra.audioSession", qos: .userInitiated)

    /// 表示"原声"的 MIDI 音符编号。LoopClock 在 AudioKit 音序器里把每个画出的音
    /// 存成 rootNote + 半音数，播放时在这里换算回半音数。
    static let rootNote = 60
    /// 同一个声音最多能同时响几份。
    private static let voicesPerSound = 4
    /// 解码后声音的格式。
    private static let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44_100,
                                              channels: 1, interleaved: false)!
    /// 比这个值小的采样（约 -40 dBFS）算作静音。
    private static let silenceThreshold: Float = 0.01

    init() {
        // 音频线路变化（比如插拔耳机）会让引擎停下；这里重新启动。
        observers.append(NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            guard let self = self, !self.isRecording else { return }
            print("Audio route changed; restarting engine")
            self.startEngineIfNeeded()
        })
        // 回到 App 时：确保音频会话已激活、引擎在运行。
        observers.append(NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.sessionQueue.async {
                try? AVAudioSession.sharedInstance().setActive(true)
                DispatchQueue.main.async { self?.startEngineIfNeeded() }
            }
        })
        // 先（在后台线程）设置音频会话，再在扬声器线路上启动引擎。
        sessionQueue.async { [weak self] in
            self?.configureSession()
            DispatchQueue.main.async {
                guard let self = self else { return }
                _ = self.engine.mainMixerNode          // 创建混音器 -> 扬声器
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

    // MARK: 播放接口

    /// 播放一个声音。`semitones` 表示升高几个半音（0 = 原声）。
    func play(url: URL?, semitones: Int = 0) {
        play(url: url, fractionalSemitones: Double(semitones))
    }

    func play(url: URL?, fractionalSemitones: Double) {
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
        pool.play(semitones: fractionalSemitones)
    }

    /// 提前载入声音，这样第一次点击也没有延迟。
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

    /// 录音里只要有比静音响的部分就返回 true。
    func hasAudibleSound(url: URL) -> Bool {
        guard let decoded = decode(url: url), let data = decoded.floatChannelData?[0] else { return false }
        for index in 0..<Int(decoded.frameLength) where abs(data[index]) > Self.silenceThreshold {
            return true
        }
        return false
    }

    /// 返回某个声音的声部，第一次用时创建。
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

    /// 读取音频文件并转成单声道浮点格式。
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

    /// 切掉声音开始前和淡出后的静音。
    /// 如果整段都是静音就返回 nil。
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
        let start = max(0, first - Int(0.005 * sampleRate))      // 起音前保留 5 毫秒
        let end = min(count, last + Int(0.08 * sampleRate))      // 保留 80 毫秒的尾音
        let length = end - start
        guard length > 0,
              let trimmed = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: AVAudioFrameCount(length)),
              let output = trimmed.floatChannelData?[0] else { return nil }
        trimmed.frameLength = AVAudioFrameCount(length)
        for index in 0..<length {
            output[index] = data[start + index]
        }
        // 结尾做个短淡出，切口就不会有爆音。
        let fade = min(length, Int(0.02 * sampleRate))
        for index in 0..<fade {
            output[length - 1 - index] *= Float(index) / Float(fade)
        }
        return trimmed
    }

    /// 手机录音通常比 Demo 声音小很多。把每个声音放大到最响处接近满格
    /// （最多放大 30 倍，免得把纯噪音也放得很大）。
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

    // MARK: 录音接口（AVAudioRecorder，和课上示例 06-Voice-Recorder 一样）

    /// 用户第一次录音时会弹出系统的麦克风权限提示。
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
        // 录音器会占用音频硬件；先暂停播放，避免两边冲突。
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

    /// Import a short sound into the same preview lifecycle as a recording.
    func importPreview(from source: URL) throws {
        let file = try AVAudioFile(forReading: source)
        let duration = Double(file.length) / file.processingFormat.sampleRate
        guard duration > 0, duration <= Self.maxRecordingSeconds else { throw AudioError.invalidDuration }
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(source.pathExtension)
        try FileManager.default.copyItem(at: source, to: destination)
        discardPreview()
        previewURL = destination
        secondsRecorded = duration
    }

    /// 删除临时录音（保存之后，或用户取消时）。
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

    enum AudioError: Error { case couldNotStart, invalidDuration }
}

/// 一个播放器加它的变调器。
private final class Voice {
    let player = AVAudioPlayerNode()
    let pitch = AVAudioUnitTimePitch()
}

/// 一个声音的所有声部。每点一下轮流用下一个声部。
private final class VoicePool {
    let voices: [Voice]
    let buffer: AVAudioPCMBuffer
    private var next = 0

    init(voices: [Voice], buffer: AVAudioPCMBuffer) {
        self.voices = voices
        self.buffer = buffer
    }

    func play(semitones: Double) {
        let voice = voices[next]
        next = (next + 1) % voices.count
        voice.pitch.pitch = Float(semitones * 100)    // 单位：音分
        voice.player.stop()
        voice.player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        voice.player.play()
    }

    func stop() {
        for voice in voices { voice.player.stop() }
    }
}
