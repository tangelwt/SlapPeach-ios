import SwiftUI

enum Theme {
    static let tealDeep = Color(hex: 0x00787D)
    static let teal = Color(hex: 0x009B9D)
    static let tealMid = Color(hex: 0x00B7B1)
    static let tealLight = Color(hex: 0x72E8DA)
    static let lagoon = Color(hex: 0x005B62)
    static let glassShade = Color(hex: 0x7EC7C6)
    static let peach = Color(hex: 0xFF896C)
    static let peachSoft = Color(hex: 0xFFBF95)
    static let peachHighlight = Color(hex: 0xFFF1D9)
    static let peachDeep = Color(hex: 0xCB4D42)
    static let cherry = Color(hex: 0xFF627F)
    static let apricot = Color(hex: 0xFFB56B)
    static let glass = Color(hex: 0xBFECE6)
    static let glassBright = Color(hex: 0xEBFFFA)
    static let glassMilk = Color(hex: 0xFFF1E3)
    static let ink = Color(hex: 0x064E53)
    static let accent = Color(hex: 0xEB5358)
    static let accentWarm = Color(hex: 0xFFB970)
    static let paper = Color(hex: 0xEDFCF8)

    static var peachGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: apricot, location: 0),
                .init(color: peach, location: 0.38),
                .init(color: Color(hex: 0xFF695F), location: 0.68),
                .init(color: cherry, location: 1),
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
    var editor = false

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
                        Color(hex: 0x00989B), Color(hex: 0x009F9E), Theme.teal,
                        Color(hex: 0x00AAA9), Color(hex: 0x00A7A4), Theme.tealMid,
                        Theme.tealMid, Color(hex: 0x00ABA6), Color(hex: 0x00C1B9),
                    ]
                )

                RadialGradient(
                    colors: [Theme.tealLight.opacity(0.32), .clear],
                    center: UnitPoint(x: 0.52, y: 0.85),
                    startRadius: 5,
                    endRadius: width * 0.7
                )

                fold(warm: !editor)
                    .frame(width: width * 0.67, height: height * 0.30)
                    .rotationEffect(.degrees(25))
                    .position(x: width * 0.93, y: height * 0.052)
                fold(warm: false)
                    .frame(width: width * 0.64, height: height * 0.39)
                    .rotationEffect(.degrees(180))
                    .position(x: width * 0.06, y: height * 1.035)
                fold(warm: false)
                    .frame(width: width * 0.46, height: height * 0.31)
                    .rotationEffect(.degrees(13))
                    .position(x: width * 1.15, y: height * 0.63)
                if editor {
                    fold(warm: true)
                        .frame(width: width * 0.62, height: height * 0.24)
                        .rotationEffect(.degrees(86))
                        .position(x: width * 0.99, y: height * 1.02)
                }

                droplet(size: 26).position(x: width * 0.65, y: height * 0.11)
                droplet(size: 10).position(x: width * 0.58, y: height * 0.057)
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
                        ? [Theme.cherry, Theme.peach.opacity(0.95), Theme.apricot.opacity(0.78), Theme.glassMilk.opacity(0.58)]
                        : [Theme.teal.opacity(0.22), Theme.tealLight.opacity(0.22), Theme.glass.opacity(0.46)],
                    center: UnitPoint(x: 0.53, y: 0.45),
                    startRadius: 8,
                    endRadius: 170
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
            .overlay {
                shape.stroke(LinearGradient(colors: [.white, .white.opacity(0.16), .white.opacity(0.65)], startPoint: .leading, endPoint: .trailing), lineWidth: 6)
                    .scaleEffect(0.94)
                    .blur(radius: 1.2)
                    .clipShape(shape)
            }
            .shadow(color: Theme.tealDeep.opacity(0.26), radius: 12, y: 8)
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
}

/// The brightest reflection follows the curve of the upper left corner.
/// The thinner one on the opposite side gives the glass a visible inner wall.
struct GlassRim<Surface: InsettableShape>: View {
    let shape: Surface
    var width: CGFloat = 3
    var warm = false

    var body: some View {
        let reflected = warm ? Theme.peachHighlight : Theme.glassBright
        ZStack {
            shape.strokeBorder(
                LinearGradient(
                    colors: [.white, reflected.opacity(0.43), .white.opacity(0.20), reflected.opacity(0.86)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ),
                lineWidth: max(0.9, width * 0.38)
            )
            if width > 1.6 {
                shape.inset(by: width * 0.45).strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.78), location: 0),
                            .init(color: .white.opacity(0.08), location: 0.20),
                            .init(color: .clear, location: 0.76),
                            .init(color: reflected.opacity(0.65), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: width * 1.65
                )
                .blur(radius: width * 0.53)
                .clipShape(shape)
                shape.inset(by: width * 0.84).strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: .white, location: 0),
                            .init(color: .white.opacity(0.93), location: 0.072),
                            .init(color: .clear, location: 0.17),
                            .init(color: .clear, location: 0.82),
                            .init(color: reflected.opacity(0.80), location: 0.94),
                            .init(color: .clear, location: 1),
                        ],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: width * 0.78
                )
            }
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
            if reduceTransparency {
                shape.fill(tone == .frosted ? Theme.glassBright : Theme.tealDeep)
            } else {
                switch tone {
                case .frosted:
                    shape.fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .light)
                    shape.fill(LinearGradient(
                        colors: [Theme.glassMilk.opacity(0.69), Theme.glassBright.opacity(0.51), Theme.glass.opacity(0.46)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                case .clear:
                    shape.fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .light)
                        .opacity(0.28)
                    shape.fill(LinearGradient(
                        colors: [.white.opacity(0.24), Theme.tealDeep.opacity(0.23), Theme.glass.opacity(0.20)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                case .sunset:
                    shape.fill(Theme.teal.opacity(0.15))
                        .glassEffect(.clear, in: shape)
                    shape.fill(EllipticalGradient(
                        colors: [Theme.apricot, Theme.peach.opacity(0.96), Theme.cherry.opacity(0.44), .clear],
                        center: UnitPoint(x: -0.05, y: 0.80), endRadiusFraction: 0.82
                    ))
                    shape.fill(LinearGradient(
                        colors: [.white.opacity(0.18), .clear, Theme.tealLight.opacity(0.26)],
                        startPoint: .top, endPoint: .bottom
                    ))
                }
            }
            GlassRim(shape: shape, width: rim)
        }
        .shadow(color: Theme.tealDeep.opacity(0.17), radius: rim * 2, y: rim * 1.4)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct JellyGel<Surface: InsettableShape>: View {
    let shape: Surface
    var rim: CGFloat = 3

    var body: some View {
        ZStack {
            shape.fill(Theme.peachGradient)
                .offset(y: rim * 0.76)
                .shadow(color: Theme.peachDeep.opacity(0.34), radius: rim * 1.7, y: rim * 1.2)
            shape.fill(Theme.peachGradient)
            shape.fill(EllipticalGradient(
                colors: [Theme.peachHighlight.opacity(0.78), .white.opacity(0.16), .clear],
                center: UnitPoint(x: 0.32, y: -0.18), endRadiusFraction: 0.67
            ))
            shape.fill(LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.40),
                    .init(color: Color(hex: 0xFF5E47).opacity(0.26), location: 0.71),
                    .init(color: Theme.apricot.opacity(0.80), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            ))
            GlassRim(shape: shape, width: rim, warm: true)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// Shared glass collar for the peach in the dock and the recording control.
struct GelMedallion<Label: View>: View {
    let diameter: CGFloat
    @ViewBuilder var label: Label

    var body: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(
                    colors: [Theme.peachSoft, .white, Theme.glass, Theme.peachSoft, Theme.peach, Theme.glassMilk, Theme.peachSoft],
                    center: .center
                ))
                .opacity(0.79)
                .overlay { GlassRim(shape: Circle(), width: 3) }
                .shadow(color: Theme.peachDeep.opacity(0.28), radius: 5, y: 4)
            Circle()
                .strokeBorder(.white.opacity(0.72), lineWidth: 1)
                .padding(3)
            JellyGel(shape: Circle(), rim: 3)
                .padding(6)
            label
        }
        .frame(width: diameter, height: diameter)
    }
}

struct GelPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && !reduceMotion
        configuration.label
            .scaleEffect(x: pressed ? 1.045 : 1, y: pressed ? 0.87 : 1, anchor: .bottom)
            .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.51), value: pressed)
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
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .jellyGel(in: Capsule(), rim: 3.6)
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.72)
            .scaleEffect(x: configuration.isPressed && !reduceMotion ? 1.018 : 1,
                         y: configuration.isPressed && !reduceMotion ? 0.88 : 1)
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
    var dock = false

    var body: some View {
        ZStack {
            PeachShape()
                .fill(RadialGradient(
                    colors: [Theme.peachHighlight, Theme.apricot, Theme.peach, Theme.cherry],
                    center: UnitPoint(x: 0.73, y: 0.22), startRadius: 0, endRadius: size * 0.77
                ))
                .overlay {
                    PeachShape()
                        .stroke(LinearGradient(
                            colors: [.white, .white.opacity(dock ? 0.72 : 0.16), Theme.peachSoft],
                            startPoint: .top, endPoint: .bottom
                        ), lineWidth: size * 0.033)
                }
                .overlay {
                    Path { path in
                        path.move(to: CGPoint(x: size * 0.49, y: size * 0.14))
                        path.addCurve(to: CGPoint(x: size * 0.56, y: size * 0.69),
                                      control1: CGPoint(x: size * 0.65, y: size * 0.27),
                                      control2: CGPoint(x: size * 0.64, y: size * 0.55))
                    }
                    .stroke(LinearGradient(colors: [.white, .white.opacity(0.10)], startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: size * 0.045, lineCap: .round))
                    .shadow(color: Theme.peachDeep, radius: 1, x: -1)
                }
                .overlay {
                    Ellipse().fill(.white.opacity(0.86))
                        .frame(width: size * 0.10, height: size * 0.18)
                        .rotationEffect(.degrees(-33))
                        .offset(x: size * 0.30, y: -size * 0.15)
                }
                .frame(width: size, height: size * 0.86)
                .offset(y: size * 0.07)
            leaf(width: 0.48, angle: 18).offset(x: -size * 0.18, y: -size * 0.36)
            leaf(width: 0.32, angle: -21).offset(x: size * 0.17, y: -size * 0.35)
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.peachDeep.opacity(0.38), radius: size * 0.07, y: size * 0.07)
        .accessibilityHidden(true)
    }

    private func leaf(width: CGFloat, angle: Double) -> some View {
        Ellipse()
            .fill(LinearGradient(
                colors: dock ? [.white, Theme.peachHighlight] : [Theme.tealLight, Theme.teal, Theme.tealDeep],
                startPoint: .top, endPoint: .bottom
            ))
            .overlay { Ellipse().strokeBorder(.white.opacity(0.75), lineWidth: 0.8) }
            .frame(width: size * width, height: size * 0.17)
            .rotationEffect(.degrees(angle))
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
    var tagline: LocalizedStringKey? = nil
    var badge = false

    var body: some View {
        HStack(spacing: compact ? 8 : 10) {
            if badge {
                PeachMark(size: 32)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "hand.raised.fill")
                            .foregroundStyle(.white.opacity(0.94))
                            .font(.system(size: 15))
                            .rotationEffect(.degrees(33))
                    }
                    .frame(width: 40, height: 40)
                    .jellyGlass(cornerRadius: 12, tone: .clear, rim: 2.2)
            } else {
                PeachMark(size: compact ? 34 : 40)
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 0) {
                    Text(verbatim: "Slap")
                        .foregroundStyle(.white)
                    Text(verbatim: "Peach")
                        .foregroundStyle(LinearGradient(colors: [Theme.peachHighlight, Theme.peach, Theme.cherry], startPoint: .top, endPoint: .bottom))
                }
                .font(.system(size: compact ? 20 : 26, weight: .heavy, design: .rounded))
                .shadow(color: Theme.tealDeep.opacity(0.34), radius: 2, y: 1)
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
            let barWidth = max(1, min(6, geometry.size.width / CGFloat(barCount * 2)))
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
        let amplitude = abs(sin(Double(index) * 2.19 + time * 7) * cos(Double(index) * 0.36 + time * 2))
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
