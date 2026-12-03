import Foundation
import Observation
import AudioKit

/// 用 **AudioKit 的 `AppleSequencer`**（底层是苹果的 MusicPlayer）播放画好的循环，
/// 节拍比用 `Timer` 更稳。
///
/// 工作原理：
/// - 每个画出来的音都变成 "notes" 轨道上的一个 MIDI 音符。MIDI 通道表示由哪个
///   物品来演奏（通道 0 = 第一个物品），音符编号表示音高
///   （60 = 原声，62 = 高两个半音，……）。
/// - 另一条 "clock" 轨道在每个节拍上都有一个音符（通道 15，音符编号 = 第几拍），
///   这样画面就知道播放线走到了哪里。
/// - 两条轨道都发给一个 `MIDICallbackInstrument`，它的回调通过 `SoundEngine`
///   播放对应物品，并更新播放线。
/// - 保险机制：如果 iOS 拒绝创建 MIDI 接收端（需要开启 "audio" 后台模式），
///   音序器会把音符发给苹果内置的 General MIDI 合成器，而不是我们的物品。
///   这种情况下循环改用 `DispatchSourceTimer` 计时。
/// 使用课上第 4 周讲的 iOS 17 `@Observable` 数据模型。
@Observable
final class LoopClock {
    private(set) var playhead = -1
    private(set) var isPlaying = false
    /// 循环每绕回开头一次就加一（用来触发画布上的 Pow 闪光）。
    private(set) var loopCount = 0
    /// 此刻正在发声的物品（用来让 Play 页上的物品发光）。
    private(set) var activeObjects: Set<UUID> = []

    @ObservationIgnored weak var sound: SoundEngine?
    private let sequencer = AppleSequencer()
    private let receiver = MIDICallbackInstrument(midiInputName: "Object Orchestra Loop")
    @ObservationIgnored private var notesTrack: MusicTrackManager?
    @ObservationIgnored private var clockTrack: MusicTrackManager?
    /// 通道编号 → 物品和它的声音。
    @ObservationIgnored private var objectIDs: [UUID] = []
    @ObservationIgnored private var soundURLs: [URL?] = []
    @ObservationIgnored private var activeCounts: [UUID: Int] = [:]
    /// 每个节拍上的音，给保险计时器用：（物品序号，半音数）。
    @ObservationIgnored private var notesByStep: [[(channel: Int, semitones: Int)]] =
        Array(repeating: [], count: Orchestra.steps)
    @ObservationIgnored private var fallbackTimer: DispatchSourceTimer?
    @ObservationIgnored private var fallbackStep = 0
    /// AudioKit 的 MIDI 接收端存在时为 true，这时音序器才能回调到 App。
    private var usesSequencer: Bool { receiver.midiIn != 0 }

    private static let clockChannel: MIDIChannel = 15
    /// 循环是 16 个八分音符节拍 = 8 拍。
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

        // 回调在 MIDI 线程上触发；改状态之前先切回主线程。
        receiver.callback = { [weak self] status, data1, data2 in
            let isNoteOn = (status & 0xF0) == 0x90 && data2 > 0
            guard isNoteOn else { return }
            let channel = status & 0x0F
            DispatchQueue.main.async { self?.handle(channel: channel, note: data1) }
        }
    }

    /// 根据乐团里画的线重建 MIDI 轨道。播放中调用也没问题。
    func load(_ orchestra: Orchestra, library: OrchestraLibrary) {
        let wasPlaying = isPlaying
        let position = wasPlaying ? sequencer.currentRelativePosition.beats : 0
        if wasPlaying && usesSequencer { sequencer.stop() }

        objectIDs = orchestra.objects.map(\.id)
        soundURLs = orchestra.objects.map { library.soundURL(for: $0) }

        notesTrack?.clear()
        clockTrack?.clear()

        // 音符：每个画出的音对应一个 MIDI 音符；同一物品、同一拍、同一音高只加一次。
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
        // 时钟：每个节拍一个滴答。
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

    // MARK: 保险计时器

    private func startFallbackTimer() {
        fallbackStep = 0
        let timer = DispatchSource.makeTimerSource(queue: .main)
        // 从开始时刻起按固定间隔重复，所以循环不会越走越偏。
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

    // MARK: 事件处理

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

    /// 让物品亮一下；音符重叠时保持常亮。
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
