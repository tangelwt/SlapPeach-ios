import SwiftUI

enum Theme {
    static let tealDeep = Color(hex: 0x006B74)
    static let teal = Color(hex: 0x007D82)
    static let tealMid = Color(hex: 0x00A4A3)
    static let tealLight = Color(hex: 0x66E1D7)
    static let lagoon = Color(hex: 0x004C54)
    static let glassShade = Color(hex: 0x7EC7C6)
    static let peach = Color(hex: 0xFF9272)
    static let peachSoft = Color(hex: 0xFFC0A3)
    static let peachHighlight = Color(hex: 0xFFF1D9)
    static let peachDeep = Color(hex: 0xAD3553)
    static let cherry = Color(hex: 0xF14F72)
    static let apricot = Color(hex: 0xFFB770)
    static let glass = Color(hex: 0xBFECE6)
    static let glassBright = Color(hex: 0xEBFFFA)
    static let glassMilk = Color(hex: 0xFFF1E3)
    static let ink = Color(hex: 0x064E53)
    static let accent = Color(hex: 0xE95663)
    static let accentWarm = Color(hex: 0xFFB970)
    static let paper = Color(hex: 0xEDFCF8)

    static var peachGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: apricot, location: 0),
                .init(color: peach, location: 0.38),
                .init(color: cherry, location: 0.77),
                .init(color: peachDeep, location: 1),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var jellyGlassFill: LinearGradient {
        LinearGradient(
            colors: [glassBright.opacity(0.55), glass.opacity(0.30), teal.opacity(0.30)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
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
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            ZStack {
                MeshGradient(
                    width: 3,
                    height: 3,
                    points: [[0, 0], [0.52, 0], [1, 0], [0, 0.47], [0.51, 0.51], [1, 0.56], [0, 1], [0.51, 1], [1, 1]],
                    colors: [
                        Theme.tealDeep, Theme.teal, Theme.lagoon,
                        Color(hex: 0x008A90), Color(hex: 0x009D9D), Theme.tealMid,
                        Theme.teal, Color(hex: 0x00A6A7), Color(hex: 0x45C9BF),
                    ]
                )

                RadialGradient(
                    colors: [Theme.tealLight.opacity(0.55), .clear],
                    center: UnitPoint(x: 0.52, y: 0.85),
                    startRadius: 5,
                    endRadius: width * 0.7
                )

                fold(warm: true)
                    .frame(width: width * 0.57, height: height * 0.28)
                    .rotationEffect(.degrees(25))
                    .position(x: width * 0.99, y: height * 0.035)
                fold(warm: false)
                    .frame(width: width * 0.64, height: height * 0.39)
                    .rotationEffect(.degrees(180))
                    .position(x: width * 0.06, y: height * 1.035)
                fold(warm: false)
                    .frame(width: width * 0.46, height: height * 0.31)
                    .rotationEffect(.degrees(13))
                    .position(x: width * 1.12, y: height * 0.71)

                droplet(size: 26).position(x: width * 0.66, y: height * 0.13)
                droplet(size: 10).position(x: width * 0.59, y: height * 0.058)
                droplet(size: 15).position(x: width * 0.88, y: height * 0.47)
                droplet(size: 21).position(x: width * 0.075, y: height * 0.74)
                droplet(size: 8).position(x: width * 0.15, y: height * 0.79)
            }
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func fold(warm: Bool) -> some View {
        let shape = LiquidFold()
        return shape
            .fill(
                RadialGradient(
                    colors: warm
                        ? [Theme.cherry.opacity(0.86), Theme.peach.opacity(0.88), Theme.apricot.opacity(0.54), Theme.glass.opacity(0.26)]
                        : [Theme.teal.opacity(0.22), Theme.tealLight.opacity(0.22), Theme.glass.opacity(0.46)],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: 210
                )
            )
            .overlay {
                shape.stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.92), Theme.glassBright.opacity(0.18), Theme.peachHighlight.opacity(0.72)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2
                )
            }
            .overlay {
                shape.stroke(Theme.glassBright.opacity(0.58), lineWidth: 6)
                    .blur(radius: 3.5)
                    .clipShape(shape)
            }
            .shadow(color: Theme.lagoon.opacity(0.38), radius: 16, y: 9)
    }

    private func droplet(size: CGFloat) -> some View {
        Ellipse()
            .fill(RadialGradient(colors: [.clear, Theme.glass.opacity(0.26)], center: .center, startRadius: 1, endRadius: size / 2))
            .overlay {
                Ellipse()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.8), Theme.tealLight.opacity(0.1), Theme.glassBright.opacity(0.62)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )
            }
            .frame(width: size, height: size * 0.86)
            .rotationEffect(.degrees(-27))
            .shadow(color: Theme.lagoon.opacity(0.35), radius: 3, y: 2)
    }
}

private struct LiquidFold: Shape {
    func path(in rect: CGRect) -> Path {
        let outline = Path { path in
            path.move(to: CGPoint(x: 0.03, y: 0.08))
            path.addCurve(to: CGPoint(x: 0.92, y: 0.10), control1: CGPoint(x: 0.33, y: -0.07), control2: CGPoint(x: 0.73, y: -0.02))
            path.addCurve(to: CGPoint(x: 0.90, y: 0.91), control1: CGPoint(x: 1.04, y: 0.26), control2: CGPoint(x: 1.08, y: 0.69))
            path.addCurve(to: CGPoint(x: 0.49, y: 0.77), control1: CGPoint(x: 0.76, y: 1.10), control2: CGPoint(x: 0.64, y: 0.86))
            path.addCurve(to: CGPoint(x: 0.13, y: 0.55), control1: CGPoint(x: 0.34, y: 0.68), control2: CGPoint(x: 0.18, y: 0.70))
            path.addCurve(to: CGPoint(x: 0.03, y: 0.08), control1: CGPoint(x: 0.07, y: 0.40), control2: CGPoint(x: -0.05, y: 0.23))
            path.closeSubpath()
        }
        return outline.applying(CGAffineTransform(a: rect.width, b: 0, c: 0, d: rect.height, tx: rect.minX, ty: rect.minY))
    }
}

enum JellyGlassTone: Equatable {
    case frosted
    case clear
    case sunset

    var tint: Color {
        switch self {
        case .frosted: Theme.glassBright
        case .clear: Theme.tealDeep
        case .sunset: Theme.tealDeep
        }
    }

    var opacity: Double {
        switch self {
        case .frosted: 0.68
        case .clear: 0.48
        case .sunset: 0.61
        }
    }

    var solidFill: Color {
        switch self {
        case .frosted: Color(hex: 0xD2F4EE)
        case .clear: Theme.tealDeep
        case .sunset: Theme.lagoon
        }
    }
}

/// A rim that catches light from the top left and reflects it off the lower edge.
struct GlassRim<Surface: InsettableShape>: View {
    let shape: Surface
    var width: CGFloat = 3
    var warm = false

    var body: some View {
        let reflection = warm ? Theme.peachHighlight : Theme.glassBright
        ZStack {
            shape.strokeBorder(
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.94), location: 0),
                        .init(color: reflection.opacity(0.37), location: 0.31),
                        .init(color: Theme.lagoon.opacity(0.16), location: 0.54),
                        .init(color: reflection.opacity(0.72), location: 0.89),
                        .init(color: .white.opacity(0.83), location: 1),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: max(1, width / 2)
            )
            shape.inset(by: width * 0.72)
                .strokeBorder(
                    LinearGradient(
                        colors: [reflection.opacity(0.76), .clear, .clear, reflection.opacity(0.42)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: width
                )
                .blur(radius: width * 0.57)
                .clipShape(shape)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct JellyGlassSurface<Surface: InsettableShape>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let shape: Surface
    var tone: JellyGlassTone = .frosted
    var rim: CGFloat = 3

    var body: some View {
        ZStack {
            shape.fill(Theme.lagoon.opacity(0.20))
                .offset(y: rim)
                .shadow(color: Theme.lagoon.opacity(0.30), radius: rim * 3, y: rim * 2)

            if reduceTransparency {
                shape.fill(tone.solidFill)
            } else {
                shape.fill(.ultraThinMaterial)
                    .opacity(tone == .frosted ? 0.70 : 0.46)
                shape.fill(
                    LinearGradient(
                        colors: [tone.tint.opacity(tone.opacity), tone.tint.opacity(tone.opacity * 0.62)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                if tone == .sunset {
                    shape.fill(
                        RadialGradient(
                            colors: [Theme.cherry.opacity(0.77), Theme.peach.opacity(0.63), .clear],
                            center: .bottomLeading,
                            startRadius: 0,
                            endRadius: 196
                        )
                    )
                }
            }

            GlassRim(shape: shape, width: rim)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Opaque fruit gel with a suspended highlight and warmer light along the lower rim.
struct JellyGel<Surface: InsettableShape>: View {
    let shape: Surface
    var rim: CGFloat = 3

    var body: some View {
        ZStack {
            shape.fill(Theme.peachDeep.opacity(0.84))
                .offset(y: rim)
                .shadow(color: Theme.lagoon.opacity(0.41), radius: rim * 2.5, y: rim * 1.5)

            shape.fill(Theme.peachGradient)
            shape.fill(
                RadialGradient(
                    colors: [Theme.peachHighlight.opacity(0.74), Theme.apricot.opacity(0.38), .clear],
                    center: UnitPoint(x: 0.18, y: -0.14),
                    startRadius: 0,
                    endRadius: 91
                )
            )
            shape.fill(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.06),
                        .init(color: Theme.peachDeep.opacity(0.44), location: 0.61),
                        .init(color: Theme.apricot.opacity(0.46), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            GlassRim(shape: shape, width: rim, warm: true)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    func jellyGlass(cornerRadius: CGFloat = 28, tone: JellyGlassTone = .frosted, rim: CGFloat = 3) -> some View {
        background { JellyGlassSurface(shape: RoundedRectangle(cornerRadius: cornerRadius), tone: tone, rim: rim) }
    }

    func jellyPill(tone: JellyGlassTone = .clear) -> some View {
        background { JellyGlassSurface(shape: Capsule(), tone: tone, rim: 1.6) }
    }

    func jellyGel<Surface: InsettableShape>(in shape: Surface, rim: CGFloat = 3) -> some View {
        background { JellyGel(shape: shape, rim: rim) }
    }
}

struct JellyPrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)
            .shadow(color: Theme.peachDeep.opacity(0.7), radius: 1, y: 1)
            .padding(.horizontal, 22)
            .padding(.vertical, 15)
            .jellyGel(in: Capsule())
            .opacity(isEnabled ? 1 : 0.67)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .offset(y: configuration.isPressed && !reduceMotion ? 2 : 0)
            .animation(reduceMotion ? nil : .spring(response: 0.29, dampingFraction: 0.57), value: configuration.isPressed)
    }
}

struct JellyButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .jellyPill(tone: .frosted)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.29, dampingFraction: 0.57), value: configuration.isPressed)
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
        ZStack(alignment: .top) {
            PeachShape()
                .fill(
                    RadialGradient(
                        colors: [Theme.peachHighlight, Theme.apricot, Theme.peach, Theme.cherry],
                        center: UnitPoint(x: 0.28, y: 0.20),
                        startRadius: 1,
                        endRadius: size * 0.74
                    )
                )
                .overlay {
                    Capsule()
                        .fill(
                            LinearGradient(colors: [Theme.peachDeep.opacity(0.64), .clear], startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: size * 0.095, height: size * 0.63)
                        .rotationEffect(.degrees(-14))
                        .offset(x: size * 0.02)
                        .blur(radius: size * 0.022)
                }
                .overlay {
                    PeachShape()
                        .stroke(
                            LinearGradient(
                                colors: [Theme.peachHighlight, .clear, Theme.peachSoft],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: max(1, size * 0.035)
                        )
                }
                .frame(width: size, height: size * 0.86)
                .padding(.top, size * 0.14)

            Ellipse()
                .fill(LinearGradient(colors: [Theme.tealLight, Theme.teal], startPoint: .top, endPoint: .bottom))
                .overlay { Ellipse().strokeBorder(Theme.glassBright.opacity(0.65), lineWidth: 0.8) }
                .frame(width: size * 0.43, height: size * 0.17)
                .rotationEffect(.degrees(17))
                .offset(x: -size * 0.14, y: size * 0.03)
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.peachDeep.opacity(0.66), radius: size * 0.09, y: size * 0.075)
        .accessibilityHidden(true)
    }
}

private struct PeachShape: Shape {
    func path(in rect: CGRect) -> Path {
        let outline = Path { path in
            path.move(to: CGPoint(x: 0.51, y: 0.18))
            path.addCurve(to: CGPoint(x: 0.97, y: 0.41), control1: CGPoint(x: 0.75, y: -0.10), control2: CGPoint(x: 0.97, y: 0.08))
            path.addCurve(to: CGPoint(x: 0.52, y: 0.97), control1: CGPoint(x: 0.98, y: 0.69), control2: CGPoint(x: 0.69, y: 0.91))
            path.addCurve(to: CGPoint(x: 0.03, y: 0.42), control1: CGPoint(x: 0.32, y: 0.95), control2: CGPoint(x: 0.04, y: 0.67))
            path.addCurve(to: CGPoint(x: 0.51, y: 0.18), control1: CGPoint(x: 0.03, y: 0.12), control2: CGPoint(x: 0.27, y: -0.02))
            path.closeSubpath()
        }
        return outline.applying(CGAffineTransform(a: rect.width, b: 0, c: 0, d: rect.height, tx: rect.minX, ty: rect.minY))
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
                        .foregroundStyle(Theme.peachGradient)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var isPlaying = false
    var barCount = 22
    var warm = false

    var body: some View {
        GeometryReader { geometry in
            let barWidth = max(1, min(4, geometry.size.width / CGFloat(barCount * 2)))
            TimelineView(.animation(minimumInterval: 1.0 / 16, paused: !isPlaying || reduceMotion)) { timeline in
                let time = isPlaying && !reduceMotion ? timeline.date.timeIntervalSinceReferenceDate : 0
                HStack(spacing: barWidth) {
                    ForEach(0..<barCount, id: \.self) { index in
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: warm || index >= barCount / 2
                                        ? [Theme.cherry, Theme.apricot]
                                        : [Theme.tealLight, Theme.teal],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: barWidth, height: barHeight(index: index, time: time))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: 34)
        .accessibilityHidden(true)
    }

    private func barHeight(index: Int, time: TimeInterval) -> CGFloat {
        let fraction = Double(index) / Double(max(1, barCount - 1))
        let taper = sin(fraction * .pi)
        let amplitude = abs(sin(Double(index) * 1.6 + time * 7))
        return 4 + CGFloat(taper * (9 + amplitude * 20))
    }
}

struct JellyOrb: View {
    var icon: String = ""
    var fill: Bool
    var size: CGFloat = 68

    var body: some View {
        ZStack {
            if fill {
                JellyGel(shape: Circle(), rim: 2.2)
            } else {
                JellyGlassSurface(shape: Circle(), rim: 2)
            }

            if !icon.isEmpty {
                Image(systemName: icon)
                    .font(.system(size: size * 0.40, weight: .bold))
                    .foregroundStyle(fill ? .white : Theme.ink)
                    .shadow(color: fill ? Theme.peachDeep : .clear, radius: 1, y: 1)
            }
        }
        .frame(width: size, height: size)
    }
}
