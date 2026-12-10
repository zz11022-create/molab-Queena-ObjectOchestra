import Foundation
import Observation
import AudioKit

/// 用 **AudioKit 的 `AppleSequencer`**（底层是苹果的 MusicPlayer）播放画好的循环，
/// 节拍比用 `Timer` 更稳。
///
/// AudioKit 在每个十六分音符位置发送一个时钟事件；主线程按该位置的音符表
/// 播放物体声音，并更新播放线。音高使用 Double，因此 Pitch snap 关闭时
/// 可以保留连续音高，不受 MIDI 整数音高限制。
/// MIDI 接收端不可用时，使用 DispatchSourceTimer 驱动同一个事件处理函数。
/// 使用课上第 4 周讲的 iOS 17 `@Observable` 数据模型。
@Observable
final class LoopClock {
    private(set) var playhead = -1
    private(set) var isPlaying = false
    private var tempo = 90.0
    private var stepDuration: Double { 60 / tempo / 4 }
    /// 循环每绕回开头一次就加一（用来触发画布上的 Pow 闪光）。
    private(set) var loopCount = 0
    /// 此刻正在发声的物品（用来让 Play 页上的物品发光）。
    private(set) var activeObjects: Set<UUID> = []

    @ObservationIgnored weak var sound: SoundEngine?
    private let sequencer = AppleSequencer()
    private let receiver = MIDICallbackInstrument(midiInputName: "Knickknack Loop")
    @ObservationIgnored private var notesTrack: MusicTrackManager?
    @ObservationIgnored private var clockTrack: MusicTrackManager?
    /// 通道编号 → 物品和它的声音。
    @ObservationIgnored private var objectIDs: [UUID] = []
    @ObservationIgnored private var soundURLs: [URL?] = []
    @ObservationIgnored private var activeCounts: [UUID: Int] = [:]
    /// 每个节拍上的音，给保险计时器用：（物品序号，半音数）。
    @ObservationIgnored private var notesByStep: [[(channel: Int, semitones: Double)]] =
        Array(repeating: [], count: Orchestra.steps)
    @ObservationIgnored private var fallbackTimer: DispatchSourceTimer?
    @ObservationIgnored private var fallbackStep = 0
    /// AudioKit 的 MIDI 接收端存在时为 true，这时音序器才能回调到 App。
    private var usesSequencer: Bool { receiver.midiIn != 0 }

    private static let clockChannel: MIDIChannel = 15
    /// 循环是 32 个十六分音符节拍 = 8 拍。
    private static let loopBeats = Double(Orchestra.steps) / 4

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
        let tempoChanged = tempo != orchestra.beatsPerMinute
        tempo = orchestra.beatsPerMinute
        let position = wasPlaying ? sequencer.currentRelativePosition.beats : 0
        if wasPlaying && usesSequencer { sequencer.stop() }

        objectIDs = orchestra.objects.map(\.id)
        soundURLs = orchestra.objects.map { library.soundURL(for: $0) }

        notesTrack?.clear()
        clockTrack?.clear()

        // 音符：每个画出的音对应一个 MIDI 音符；同一物品、同一拍、同一音高只加一次。
        var added = Set<String>()
        var byStep: [[(channel: Int, semitones: Double)]] = Array(repeating: [], count: Orchestra.steps)
        for stroke in orchestra.strokes {
            guard let channel = objectIDs.firstIndex(of: stroke.objectID) else { continue }
            for note in stroke.notes {
                guard Orchestra.pentatonic.indices.contains(note.pitchIndex), (0..<Orchestra.steps).contains(note.step) else { continue }
                let key = "\(channel)-\(note.step)-\(note.semitones)"
                guard !added.contains(key) else { continue }
                added.insert(key)
                if byStep.indices.contains(note.step) {
                    byStep[note.step].append((channel, note.semitones))
                }

            }
        }
        // 时钟：每个节拍一个滴答。
        for step in 0..<Orchestra.steps {
            clockTrack?.add(noteNumber: MIDINoteNumber(step),
                            velocity: 1,
                            position: AudioKit.Duration(beats: Double(step) * 0.25),
                            duration: AudioKit.Duration(beats: 0.1),
                            channel: Self.clockChannel)
        }

        notesByStep = byStep

        let length = AudioKit.Duration(beats: Self.loopBeats)
        sequencer.setLength(length)
        sequencer.setTempo(tempo)
        sequencer.enableLooping(length)

        if wasPlaying && !usesSequencer && tempoChanged {
            fallbackTimer?.cancel()
            startFallbackTimer()
        }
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
        timer.schedule(deadline: .now(), repeating: stepDuration, leeway: .milliseconds(1))
        timer.setEventHandler { [weak self] in
            guard let self = self, self.isPlaying else { return }
            let step = self.fallbackStep % Orchestra.steps
            self.fallbackStep += 1
            self.handle(channel: Self.clockChannel, note: MIDINoteNumber(step))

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
            if notesByStep.indices.contains(step) {
                for item in notesByStep[step] where objectIDs.indices.contains(item.channel) {
                    sound?.play(url: soundURLs[item.channel], fractionalSemitones: item.semitones)
                    markActive(objectIDs[item.channel])
                }
            }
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
        DispatchQueue.main.asyncAfter(deadline: .now() + stepDuration * 0.9) { [weak self] in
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
