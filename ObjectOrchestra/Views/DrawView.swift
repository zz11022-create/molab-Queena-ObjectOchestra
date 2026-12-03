import SwiftUI
import Pow

/// Draw 模式：选一个物品当画笔来画。从左到右是时间，从上到下是音高。
/// 线条会吸附到 16 个节拍和 5 个五声音阶音上，所以画什么都在拍子上、都不走调。
struct DrawView: View {
    let orchestra: Orchestra
    var clock: LoopClock

    @Environment(OrchestraLibrary.self) private var library
    @Environment(SoundEngine.self) private var sound

    @State private var brushID: UUID?
    @State private var livePoints: [NormalizedPoint] = []
    @State private var lastLiveCell: Note?

    private var brush: SoundObject? {
        orchestra.objects.first(where: { $0.id == brushID }) ?? orchestra.objects.first
    }

    var body: some View {
        VStack(spacing: 18) {
            if orchestra.objects.isEmpty {
                emptyState
            } else {
                canvasCard
                brushPalette
            }
        }
    }

    // MARK: 画布卡片

    private var canvasCard: some View {
        VStack(spacing: 10) {
            HStack {
                Eyebrow(text: "Loop · 2 bars")
                Spacer()
                Eyebrow(text: clock.isPlaying ? "● Beat \(clock.playhead / 2 + 1)" : "Stopped", color: .ink)
            }
            HStack(spacing: 6) {
                VStack {
                    Eyebrow(text: "High", color: .softInk)
                    Spacer()
                    Image(systemName: "arrow.up")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.softInk)
                    Spacer()
                    Eyebrow(text: "Low", color: .softInk)
                }
                .frame(width: 30)
                canvas
            }
            HStack(spacing: 0) {
                ForEach(1...8, id: \.self) { beat in
                    let isCurrent = clock.isPlaying && clock.playhead / 2 + 1 == beat
                    Text("\(beat)")
                        .font(.system(size: 10, weight: isCurrent ? .semibold : .regular, design: .monospaced))
                        .foregroundStyle(isCurrent ? Color.ink : Color.softInk)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.leading, 36)
        }
        .padding(20)
        .frostedCard(radius: 36)
        // Pow：循环每绕回开头一次，一道光扫过卡片。
        .changeEffect(.shine(duration: 0.9), value: clock.loopCount)
    }

    private var canvas: some View {
        GeometryReader { proxy in
            let size = proxy.size
            Canvas { context, canvasSize in
                drawGrid(in: &context, size: canvasSize)
                drawPlayhead(in: &context, size: canvasSize)
                for stroke in orchestra.strokes {
                    drawStroke(stroke, in: &context, size: canvasSize)
                }
                if let brush = brush, livePoints.count > 0 {
                    drawLine(livePoints, color: Palette.deep(brush.colorIndex), in: &context, size: canvasSize)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        draw(at: value.location, size: size)
                    }
                    .onEnded { _ in
                        finishStroke()
                    }
            )
        }
        .overlay(alignment: .center) {
            if orchestra.strokes.isEmpty && livePoints.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "scribble.variable")
                        .font(.system(size: 28, weight: .light))
                    Text("Draw a line here")
                        .font(.system(.body, design: .rounded))
                    Text("Higher means higher notes")
                        .font(.ooCaption)
                        .foregroundStyle(Color.softInk)
                }
                .foregroundStyle(Color.ink.opacity(0.8))
                .allowsHitTesting(false)
            }
        }
    }

    private func cellRect(step: Int, pitchIndex: Int, size: CGSize) -> CGRect {
        let cellWidth = size.width / CGFloat(Orchestra.steps)
        let cellHeight = size.height / CGFloat(Orchestra.pitchCount)
        let row = Orchestra.pitchCount - 1 - pitchIndex
        return CGRect(x: CGFloat(step) * cellWidth, y: CGFloat(row) * cellHeight, width: cellWidth, height: cellHeight)
    }

    private func drawGrid(in context: inout GraphicsContext, size: CGSize) {
        // 音高行：白色虚线，在磨砂玻璃上看得清。
        for row in 0..<Orchestra.pitchCount {
            let y = size.height * (CGFloat(row) + 0.5) / CGFloat(Orchestra.pitchCount)
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
            context.stroke(path, with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: 1, dash: [2, 5]))
        }
        // 每 4 拍一条小节线；中间那条（第 1 和第 2 小节之间）更明显。
        for step in stride(from: 4, to: Orchestra.steps, by: 4) {
            let x = size.width * CGFloat(step) / CGFloat(Orchestra.steps)
            var path = Path()
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
            context.stroke(path, with: .color(.white.opacity(step == 8 ? 0.95 : 0.5)), lineWidth: 1)
        }
    }

    private func drawStroke(_ stroke: Stroke, in context: inout GraphicsContext, size: CGSize) {
        guard let object = orchestra.objects.first(where: { $0.id == stroke.objectID }) else { return }
        let color = Palette.deep(object.colorIndex)
        drawLine(stroke.points, color: color, in: &context, size: size)

        // 线吸附到音符的位置显示小圆点；播放线经过时会发光。
        for note in stroke.notes {
            let rect = cellRect(step: note.step, pitchIndex: note.pitchIndex, size: size)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let isPlaying = note.step == clock.playhead
            if isPlaying {
                let glow = CGRect(x: center.x - 18, y: center.y - 18, width: 36, height: 36)
                var glowContext = context
                glowContext.addFilter(.blur(radius: 8))
                glowContext.fill(Path(ellipseIn: glow), with: .color(color.opacity(0.85)))
            }
            let radius: CGFloat = isPlaying ? 7 : 3.5
            let dot = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            context.fill(dot, with: .color(.white))
            context.stroke(dot, with: .color(color), lineWidth: 1.5)
        }
    }

    private func drawLine(_ points: [NormalizedPoint], color: Color, in context: inout GraphicsContext, size: CGSize) {
        guard !points.isEmpty else { return }
        let mapped = points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
        var path = Path()
        if points.count == 1 {
            path.addEllipse(in: CGRect(x: mapped[0].x - 7, y: mapped[0].y - 7, width: 14, height: 14))
            context.fill(path, with: .color(color.opacity(0.9)))
            return
        }
        path.addLines(mapped)

        // 柔和的白色光晕加实心线芯，看起来像在玻璃上喷枪画出的笔触。
        var halo = context
        halo.addFilter(.blur(radius: 5))
        halo.stroke(path, with: .color(.white.opacity(0.6)),
                    style: StrokeStyle(lineWidth: 16, lineCap: .round, lineJoin: .round))
        context.stroke(path, with: .color(color),
                       style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
    }

    private func drawPlayhead(in context: inout GraphicsContext, size: CGSize) {
        guard clock.isPlaying, clock.playhead >= 0 else { return }
        let stepWidth = size.width / CGFloat(Orchestra.steps)
        let band = CGRect(x: CGFloat(clock.playhead) * stepWidth, y: 0, width: stepWidth, height: size.height)
        context.fill(Path(roundedRect: band, cornerRadius: stepWidth / 2), with: .color(.white.opacity(0.55)))
    }

    // MARK: 绘画输入

    private func draw(at location: CGPoint, size: CGSize) {
        guard let brush = brush, size.width > 0, size.height > 0 else { return }
        let point = NormalizedPoint(x: min(1, max(0, Double(location.x / size.width))),
                                    y: min(1, max(0, Double(location.y / size.height))))
        livePoints.append(point)

        // 手指进入新的格子就播放这个音，所以画的同时也在演奏。
        let step = min(Orchestra.steps - 1, Int(point.x * Double(Orchestra.steps)))
        let row = min(Orchestra.pitchCount - 1, Int(point.y * Double(Orchestra.pitchCount)))
        let cell = Note(step: step, pitchIndex: Orchestra.pitchCount - 1 - row)
        if cell != lastLiveCell {
            lastLiveCell = cell
            sound.play(url: library.soundURL(for: brush), semitones: Orchestra.pentatonic[cell.pitchIndex])
        }
    }

    private func finishStroke() {
        defer {
            livePoints = []
            lastLiveCell = nil
        }
        guard let brush = brush, !livePoints.isEmpty else { return }
        let stroke = Stroke(objectID: brush.id, points: livePoints, notes: Stroke.snap(livePoints))
        library.addStroke(stroke, to: orchestra.id)
    }

    // MARK: 画笔

    private var brushPalette: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: "Draw with")
            HStack(spacing: 10) {
                ForEach(orchestra.objects) { object in
                    brushTile(object)
                }
            }
        }
        // Pow：切换画笔时轻轻震动一下。
        .changeEffect(.feedback(hapticImpact: .light), value: brushID)
    }

    private func brushTile(_ object: SoundObject) -> some View {
        let isSelected = object.id == brush?.id
        let tileShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return Button {
            brushID = object.id
            sound.play(url: library.soundURL(for: object))
        } label: {
            VStack(spacing: 6) {
                ObjectArtwork(object: object, size: 44)
                Text(object.name)
                    .font(.system(.caption, design: .rounded, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 84)
            .contentShape(tileShape)
            .glassSurface(tileShape, tint: isSelected ? Palette.glass(object.colorIndex).opacity(0.5) : nil, interactive: true)
            .overlay(tileShape.strokeBorder(Palette.deep(object.colorIndex), lineWidth: isSelected ? 1.5 : 0))
            .scaleEffect(isSelected ? 1.04 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Draw with \(object.name)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "scribble.variable")
                .font(.system(size: 36, weight: .light))
            Text("Add an object in Play first")
                .font(.system(.title3, design: .rounded, weight: .light))
            Text("Each object becomes a brush you can draw with.")
                .font(.ooCaption)
                .foregroundStyle(Color.softInk)
            Spacer()
        }
        .foregroundStyle(Color.ink)
        .multilineTextAlignment(.center)
    }
}
