import Foundation
import Observation
import UIKit

/// 用 JSON 保存所有乐团，照片和录音作为单独的文件存在 Documents/Media 里。
/// 每次改动都立刻保存（自动保存）。Demo 只存在内存里，每次启动都会重置。
///
/// 使用课上第 4 周的 iOS 17 `@Observable` 数据模型，通过 `.environment(library)`
/// 传给各页面，页面里用 `@Environment(OrchestraLibrary.self)` 读取。
/// 存取用的是课上的 `saveJSON` / `loadJSON` 工具函数（SaveLoadJSON.swift，第 6 周）。
@Observable
final class OrchestraLibrary {
    private(set) var orchestras: [Orchestra] = []
    /// 本次运行的 Demo 副本：用户可以在上面画，但永远不会保存。
    private(set) var demo: Orchestra = .demo
    /// Studio 里正在显示的乐团。RootView 用 @AppStorage 在两次启动之间记住它。
    private(set) var currentID: UUID = Orchestra.demoID
    /// 新建乐团后需要直接打开添加物品页面时设为 true。
    var shouldStartCapture = false

    private let fileManager = FileManager.default
    private let imageCache = NSCache<NSString, UIImage>()
    /// 页面绘制时会修改它，所以不能被观察。
    @ObservationIgnored private var missingImages = Set<String>()
    private let indexFileName = "orchestras_v2.json"

    private var documents: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var mediaFolder: URL { documents.appendingPathComponent("Media", isDirectory: true) }

    @ObservationIgnored private let inMemory: Bool

    init(inMemory: Bool = false) {
        self.inMemory = inMemory
        if inMemory {
            orchestras = [.reference]
            currentID = Orchestra.referenceID
            return
        }
        load()
        if orchestras.contains(where: { $0.id == Orchestra.referenceID }) { currentID = Orchestra.referenceID }
        if !UserDefaults.standard.bool(forKey: "installedApprovedReferenceV1") {
            if !orchestras.contains(where: { $0.id == Orchestra.referenceID }) {
                orchestras.insert(.reference, at: 0)
                save()
            }
            currentID = Orchestra.referenceID
            UserDefaults.standard.set(true, forKey: "installedApprovedReferenceV1")
        }
    }

    // MARK: 查找

    func orchestra(for id: UUID) -> Orchestra? {
        if id == Orchestra.demoID { return demo }
        return orchestras.first(where: { $0.id == id })
    }

    var current: Orchestra {
        orchestra(for: currentID) ?? demo
    }

    // MARK: 乐团

    func open(_ id: UUID) {
        if id == Orchestra.demoID { demo = .demo }   // Demo 每次都从头开始
        currentID = id
    }

    /// 重新打开上次记住的乐团（如果它还在的话）。
    func restore(_ id: UUID) {
        guard id == Orchestra.demoID || orchestras.contains(where: { $0.id == id }) else { return }
        currentID = id
    }

    /// 新建一个空乐团并打开，同时让 Studio 开始添加第一个物品。
    func startNewOrchestra() {
        let orchestra = Orchestra(name: "Orchestra \(orchestras.count + 1)", savedToLibrary: false)
        orchestras.insert(orchestra, at: 0)
        save()
        open(orchestra.id)
        shouldStartCapture = true
    }

    /// Save edited demo music as an independent album; bundled sounds remain bundled.
    func saveDemoAsAlbum() {
        var album = demo
        album.id = UUID()
        album.name = "Kitchen Beats Copy"
        album.isDemo = false
        album.savedToLibrary = true
        album.hasUnsavedChanges = false
        album.createdAt = Date()
        album.updatedAt = Date()
        orchestras.insert(album, at: 0)
        save()
        open(album.id)
    }

    func markSaved(_ id: UUID) {
        guard let index = orchestras.firstIndex(where: { $0.id == id }) else { return }
        orchestras[index].savedToLibrary = true
        orchestras[index].hasUnsavedChanges = false
        save()
    }

    func setPitchSnap(_ enabled: Bool, in id: UUID) {
        update(id) { orchestra in
            orchestra.pitchSnap = enabled
            for i in orchestra.strokes.indices {
                orchestra.strokes[i].notes = Stroke.snap(orchestra.strokes[i].points, quantized: enabled)
            }
        }
    }

    func setTempo(_ value: Double, in id: UUID) {
        update(id) { $0.tempo = min(200, max(40, value)) }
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

    /// 应用一次修改。Demo 的修改只留在内存里，其他乐团的修改都会保存。
    private func update(_ id: UUID, _ change: (inout Orchestra) -> Void) {
        if id == Orchestra.demoID {
            change(&demo)
            return
        }
        guard let index = orchestras.firstIndex(where: { $0.id == id }) else { return }
        change(&orchestras[index])
        orchestras[index].updatedAt = Date()
        orchestras[index].hasUnsavedChanges = true
        save()
    }

    // MARK: 物品

    /// 把照片和录音复制到永久存储，然后添加这个物品。
    /// 抠图照片（透明背景）存成 PNG；普通照片存成正方形 JPEG。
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
        let audioName = UUID().uuidString + "." + (recordingURL.pathExtension.isEmpty ? "m4a" : recordingURL.pathExtension)
        let imageURL = mediaFolder.appendingPathComponent(photoName)
        let audioURL = mediaFolder.appendingPathComponent(audioName)

        try photoData.write(to: imageURL, options: .atomic)
        do {
            try fileManager.copyItem(at: recordingURL, to: audioURL)
        } catch {
            try? fileManager.removeItem(at: imageURL)
            throw error
        }

        // 给新物品分配这个乐团里还没用过的第一个颜色。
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

    /// 删除一个物品、它的文件，以及用它画的所有线。
    func removeObject(_ objectID: UUID, from orchestraID: UUID) {
        guard orchestraID != Orchestra.demoID,
              let object = orchestra(for: orchestraID)?.objects.first(where: { $0.id == objectID }) else { return }
        update(orchestraID) { orchestra in
            orchestra.objects.removeAll { $0.id == objectID }
            orchestra.strokes.removeAll { $0.objectID == objectID }
        }
        deleteFiles(of: object)
    }

    // MARK: 绘画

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

    // MARK: 文件

    func soundURL(for object: SoundObject) -> URL? {
        if object.isBundled {
            // Older starter projects shared the book filename for folded paper.
            let file = object.photoFile == "reference_paper" && object.soundFile == "demo_book.wav"
                ? "demo_paper.wav" : object.soundFile
            let name = (file as NSString).deletingPathExtension
            let ext = (object.soundFile as NSString).pathExtension
            return Bundle.main.url(forResource: name, withExtension: ext)
        }
        return mediaFolder.appendingPathComponent(object.soundFile)
    }

    /// 图片要缓存，因为漂浮的物品每秒会重绘很多次。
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

    /// 从中间裁成正方形，并缩小到最大 800 像素。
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

    /// 把抠图放在透明正方形里，四周留一点空白，最大 800 像素。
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
        guard !inMemory else { return }
        do {
            try saveJSON(fileName: indexFileName, val: orchestras)
        } catch {
            print("Unable to save orchestras: \(error)")
        }
    }

    private func load() {
        // 第一次启动时还没有文件：loadJSON 会抛出 FileError.missing，我们就从空列表开始。
        orchestras = (try? loadJSON([Orchestra].self, fileName: indexFileName)) ?? []
        // Preserve the musical pitch and timing of existing 16-step / one-octave loops.
        var migrated = false
        for i in orchestras.indices where orchestras[i].gridVersion == nil {
            orchestras[i].migrateLegacyGrid()
            migrated = true
        }
        if migrated { save() }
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

#if DEBUG
extension OrchestraLibrary {
    static func verifyInteractionState() {
        let test = OrchestraLibrary(inMemory: true)
        let id = Orchestra.referenceID
        test.markSaved(id)
        precondition(test.current.savedToLibrary == true && test.current.hasUnsavedChanges == false)
        test.rename(id, to: "Renamed")
        precondition(test.current.name == "Renamed" && test.current.hasUnsavedChanges == true)
        test.setTempo(500, in: id)
        precondition(test.current.beatsPerMinute == 200)
        test.setTempo(1, in: id)
        precondition(test.current.beatsPerMinute == 40)
        test.setPitchSnap(false, in: id)
        precondition(test.current.strokes.flatMap(\.notes).allSatisfy { $0.continuousSemitones != nil })
        test.setPitchSnap(true, in: id)
        precondition(test.current.strokes.flatMap(\.notes).allSatisfy { $0.continuousSemitones == nil })
        test.undoStroke(in: id)
        precondition(test.current.strokes.count == 2)
        test.clearStrokes(in: id)
        precondition(test.current.strokes.isEmpty)
        test.startNewOrchestra()
        let newID = test.currentID
        precondition(test.shouldStartCapture && test.current.objects.isEmpty)
        test.open(id)
        precondition(test.currentID == id)
        test.delete(newID)
        precondition(test.orchestra(for: newID) == nil)
        test.restore(Orchestra.demoID)
        precondition(test.currentID == Orchestra.demoID)
        let result = "PASS: isolated save/edit, tempo bounds, pitch snap, undo/clear, create/open/delete and restore state"
        print(result)
        try? result.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("ui-audit.txt"), atomically: true, encoding: .utf8)
    }
}
#endif
