import SwiftUI

/// Palette sampled from the four Slap Peach mockup screens
/// (tonight, matches, profile, discover), not the app icon.
enum Theme {
    static let tealDeep = Color(hex: 0x00A6AA)
    static let teal = Color(hex: 0x00A8A8)
    static let tealMid = Color(hex: 0x00B0B0)
    static let tealLight = Color(hex: 0x4ACFC9)
    static let tealGlass = Color(hex: 0x00B8B8)
    static let glassShade = Color(hex: 0x85B9BD)
    static let peachBlob = Color(hex: 0xEA836D)
    static let peachBlobDeep = Color(hex: 0xE08374)
    static let peach = Color(hex: 0xF89870)
    static let peachHot = Color(hex: 0xFE9C57)
    static let peachButton = Color(hex: 0xFF9858)
    static let peachHighlight = Color(hex: 0xFFF0E4)
    static let peachSoft = Color(hex: 0xF8A078)
    static let peachDeep = Color(hex: 0xC08058)
    static let peachIcon = Color(hex: 0xFF9062)
    static let glass = Color(hex: 0xD0E8E0)
    static let glassBright = Color(hex: 0xE8F8F8)
    static let glassMilk = Color(hex: 0xFBEEE4)
    static let ink = Color(hex: 0x2A6E70)
    static let accent = Color(hex: 0xFF9858)
    static let accentWarm = Color(hex: 0xFE9C57)
    static let paper = Color(hex: 0xE8F8F8)

    static var peachGradient: LinearGradient {
        LinearGradient(
            colors: [peachButton, peachHot, peach, peachDeep],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [tealDeep, teal, tealMid, tealLight],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var jellyGlassFill: LinearGradient {
        LinearGradient(
            colors: [
                glassBright.opacity(0.88),
                glass.opacity(0.62),
                tealGlass.opacity(0.28),
                glassShade.opacity(0.30),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

struct ScreenBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.backgroundGradient
                wash(size: 460, x: geo.size.width * 0.92, y: geo.size.height * 0.04, color: Theme.peachBlob.opacity(0.92))
                wash(size: 280, x: geo.size.width * 1.02, y: geo.size.height * 0.16, color: Theme.peachBlobDeep.opacity(0.70))
                wash(size: 340, x: geo.size.width * -0.04, y: geo.size.height * 0.96, color: Theme.peach.opacity(0.55))
                wash(size: 260, x: geo.size.width * 0.18, y: geo.size.height * 0.08, color: Theme.tealLight.opacity(0.22))
                wash(size: 420, x: geo.size.width * 0.50, y: geo.size.height * 1.04, color: Theme.glassShade.opacity(0.45))
                bubble(size: 86, x: geo.size.width * 0.78, y: geo.size.height * 0.12)
                bubble(size: 54, x: geo.size.width * 0.16, y: geo.size.height * 0.38)
                bubble(size: 70, x: geo.size.width * 0.88, y: geo.size.height * 0.62)
                bubble(size: 48, x: geo.size.width * 0.30, y: geo.size.height * 0.78)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }

    private func wash(size: CGFloat, x: CGFloat, y: CGFloat, color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .blur(radius: 42)
            .position(x: x, y: y)
            .allowsHitTesting(false)
    }

    private func bubble(size: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Color.white.opacity(0.72),
                        Theme.glassBright.opacity(0.22),
                        Theme.tealDeep.opacity(0.08),
                    ],
                    center: .topLeading,
                    startRadius: 2,
                    endRadius: size * 0.72
                )
            )
            .overlay {
                Circle().stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.9), Theme.glassShade.opacity(0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.5
                )
            }
            .shadow(color: Theme.glassShade.opacity(0.35), radius: 8, y: 5)
            .frame(width: size, height: size)
            .position(x: x, y: y)
            .allowsHitTesting(false)
    }
}

struct JellyGlass: ViewModifier {
    var cornerRadius: CGFloat = 28

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Theme.glassShade.opacity(0.55))
                        .offset(y: 8)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Theme.jellyGlassFill)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.0),
                                    Theme.peachBlob.opacity(0.16),
                                    Theme.glassShade.opacity(0.38),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.88), Theme.glassBright.opacity(0.18), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .padding(2)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .topLeading) {
                Capsule()
                    .fill(Color.white.opacity(0.7))
                    .frame(width: 58, height: 10)
                    .blur(radius: 1)
                    .padding(.leading, 18)
                    .padding(.top, 10)
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.95), Theme.glass.opacity(0.45), Theme.glassShade.opacity(0.55)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 2
                    )
                    .allowsHitTesting(false)
            }
            .shadow(color: Theme.tealDeep.opacity(0.45), radius: 5, y: 4)
            .shadow(color: Theme.tealDeep.opacity(0.32), radius: 18, y: 12)
    }
}

extension View {
    func jellyGlass(cornerRadius: CGFloat = 28) -> some View {
        modifier(JellyGlass(cornerRadius: cornerRadius))
    }

    func jellyPill() -> some View {
        background {
            Capsule().fill(.ultraThinMaterial)
            Capsule().fill(Theme.jellyGlassFill)
        }
        .overlay {
            Capsule()
                .fill(LinearGradient(colors: [Color.white.opacity(0.75), .clear], startPoint: .top, endPoint: .center))
                .padding(1.5)
                .allowsHitTesting(false)
        }
        .overlay {
            Capsule()
                .strokeBorder(Color.white.opacity(0.88), lineWidth: 1.5)
                .allowsHitTesting(false)
        }
        .shadow(color: Theme.glassShade.opacity(0.32), radius: 8, y: 5)
    }
}

struct JellyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .padding(.vertical, 15)
            .background {
                ZStack {
                    Capsule()
                        .fill(Theme.peachDeep.opacity(0.70))
                        .offset(y: 5)
                    Capsule().fill(Theme.peachGradient)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Theme.peachHighlight.opacity(0.85), Color.white.opacity(0.12), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .padding(2)
                    Capsule()
                        .fill(Theme.peachDeep.opacity(0.32))
                        .padding(.top, 22)
                        .blur(radius: 4)
                }
            }
            .overlay(alignment: .top) {
                Capsule()
                    .fill(Theme.peachHighlight.opacity(0.7))
                    .frame(height: 8)
                    .padding(.horizontal, 28)
                    .padding(.top, 6)
                    .blur(radius: 0.6)
                    .allowsHitTesting(false)
            }
            .overlay {
                Capsule().strokeBorder(Color.white.opacity(0.72), lineWidth: 1.5).allowsHitTesting(false)
            }
            .shadow(color: Theme.peachDeep.opacity(0.48), radius: configuration.isPressed ? 3 : 12, y: configuration.isPressed ? 2 : 8)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .offset(y: configuration.isPressed ? 2 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

struct JellyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background {
                ZStack {
                    Capsule().fill(Theme.glassShade.opacity(0.34)).offset(y: 3)
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(Theme.jellyGlassFill)
                    Capsule()
                        .fill(LinearGradient(colors: [Color.white.opacity(0.78), .clear], startPoint: .top, endPoint: .center))
                        .padding(2)
                }
            }
            .overlay { Capsule().strokeBorder(Color.white.opacity(0.88), lineWidth: 1.5).allowsHitTesting(false) }
            .shadow(color: Theme.glassShade.opacity(0.32), radius: configuration.isPressed ? 3 : 10, y: configuration.isPressed ? 2 : 6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == JellyPrimaryButtonStyle {
    static var jellyPrimary: JellyPrimaryButtonStyle { JellyPrimaryButtonStyle() }
}

extension ButtonStyle where Self == JellyButtonStyle {
    static var jelly: JellyButtonStyle { JellyButtonStyle() }
}

struct RemotePhoto: View {
    let url: String
    var body: some View {
        AsyncImage(url: URL(string: url)) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            case .failure:
                Theme.peachGradient
                    .overlay { Image(systemName: "person.fill").font(.largeTitle).foregroundStyle(.white.opacity(0.85)) }
            default:
                Theme.peachGradient.overlay { ProgressView().tint(.white) }
            }
        }
    }
}

struct PeachMark: View {
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.peachDeep.opacity(0.55))
                .offset(y: size * 0.08)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Theme.peachHighlight, Theme.peachSoft, Theme.peachIcon, Theme.peachDeep],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: size
                    )
                )
            Capsule()
                .fill(Theme.peachDeep.opacity(0.38))
                .frame(width: size * 0.08, height: size * 0.42)
            Ellipse()
                .fill(Theme.peachHighlight.opacity(0.9))
                .frame(width: size * 0.28, height: size * 0.16)
                .offset(x: -size * 0.16, y: -size * 0.18)
            Capsule()
                .fill(Theme.glassShade)
                .frame(width: size * 0.08, height: size * 0.16)
                .offset(y: -size * 0.42)
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.peachDeep.opacity(0.45), radius: 8, y: 5)
    }
}

struct SlapPeachWordmark: View {
    var compact = false
    var tagline: String? = nil

    var body: some View {
        HStack(spacing: compact ? 8 : 10) {
            PeachMark(size: compact ? 30 : 38)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 0) {
                    Text("Slap")
                        .foregroundStyle(.white)
                    Text("Peach")
                        .foregroundStyle(Theme.peachSoft)
                }
                .font(.system(size: compact ? 20 : 26, weight: .heavy, design: .rounded))
                .shadow(color: Theme.glassShade.opacity(0.45), radius: 3, y: 1)
                if let tagline {
                    Text(tagline)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Slap Peach")
    }
}

struct VoiceWaveform: View {
    var isPlaying = false
    var barCount = 22
    var tint: Color = Theme.peach

    var body: some View {
        TimelineView(.animation(minimumInterval: isPlaying ? 0.1 : 1.0, paused: false)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 3) {
                ForEach(0..<barCount, id: \.self) { index in
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: index.isMultiple(of: 2) ? [Theme.tealLight, Theme.teal] : [Theme.peachButton, Theme.peach],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 3.5, height: barHeight(index: index, time: t))
                }
            }
        }
        .frame(height: 34)
        .accessibilityHidden(true)
    }

    private func barHeight(index: Int, time: TimeInterval) -> CGFloat {
        let wave = abs(sin(time * (isPlaying ? 6.4 : 1.6) + Double(index) * 0.48))
        return 7 + CGFloat(wave) * (isPlaying ? 24 : 16)
    }
}

struct JellyOrb: View {
    var icon: String = ""
    var fill: Bool
    var size: CGFloat = 68

    var body: some View {
        ZStack {
            Circle()
                .fill((fill ? Theme.peachDeep : Theme.glassShade).opacity(0.55))
                .offset(y: 5)
            Circle()
                .fill(fill ? AnyShapeStyle(Theme.peachGradient) : AnyShapeStyle(Theme.jellyGlassFill))
            Circle()
                .fill(LinearGradient(colors: [Color.white.opacity(0.78), Color.white.opacity(0.08), .clear], startPoint: .top, endPoint: .bottom))
                .padding(3)
            Ellipse()
                .fill(Theme.peachHighlight.opacity(fill ? 0.7 : 0.4))
                .frame(width: size * 0.38, height: size * 0.16)
                .offset(y: -size * 0.22)
            if !icon.isEmpty {
                Image(systemName: icon)
                    .font(.title2.bold())
                    .foregroundStyle(fill ? .white : Theme.ink)
            }
        }
        .frame(width: size, height: size)
        .overlay { Circle().stroke(Color.white.opacity(0.82), lineWidth: 1.8) }
        .shadow(color: (fill ? Theme.peachDeep : Theme.glassShade).opacity(0.42), radius: 10, y: 7)
    }
}
