import SwiftUI
import UIKit
import Pow

/// Which object (lane) and which note dot a finger is on. `dot == -1` means the object itself.
struct HitKey: Hashable {
    let lane: Int
    let dot: Int
}

/// Shared geometry, so drawing and touch detection always agree.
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
    /// Dots rise from low (left) to high (right), so pitch reads at a glance.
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

/// Remembers which dot each finger was last on, so sliding triggers each dot once.
private final class TouchTracker {
    var lastHit: [ObjectIdentifier: HitKey] = [:]
}

/// Play mode: every object sits on a frosted card with a string of 5 pentatonic dots.
/// Tap the glass orb for the original sound, tap or slide across dots to play a melody.
/// Several fingers can play at once.
struct PlayView: View {
    let orchestra: Orchestra
    let isEditing: Bool
    /// Objects that sounded on the loop's current step (they glow along with the loop).
    let activeObjects: Set<UUID>
    /// Objects that have lines drawn in the loop.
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
    /// Pow change effects fire when these counters change.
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

                // The touch surface covers only the lanes that have objects,
                // so the "Add an object" lane below stays tappable.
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

    // MARK: Lanes

    private func objectLane(_ object: SoundObject, lane: Int, layout: LaneLayout) -> some View {
        let centerY = layout.laneCenterY(lane)
        let deep = Palette.deep(object.colorIndex)
        let objectLit = lit.contains(HitKey(lane: lane, dot: -1)) || activeObjects.contains(object.id)
        let state: String = objectLit ? "● Playing" : (inLoopObjects.contains(object.id) ? "In loop" : "")

        return ZStack(alignment: .topLeading) {
            // Frosted card (content layer)
            Color.clear
                .frame(width: layout.size.width, height: layout.cardHeight)
                .frostedCard(radius: 28, glow: objectLit ? deep : nil)
                .position(x: layout.size.width / 2, y: centerY)
                .animation(.easeOut(duration: 0.2), value: objectLit)

            // Name and state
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

            // The string
            Capsule()
                .fill(Color.white.opacity(0.8))
                .frame(width: max(0, layout.stringEnd - layout.stringStart), height: 1.5)
                .position(x: (layout.stringStart + layout.stringEnd) / 2, y: centerY + 4)

            // The 5 note dots: small glass beads, rising and growing with pitch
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

            // The object: a tinted glass orb, floating gently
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
                // Soft coloured light behind the glass, stronger while it sounds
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
        // Pow: rings ripple out of the orb and the phone taps lightly each time it's played…
        .changeEffect(.ping(shape: Circle(), style: glassColor, count: 2), value: hits[object.id, default: 0])
        .changeEffect(.feedback(hapticImpact: .light), value: hits[object.id, default: 0])
        // …and sparkles burst out when a new object says hello.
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

    // MARK: Touch handling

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

// MARK: - Multi-touch

/// A transparent UIKit view that reports every finger separately.
/// SwiftUI gestures only follow one finger, but playing an instrument needs several.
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
