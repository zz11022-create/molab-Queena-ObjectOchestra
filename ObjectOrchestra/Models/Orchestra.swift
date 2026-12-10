import Foundation

/// 一个变成乐器的真实物品。
struct SoundObject: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorIndex: Int
    /// 用户物品：Documents/Media 里的文件名。Demo 物品：Assets 里的图片名（可选）。
    var photoFile: String?
    /// 用户物品：Documents/Media 里的文件名。Demo 物品：App 包里的文件名。
    var soundFile: String
    /// 没有照片时显示的 SF Symbol 图标（Demo 占位用）。
    var symbol: String = "waveform"
    var isBundled: Bool = false

    /// 抠图照片存成透明 PNG，所以看文件名后缀就知道是哪种。
    var isCutout: Bool { photoFile?.lowercased().hasSuffix(".png") == true }
}

/// Draw 画布上的一个位置，横竖两个方向都归一化到 0...1。
struct NormalizedPoint: Codable, Hashable {
    var x: Double
    var y: Double
}

/// Draw 网格上的一个音。`pitchIndex` 为 0 是两个八度五声音阶的最低音，9 是最高音（共 10 个音高）。
/// 关闭 Pitch snap 时，`continuousSemitones` 保存不落在音阶上的连续音高。
struct Note: Codable, Hashable {
    var step: Int
    var pitchIndex: Int
    var continuousSemitones: Double? = nil
    var semitones: Double { continuousSemitones ?? Double(Orchestra.pentatonic[pitchIndex]) }
}

/// 用某个物品当画笔画出的一条线。
struct Stroke: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var objectID: UUID
    var points: [NormalizedPoint]
    var notes: [Note]

    /// 把手画的线变成音符：线经过的每一列（节拍）对应一个音，
    /// 音高取这一列里最接近线平均高度的那一行。
    static func snap(_ points: [NormalizedPoint], quantized: Bool = true) -> [Note] {
        let dense = densify(points)
        var heightsByStep: [Int: [Double]] = [:]
        for point in dense {
            let step = min(Orchestra.steps - 1, max(0, Int(point.x * Double(Orchestra.steps))))
            heightsByStep[step, default: []].append(point.y)
        }
        return heightsByStep.keys.sorted().map { step in
            let heights = heightsByStep[step] ?? [0.5]
            let average = heights.reduce(0, +) / Double(heights.count)
            let row = min(Orchestra.pitchCount - 1, max(0, Int(average * Double(Orchestra.pitchCount))))
            return Note(step: step, pitchIndex: Orchestra.pitchCount - 1 - row, continuousSemitones: quantized ? nil : Orchestra.continuousPitch(at: average))
        }
    }

    /// 在点和点之间补点，这样快速划过时也不会跳过某一列。
    private static func densify(_ points: [NormalizedPoint]) -> [NormalizedPoint] {
        guard points.count > 1 else { return points }
        var result: [NormalizedPoint] = [points[0]]
        for index in 1..<points.count {
            let a = points[index - 1]
            let b = points[index]
            let distance = max(abs(b.x - a.x), abs(b.y - a.y))
            let pieces = max(1, Int(distance / 0.01))
            for piece in 1...pieces {
                let t = Double(piece) / Double(pieces)
                result.append(NormalizedPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
        }
        return result
    }

    /// 用音符反过来生成线条（用于 Demo 里预先画好的旋律）。
    /// 相邻节拍上的音连成一条线；中间有空档就另起一条。
    static func fromNotes(objectID: UUID, notes: [Note]) -> [Stroke] {
        var groups: [[Note]] = []
        for note in notes.sorted(by: { $0.step < $1.step }) {
            if let last = groups.last?.last, note.step - last.step == 1 {
                groups[groups.count - 1].append(note)
            } else {
                groups.append([note])
            }
        }
        return groups.map { group in
            let points = group.map { note in
                NormalizedPoint(x: (Double(note.step) + 0.5) / Double(Orchestra.steps),
                                y: (Double(Orchestra.pitchCount - 1 - note.pitchIndex) + 0.5) / Double(Orchestra.pitchCount))
            }
            return Stroke(objectID: objectID, points: points, notes: group)
        }
    }
}

struct Orchestra: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var objects: [SoundObject] = []
    var strokes: [Stroke] = []
    var isDemo: Bool = false
    /// Missing in older saves; migrated before playback.
    var gridVersion: Int? = 2
    var pitchSnap: Bool? = true
    var hasUnsavedChanges: Bool? = false
    var savedToLibrary: Bool?
    var tempo: Double? = 90
    var beatsPerMinute: Double { tempo ?? 90 }

    /// One-time upgrade: keep old notes at the same pitch and musical beat.
    mutating func migrateLegacyGrid() {
        guard gridVersion == nil else { return }
        for i in strokes.indices {
            strokes[i].points = strokes[i].points.map { NormalizedPoint(x: $0.x, y: 0.5 + $0.y * 0.5) }
            strokes[i].notes = strokes[i].notes.map { Note(step: $0.step * 2, pitchIndex: $0.pitchIndex) }
        }
        gridVersion = 2
    }

    // MARK: 音乐规则

    static let maxObjects = 4
    /// 一个循环 = 32 个十六分音符节拍（2 小节）。
    static let steps = 32
    /// 大调五声音阶，数值是比原始录音高几个半音。
    static let pentatonic = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21]
    static var pitchCount: Int { pentatonic.count }
    static func continuousPitch(at y: Double) -> Double {
        let pitch = min(9, max(0, 9.5 - y * 10))
        let lower = Int(pitch), upper = min(9, lower + 1)
        return Double(pentatonic[lower]) + Double(pentatonic[upper] - pentatonic[lower]) * (pitch - Double(lower))
    }
    static let bpm = 90.0
    /// 一个十六分音符节拍的时长（秒）。
    static var stepDuration: Double { 60.0 / bpm / 4.0 }

    // MARK: Demo

    static let referenceID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!

    /// Editable starter from the approved prototype; independent of existing user projects.
    static var reference: Orchestra {
        let cup = SoundObject(name: "Ceramic cup", colorIndex: 0, photoFile: "reference_cup", soundFile: "demo_cup.wav", isBundled: true)
        let paper = SoundObject(name: "Folded paper", colorIndex: 1, photoFile: "reference_paper", soundFile: "demo_book.wav", isBundled: true)
        func curve(_ object: SoundObject, _ y: Double, _ amplitude: Double) -> Stroke {
            let points = (0..<90).map { i in
                let x = Double(i) / 89
                return NormalizedPoint(x: 0.1 + x * 0.8, y: y + sin(x * .pi * 2) * amplitude)
            }
            return Stroke(objectID: object.id, points: points, notes: Stroke.snap(points))
        }
        let dot = [NormalizedPoint(x: 0.70, y: 0.55)]
        return Orchestra(id: referenceID, name: "Morning table", objects: [cup, paper],
                         strokes: [curve(cup, 0.28, 0.11), curve(paper, 0.47, 0.08), Stroke(objectID: cup.id, points: dot, notes: Stroke.snap(dot))], savedToLibrary: false)
    }

    static let demoID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private static let cupID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    private static let keysID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A2")!
    private static let bookID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A3")!
    private static let spoonID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A4")!

    /// Demo 乐团使用透明物体图片和内置物品录音；副本共享相同素材。
    /// 用同名的真实录音替换 Resources 里的 WAV 文件即可。
    static var demo: Orchestra {
        Orchestra(
            id: demoID,
            name: "Kitchen Beats",
            objects: [
                SoundObject(id: cupID, name: "Cup", colorIndex: 0, photoFile: "demo_cup",
                            soundFile: "demo_cup.wav", symbol: "cup.and.saucer.fill", isBundled: true),
                SoundObject(id: keysID, name: "Keys", colorIndex: 1, photoFile: "demo_keys",
                            soundFile: "demo_keys.wav", symbol: "key.fill", isBundled: true),
                SoundObject(id: bookID, name: "Book", colorIndex: 2, photoFile: "demo_book",
                            soundFile: "demo_book.wav", symbol: "book.closed.fill", isBundled: true),
                SoundObject(id: spoonID, name: "Spoon", colorIndex: 3, photoFile: "demo_spoon",
                            soundFile: "demo_spoon.wav", symbol: "fork.knife", isBundled: true)
            ],
            // Original two-bar call-and-response, 108 BPM. Cup carries the
            // pentatonic hook; short paired notes draw little rising/falling gestures.
            // Leave rests for the recorded objects' natural decays.
            strokes: Stroke.fromNotes(objectID: cupID, notes: [
                    Note(step: 0, pitchIndex: 2),
                    Note(step: 3, pitchIndex: 3), Note(step: 4, pitchIndex: 4),
                    Note(step: 7, pitchIndex: 3), Note(step: 8, pitchIndex: 2),
                    Note(step: 10, pitchIndex: 1),
                    Note(step: 14, pitchIndex: 2), Note(step: 15, pitchIndex: 3),
                    Note(step: 16, pitchIndex: 4),
                    Note(step: 19, pitchIndex: 5), Note(step: 20, pitchIndex: 4),
                    Note(step: 23, pitchIndex: 3), Note(step: 24, pitchIndex: 2),
                    Note(step: 26, pitchIndex: 1), Note(step: 28, pitchIndex: 0)
                ])
                + Stroke.fromNotes(objectID: bookID, notes:
                    [0, 8, 14, 16, 24].map { Note(step: $0, pitchIndex: 0) })
                + Stroke.fromNotes(objectID: keysID, notes:
                    [4, 12, 20, 28].map { Note(step: $0, pitchIndex: 0) })
                + Stroke.fromNotes(objectID: spoonID, notes: [
                    Note(step: 6, pitchIndex: 0), Note(step: 12, pitchIndex: 0),
                    Note(step: 22, pitchIndex: 0), Note(step: 30, pitchIndex: 0)
                ]),
            isDemo: true,
            tempo: 108
        )
    }
}
