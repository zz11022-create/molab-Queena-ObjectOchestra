import SwiftUI
import Pow

enum StudioMode: Hashable {
    case play, draw, library
}

/// 主界面：像弹琴弦一样演奏物品（Play），或画出会循环的旋律（Draw）。
/// 分层（设计规范）：内容放在磨砂卡片上，控件用 Liquid Glass。
struct StudioView: View {
    let orchestraID: UUID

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
    @State private var showOrchestras = false
    @State private var showCanvasMenu = false
    @State private var objectToRemove: SoundObject?

    private var orchestra: Orchestra {
        library.orchestra(for: orchestraID) ?? library.demo
    }

    private var inLoopObjects: Set<UUID> {
        Set(orchestra.strokes.map(\.objectID))
    }

    var body: some View {
        ZStack {
            DreamyBackground(mood: mode == .play ? .play : mode == .draw ? .draw : .library, isPlaying: mode == .draw && clock.isPlaying)

            VStack(spacing: 0) {
                if mode == .play { header.padding(.top, 16).padding(.bottom, 10) }
                if mode == .draw { drawToolbar.padding(.top, 16).padding(.bottom, 14) }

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
                                 onRemove: { object in objectToRemove = object },
                                 onEdit: { isEditing.toggle() })
                    case .draw:
                        DrawView(orchestra: orchestra, clock: clock)
                    case .library:
                        LibraryView(close: { mode = .play })
                    }
                }
                .frame(maxHeight: .infinity)

                if mode != .draw { transport }

                navigation.padding(.top, 10)
            }
            .padding(.horizontal, 20)
            .padding(.top, -16)
            .padding(.bottom, 0)
        }
        .overlay(alignment: .topTrailing) {
            if showCanvasMenu {
                ZStack(alignment: .topTrailing) {
                    Color.clear.contentShape(Rectangle()).onTapGesture { showCanvasMenu = false }
                    canvasMenu.padding(.top, 54).padding(.trailing, 20)
                }
            }
        }
        .foregroundStyle(Color.ink)
        .preferredColorScheme(.light)
        .overlay {
            GeometryReader { geometry in
                if showCapture || showOrchestras {
                    ZStack(alignment: .bottom) {
                        Color(hex: 0x273952).opacity(0.19)
                            .ignoresSafeArea()
                            .onTapGesture { closePanel() }
                        VStack(spacing: 0) {
                            Capsule().fill(Color(hex: 0x45516A).opacity(0.25))
                                .frame(width: 34, height: 4)
                                .frame(maxWidth: .infinity).frame(height: 28)
                                .contentShape(Rectangle())
                                .gesture(DragGesture().onEnded { if $0.translation.height > 40 { closePanel() } })
                                .accessibilityLabel("Dismiss panel")
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction { closePanel() }
                            if showCapture {
                                CaptureView(orchestraID: orchestraID,
                                            onAdded: { object in newObject = object },
                                            onClose: { closePanel() })
                            } else {
                                orchestraPicker
                            }
                        }
                        .padding(.bottom, max(geometry.safeAreaInsets.bottom, 16))
                        .frame(width: geometry.size.width, height: geometry.size.height * 0.67)
                        .background(SheetMist())
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30))
                        .overlay(alignment: .top) {
                            UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30)
                                .strokeBorder(Color.white.opacity(0.5), lineWidth: 1)
                                .allowsHitTesting(false)
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .accessibilityAddTraits(.isModal)
                    }
                }
            }.ignoresSafeArea()
        }
        .animation(.easeOut(duration: 0.28), value: showCapture)
        .animation(.easeOut(duration: 0.28), value: showOrchestras)
        .onChange(of: showCapture) { _, visible in if !visible { sayHello() } }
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
            #if DEBUG
            // Launch-only visual QA; never changes saved projects.
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("--verify-interactions") { OrchestraLibrary.verifyInteractionState() }
            if let index = arguments.firstIndex(of: "--preview-page"), arguments.indices.contains(index + 1) {
                switch arguments[index + 1] {
                case "Draw": mode = .draw
                case "Library": mode = .library
                case "Capture": showCapture = true
                case "Orchestras": showOrchestras = true
                case "Settings":
                    mode = .draw
                    DispatchQueue.main.async { showCanvasMenu = true }
                case "Playing": mode = .draw; clock.start()
                default: break
                }
            }
            #endif
            if library.shouldStartCapture {
                library.shouldStartCapture = false
                // 等正在关闭的弹窗（比如乐团列表）收起后，再打开添加物品页面。
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { showCapture = true }
            }
        }
        .onDisappear { clock.stop() }
        // 线条或物品一有变化就重建 MIDI 循环（播放不会中断）。
        .onChange(of: orchestra.strokes) { _, _ in loadLoop() }
        .onChange(of: orchestra.tempo) { _, _ in loadLoop() }
        .onChange(of: orchestra.objects) { _, _ in loadLoop() }
        .onChange(of: mode) { _, _ in isEditing = false; showCanvasMenu = false }
    }

    // MARK: 顶部标题栏

    private var header: some View {
        HStack(spacing: 8) {
            Button { showOrchestras = true } label: {
                PrototypeIcon(name: "square.3.layers.3d").frame(width: 44, height: 44)
            }.buttonStyle(.plain).accessibilityLabel("Switch orchestra")
            TextField("Orchestra name", text: Binding(get: { orchestra.name }, set: { library.rename(orchestraID, to: $0) }))
                .font(.system(size: 17, weight: .medium)).tracking(-0.3)
                .frame(height: 44)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.ink.opacity(0.14)).frame(height: 1) }
            Button { saveAlbum() } label: {
                Text(orchestra.isDemo || orchestra.savedToLibrary == false || orchestra.hasUnsavedChanges == true ? "Save" : "Saved").frame(width: 56)
            }
                .buttonStyle(PrototypeButtonStyle(horizontalPadding: 0)).frame(width: 56).disabled(!orchestra.isDemo && orchestra.savedToLibrary != false && orchestra.hasUnsavedChanges != true)
        }
    }

    private var drawToolbar: some View {
        HStack(spacing: 4) {
            Button { showOrchestras = true } label: {
                HStack(spacing: 5) {
                    Text(orchestra.name).font(.system(size: 17, weight: .medium)).tracking(-0.3).lineLimit(1)
                    PrototypeIcon(name: "chevron.down")
                }.frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            }.buttonStyle(.plain)
            Button(action: toggleLoop) {
                PrototypeIcon(name: clock.isPlaying ? "stop" : "play").frame(width: 48, height: 44)
                    .foregroundStyle(.white).background(Color(hex: 0x2F3C5B), in: Capsule())
            }.buttonStyle(.plain).accessibilityLabel(clock.isPlaying ? "Stop loop" : "Play loop")
            Button { library.undoStroke(in: orchestraID) } label: {
                PrototypeIcon(name: "arrow.uturn.backward").frame(width: 44, height: 44)
            }.buttonStyle(.plain).disabled(orchestra.strokes.isEmpty).accessibilityLabel("Undo last line")
            Button { showCanvasMenu.toggle() } label: {
                PrototypeIcon(name: "ellipsis", size: 19).frame(width: 44, height: 44)
                    .background(Color(hex: 0xEEF0F2).opacity(0.41), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Canvas settings")

        }.frame(height: 48)
    }

    private var canvasMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { library.setPitchSnap(!(orchestra.pitchSnap ?? true), in: orchestraID) } label: {
                HStack(spacing: 6) {
                    Image(systemName: orchestra.pitchSnap ?? true ? "checkmark.square.fill" : "square")
                        .font(.system(size: 16))
                    Text("Pitch snap")
                }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }.accessibilityValue(orchestra.pitchSnap ?? true ? "On" : "Off")
            Text("10 pitches · 32 steps").font(.system(size: 11)).tracking(0.3)
                .foregroundStyle(Color(hex: 0x54617A)).padding(.top, 8)
            Button("Save orchestra") { saveAlbum(); showCanvasMenu = false }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            Button("Rename orchestra") { showCanvasMenu = false; renameText = orchestra.name; showRenameOrchestra = true }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            Button {
                clock.stop(); library.clearStrokes(in: orchestraID); showCanvasMenu = false
            } label: {
                HStack(spacing: 9) { PrototypeIcon(name: "trash", size: 16); Text("Clear") }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }.foregroundStyle(Color(hex: 0x84535F)).disabled(orchestra.strokes.isEmpty).padding(.top, 10)
        }.font(.system(size: 13)).buttonStyle(.plain)
            .padding(.vertical, 13).padding(.horizontal, 15).frame(width: 230)
            .background(Color(hex: 0xE6EAF0).opacity(0.95), in: RoundedRectangle(cornerRadius: 21))
            .shadow(color: Color(hex: 0x35445C).opacity(0.15), radius: 17, y: 12)
    }

    private var transport: some View {
        HStack(spacing: 15) {
            VStack(alignment: .leading, spacing: 5) {
                Text(mode == .play ? "LOOP" : "CURRENT ORCHESTRA").font(.system(size: 11)).tracking(1.3)
                Text(mode == .play ? "\(orchestra.strokes.count) lines · 2 bars" : orchestra.name)
                    .font(.system(size: 14, weight: .medium)).lineLimit(1)
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(Int(orchestra.beatsPerMinute))").font(.system(size: 17))
                Text("BPM").font(.system(size: 11))
            }
            Button(action: toggleLoop) {
                PrototypeIcon(name: clock.isPlaying ? "stop" : "play")
                    .frame(width: 46,height: 46).foregroundStyle(.white)
                    .background(Color(hex: 0x2F3C5B),in:Circle())
            }.buttonStyle(.plain).accessibilityLabel(clock.isPlaying ? "Stop loop" : "Play loop")
        }
        .padding(.vertical, 12)
        .overlay(alignment: .top) { Rectangle().fill(Color.ink.opacity(0.14)).frame(height: 1) }
    }

    private var navigation: some View {
        HStack(spacing: 0) {
            tab(.play, title: "Play", symbol: "waveform")
            tab(.draw, title: "Draw", symbol: "pencil.line")
            tab(.library, title: "Library", symbol: "books.vertical")
        }.padding(5).frame(height: 61)
        .background(Color(hex: 0xF1F1F0).opacity(0.50), in: Capsule())
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.33), lineWidth: 0.5))
        .shadow(color: Color(hex: 0x354666).opacity(0.047), radius: 9, y: 5)
    }

    private func tab(_ value: StudioMode, title: String, symbol: String) -> some View {
        Button { mode = value } label: {
            HStack(spacing: 6) {
                PrototypeIcon(name: symbol)
                Text(title).font(.system(size: 12))
            }.frame(maxWidth: .infinity, minHeight: 51)
            .background(mode == value ? Color(hex: 0xE9EDF2).opacity(0.72) : .clear, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(mode == value ? .isSelected : [])
    }

    private func saveAlbum() {
        if orchestra.isDemo { clock.stop(); library.saveDemoAsAlbum() }
        else { library.markSaved(orchestra.id) }
    }

    private func toggleLoop() {
        if orchestra.strokes.isEmpty { mode = .draw }
        else if clock.isPlaying { clock.stop() }
        else { clock.start() }
    }

    private func closePanel() {
        showCapture = false
        showOrchestras = false
    }

    private var orchestraPicker: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Your orchestras").font(.system(size: 20))
                Spacer()
                Button("Done") { showOrchestras = false }.font(.system(size: 13)).frame(minWidth: 44, minHeight: 44)
            }
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(library.orchestras + [library.demo]) { item in
                        Button {
                            clock.stop(); showOrchestras = false; library.open(item.id)
                        } label: {
                            HStack(spacing: 12) {
                                AlbumCover(id: item.id).frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.name).font(.system(size: 16, weight: .medium)).lineLimit(1)
                                    Text("\(item.objects.count) objects · \(Int(item.beatsPerMinute)) BPM").font(.system(size: 12)).foregroundStyle(Color.softInk)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: item.id == orchestraID ? "checkmark.circle.fill" : "chevron.right")
                                    .font(.system(size: item.id == orchestraID ? 20 : 13))
                            }.padding(12).frame(maxWidth: .infinity)
                                .background(Color.white.opacity(item.id == orchestraID ? 0.38 : 0.16), in: RoundedRectangle(cornerRadius: 22))
                                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.4), lineWidth: 1))
                        }.buttonStyle(.plain)
                    }
                    Button {
                        clock.stop(); showOrchestras = false; library.startNewOrchestra()
                    } label: {
                        Label("New orchestra", systemImage: "plus").font(.system(size: 15))
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(.white).background(Color(hex: 0x34425D), in: Capsule())
                    }.buttonStyle(.plain).padding(.top, 4)
                }
            }
        }.padding(.horizontal, 22).padding(.top, 4).foregroundStyle(Color.ink)

    }

    // MARK: 循环

    /// 把当前画好的内容交给 AudioKit 音序器。
    private func loadLoop() {
        clock.sound = sound
        clock.load(orchestra, library: library)
    }

    // MARK: 打招呼

    /// 新物品加进来后，播放一次它的声音，弹跳一下并迸出闪光。
    private func sayHello() {
        guard let object = newObject else { return }
        newObject = nil
        mode = .play
        sound.preload([library.soundURL(for: object)].compactMap { $0 })
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { helloObjectID = object.id }
    }
}
