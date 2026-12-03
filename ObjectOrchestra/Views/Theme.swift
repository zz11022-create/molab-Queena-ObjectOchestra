import SwiftUI
import UIKit

// MARK: - Colors (PRD §9.2)

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    static let cream = Color(hex: 0xF3ECE3)
    static let ink = Color(hex: 0x2E3F7A)
    /// Secondary text. Darker than before so it stays readable on glass.
    static let softInk = Color(hex: 0x4A5280)
    static let aqua = Color(hex: 0xA8DDD6)
}

enum Palette {
    /// Soft pastel per object: peach, powder blue, lavender, blush.
    static let objectColors: [Color] = [
        Color(hex: 0xF4C2A1), Color(hex: 0xA9C8EC), Color(hex: 0xC9C3EC), Color(hex: 0xF2C4CE)
    ]
    /// Deeper version of each object color, for lines and dots that must stay visible.
    static let objectDeep: [Color] = [
        Color(hex: 0xE08A5C), Color(hex: 0x5F8FD0), Color(hex: 0x8A80D2), Color(hex: 0xD27A92)
    ]
    /// Saturated "glass tint" per object: what the object's glass orb is tinted with.
    static let objectGlass: [Color] = [
        Color(hex: 0xF7B489), Color(hex: 0x8DB6F0), Color(hex: 0xB7A9F0), Color(hex: 0xF4A9C0)
    ]

    static func soft(_ index: Int) -> Color { objectColors[abs(index) % objectColors.count] }
    static func deep(_ index: Int) -> Color { objectDeep[abs(index) % objectDeep.count] }
    static func glass(_ index: Int) -> Color { objectGlass[abs(index) % objectGlass.count] }
}

// MARK: - Type (design spec v0.1)

extension Font {
    /// Orchestra name: large, light, rounded.
    static let ooLargeTitle = Font.system(.largeTitle, design: .rounded, weight: .light)
    /// Sheet titles.
    static let ooTitle = Font.system(.title, design: .rounded, weight: .light)
    /// Buttons and controls.
    static let ooControl = Font.system(.subheadline, design: .rounded, weight: .medium)
    /// Hints under cards.
    static let ooCaption = Font.system(.caption, design: .rounded)
}

/// Small monospaced caps label used at the top of cards ("CUP · PLAYING").
struct Eyebrow: View {
    let text: String
    var color: Color = Color.ink.opacity(0.7)

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .tracking(2)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

// MARK: - Liquid Glass (iOS 26) with a frosted fallback

extension View {
    /// Apple's Liquid Glass on iOS 26+, a frosted material on older systems.
    /// Use it for the control layer: buttons, pickers, bars, orbs.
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

    /// A lighter frosted panel for content (object lanes, the Draw canvas).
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

    /// Native glass button styles on iOS 26+, a matching capsule style before that.
    /// The label colour is set here on purpose: screens set ink as their text colour, and
    /// without this a prominent (ink-tinted) button would get ink text on ink glass.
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

// MARK: - Background: pastel light + Inferno grain

/// Grain made by Inferno's `whiteNoise` Metal shader (Shaders/WhiteNoise.metal).
/// The time value is fixed, so the grain is still rather than flickering.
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

/// The dreamy background: cream with saturated pastel light, so the glass above has colour to bend.
struct DreamyBackground: View {
    var body: some View {
        ZStack {
            Color.cream
            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height
                ZStack {
                    Circle().fill(Palette.glass(1).opacity(0.85))
                        .frame(width: w * 0.8).position(x: w * 0.05, y: h * 0.1)
                    Circle().fill(Palette.glass(0).opacity(0.8))
                        .frame(width: w * 0.62).position(x: w * 0.98, y: h * 0.3)
                    Circle().fill(Palette.glass(2).opacity(0.75))
                        .frame(width: w * 0.68).position(x: w * 0.08, y: h * 0.62)
                    Circle().fill(Palette.glass(3).opacity(0.75))
                        .frame(width: w * 0.68).position(x: w * 0.95, y: h * 0.8)
                    Circle().fill(Color.aqua.opacity(0.8))
                        .frame(width: w * 0.58).position(x: w * 0.45, y: h * 1.02)
                }
                .blur(radius: 50)
            }
            GrainOverlay()
        }
        .ignoresSafeArea()
    }
}

// MARK: - Object artwork

/// Shows an object's photo in a circle, or its symbol if it has no photo yet.
struct ObjectArtwork: View {
    let object: SoundObject
    var size: CGFloat
    @Environment(OrchestraLibrary.self) private var library

    var body: some View {
        ZStack {
            Circle().fill(Palette.soft(object.colorIndex))
            if let image = library.image(for: object) {
                if object.isCutout {
                    // A cut-out sits on its color like a sticker, with a soft shadow.
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .padding(size * 0.1)
                        .shadow(color: Palette.deep(object.colorIndex).opacity(0.35), radius: size * 0.04, y: size * 0.03)
                } else {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            } else {
                Image(systemName: object.symbol)
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(Palette.deep(object.colorIndex))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

/// An object's photo set inside a tinted glass orb.
struct GlassOrb: View {
    let object: SoundObject
    var size: CGFloat

    var body: some View {
        ObjectArtwork(object: object, size: size - 10)
            .padding(5)
            .glassSurface(Circle(), tint: Palette.glass(object.colorIndex).opacity(0.55))
    }
}

// MARK: - Buttons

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

/// Round glass icon button, 44 pt.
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
