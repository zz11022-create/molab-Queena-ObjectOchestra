import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit
import Pow

/// 添加物品：分三个编号步骤（照片、名字、声音）把一个真实物品变成乐器。
/// 每一步放在磨砂卡片上；按钮是 Liquid Glass。
struct CaptureView: View {
    let orchestraID: UUID
    let onAdded: (SoundObject) -> Void

    let onClose: () -> Void
    @Environment(OrchestraLibrary.self) private var library
    @Environment(SoundEngine.self) private var sound

    @State private var selectedItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var showCamera = false
    @State private var showAudioImporter = false
    /// 从背景里抠出来的物品（处理中，或者没找到物品时为 nil）。
    @State private var cutout: UIImage?
    @State private var isLifting = false
    @State private var useCutout = true
    /// 每换一张照片就加一，这样旧照片的慢速抠图结果会被忽略。
    @State private var photoVersion = 0
    @State private var name = ""
    @State private var errorMessage: String?
    @State private var offerSettings = false
    /// 每录到一次有效声音就加一（触发 Pow 闪光和成功震动）。
    @State private var goodRecordings = 0

    private var hasRecording: Bool { sound.previewURL != nil && !sound.isRecording }
    private var canAdd: Bool { photoData != nil && !isLifting && hasRecording }
    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    private var currentStep: Int { photoData == nil ? 1 : (hasRecording ? 3 : (name.isEmpty ? 2 : 3)) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Add an object").font(.system(size: 20))
                Spacer()
                Button("Cancel") { onClose() }.font(.system(size: 13)).frame(minWidth: 44, minHeight: 44)
            }.padding(.horizontal, 18).padding(.top, 4).padding(.bottom, 12)
            ScrollViewReader { scroll in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    photoStep
                    nameStep
                    soundStep.id("capture-sound")


                }
                .padding(.horizontal, 18).padding(.bottom, 8)
            }
            .foregroundStyle(Color.ink)
            .clipped()
            .onAppear {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--preview-capture-bottom") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        scroll.scrollTo("capture-sound", anchor: .bottom)
                    }
                }
                #endif
            }
            }
                VStack(spacing: 7) {
                    Button(action: add) {
                        Text("Add to orchestra").font(.system(size: 15)).frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(Color(hex: canAdd ? 0xF7F4ED : 0xE4E4E9)).background(Color(hex: canAdd ? 0x34425D : 0x979EAF), in: Capsule())
                    }.buttonStyle(.plain).disabled(!canAdd)
                    Text("Add a photo and a sound to finish.").font(.system(size: 11)).foregroundStyle(Color.softInk)
                }.padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 16)
            .sheet(isPresented: $showCamera) {
                CameraPicker(imageData: $photoData, isPresented: $showCamera)
                    .ignoresSafeArea()
            }
            .fileImporter(isPresented: $showAudioImporter, allowedContentTypes: [.audio]) { result in
                do {
                    let url = try result.get()
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    try sound.importPreview(from: url)
                } catch { errorMessage = "Choose a readable audio file up to 5 seconds long." }
            }
            .onChange(of: selectedItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self) {
                        photoData = data
                    }
                }
            }
            .onChange(of: photoData) { _, data in
                liftSubject(from: data)
            }
            .onChange(of: sound.isRecording) { wasRecording, isRecording in
                if wasRecording && !isRecording { checkRecording() }
            }
            .alert("Something went wrong", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                if offerSettings {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage ?? "")
            }
            .onDisappear {
                // 取消（或完成）时都不会留下多余的临时录音。
                sound.discardPreview()
            }
        }
        .foregroundStyle(Color.ink)

    }

    // MARK: 第 1 步 · 照片

    private var photoStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                StepBadge(number: 1, isDone: photoData != nil)
                VStack(alignment: .leading, spacing: 3) {
                    Text("PHOTO").font(.system(size: 12, weight: .medium)).tracking(1).foregroundStyle(Color(hex: 0x445473))
                }
                Spacer()
                if photoData != nil {
                    Group {
                        if let cutout, useCutout { Image(uiImage: cutout).resizable().scaledToFit() }
                        else if let data = photoData, let image = UIImage(data: data) { Image(uiImage: image).resizable().scaledToFit() }
                    }.frame(width: 32, height: 32)
                }
            }
            if cutout != nil {
                // 如果抠图漏掉了物品的一部分，用户可以改用完整照片。
                Toggle(isOn: $useCutout.animation(.spring(duration: 0.35))) {
                    Label("Cut out background", systemImage: "scissors")
                        .font(.ooCaption)
                }
                .tint(Color.ink)
            }
            HStack(spacing: 8) {
                if cameraAvailable {
                    Button {
                        showCamera = true
                    } label: {
                        HStack(spacing: 7) { PrototypeIcon(name: "camera", size: 17); Text(photoData == nil ? "Take photo" : "Retake") }
                            .font(.ooControl)
                            .frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .buttonStyle(PrototypeButtonStyle())
                }
                PhotosPicker(selection: $selectedItem, matching: .images) {
                    HStack(spacing: 7) { PrototypeIcon(name: "images", size: 17); Text(cameraAvailable ? "Library" : "Choose photo") }
                        .font(.ooControl)
                        .frame(maxWidth: .infinity, minHeight: 28)
                }
                .buttonStyle(PrototypeButtonStyle())
            }
            Text(photoData == nil ? "No photo selected" : photoStatus)
                .font(.system(size: 11)).foregroundStyle(Color(hex: 0x53627B))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .prototypeGroup()
    }

    // MARK: 第 2 步 · 名字

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                StepBadge(number: 2, isDone: !name.trimmingCharacters(in: .whitespaces).isEmpty)
                Text("NAME").font(.system(size: 12, weight: .medium)).tracking(1).foregroundStyle(Color(hex: 0x445473))
            }
            TextField("", text: $name, prompt: Text("Cup, Keys, Book...").foregroundStyle(Color(hex: 0x757575)))
                .font(.system(size: 16)).textInputAutocapitalization(.words).submitLabel(.done)
                .padding(.horizontal, 16).frame(minHeight: 48)
                .background(Color(hex: 0xF5F5F1).opacity(0.52), in: RoundedRectangle(cornerRadius: 24))
                .accessibilityLabel("Object name")
                .onChange(of: name) { _, value in if value.count > 16 { name = String(value.prefix(16)) } }
        }.padding(14).prototypeGroup()
    }

    // MARK: 第 3 步 · 声音

    private var soundStep: some View {
        VStack(spacing: 12) {
            HStack(spacing: 9) {
                StepBadge(number: 3, isDone: hasRecording)
                Text("SOUND").font(.system(size: 12, weight: .medium)).tracking(1).foregroundStyle(Color(hex: 0x445473))
                Spacer()
                if sound.isRecording {
                    Text(String(format: "%.1f / 5 s", sound.secondsRecorded)).font(.system(size: 11)).monospacedDigit()
                }
            }

            VStack(spacing: 12) {
            Button(action: toggleRecording) {
                ZStack {
                    if sound.isRecording {
                        RecordingWaves(level: sound.level, color: Palette.glass(3))
                            .frame(width: 80, height: 80)
                            .transition(.opacity)
                    }
                    VStack(spacing: 6) {
                        PrototypeIcon(name: sound.isRecording ? "stop" : "mic", size: 27)
                        Text(sound.isRecording ? "Stop" : hasRecording ? "Record again" : "Record").font(.system(size: 11))
                    }
                        .foregroundStyle(.white)
                        .frame(width: 80, height: 80)
                        .background(sound.isRecording ? Color(hex: 0x9A5364) : Color(hex: 0x34425D), in: Circle())
                        .scaleEffect(1 + CGFloat(sound.level) * 0.12)
                        .animation(.easeOut(duration: 0.08), value: sound.level)
                }
                .frame(width: 80, height: 80)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.top, 10).padding(.bottom, 4)
            .accessibilityLabel(sound.isRecording ? "Stop recording" : "Record sound")

            Text(statusText)
                .font(.system(size: 12))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }

            HStack(spacing: 8) {
                Button("Upload audio") { showAudioImporter = true }
                Button("Use demo sound") {
                    do {
                        guard let url = Bundle.main.url(forResource: "demo_cup", withExtension: "wav") else { return }
                        try sound.importPreview(from: url)
                    } catch { errorMessage = "The demo sound could not be loaded." }
                }
            }.font(.system(size: 12)).buttonStyle(.plain).underline().frame(minHeight: 44)

            Text(hasRecording ? "Sound ready" : "No sound selected")
                .font(.system(size: 11)).foregroundStyle(Color(hex: 0x53627B))
                .frame(maxWidth: .infinity, alignment: .leading)
            if hasRecording {
                Button {
                    sound.play(url: sound.previewURL)
                } label: {
                    Label("Listen", systemImage: "play.fill")
                        .font(.ooControl)
                }
                .buttonStyle(PrototypeButtonStyle())
            }
        }
        .padding(14)
        .prototypeGroup()
        // Pow：录到声音时，一道光扫过卡片，手机同时震动确认。
        .changeEffect(.shine(duration: 0.8), value: goodRecordings)
        .changeEffect(.feedback(hapticNotification: .success), value: goodRecordings)
    }

    private var statusText: String {
        if sound.isRecording {
            return String(format: "Recording… %.1f s", sound.secondsRecorded)
        }
        if hasRecording {
            return "Got it! Listen back, or tap the mic to try again."
        }
        return "Choose a sound or record up to 5 seconds."
    }

    private func toggleRecording() {
        if sound.isRecording {
            sound.stopRecording()
            return
        }
        sound.requestPermissionAndRecord { success in
            if !success {
                offerSettings = SoundEngine.microphoneDenied
                errorMessage = offerSettings
                    ? "Knickknack needs the microphone to record your object. You can turn it on in Settings."
                    : "Recording couldn't start. Try again."
            }
        }
    }

    /// 录音刚结束时：如果是静音就拒绝，否则把裁剪后的声音播放一遍。
    private func checkRecording() {
        guard let url = sound.previewURL else { return }
        if sound.hasAudibleSound(url: url) {
            goodRecordings += 1
            sound.play(url: url)
        } else {
            sound.discardPreview()
            offerSettings = false
            errorMessage = "We couldn't hear anything. Try again closer to the mic."
        }
    }

    private var photoStatus: String {
        if photoData == nil { return "Photograph your object" }
        if isLifting { return "Cutting out your object…" }
        if cutout == nil { return "Using the full photo" }
        return useCutout ? "Cut out · looks good" : "Using the full photo"
    }

    /// 对新照片运行 Vision 抠图（SubjectLifter.swift）。
    private func liftSubject(from data: Data?) {
        photoVersion += 1
        let version = photoVersion
        cutout = nil
        useCutout = true
        guard let data, let image = UIImage(data: data) else {
            isLifting = false
            return
        }
        isLifting = true
        Task {
            let lifted = await SubjectLifter.cutout(from: image)
            guard version == photoVersion else { return }
            withAnimation(.spring(duration: 0.45)) {
                cutout = lifted
                isLifting = false
            }
        }
    }

    private func add() {
        guard let url = sound.previewURL else { return }
        let useLifted = useCutout && cutout != nil
        let original = photoData.flatMap { UIImage(data: $0) }
        guard let photo = useLifted ? cutout : original else { return }
        do {
            let object = try library.addObject(to: orchestraID, name: name, photo: photo,
                                               isCutout: useLifted, recordingURL: url)
            onAdded(object)
            onClose()
        } catch {
            offerSettings = false
            errorMessage = error.localizedDescription
        }
    }
}

/// 每一步前面的编号圆圈；这一步完成后变成对勾。
private struct StepBadge: View {
    let number: Int
    let isDone: Bool

    var body: some View {
        ZStack {
            if isDone {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
            } else {
                Text("\(number)")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.ink)
            }
        }
        .frame(width: 27, height: 27)
        .background(Circle().fill(isDone ? Color.ink : Color.clear))
        .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 1))
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDone)
    }
}

/// 录音时从麦克风向外扩散的波纹，输入声音越大波纹越亮
/// （Inferno 的 `circleWave` Metal 着色器，Shaders/CircleWaveTransformation.metal）。
private struct RecordingWaves: View {
    let level: Double
    let color: Color
    @State private var start = Date.now

    var body: some View {
        let brightness = 0.6 + level * 2.0
        let tint = color
        TimelineView(.animation) { timeline in
            let elapsed = start.distance(to: timeline.date)
            Rectangle()
                .fill(Color.white)
                .visualEffect { content, proxy in
                    content.colorEffect(
                        ShaderLibrary.circleWave(
                            .float2(proxy.size),
                            .float(elapsed),
                            .float(brightness),
                            .float(1),
                            .float(1.5),
                            .float(70),
                            .float2(0.5, 0.5),
                            .color(tint)
                        )
                    )
                }
                .clipShape(Circle())
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private extension View {
    func chipStyle() -> some View {
        self
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.75), in: Capsule())
    }
}

// MARK: - 相机

/// 包装系统相机，让用户不用离开 App 就能给物品拍照。
struct CameraPicker: UIViewControllerRepresentable {
    @Binding var imageData: Data?
    @Binding var isPresented: Bool

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) { }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.imageData = image.jpegData(compressionQuality: 0.9)
            }
            parent.isPresented = false
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.isPresented = false
        }
    }
}

private extension View {
    func prototypeGroup() -> some View {
        self.background(Color(hex: 0xF2F3EF).opacity(0.27), in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.4), lineWidth: 1))
    }
}
