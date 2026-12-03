import SwiftUI
import Pow

enum StudioMode: Hashable {
    case play, draw
}

/// The main screen: play objects like strings (Play) or draw melodies that loop (Draw).
/// Layers (design spec): content on frosted cards, controls on Liquid Glass.
struct StudioView: View {
    let orchestraID: UUID
    let openLibrary: () -> Void

    @Environment(OrchestraLibrary.self) private var library
    @Environment(SoundEngine.self) private var sound
    @AppStorage("hasPlayedOnce") private var hasPlayedOnce = false
    @Environment(LoopClock.self) private var clock

    @State private var mode: StudioMode = .play
    @State private var isEditing = false
    @State private var showCapture = false
    @State private var newObject: SoundObject?
    @State private var helloObjectID: UUID?

    @State private var showRenameOrchestra = false
    @State private var objectToRename: SoundObject?
    @State private var renameText = ""
    @State private var objectToRemove: SoundObject?

    private var orchestra: Orchestra {
        library.orchestra(for: orchestraID) ?? library.demo
    }

    private var inLoopObjects: Set<UUID> {
        Set(orchestra.strokes.map(\.objectID))
    }

    var body: some View {
        ZStack {
            DreamyBackground()

            VStack(spacing: 18) {
                header
                ModePicker(mode: $mode)

                Group {
                    switch mode {
                    case .play:
                        PlayView(orchestra: orchestra,
                                 isEditing: isEditing,
                                 activeObjects: clock.activeObjects,
                                 inLoopObjects: inLoopObjects,
                                 helloObjectID: $helloObjectID,
                                 onFirstTouch: { withAnimation { hasPlayedOnce = true } },
                                 onAdd: { showCapture = true },
                                 onRename: { object in
                                     renameText = object.name
                                     objectToRename = object
                                 },
                                 onRemove: { object in objectToRemove = object })
                    case .draw:
                        DrawView(orchestra: orchestra, clock: clock)
                    }
                }
                .frame(maxHeight: .infinity)

                if mode == .play && !hasPlayedOnce {
                    Text("Tap an object, or slide across its dots")
                        .font(.ooCaption)
                        .foregroundStyle(Color.softInk)
                        .transition(.opacity)
                }

                bottomBar
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .foregroundStyle(Color.ink)
        .sheet(isPresented: $showCapture, onDismiss: sayHello) {
            CaptureView(orchestraID: orchestraID, onAdded: { object in newObject = object })
        }
        .alert("Rename orchestra", isPresented: $showRenameOrchestra) {
            TextField("Name", text: $renameText)
            Button("Save") { library.rename(orchestraID, to: renameText) }
            Button("Cancel", role: .cancel) { }
        }
        .alert("Rename object", isPresented: Binding(
            get: { objectToRename != nil },
            set: { if !$0 { objectToRename = nil } }
        )) {
            TextField("Name", text: $renameText)
            Button("Save") {
                if let object = objectToRename {
                    library.renameObject(object.id, in: orchestraID, to: renameText)
                }
                objectToRename = nil
            }
            Button("Cancel", role: .cancel) { objectToRename = nil }
        }
        .confirmationDialog("Remove \(objectToRemove?.name ?? "this object")?",
                            isPresented: Binding(
                                get: { objectToRemove != nil },
                                set: { if !$0 { objectToRemove = nil } }
                            ),
                            titleVisibility: .visible) {
            Button("Remove object", role: .destructive) {
                if let object = objectToRemove {
                    library.removeObject(object.id, from: orchestraID)
                    if library.orchestra(for: orchestraID)?.objects.isEmpty ?? true { isEditing = false }
                }
                objectToRemove = nil
            }
        } message: {
            Text("Its recording and any lines drawn with it will be deleted.")
        }
        .onAppear {
            sound.preload(orchestra.objects.compactMap { library.soundURL(for: $0) })
            loadLoop()
            if library.shouldStartCapture {
                library.shouldStartCapture = false
                // Wait for any closing sheet (e.g. the Library) before opening Capture.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { showCapture = true }
            }
        }
        .onDisappear { clock.stop() }
        // Redraw the MIDI loop whenever a line or an object changes (it keeps playing).
        .onChange(of: orchestra.strokes) { _, _ in loadLoop() }
        .onChange(of: orchestra.objects) { _, _ in loadLoop() }
        .onChange(of: mode) { _, _ in isEditing = false }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Eyebrow(text: orchestra.isDemo ? "Demo orchestra" : "Your orchestra")
                Spacer()
                if !orchestra.isDemo && mode == .play && !orchestra.objects.isEmpty {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { isEditing.toggle() }
                    } label: {
                        Image(systemName: isEditing ? "checkmark" : "slider.horizontal.3")
                    }
                    .buttonStyle(GlassIconButtonStyle())
                    .accessibilityLabel(isEditing ? "Done editing" : "Edit objects")
                }
                Button(action: openLibrary) {
                    Image(systemName: "square.stack")
                }
                .buttonStyle(GlassIconButtonStyle())
                .accessibilityLabel("Your orchestras")
            }

            HStack(alignment: .lastTextBaseline) {
                Button {
                    guard !orchestra.isDemo else { return }
                    renameText = orchestra.name
                    showRenameOrchestra = true
                } label: {
                    Text(orchestra.name)
                        .font(.ooLargeTitle)
                        .tracking(-0.8)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .buttonStyle(.plain)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Int(Orchestra.bpm))")
                        .font(.system(.title3, design: .monospaced, weight: .light))
                    Eyebrow(text: "BPM")
                }
            }
        }
    }

    // MARK: Bottom bar (control layer: Liquid Glass)

    private var bottomBar: some View {
        HStack(spacing: 10) {
            if mode == .draw {
                Button {
                    library.undoStroke(in: orchestraID)
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                        .font(.ooControl)
                        .frame(minHeight: 30)
                }
                .glassButton()
                .accessibilityLabel("Undo last line")
                .disabled(orchestra.strokes.isEmpty)
            }

            loopButton

            if mode == .draw {
                Button {
                    clock.stop()
                    library.clearStrokes(in: orchestraID)
                } label: {
                    Label("Clear", systemImage: "trash")
                        .font(.ooControl)
                        .frame(minHeight: 30)
                }
                .glassButton()
                .accessibilityLabel("Clear canvas")
                .disabled(orchestra.strokes.isEmpty)
            } else if orchestra.isDemo {
                Button {
                    clock.stop()
                    library.startNewOrchestra()
                } label: {
                    Label("Make your own", systemImage: "sparkles")
                        .font(.ooControl)
                        .frame(minHeight: 30)
                }
                .glassButton()
            }
        }
    }

    /// Play / stop the drawn loop. If nothing is drawn yet, it takes you to Draw instead.
    private var loopButton: some View {
        Button {
            if orchestra.strokes.isEmpty {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { mode = .draw }
            } else if clock.isPlaying {
                clock.stop()
            } else {
                clock.start()
            }
        } label: {
            ShimmerLabel(isShimmering: clock.isPlaying) {
                Label(loopTitle, systemImage: clock.isPlaying ? "stop.fill" : (orchestra.strokes.isEmpty ? "scribble.variable" : "play.fill"))
                    .font(.ooControl)
            }
            .frame(maxWidth: .infinity, minHeight: 30)
        }
        .glassButton(prominent: true)
        .changeEffect(.feedback(hapticImpact: .medium), value: clock.isPlaying)
    }

    private var loopTitle: String {
        if orchestra.strokes.isEmpty { return "Draw a loop" }
        return clock.isPlaying ? "Stop loop" : "Play loop"
    }

    // MARK: Loop

    /// Hands the current drawings to the AudioKit sequencer.
    private func loadLoop() {
        clock.sound = sound
        clock.load(orchestra, library: library)
    }

    // MARK: Hello

    /// After a new object is added, it plays its sound once, bounces and sparkles.
    private func sayHello() {
        guard let object = newObject else { return }
        newObject = nil
        mode = .play
        sound.preload([library.soundURL(for: object)].compactMap { $0 })
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { helloObjectID = object.id }
    }
}

// MARK: - Mode picker

/// Play / Draw switch. On iOS 26 the selected pill is one piece of Liquid Glass that
/// flows from one side to the other; earlier systems get a frosted pill that slides.
struct ModePicker: View {
    @Binding var mode: StudioMode
    @Namespace private var namespace

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                GlassEffectContainer(spacing: 8) {
                    segments(glass: true)
                }
            } else {
                segments(glass: false)
                    .padding(4)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.6), lineWidth: 0.8))
            }
        }
        .changeEffect(.feedback(hapticImpact: .light), value: mode)
    }

    @ViewBuilder
    private func segments(glass: Bool) -> some View {
        HStack(spacing: 4) {
            segment(.play, title: "Play", icon: "hand.tap", glass: glass)
            segment(.draw, title: "Draw", icon: "scribble.variable", glass: glass)
        }
    }

    private func segment(_ value: StudioMode, title: String, icon: String, glass: Bool) -> some View {
        let isSelected = mode == value
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { mode = value }
        } label: {
            Label(title, systemImage: icon)
                .font(.ooControl)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, minHeight: 40)
                .contentShape(Capsule())
                .modifier(SegmentBackground(isSelected: isSelected, glass: glass, namespace: namespace))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SegmentBackground: ViewModifier {
    let isSelected: Bool
    let glass: Bool
    let namespace: Namespace.ID

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if glass && isSelected {
                content
                    .glassEffect(.regular.interactive(), in: Capsule())
                    .glassEffectID("selected-mode", in: namespace)
            } else if glass {
                content
            } else {
                fallback(content)
            }
        } else {
            fallback(content)
        }
    }

    private func fallback(_ content: Content) -> some View {
        content.background {
            if isSelected {
                Capsule()
                    .fill(Color.white.opacity(0.75))
                    .shadow(color: Color.ink.opacity(0.14), radius: 6, y: 3)
                    .matchedGeometryEffect(id: "selected-mode", in: namespace)
            }
        }
    }
}

// MARK: - Inferno shimmer

/// While the loop plays, a band of light sweeps across the button label
/// (Inferno's `shimmer` Metal shader, Shaders/Shimmer.metal).
struct ShimmerLabel<Content: View>: View {
    let isShimmering: Bool
    @ViewBuilder let content: Content
    @State private var start = Date.now

    var body: some View {
        if isShimmering {
            let loopLength = Orchestra.stepDuration * Double(Orchestra.steps / 2)
            TimelineView(.animation) { timeline in
                let elapsed = start.distance(to: timeline.date)
                content
                    // Slightly off-white, so the shimmer has room to brighten it to pure white.
                    .foregroundStyle(Color(hex: 0xD3DAF5))
                    .visualEffect { view, proxy in
                        view.colorEffect(
                            ShaderLibrary.shimmer(
                                .float2(proxy.size),
                                .float(elapsed),
                                .float(loopLength),
                                .float(0.35),
                                .float(0.9)
                            )
                        )
                    }
            }
        } else {
            content
        }
    }
}
