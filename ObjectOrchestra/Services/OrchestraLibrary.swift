import Foundation
import Observation
import UIKit

/// Stores orchestras as JSON and keeps photos/recordings as separate files in Documents/Media.
/// Every change is saved immediately (autosave). The demo lives only in memory and resets each launch.
///
/// Uses the iOS 17 `@Observable` data model from class (Week 04), shared with views through
/// `.environment(library)` and read with `@Environment(OrchestraLibrary.self)`.
/// Saving and loading use the class's `saveJSON` / `loadJSON` helpers (SaveLoadJSON.swift, Week 06).
@Observable
final class OrchestraLibrary {
    private(set) var orchestras: [Orchestra] = []
    /// Session copy of the demo: users can draw on it, but it is never saved.
    private(set) var demo: Orchestra = .demo
    /// The orchestra shown in the Studio. RootView remembers it between launches with @AppStorage.
    private(set) var currentID: UUID = Orchestra.demoID
    /// Set when a new orchestra should open straight into the capture sheet.
    var shouldStartCapture = false

    private let fileManager = FileManager.default
    private let imageCache = NSCache<NSString, UIImage>()
    /// Changed while views draw, so it must not be observed.
    @ObservationIgnored private var missingImages = Set<String>()
    private let indexFileName = "orchestras_v2.json"

    private var documents: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var mediaFolder: URL { documents.appendingPathComponent("Media", isDirectory: true) }

    init() {
        load()
    }

    // MARK: Lookup

    func orchestra(for id: UUID) -> Orchestra? {
        if id == Orchestra.demoID { return demo }
        return orchestras.first(where: { $0.id == id })
    }

    var current: Orchestra {
        orchestra(for: currentID) ?? demo
    }

    // MARK: Orchestras

    func open(_ id: UUID) {
        if id == Orchestra.demoID { demo = .demo }   // the demo always starts fresh
        currentID = id
    }

    /// Reopens the orchestra remembered from last time, if it still exists.
    func restore(_ id: UUID) {
        guard orchestras.contains(where: { $0.id == id }) else { return }
        currentID = id
    }

    /// Creates an empty orchestra, opens it, and asks the Studio to start capturing the first object.
    func startNewOrchestra() {
        let orchestra = Orchestra(name: "Orchestra \(orchestras.count + 1)")
        orchestras.insert(orchestra, at: 0)
        save()
        open(orchestra.id)
        shouldStartCapture = true
    }

    func rename(_ id: UUID, to name: String) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        update(id) { $0.name = String(cleaned.prefix(24)) }
    }

    func delete(_ id: UUID) {
        guard let index = orchestras.firstIndex(where: { $0.id == id }) else { return }
        let removed = orchestras.remove(at: index)
        removed.objects.forEach { deleteFiles(of: $0) }
        save()
        if currentID == id { open(Orchestra.demoID) }
    }

    /// Applies a change. Changes to the demo stay in memory; everything else is saved.
    private func update(_ id: UUID, _ change: (inout Orchestra) -> Void) {
        if id == Orchestra.demoID {
            change(&demo)
            return
        }
        guard let index = orchestras.firstIndex(where: { $0.id == id }) else { return }
        change(&orchestras[index])
        orchestras[index].updatedAt = Date()
        save()
    }

    // MARK: Objects

    /// Copies the photo and recording into permanent storage and adds the object.
    /// A cut-out photo (transparent background) is kept as PNG; a regular photo as a square JPEG.
    @discardableResult
    func addObject(to orchestraID: UUID, name: String, photo image: UIImage, isCutout: Bool,
                   recordingURL: URL) throws -> SoundObject {
        guard orchestraID != Orchestra.demoID,
              let index = orchestras.firstIndex(where: { $0.id == orchestraID }) else {
            throw LibraryError.orchestraMissing
        }
        let existing = orchestras[index].objects
        guard existing.count < Orchestra.maxObjects else { throw LibraryError.orchestraFull }

        try fileManager.createDirectory(at: mediaFolder, withIntermediateDirectories: true)
        guard let photoData = isCutout ? squareCutoutPNG(image) : squareJPEG(image) else {
            throw LibraryError.invalidPhoto
        }
        let photoName = UUID().uuidString + (isCutout ? ".png" : ".jpg")
        let audioName = UUID().uuidString + ".m4a"
        let imageURL = mediaFolder.appendingPathComponent(photoName)
        let audioURL = mediaFolder.appendingPathComponent(audioName)

        try photoData.write(to: imageURL, options: .atomic)
        do {
            try fileManager.copyItem(at: recordingURL, to: audioURL)
        } catch {
            try? fileManager.removeItem(at: imageURL)
            throw error
        }

        // Give the new object the first color not already used in this orchestra.
        let usedColors = Set(existing.map(\.colorIndex))
        let color = (0..<Orchestra.maxObjects).first(where: { !usedColors.contains($0) }) ?? existing.count

        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let object = SoundObject(name: cleaned.isEmpty ? "Object \(existing.count + 1)" : String(cleaned.prefix(16)),
                                 colorIndex: color, photoFile: photoName, soundFile: audioName)
        update(orchestraID) { $0.objects.append(object) }
        return object
    }

    func renameObject(_ objectID: UUID, in orchestraID: UUID, to name: String) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, orchestraID != Orchestra.demoID else { return }
        update(orchestraID) { orchestra in
            if let index = orchestra.objects.firstIndex(where: { $0.id == objectID }) {
                orchestra.objects[index].name = String(cleaned.prefix(16))
            }
        }
    }

    /// Removes an object, its files, and any lines drawn with it.
    func removeObject(_ objectID: UUID, from orchestraID: UUID) {
        guard orchestraID != Orchestra.demoID,
              let object = orchestra(for: orchestraID)?.objects.first(where: { $0.id == objectID }) else { return }
        update(orchestraID) { orchestra in
            orchestra.objects.removeAll { $0.id == objectID }
            orchestra.strokes.removeAll { $0.objectID == objectID }
        }
        deleteFiles(of: object)
    }

    // MARK: Draw

    func addStroke(_ stroke: Stroke, to orchestraID: UUID) {
        guard !stroke.notes.isEmpty else { return }
        update(orchestraID) { $0.strokes.append(stroke) }
    }

    func undoStroke(in orchestraID: UUID) {
        update(orchestraID) { orchestra in
            if !orchestra.strokes.isEmpty { orchestra.strokes.removeLast() }
        }
    }

    func clearStrokes(in orchestraID: UUID) {
        update(orchestraID) { $0.strokes.removeAll() }
    }

    // MARK: Files

    func soundURL(for object: SoundObject) -> URL? {
        if object.isBundled {
            let name = (object.soundFile as NSString).deletingPathExtension
            let ext = (object.soundFile as NSString).pathExtension
            return Bundle.main.url(forResource: name, withExtension: ext)
        }
        return mediaFolder.appendingPathComponent(object.soundFile)
    }

    /// Images are cached because floating objects redraw many times per second.
    func image(for object: SoundObject) -> UIImage? {
        guard let file = object.photoFile else { return nil }
        if let cached = imageCache.object(forKey: file as NSString) { return cached }
        if missingImages.contains(file) { return nil }
        let image = object.isBundled
            ? UIImage(named: file)
            : UIImage(contentsOfFile: mediaFolder.appendingPathComponent(file).path)
        if let image = image {
            imageCache.setObject(image, forKey: file as NSString)
        } else {
            missingImages.insert(file)
        }
        return image
    }

    private func deleteFiles(of object: SoundObject) {
        guard !object.isBundled else { return }
        if let photo = object.photoFile {
            try? fileManager.removeItem(at: mediaFolder.appendingPathComponent(photo))
        }
        try? fileManager.removeItem(at: mediaFolder.appendingPathComponent(object.soundFile))
    }

    /// Center-crops to a square and scales down to 800 px.
    private func squareJPEG(_ image: UIImage) -> Data? {
        let side = min(image.size.width, image.size.height)
        guard side > 0 else { return nil }
        let target: CGFloat = min(800, side)
        let scale = target / side
        let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let origin = CGPoint(x: (target - drawSize.width) / 2, y: (target - drawSize.height) / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: target, height: target), format: format)
        return renderer.jpegData(withCompressionQuality: 0.85) { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }

    /// Fits a cut-out on a transparent square with a little breathing room, max 800 px.
    private func squareCutoutPNG(_ image: UIImage) -> Data? {
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { return nil }
        let target: CGFloat = min(800, longest * 1.1)
        let scale = (target * 0.9) / longest
        let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let origin = CGPoint(x: (target - drawSize.width) / 2, y: (target - drawSize.height) / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: target, height: target), format: format)
        return renderer.pngData { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }

    private func save() {
        do {
            try saveJSON(fileName: indexFileName, val: orchestras)
        } catch {
            print("Unable to save orchestras: \(error)")
        }
    }

    private func load() {
        // No file yet on first launch: loadJSON throws FileError.missing and we start empty.
        orchestras = (try? loadJSON([Orchestra].self, fileName: indexFileName)) ?? []
    }

    enum LibraryError: LocalizedError {
        case orchestraMissing, orchestraFull, invalidPhoto
        var errorDescription: String? {
            switch self {
            case .orchestraMissing: return "This orchestra no longer exists."
            case .orchestraFull: return "An orchestra can hold up to four objects."
            case .invalidPhoto: return "That photo couldn't be used. Try another one."
            }
        }
    }
}
