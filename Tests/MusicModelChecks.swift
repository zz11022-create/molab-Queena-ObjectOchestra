import Foundation

@main
struct MusicModelChecks {
    static func main() throws {
        // Both endpoints and a fast gesture must span the whole loop without gaps.
        let points = [NormalizedPoint(x: 0,y: 1),NormalizedPoint(x: 1,y: 0)]
        let notes = Stroke.snap(points)
        precondition(notes.count == 32)
        precondition(notes.first?.pitchIndex == 0 && notes.last?.pitchIndex == 9)
        precondition(notes.allSatisfy { (0..<32).contains($0.step) && (0..<10).contains($0.pitchIndex) })
        precondition(abs(Orchestra.stepDuration * 32 - 60.0 / Orchestra.bpm * 8) < 0.0001)
        let object = SoundObject(name: "Cup",colorIndex:0,soundFile:"cup.m4a")
        var old = Orchestra(name: "Saved loop",objects:[object],strokes:[Stroke(objectID:object.id,points:[NormalizedPoint(x:0.5,y:0.1)],notes:[Note(step:8,pitchIndex:4)])])
        // Actually decode an old JSON without the new field.
        let encoded = try JSONEncoder().encode(old)
        var json = try JSONSerialization.jsonObject(with: encoded) as! [String:Any]
        json.removeValue(forKey:"gridVersion")
        old = try JSONDecoder().decode(Orchestra.self,from:JSONSerialization.data(withJSONObject:json))
        precondition(old.gridVersion == nil)
        old.migrateLegacyGrid()
        precondition(old.strokes[0].notes == [Note(step:16,pitchIndex:4)])
        precondition(abs(old.strokes[0].points[0].y-0.55) < 0.0001)
        precondition(old.objects[0].soundFile == "cup.m4a")
        let once = old.strokes
        old.migrateLegacyGrid()
        precondition(old.strokes == once)
        let restored = try JSONDecoder().decode(Orchestra.self,from:JSONEncoder().encode(old))
        precondition(restored.strokes == once && restored.gridVersion == 2)
        precondition(Orchestra.demo.strokes.flatMap(\.notes).contains { $0.step >= 16 })
        let demo = Orchestra.demo
        precondition(demo.beatsPerMinute == 108)
        precondition(Set(demo.strokes.map(\.objectID)) == Set(demo.objects.map(\.id)))
        for stroke in demo.strokes {
            precondition(Stroke.snap(stroke.points) == stroke.notes)
        }
        let starter = Orchestra.reference
        precondition(starter.objects.count == 2 && starter.strokes.count == 3)
        precondition(starter.strokes.allSatisfy { stroke in starter.objects.contains { $0.id == stroke.objectID } })
        let decodedStarter = try JSONDecoder().decode(Orchestra.self, from: JSONEncoder().encode(starter))
        precondition(decodedStarter.savedToLibrary == false && decodedStarter.strokes == starter.strokes)
        precondition(restored.savedToLibrary == nil)
        let continuous = Stroke.snap([NormalizedPoint(x: 0.3, y: 0.23)], quantized: false)
        precondition(abs(continuous[0].semitones - 16.6) < 0.001)
        precondition(Stroke.snap([NormalizedPoint(x: 0.3, y: 0.23)])[0].semitones == 16)
        precondition(Orchestra.continuousPitch(at: -1) == 21 && Orchestra.continuousPitch(at: 2) == 0)
        let continuousStroke = Stroke(objectID: object.id, points: [], notes: continuous)
        let decodedContinuous = try JSONDecoder().decode(Stroke.self, from: JSONEncoder().encode(continuousStroke))
        precondition(decodedContinuous.notes == continuous)
        print("PASS: snapping, two-bar timing, old-save decoding/migration, idempotence, roundtrip and demo coverage")
    }
}
