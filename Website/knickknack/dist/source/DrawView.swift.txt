import SwiftUI
import Pow

/// Horizontal = time; vertical = pitch. The open canvas keeps guides local to the gesture.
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
        VStack(spacing: 14) {
            canvas.frame(maxHeight: .infinity)
                .background(LinearGradient(colors: [Color(hex: 0xEFF1F1).opacity(0.1), Color(hex: 0xE7EAF0).opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26))
                .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color(hex: 0xF2F3F1).opacity(0.33), lineWidth: 1))
                .overlay(alignment: .top) {
                    VStack(spacing: 8) {
                        HStack { Text("↑ Higher pitch"); Spacer(); Text("Time →") }.opacity(livePoints.isEmpty ? 1 : 0)
                        HStack { Spacer(); Text(clock.isPlaying ? "Bar \(max(0, clock.playhead) / 16 + 1) / 2 · Beat \(max(0, clock.playhead) % 16 / 4 + 1) / 4" : "2 bars · \(Int(orchestra.beatsPerMinute)) BPM") }
                    }.font(.system(size: 11)).tracking(0.3).foregroundStyle(Color(hex: 0x53617A))
                        .padding(.horizontal, 16).padding(.top, 14).allowsHitTesting(false)
                }
                .overlay(alignment: .bottom) {
                    HStack { Text("BAR 1"); Spacer(); Text("BAR 2") }.font(.system(size: 11)).tracking(0.3)
                        .foregroundStyle(Color(hex: 0x4C5B78)).padding(.horizontal, 16).padding(.bottom, 12).allowsHitTesting(false)
                }
            brushPalette.frame(height: 102, alignment: .top)
        }.padding(.bottom, 10)
    }

    private var canvas: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                drawGuides(in: &context, size: size)
                drawPlayhead(in: &context, size: size)
                for stroke in orchestra.strokes {
                    guard let object = orchestra.objects.first(where: { $0.id == stroke.objectID }) else { continue }
                    drawLine(stroke.points, index: object.colorIndex, in: &context, size: size)
                    for note in stroke.notes where clock.isPlaying && note.step == clock.playhead {
                        let x = (CGFloat(note.step) + 0.5) * size.width / CGFloat(Orchestra.steps)
                        let near = stroke.points.filter { min(31, Int($0.x * 32)) == note.step }
                        let y = near.isEmpty ? (CGFloat(9 - note.pitchIndex) + 0.5) * size.height / 10 : near.map(\.y).reduce(0,+) / Double(near.count) * size.height
                        let center = CGPoint(x: x, y: y)
                        context.fill(Path(ellipseIn: CGRect(x: x - 19, y: y - 19, width: 38, height: 38)), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF5DC).opacity(0.67), Color(hex: 0xBDDFEA).opacity(0.63), Color(hex: 0xE8B8D3).opacity(0.36), .clear]), center: center, startRadius: 1, endRadius: 19))
                        context.fill(Path(ellipseIn: CGRect(x: x - 3, y: y - 3, width: 6, height: 6)), with: .color(Color(hex: 0xF9F4ED)))
                    }
                }
                if let brush { drawLine(livePoints, index: brush.colorIndex, in: &context, size: size) }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { draw(at: $0.location, size: proxy.size) }.onEnded { _ in finishStroke() })
            .overlay(alignment: .topLeading) {
                if let cell = lastLiveCell, let point = livePoints.last {
                    let quantized = orchestra.pitchSnap ?? true
                    let pitch = quantized ? Double(Orchestra.pentatonic[cell.pitchIndex]) : Orchestra.continuousPitch(at: point.y)
                    Text(String(format: quantized ? "+%.0f st · step %d" : "+%.1f st · step %d", pitch, cell.step + 1))
                        .font(.system(size: 12)).monospacedDigit().foregroundStyle(Color(hex: 0xF5F4EF))
                        .padding(.vertical, 7).padding(.horizontal, 10)
                        .background(Color(hex: 0x34435D).opacity(0.91), in: RoundedRectangle(cornerRadius: 13)).fixedSize()
                        .position(x: max(70, min(proxy.size.width - 70, point.x * proxy.size.width)), y: max(49, point.y * proxy.size.height - 17) - 14)
                        .allowsHitTesting(false)
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius: 26))
        .overlay {
            if orchestra.strokes.isEmpty && livePoints.isEmpty {
                Text(orchestra.objects.isEmpty ? "Add an object to start" : "Tap or draw here")
                    .font(.system(size: 20)).foregroundStyle(Color.softInk).multilineTextAlignment(.center).padding(16).allowsHitTesting(false)
            }
        }
        .accessibilityLabel("Drawing canvas. Horizontal is time, vertical is pitch. Two bars, ten pitches.")
    }

    private func drawGuides(in context: inout GraphicsContext, size: CGSize) {
        for fraction in [0.1, 0.5, 0.9] {
            let y = size.height * fraction
            var tick = Path(); tick.move(to: CGPoint(x:8,y:y)); tick.addLine(to: CGPoint(x:16,y:y))
            context.stroke(tick, with: .color(Color(hex:0x536A90).opacity(0.14)), lineWidth:1)
        }
        if let p = livePoints.last {
            let y = (floor(p.y * 10)+0.5)*size.height/10
            var guide=Path();guide.move(to:CGPoint(x:max(18,p.x*size.width-46),y:y));guide.addLine(to:CGPoint(x:min(size.width-18,p.x*size.width+46),y:y))
            context.stroke(guide,with:.color(Color(hex:0x536A90).opacity(0.27)),style:StrokeStyle(lineWidth:1,dash:[2,5]))
        }
    }

    private func drawLine(_ points: [NormalizedPoint], index: Int, in context: inout GraphicsContext, size: CGSize) {
        guard let first = points.first else { return }
        let mapped = points.map { CGPoint(x: $0.x*size.width,y:$0.y*size.height) }
        var path = Path()
        if points.count == 1 {
            path.addEllipse(in: CGRect(x: first.x*size.width-2.75,y:first.y*size.height-2.75,width:5.5,height:5.5))
            context.fill(path, with: .color(Palette.stroke(index).opacity(0.9)))
            return
        }
        path.move(to: mapped[0])
        for i in 1..<mapped.count-1 {
            path.addQuadCurve(to: CGPoint(x:(mapped[i].x+mapped[i+1].x)/2,y:(mapped[i].y+mapped[i+1].y)/2),control:mapped[i])
        }
        path.addLine(to: mapped[mapped.count-1])
        let style = StrokeStyle(lineWidth: 2.75,lineCap:.round,lineJoin:.round)
        var glow = context
        glow.addFilter(.blur(radius: 3))
        glow.stroke(path, with: .color(Palette.stroke(index).opacity(0.35)), style: style)
        context.opacity = 0.9
        context.stroke(path, with: .linearGradient(Gradient(colors: Palette.strokeGradient(index)), startPoint: CGPoint(x:0,y:size.height*0.2),endPoint:CGPoint(x:size.width,y:size.height*0.8)),style:style)
        context.opacity = 1
    }

    private func drawPlayhead(in context: inout GraphicsContext, size: CGSize) {
        guard clock.isPlaying, clock.playhead >= 0 else { return }
        let x = (CGFloat(clock.playhead)+0.5)*size.width/CGFloat(Orchestra.steps)
        let sweep = CGRect(x: x - 16, y: 0, width: 32, height: size.height)
        context.fill(Path(sweep), with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xF7F7F3).opacity(0.4), .clear]), startPoint: CGPoint(x: x - 16, y: 0), endPoint: CGPoint(x: x + 16, y: 0)))
        var line = Path();line.move(to:CGPoint(x:x,y:0));line.addLine(to:CGPoint(x:x,y:size.height))
        context.stroke(line,with:.color(Color(hex: 0x7387AA).opacity(0.27)),lineWidth:1)
    }

    private func draw(at location: CGPoint, size: CGSize) {
        guard let brush, size.width > 0, size.height > 0 else { return }
        let point = NormalizedPoint(x:min(0.999,max(0,location.x/size.width)),y:min(0.999,max(0,location.y/size.height)))
        livePoints.append(point)
        let cell = Note(step:Int(point.x*Double(Orchestra.steps)),pitchIndex:Orchestra.pitchCount-1-Int(point.y*Double(Orchestra.pitchCount)))
        if cell != lastLiveCell {
            lastLiveCell = cell
            sound.play(url:library.soundURL(for:brush),fractionalSemitones: orchestra.pitchSnap ?? true ? Double(Orchestra.pentatonic[cell.pitchIndex]) : Orchestra.continuousPitch(at: point.y))
        }
    }

    private func finishStroke() {
        defer { livePoints=[];lastLiveCell=nil }
        guard let brush, !livePoints.isEmpty else { return }
        library.addStroke(Stroke(objectID:brush.id,points:livePoints,notes:Stroke.snap(livePoints, quantized: orchestra.pitchSnap ?? true)),to:orchestra.id)
    }

    private var brushPalette: some View {
        HStack(spacing: 4) {
            ForEach(orchestra.objects) { object in
                let selected = object.id == brush?.id
                Button { brushID = object.id; sound.play(url: library.soundURL(for: object)) } label: {
                    VStack(spacing: 4) {
                        ObjectArtwork(object: object, size: 55, height: 48)
                        Text(object.name).font(.system(size: 12)).multilineTextAlignment(.center).lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 7).padding(.horizontal, 4)
                    .frame(maxWidth: 92, minHeight: 90, maxHeight: 90)
                    .background {
                        if selected {
                            Ellipse()
                                .fill(RadialGradient(colors: [Color(hex: 0xD7B7C3).opacity(0.50), Color(hex: 0xD7B7C3).opacity(0)], center: .center, startRadius: 0, endRadius: 38))
                                .padding(.top, 2).padding(.bottom, 16)
                                .blur(radius: 8)
                                .allowsHitTesting(false)
                        }
                    }
                    .background(selected ? Color(hex: 0xEEF0F1).opacity(0.37) : .clear, in: RoundedRectangle(cornerRadius: 24))
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color(hex: 0xF7F6F0).opacity(selected ? 0.27 : 0), lineWidth: 1))
                    .overlay(alignment: .bottom) {
                        if selected { Circle().fill(Color(hex: 0x34415C)).frame(width: 4, height: 4).offset(y: 6) }
                    }
                    .offset(y: selected ? -5 : 0)
                }.buttonStyle(.plain)
                .accessibilityLabel("Draw with \(object.name)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.frame(maxWidth: .infinity)
        .changeEffect(.feedback(hapticImpact: .light), value: brushID)
    }
}
