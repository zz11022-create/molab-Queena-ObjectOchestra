import SwiftUI
import UIKit
import Pow

/// 手指在哪个物品（泳道）的哪个音点上。`dot == -1` 表示按在物品本身。
struct HitKey: Hashable {
    let lane: Int
    let dot: Int
}

/// 共用的布局计算，保证画出来的位置和触摸判断永远一致。
private struct LaneLayout {
    let size: CGSize
    static let gap: CGFloat = 12
    static let inset: CGFloat = 18

    var laneHeight: CGFloat { size.height / CGFloat(Orchestra.maxObjects) }
    var cardHeight: CGFloat { max(0, laneHeight - Self.gap) }
    var objectSize: CGFloat { max(44, min(cardHeight - 28, 64)) }
    var objectCenterX: CGFloat { Self.inset + objectSize / 2 }
    var stringStart: CGFloat { Self.inset + objectSize + 20 }
    var stringEnd: CGFloat { size.width - Self.inset }
    var dotSpacing: CGFloat { max(1, (stringEnd - stringStart) / CGFloat(Orchestra.pitchCount)) }

    func laneCenterY(_ lane: Int) -> CGFloat { laneHeight * (CGFloat(lane) + 0.5) }
    func dotX(_ index: Int) -> CGFloat { stringStart + dotSpacing * (CGFloat(index) + 0.5) }
    /// 音点从低（左）到高（右）逐渐升高，一眼就能看出音高。
    func dotY(_ index: Int, lane: Int) -> CGFloat { laneCenterY(lane) + 12 - CGFloat(index) * 6 }
    func labelY(_ lane: Int) -> CGFloat { laneCenterY(lane) - cardHeight / 2 + 20 }

    func hit(_ point: CGPoint, laneCount: Int) -> HitKey? {
        guard point.y >= 0, point.x >= 0 else { return nil }
        let lane = Int(point.y / laneHeight)
        guard lane < laneCount else { return nil }
        if point.x < stringStart - 10 { return HitKey(lane: lane, dot: -1) }
        let dot = min(Orchestra.pitchCount - 1, max(0, Int((point.x - stringStart) / dotSpacing)))
        return HitKey(lane: lane, dot: dot)
    }
}

/// 记住每根手指上一次在哪个音点上，这样滑过时每个音点只触发一次。
private final class TouchTracker {
    var lastHit: [ObjectIdentifier: HitKey] = [:]
}

/// Play 模式：每个物品放在一张磨砂卡片上，带一串 5 个五声音阶音点。
/// 点玻璃球播放原声，点击或滑过音点演奏旋律。
/// 支持多根手指同时演奏。
struct PlayView: View {
    let orchestra: Orchestra
    let isEditing: Bool
    /// 在循环当前节拍上发声的物品（它们会跟着循环发光）。
    let activeObjects: Set<UUID>
    /// 在循环里画了线的物品。
    let inLoopObjects: Set<UUID>
    @Binding var helloObjectID: UUID?
    let onFirstTouch: () -> Void
    let onAdd: () -> Void
    let onRename: (SoundObject) -> Void
    let onRemove: (SoundObject) -> Void

    @Environment(OrchestraLibrary.self) private var library
    @Environment(SoundEngine.self) private var sound
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var lit: Set<HitKey> = []
    @State private var tracker = TouchTracker()
    @State private var reportedFirstTouch = false
    /// 这些计数变化时触发 Pow 动效。
    @State private var hits: [UUID: Int] = [:]
    @State private var hellos: [UUID: Int] = [:]

    var body: some View {
        GeometryReader { proxy in
            let layout = LaneLayout(size: proxy.size)
            let count = orchestra.objects.count

            ZStack(alignment: .topLeading) {
                ForEach(0..<Orchestra.maxObjects, id: \.self) { lane in
                    if lane < count {
                        objectLane(orchestra.objects[lane], lane: lane, layout: layout)
                    } else if lane == count && !orchestra.isDemo {
                        addLane(lane: lane, layout: layout)
                    }
                }

                // 触摸层只覆盖有物品的泳道，
                // 这样下面的"Add an object"泳道依然可以点。
                if !isEditing && count > 0 {
                    MultiTouchSurface { id, point, phase in
                        handleTouch(id: id, point: point, phase: phase, layout: layout)
                    }
                    .frame(width: proxy.size.width, height: layout.laneHeight * CGFloat(count))
                }
            }
        }
        .onChange(of: helloObjectID) { _, id in
            guard let id = id, let lane = orchestra.objects.firstIndex(where: { $0.id == id }) else { return }
            hellos[id, default: 0] += 1
            trigger(HitKey(lane: lane, dot: -1))
            helloObjectID = nil
        }
    }

    // MARK: 泳道

    private func objectLane(_ object: SoundObject, lane: Int, layout: LaneLayout) -> some View {
        let centerY = layout.laneCenterY(lane)
        let deep = Palette.deep(object.colorIndex)
        let objectLit = lit.contains(HitKey(lane: lane, dot: -1)) || activeObjects.contains(object.id)
        let state: String = objectLit ? "● Playing" : (inLoopObjects.contains(object.id) ? "In loop" : "")

        return ZStack(alignment: .topLeading) {
            // 磨砂卡片（内容层）
            Color.clear
                .frame(width: layout.size.width, height: layout.cardHeight)
                .frostedCard(radius: 28, glow: objectLit ? deep : nil)
                .position(x: layout.size.width / 2, y: centerY)
                .animation(.easeOut(duration: 0.2), value: objectLit)

            // 名字和状态
            HStack {
                Button {
                    if isEditing { onRename(object) }
                } label: {
                    HStack(spacing: 4) {
                        Eyebrow(text: object.name, color: .ink)
                        if isEditing {
                            Image(systemName: "pencil")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Color.ink)
                        }
                    }
                    .frame(minHeight: 28)
                }
                .buttonStyle(.plain)
                .disabled(!isEditing)
                Spacer()
                Eyebrow(text: state, color: objectLit ? deep : Color.ink.opacity(0.7))
            }
            .frame(width: max(0, layout.stringEnd - layout.stringStart))
            .position(x: (layout.stringStart + layout.stringEnd) / 2, y: layout.labelY(lane))

            // 琴弦
            Capsule()
                .fill(Color.white.opacity(0.8))
                .frame(width: max(0, layout.stringEnd - layout.stringStart), height: 1.5)
                .position(x: (layout.stringStart + layout.stringEnd) / 2, y: centerY + 4)

            // 5 个音点：小玻璃珠，随音高升高、变大
            ForEach(0..<Orchestra.pitchCount, id: \.self) { dot in
                let dotLit = lit.contains(HitKey(lane: lane, dot: dot))
                let diameter = 18 + CGFloat(dot) * 1.5
                Circle()
                    .fill(dotLit ? AnyShapeStyle(deep) : AnyShapeStyle(Color.white.opacity(0.5)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.95), lineWidth: 1))
                    .frame(width: diameter, height: diameter)
                    .scaleEffect(dotLit ? 1.45 : 1)
                    .shadow(color: deep.opacity(dotLit ? 0.9 : 0.2), radius: dotLit ? 12 : 3, y: dotLit ? 0 : 2)
                    .animation(.spring(response: 0.22, dampingFraction: 0.5), value: dotLit)
                    .position(x: layout.dotX(dot), y: layout.dotY(dot, lane: lane))
            }

            // 物品：一个带颜色的玻璃球，轻轻漂浮
            floatingObject(object, lane: lane, size: layout.objectSize, isLit: objectLit)
                .position(x: layout.objectCenterX, y: centerY)

            if isEditing {
                Button { onRemove(object) } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 24))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Color.white, Color.ink)
                }
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .position(x: layout.objectCenterX + layout.objectSize / 2 - 4,
                          y: centerY - layout.objectSize / 2 + 4)
                .accessibilityLabel("Remove \(object.name)")
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func floatingObject(_ object: SoundObject, lane: Int, size: CGFloat, isLit: Bool) -> some View {
        let glassColor = Palette.glass(object.colorIndex)
        return TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let bob = reduceMotion ? 0 : sin(time * 2 * .pi / 3.6 + Double(lane) * 1.4) * 2.5

            ZStack {
                // 玻璃后面的柔和彩色光，发声时更亮
                Circle()
                    .fill(glassColor)
                    .frame(width: size, height: size)
                    .blur(radius: 16)
                    .opacity(isLit ? 0.9 : 0.35)
                    .scaleEffect(isLit ? 1.3 : 1.0)
                GlassOrb(object: object, size: size)
                    .scaleEffect(isLit && !reduceMotion ? 1.08 : 1.0)
            }
            .offset(y: bob)
            .animation(.spring(response: 0.25, dampingFraction: 0.45), value: isLit)
        }
        .frame(width: size * 1.4, height: size * 1.4)
        // Pow：每次演奏时，波纹从球里荡开，手机轻轻震一下……
        .changeEffect(.ping(shape: Circle(), style: glassColor, count: 2), value: hits[object.id, default: 0])
        .changeEffect(.feedback(hapticImpact: .light), value: hits[object.id, default: 0])
        // ……新物品打招呼时迸出闪光。
        .changeEffect(.spray(origin: .center) {
            Image(systemName: "sparkle")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
        }, value: hellos[object.id, default: 0])
        .accessibilityLabel("Play \(object.name)")
    }

    private func addLane(lane: Int, layout: LaneLayout) -> some View {
        Button(action: onAdd) {
            HStack(spacing: 18) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(Color.ink)
                    .frame(width: layout.objectSize, height: layout.objectSize)
                    .glassSurface(Circle(), interactive: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(lane == 0 ? "Add your first object" : "Add an object")
                        .font(.system(.body, design: .rounded))
                    Text("Photo and a short sound")
                        .font(.ooCaption)
                        .foregroundStyle(Color.softInk)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.ink)
            .padding(.leading, LaneLayout.inset)
            .frame(width: layout.size.width, height: layout.cardHeight)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.95), style: StrokeStyle(lineWidth: 1.2, dash: [6, 5]))
                    .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: layout.size.width / 2, y: layout.laneCenterY(lane))
    }

    // MARK: 触摸处理

    private func handleTouch(id: ObjectIdentifier, point: CGPoint, phase: UITouch.Phase, layout: LaneLayout) {
        switch phase {
        case .began, .moved:
            let key = layout.hit(point, laneCount: orchestra.objects.count)
            if key != tracker.lastHit[id] {
                tracker.lastHit[id] = key
                if let key = key { trigger(key) }
            }
        default:
            tracker.lastHit[id] = nil
        }
    }

    private func trigger(_ key: HitKey) {
        guard orchestra.objects.indices.contains(key.lane) else { return }
        let object = orchestra.objects[key.lane]
        let semitones = key.dot >= 0 ? Orchestra.pentatonic[key.dot] : 0
        sound.play(url: library.soundURL(for: object), semitones: semitones)
        hits[object.id, default: 0] += 1

        flash(key)
        if key.dot >= 0 { flash(HitKey(lane: key.lane, dot: -1)) }

        if !reportedFirstTouch {
            reportedFirstTouch = true
            onFirstTouch()
        }
    }

    private func flash(_ key: HitKey) {
        lit.insert(key)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            lit.remove(key)
        }
    }
}

// MARK: - 多点触控

/// 一个透明的 UIKit 视图，分别报告每根手指的位置。
/// SwiftUI 手势只跟踪一根手指，但演奏乐器需要好几根。
struct MultiTouchSurface: UIViewRepresentable {
    var onTouch: (ObjectIdentifier, CGPoint, UITouch.Phase) -> Void

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = .clear
        view.onTouch = onTouch
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        view.onTouch = onTouch
    }

    final class TouchView: UIView {
        var onTouch: ((ObjectIdentifier, CGPoint, UITouch.Phase) -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, .began) }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, .moved) }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, .ended) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { report(touches, .cancelled) }

        private func report(_ touches: Set<UITouch>, _ phase: UITouch.Phase) {
            for touch in touches {
                onTouch?(ObjectIdentifier(touch), touch.location(in: self), phase)
            }
        }
    }
}
