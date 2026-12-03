import Foundation

/// One real-world object turned into an instrument.
struct SoundObject: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorIndex: Int
    /// For user objects: a file in Documents/Media. For demo objects: an image name in Assets (optional).
    var photoFile: String?
    /// For user objects: a file in Documents/Media. For demo objects: a file in the app bundle.
    var soundFile: String
    /// SF Symbol shown when there is no photo (demo placeholders).
    var symbol: String = "waveform"
    var isBundled: Bool = false

    /// Cut-out photos are saved as transparent PNGs, so the file name tells us which kind it is.
    var isCutout: Bool { photoFile?.lowercased().hasSuffix(".png") == true }
}

/// A position on the Draw canvas, normalized to 0...1 in both directions.
struct NormalizedPoint: Codable, Hashable {
    var x: Double
    var y: Double
}

/// One note on the Draw grid. `pitchIndex` 0 is the lowest pentatonic note, 4 the highest.
struct Note: Codable, Hashable {
    var step: Int
    var pitchIndex: Int
}

/// A line drawn with one object as the brush.
struct Stroke: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var objectID: UUID
    var points: [NormalizedPoint]
    var notes: [Note]

    /// Turns a hand-drawn line into notes: one note per step column the line passes through,
    /// at the pitch row closest to the line's average height in that column.
    static func snap(_ points: [NormalizedPoint]) -> [Note] {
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
            return Note(step: step, pitchIndex: Orchestra.pitchCount - 1 - row)
        }
    }

    /// Fills gaps between points so a fast swipe doesn't skip step columns.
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

    /// Builds strokes from notes (used for the pre-drawn demo melody).
    /// Notes on neighbouring steps are joined into one line; gaps start a new stroke.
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

    // MARK: Music rules

    static let maxObjects = 4
    /// One loop = 16 eighth-note steps (2 bars).
    static let steps = 16
    /// Major pentatonic, in semitones above the original recording.
    static let pentatonic = [0, 2, 4, 7, 9]
    static var pitchCount: Int { pentatonic.count }
    static let bpm = 90.0
    /// Length of one eighth-note step in seconds.
    static var stepDuration: Double { 60.0 / bpm / 2.0 }

    // MARK: Demo

    static let demoID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private static let cupID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    private static let keysID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A2")!
    private static let bookID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A3")!
    private static let spoonID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A4")!

    /// The demo orchestra. To use real photos, add images named demo_cup, demo_keys,
    /// demo_book and demo_spoon to Assets.xcassets; until then a symbol is shown.
    /// Replace the WAV files in Resources with real recordings using the same names.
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
            strokes: Stroke.fromNotes(objectID: bookID, notes: [0, 4, 8, 12].map { Note(step: $0, pitchIndex: 0) })
                + Stroke.fromNotes(objectID: cupID, notes: [
                    Note(step: 2, pitchIndex: 2), Note(step: 3, pitchIndex: 3), Note(step: 4, pitchIndex: 4),
                    Note(step: 6, pitchIndex: 3), Note(step: 10, pitchIndex: 2), Note(step: 11, pitchIndex: 1),
                    Note(step: 14, pitchIndex: 2)
                ])
                + Stroke.fromNotes(objectID: keysID, notes: [6, 14].map { Note(step: $0, pitchIndex: 2) }),
            isDemo: true
        )
    }
}
