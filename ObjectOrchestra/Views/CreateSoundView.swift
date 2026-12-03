import SwiftUI
import PhotosUI
import UIKit
import Pow

/// Capture: turn a real object into an instrument in three numbered steps (photo, name, sound).
/// Steps sit on frosted cards; buttons are Liquid Glass.
struct CaptureView: View {
    let orchestraID: UUID
    let onAdded: (SoundObject) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(OrchestraLibrary.self) private var library
    @Environment(SoundEngine.self) private var sound

    @State private var selectedItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var showCamera = false
    /// The object lifted out of its background (nil while working, or if no object was found).
    @State private var cutout: UIImage?
    @State private var isLifting = false
    @State private var useCutout = true
    /// Counts each photo so a slow lift from an older photo is ignored.
    @State private var photoVersion = 0
    @State private var name = ""
    @State private var errorMessage: String?
    @State private var offerSettings = false
    /// Goes up after each good recording (drives Pow's shine and success haptic).
    @State private var goodRecordings = 0

    private var hasRecording: Bool { sound.previewURL != nil && !sound.isRecording }
    private var canAdd: Bool { photoData != nil && !isLifting && hasRecording }
    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    private var currentStep: Int { photoData == nil ? 1 : (hasRecording ? 3 : (name.isEmpty ? 2 : 3)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: "New object · \(currentStep) of 3")
                        Text("Give an object a voice")
                            .font(.ooTitle)
                            .tracking(-0.7)
                    }
                    .padding(.bottom, 6)

                    photoStep
                    nameStep
                    soundStep

                    Button(action: add) {
                        Label("Add to orchestra", systemImage: "plus")
                            .font(.ooControl)
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .glassButton(prominent: true)
                    .disabled(!canAdd)
                    .padding(.top, 6)

                    Text(canAdd ? "Photos and sounds stay on this iPhone." : "Add a photo and record a sound to finish.")
                        .font(.ooCaption)
                        .foregroundStyle(Color.softInk)
                        .frame(maxWidth: .infinity)
                }
                .padding(24)
            }
            .foregroundStyle(Color.ink)
            .background(DreamyBackground())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker(imageData: $photoData, isPresented: $showCamera)
                    .ignoresSafeArea()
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
                // Cancelling (or finishing) never leaves a stray temporary recording behind.
                sound.discardPreview()
            }
        }
    }

    // MARK: Step 1 · Photo

    private var photoStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                StepBadge(number: 1, isDone: photoData != nil)
                VStack(alignment: .leading, spacing: 3) {
                    Eyebrow(text: "01 · Photo")
                    Text(photoStatus)
                        .font(.system(.subheadline, design: .rounded))
                }
                Spacer()
                ZStack {
                    if let cutout, useCutout {
                        Image(uiImage: cutout)
                            .resizable()
                            .scaledToFit()
                            .padding(6)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    } else if let data = photoData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .overlay {
                                if isLifting {
                                    ProgressView().tint(.white)
                                }
                            }
                    } else {
                        Image(systemName: "camera.macro")
                            .font(.system(size: 20, weight: .light))
                            .foregroundStyle(Color.softInk)
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(Circle())
                .padding(4)
                .glassSurface(Circle())
                .changeEffect(.shine(duration: 0.8), value: cutout != nil)
            }
            if cutout != nil {
                // Let people keep the full photo if the cut-out missed part of the object.
                Toggle(isOn: $useCutout.animation(.spring(duration: 0.35))) {
                    Label("Cut out background", systemImage: "scissors")
                        .font(.ooCaption)
                }
                .tint(Color.ink)
            }
            HStack(spacing: 10) {
                if cameraAvailable {
                    Button {
                        showCamera = true
                    } label: {
                        Label(photoData == nil ? "Take photo" : "Retake", systemImage: "camera")
                            .font(.ooControl)
                            .frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .glassButton()
                }
                PhotosPicker(selection: $selectedItem, matching: .images) {
                    Label(cameraAvailable ? "Library" : "Choose photo", systemImage: "photo.on.rectangle")
                        .font(.ooControl)
                        .frame(maxWidth: .infinity, minHeight: 28)
                }
                .glassButton()
            }
        }
        .padding(18)
        .frostedCard(radius: 18)
    }

    // MARK: Step 2 · Name

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                StepBadge(number: 2, isDone: !name.trimmingCharacters(in: .whitespaces).isEmpty)
                Eyebrow(text: "02 · Name")
            }
            TextField("Cup, Keys, Book…", text: $name)
                .font(.system(.body, design: .rounded))
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .padding(.horizontal, 18)
                .frame(minHeight: 46)
                .glassSurface(Capsule())
                .accessibilityLabel("Object name")
                .onChange(of: name) { _, newValue in
                    if newValue.count > 16 { name = String(newValue.prefix(16)) }
                }
        }
        .padding(18)
        .frostedCard(radius: 18)
    }

    // MARK: Step 3 · Sound

    private var soundStep: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                StepBadge(number: 3, isDone: hasRecording)
                Eyebrow(text: "03 · Sound")
                Spacer()
                Eyebrow(text: String(format: "%.1f / %.0f s", sound.secondsRecorded, SoundEngine.maxRecordingSeconds),
                        color: sound.isRecording ? Palette.deep(3) : Color.ink.opacity(0.7))
            }

            Button(action: toggleRecording) {
                ZStack {
                    if sound.isRecording {
                        RecordingWaves(level: sound.level, color: Palette.glass(3))
                            .frame(width: 200, height: 200)
                            .transition(.opacity)
                    }
                    Image(systemName: sound.isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 84, height: 84)
                        .glassSurface(Circle(), tint: sound.isRecording ? Palette.deep(3) : Color.ink, interactive: true)
                        .scaleEffect(1 + CGFloat(sound.level) * 0.12)
                        .animation(.easeOut(duration: 0.08), value: sound.level)
                }
                .frame(width: 200, height: 200)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(sound.isRecording ? "Stop recording" : "Record sound")

            Text(statusText)
                .font(.ooCaption)
                .foregroundStyle(Color.softInk)
                .multilineTextAlignment(.center)

            if hasRecording {
                Button {
                    sound.play(url: sound.previewURL)
                } label: {
                    Label("Listen", systemImage: "play.fill")
                        .font(.ooControl)
                }
                .glassButton()
            }
        }
        .padding(22)
        .frostedCard(radius: 28, glow: sound.isRecording || hasRecording ? Palette.deep(3) : nil)
        // Pow: a light sweeps across the card and the phone confirms when a sound is captured.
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
        return "Tap the mic, then knock, tap, shake or scratch your object."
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
                    ? "Object Orchestra needs the microphone to record your object. You can turn it on in Settings."
                    : "Recording couldn't start. Try again."
            }
        }
    }

    /// Right after recording: reject silent recordings, otherwise play the trimmed sound once.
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

    /// Runs Vision's subject lifting on the new photo (SubjectLifter.swift).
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
            dismiss()
        } catch {
            offerSettings = false
            errorMessage = error.localizedDescription
        }
    }
}

/// Numbered circle for a capture step; becomes a check mark when the step is done.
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
        .frame(width: 30, height: 30)
        .background(Circle().fill(isDone ? Color.ink : Color.white.opacity(0.6)))
        .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 1))
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDone)
    }
}

/// Rings that pulse out of the mic while recording, louder input = brighter rings
/// (Inferno's `circleWave` Metal shader, Shaders/CircleWaveTransformation.metal).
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

// MARK: - Camera

/// Wraps the system camera so users can photograph an object without leaving the app.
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
