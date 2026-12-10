import SwiftUI
import UIKit

struct PlayView: View {
    let orchestra: Orchestra
    let isEditing: Bool
    let activeObjects: Set<UUID>
    let inLoopObjects: Set<UUID>
    @Binding var helloObjectID: UUID?
    let onFirstTouch: () -> Void
    let onAdd: () -> Void
    let onRename: (SoundObject) -> Void
    let onRemove: (SoundObject) -> Void
    let onEdit: () -> Void
    @Environment(OrchestraLibrary.self) private var library
    @Environment(SoundEngine.self) private var sound
    @State private var register = 0
    @State private var lit: [UUID: Int] = [:]
    @State private var touches: [ObjectIdentifier: Int] = [:]
    @State private var feedback = ""

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Button(isEditing ? "Done" : "Edit", action: onEdit)
                        .buttonStyle(.plain).frame(minWidth: 52, minHeight: 44).disabled(orchestra.objects.isEmpty)
                    Spacer(minLength: 0)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("Tempo").font(.system(size: 13))
                        Text("BPM").font(.system(size: 10)).foregroundStyle(Color(hex: 0x505B72))
                    }
                    HStack(spacing: 0) {
                        Button { library.setTempo(orchestra.beatsPerMinute - 5, in: orchestra.id) } label: {
                            Text("−").font(.system(size: 21)).frame(width: 44, height: 44)
                        }.accessibilityLabel("Decrease tempo")
                        TextField("90", value: Binding(get: { Int(orchestra.beatsPerMinute) }, set: { library.setTempo(Double($0), in: orchestra.id) }), format: .number)
                            .keyboardType(.numberPad).multilineTextAlignment(.center).font(.system(size: 16))
                            .frame(width: 52, height: 44).background(Color(hex: 0xEDF0F2).opacity(0.44), in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityLabel("Tempo in BPM")
                        Button { library.setTempo(orchestra.beatsPerMinute + 5, in: orchestra.id) } label: {
                            Text("+").font(.system(size: 21)).frame(width: 44, height: 44)
                        }.accessibilityLabel("Increase tempo")
                    }

                }.buttonStyle(.plain).padding(.bottom,10)
                HStack {
                    Text("YOUR OBJECTS").tracking(0.3)
                    Spacer()
                    Text("\(orchestra.objects.count) / 4")
                }.font(.system(size:11)).frame(minHeight:20).padding(.vertical,12)
                    .overlay(alignment:.bottom) { Rectangle().fill(Color.ink.opacity(0.18)).frame(height:1) }
                HStack(spacing:4) {
                    octave("Lower octave",value:0)
                    octave("Higher octave",value:1)
                }.padding(4).background(Color(hex:0xEDF0F1).opacity(0.33),in:Capsule()).padding(.top,14).padding(.bottom,12)
                ForEach(orchestra.objects) { object in row(object) }
                if orchestra.objects.count < 4 {
                    Button(action:onAdd) {
                        HStack(spacing:8) {
                            Image(systemName:"plus").font(.system(size:26,weight:.light))
                                .frame(width:83,height:90)
                                .background(RadialGradient(colors:[Color.white.opacity(0.4),.clear],center:.center,startRadius:0,endRadius:45))
                            VStack(alignment:.leading,spacing:5) {
                                Text("Add an object").font(.system(size:16,weight:.medium))
                                Text("Photo + sound → your next instrument").font(.system(size:13)).foregroundStyle(Color.softInk)
                                HStack {
                                    ForEach(0..<5) { i in
                                        Text("·").font(.system(size:20)).frame(width:32,height:32)
                                            .overlay(Circle().stroke(Color.softInk.opacity(0.25),style:StrokeStyle(lineWidth:1,dash:[3,3])))
                                            .offset(y:CGFloat(i)*(-4))
                                        if i<4 { Spacer(minLength:0) }
                                    }
                                }.frame(height:45,alignment:.bottom)
                            }
                        }.padding(.top,20).padding(.bottom,12).frame(maxWidth:.infinity,alignment:.leading)
                    }.buttonStyle(.plain)
                    .overlay(alignment:.bottom) { Rectangle().fill(Color.ink.opacity(0.13)).frame(height:1) }
                }
                Text(feedback).font(.system(size:12)).foregroundStyle(Color.softInk)
                    .frame(maxWidth:.infinity,minHeight:28,alignment:.leading).padding(.top,13)
            }.padding(.bottom,12)
        }
        .onChange(of:helloObjectID) { _, id in
            if let object=orchestra.objects.first(where:{$0.id==id}) { play(object,pitch:0);helloObjectID=nil }
        }
    }

    private func octave(_ title:String,value:Int) -> some View {
        Button { register=value;touches.removeAll() } label: {
            Text(title).font(.system(size:13)).frame(maxWidth:.infinity,minHeight:44)
                .foregroundStyle(register==value ? Color.white : Color(hex:0x3D4E6B))
                .background(register==value ? Color(hex:0x34425C) : .clear,in:Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(register==value ? .isSelected : [])
    }

    private func row(_ object:SoundObject) -> some View {
        HStack(spacing:8) {
            Button { play(object,pitch:0) } label: {
                ObjectArtwork(object:object,size:80).frame(width:83,height:102)
            }.buttonStyle(.plain).accessibilityLabel("Play original \(object.name)")
            VStack(alignment:.leading,spacing:4) {
                if isEditing {
                    HStack {
                        Button(object.name) { onRename(object) }.font(.system(size:16))
                        Spacer()
                        Button("Remove",role:.destructive) { onRemove(object) }.font(.system(size:13))
                    }.frame(minHeight:44)
                } else {
                    Text(object.name).font(.system(size:16,weight:.medium)).tracking(-0.3)
                    Text(object.isBundled ? "Demo sound" : "Your recording").font(.system(size:13)).lineSpacing(4).frame(minHeight: 19.5).foregroundStyle(Color(hex:0x505B72))
                }
                notes(object)
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.frame(minHeight: 110).padding(.top,22).padding(.bottom,18)
            .overlay(alignment:.bottom) { Rectangle().fill(Color.ink.opacity(0.13)).frame(height:1) }
    }

    private func notes(_ object:SoundObject) -> some View {
        GeometryReader { proxy in
            let spacing=max(0,(proxy.size.width-44)/4)
            ZStack(alignment:.topLeading) {
                Path { p in
                    p.move(to:CGPoint(x:20,y:48));p.addLine(to:CGPoint(x:proxy.size.width-20,y:20))
                }.stroke(Color(hex:0x56648B).opacity(0.2),lineWidth:1)
                ForEach(0..<5) { i in
                    let pitch=i+register*5
                    let n=Orchestra.pentatonic[pitch]
                    Text(n==0 ? "0" : "+\(n)").font(.system(size:12))
                        .foregroundStyle(lit[object.id]==pitch ? .white : Color(hex:0x394460))
                        .frame(width:36,height:36)
                        .background(lit[object.id]==pitch ? Color(hex:0x394766) : Color(hex:0xECEDF1).opacity(0.79),in:Circle())
                        .shadow(color:Color.ink.opacity(0.08),radius:2,y:2)
                        .frame(width:44,height:44)
                        .position(x:22+CGFloat(i)*spacing,y:50-CGFloat(i)*5)
                        .accessibilityLabel("\(object.name), plus \(n) semitones")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { play(object,pitch:pitch) }
                }
                if !isEditing {
                    MultiTouchSurface { id,point,phase in
                        if phase == .ended || phase == .cancelled { touches[id]=nil;return }
                        guard point.x>=0,point.x<=proxy.size.width,point.y>=0,point.y<=72 else { touches[id]=nil;return }
                        let i=min(4,max(0,Int((point.x-22)/max(1,spacing)+0.5)))+register*5
                        if touches[id] != i { touches[id]=i;play(object,pitch:i) }
                    }
                }
            }
        }.frame(height:72)
    }

    private func play(_ object:SoundObject,pitch:Int) {
        sound.play(url:library.soundURL(for:object),semitones:Orchestra.pentatonic[pitch])
        lit[object.id]=pitch
        feedback="\(object.name) · +\(Orchestra.pentatonic[pitch]) semitones"
        onFirstTouch()
        DispatchQueue.main.asyncAfter(deadline:.now()+0.18) { if lit[object.id]==pitch { lit[object.id]=nil } }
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
