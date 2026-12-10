import SwiftUI
import UIKit

// MARK: - 颜色（PRD §9.2）

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    static let cream = Color(hex: 0xF3ECE3)
    static let ink = Color(hex: 0x293555)
    /// 次要文字颜色。比之前更深，在玻璃上也看得清。
    static let softInk = Color(hex: 0x52617C)
    static let aqua = Color(hex: 0xA8DDD6)
}

enum Palette {
    /// 每个物品的柔和色：蜜桃、粉蓝、薰衣草紫、浅粉。
    static let objectColors: [Color] = [
        Color(hex: 0xF4C2A1), Color(hex: 0xA9C8EC), Color(hex: 0xC9C3EC), Color(hex: 0xF2C4CE)
    ]
    /// 每个物品颜色的深色版本，用于必须看得清的线和点。
    static let objectDeep: [Color] = [
        Color(hex: 0xE08A5C), Color(hex: 0x5F8FD0), Color(hex: 0x8A80D2), Color(hex: 0xD27A92)
    ]
    /// 每个物品饱和度更高的"玻璃染色"：物品玻璃球用的颜色。
    static let objectGlass: [Color] = [
        Color(hex: 0xF7B489), Color(hex: 0x8DB6F0), Color(hex: 0xB7A9F0), Color(hex: 0xF4A9C0)
    ]

    // Stable, luminous brush colors from the approved prototype.
    static let strokeColors = [Color(hex: 0xFFF000), Color(hex: 0x00E5ED), Color(hex: 0xFF6629), Color(hex: 0x863DFF)]
    static func stroke(_ index: Int) -> Color { strokeColors[abs(index) % 4] }
    static func strokeGradient(_ index: Int) -> [Color] {
        let values: [[UInt32]] = [[0xEFC900, 0xFFF12D, 0xFFDB00], [0x00BAD5, 0x00E5ED, 0x00C6DF],
                                  [0xFF6629, 0xFFAD52, 0xFF7840], [0x863DFF, 0xB57AFF, 0x9454ED]]
        return values[abs(index) % 4].map { Color(hex: $0) }
    }

    static func soft(_ index: Int) -> Color { objectColors[abs(index) % objectColors.count] }
    static func deep(_ index: Int) -> Color { objectDeep[abs(index) % objectDeep.count] }
    static func glass(_ index: Int) -> Color { objectGlass[abs(index) % objectGlass.count] }
}

// MARK: - 字体（设计规范 v0.1）

extension Font {
    /// 乐团名字：大号、细体、圆体。
    static let ooLargeTitle = Font.system(.largeTitle, design: .default, weight: .light)
    /// 弹窗标题。
    static let ooTitle = Font.system(.title, design: .default, weight: .light)
    /// 按钮和控件。
    static let ooControl = Font.system(size: 13, weight: .regular)
    /// 卡片下方的提示文字。
    static let ooCaption = Font.system(size: 12)
}

/// 卡片顶部的小号等宽大写标签（"CUP · PLAYING"）。
struct Eyebrow: View {
    let text: String
    var color: Color = Color.ink.opacity(0.7)

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .tracking(2)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

// MARK: - Liquid Glass（iOS 26），旧系统用磨砂材质替代

extension View {
    /// iOS 26+ 用苹果的 Liquid Glass，旧系统用磨砂材质。
    /// 用在控件层：按钮、切换开关、按钮栏、玻璃球。
    @ViewBuilder
    func glassSurface<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(GlassMaker.make(tint: tint, interactive: interactive), in: shape)
        } else {
            self
                .background(.ultraThinMaterial, in: shape)
                .background((tint ?? .clear).opacity(0.35), in: shape)
                .overlay(shape.stroke(Color.white.opacity(0.6), lineWidth: 0.8))
                .shadow(color: Color.ink.opacity(0.12), radius: 12, y: 6)
        }
    }

    /// 给内容用的较浅的磨砂面板（物品泳道、Draw 画布）。
    func frostedCard(radius: CGFloat, glow: Color? = nil) -> some View {
        self
            .background(Material.ultraThinMaterial.opacity(0.85), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.25), .white.opacity(0.6)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing),
                                  lineWidth: 1)
            }
            .shadow(color: (glow ?? Color.ink).opacity(glow == nil ? 0.08 : 0.3), radius: 18, y: 9)
    }

    /// iOS 26+ 用原生玻璃按钮样式，之前的系统用外观一致的胶囊样式。
    /// 这里特意设置文字颜色：各页面把墨蓝设为文字颜色，
    /// 不设的话，醒目（墨蓝底）按钮就会变成墨蓝玻璃上的墨蓝字。
    @ViewBuilder
    func glassButton(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                self.foregroundStyle(Color.white).buttonStyle(.glassProminent)
            } else {
                self.foregroundStyle(Color.ink).buttonStyle(.glass)
            }
        } else {
            self.buttonStyle(FallbackGlassButtonStyle(prominent: prominent))
        }
    }
}

@available(iOS 26.0, *)
private enum GlassMaker {
    static func make(tint: Color?, interactive: Bool) -> Glass {
        var glass = Glass.regular
        if let tint = tint { glass = glass.tint(tint) }
        if interactive { glass = glass.interactive() }
        return glass
    }
}

private struct FallbackGlassButtonStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ooControl)
            .foregroundStyle(prominent ? Color.white : Color.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(prominent ? AnyShapeStyle(Color.ink.opacity(0.85)) : AnyShapeStyle(Material.ultraThinMaterial), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(prominent ? 0.3 : 0.7), lineWidth: 0.8))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - 背景：柔和的彩色光 + Inferno 颗粒

/// 颗粒由 Inferno 的 `whiteNoise` Metal 着色器生成（Shaders/WhiteNoise.metal）。
/// 时间值是固定的，所以颗粒是静止的，不会闪烁。
struct GrainOverlay: View {
    var opacity: Double = 0.12

    var body: some View {
        Rectangle()
            .fill(Color.white)
            .colorEffect(ShaderLibrary.whiteNoise(.float(7.3)))
            .blendMode(.multiply)
            .opacity(opacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// 梦幻背景：奶油色底加饱和的粉彩光，让上面的玻璃有颜色可以折射。
enum PageMood: Float { case play = 0, draw = 1, library = 2 }

/// The approved mist palette, with restrained refraction only during loop playback.
struct DreamyBackground: View {
    var mood: PageMood = .play
    var isPlaying = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now
    @State private var frozenTime: Double = 6
    @State private var modeFrom: Float = 0
    @State private var modeTarget: Float = 0
    @State private var modeChanged = Date.now
    @State private var rippleFrom: Float = 0
    @State private var rippleTarget: Float = 0
    @State private var rippleChanged = Date.now

    private func eased(_ from: Float, _ to: Float, since date: Date, now: Date) -> Float {
        from + (to - from) * Float(1 - exp(-max(0, now.timeIntervalSince(date)) * 1.52))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let time = reduceMotion ? frozenTime : 6 + start.distance(to: timeline.date) * 0.35
            let ripple: Float = reduceMotion ? 0 : eased(rippleFrom, rippleTarget, since: rippleChanged, now: timeline.date)
            let page = reduceMotion ? mood.rawValue : eased(modeFrom, modeTarget, since: modeChanged, now: timeline.date)
            Rectangle().fill(Color.cream)
                .visualEffect { view, proxy in
                    view.colorEffect(ShaderLibrary.orchestraMist(
                        .float2(proxy.size), .float(time), .float(page), .float(ripple)))
                }
        }
        .overlay {
            LinearGradient(stops: mood == .draw ? [
                .init(color: Color(hex: 0xE9EDF4).opacity(0.27), location: 0),
                .init(color: Color(hex: 0xD9E3F1).opacity(0.13), location: 0.44),
                .init(color: Color(hex: 0xCCD8EA).opacity(0.60), location: 0.78),
                .init(color: Color(hex: 0xCCD8EA).opacity(0.73), location: 1)
            ] : [
                .init(color: Color(hex: 0xEEF2EF).opacity(0.5), location: 0),
                .init(color: Color(hex: 0xEEE9F0).opacity(0.145), location: 0.45),
                .init(color: Color(hex: 0xE8E8F0).opacity(0.38), location: 1)
            ], startPoint: mood == .draw ? .top : UnitPoint(x: 0.267, y: 0), endPoint: mood == .draw ? .bottom : UnitPoint(x: 0.733, y: 1))
        }
        .onAppear { modeFrom = mood.rawValue; modeTarget = mood.rawValue; rippleTarget = isPlaying ? 1 : 0 }
        .onChange(of: mood) { _, newValue in
            let now = Date.now
            modeFrom = eased(modeFrom, modeTarget, since: modeChanged, now: now)
            modeTarget = newValue.rawValue; modeChanged = now
        }
        .onChange(of: isPlaying) { _, playing in
            let now = Date.now
            rippleFrom = eased(rippleFrom, rippleTarget, since: rippleChanged, now: now)
            rippleTarget = playing ? 1 : 0; rippleChanged = now
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced { frozenTime = 6 + start.distance(to: .now) * 0.35 }
            else { start = Date.now.addingTimeInterval(-(frozenTime - 6) / 0.35) }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - 物品图像

/// 在圆形里显示物品照片；还没有照片时显示它的图标。
struct ObjectArtwork: View {
    let object: SoundObject
    var size: CGFloat
    var height: CGFloat? = nil
    @Environment(OrchestraLibrary.self) private var library

    var body: some View {
        Group {
            if let image = library.image(for: object) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .saturation(0.72)
                    .contrast(0.94)
                    .shadow(color: Color.ink.opacity(0.1), radius: 3, y: 3)
            } else {
                Image(systemName: object.symbol)
                    .font(.system(size: size * 0.42, weight: .light))
                    .foregroundStyle(Color.softInk)
            }
        }
        .frame(width: size, height: height ?? size)

    }
}

/// 放在带颜色玻璃球里的物品照片。
struct GlassOrb: View {
    let object: SoundObject
    var size: CGFloat

    var body: some View {
        ObjectArtwork(object: object, size: size - 10)
            .padding(5)
            .glassSurface(Circle(), tint: Palette.glass(object.colorIndex).opacity(0.55))
    }
}

// MARK: - 按钮

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ooControl)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Color.ink, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// 圆形玻璃图标按钮，44pt。
struct GlassIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(Color.ink)
            .frame(width: 44, height: 44)
            .glassSurface(Circle(), interactive: true)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// Exact prototype control surfaces. Avoid platform-dependent Liquid Glass geometry.
struct PrototypeButtonStyle: ButtonStyle {
    var prominent = false
    var horizontalPadding: CGFloat = 16
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13))
            .foregroundStyle(prominent ? Color.white : Color.ink)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: 44)
            .background(prominent ? Color(hex: 0x2F3C5B) : Color(hex: 0xEEF0F2).opacity(0.55), in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Official Lucide vectors used by the prototype; license in Licenses/Lucide.txt.
struct PrototypeIcon: View {
    let name: String
    var size: CGFloat = 18
    private var asset: String {
        let names = ["waveform": "audio-lines", "books.vertical": "library", "pencil.line": "pencil-line",
                     "square.3.layers.3d": "layers", "stop": "square", "arrow.uturn.backward": "undo-2",
                     "chevron.down": "chevron-down"]
        return "lucide_" + (names[name] ?? name)
    }
    var body: some View {
        Image(asset).renderingMode(.template).resizable().scaledToFit()
            .frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// Shared frosted sheet surface, tinted by the app's pink/blue palette.
struct SheetMist: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            LinearGradient(colors: [Color(hex: 0xDED9E3).opacity(0.80), Color(hex: 0xCED5E2).opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}
