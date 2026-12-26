import SwiftUI

/// Slap Peach visual identity from the design mockups:
/// teal field, peach-orange accents, glossy jelly glass, and soft bubbles.
enum Theme {
    static let accent = Color(red: 1.00, green: 0.46, blue: 0.34)
    static let accentWarm = Color(red: 1.00, green: 0.62, blue: 0.28)
    static let peach = Color(red: 1.00, green: 0.55, blue: 0.42)
    static let ink = Color(red: 0.04, green: 0.28, blue: 0.30)
    static let teal = Color(red: 0.18, green: 0.84, blue: 0.80)
    static let tealDeep = Color(red: 0.04, green: 0.58, blue: 0.62)
    static let tealInk = Color(red: 0.03, green: 0.32, blue: 0.34)
    static let paper = Color.white.opacity(0.94)
    static let glassFill = Color.white.opacity(0.28)

    static var peachGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentWarm],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.28, green: 0.90, blue: 0.86),
                teal,
                tealDeep,
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var jellyGlassFill: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.62),
                Color.white.opacity(0.28),
                Color(red: 0.72, green: 0.98, blue: 0.96).opacity(0.34),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// Full-screen teal backdrop with floating jelly bubbles.
struct ScreenBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.backgroundGradient
                bubble(size: 168, x: geo.size.width * 0.12, y: geo.size.height * 0.10, color: .white.opacity(0.28))
                bubble(size: 92, x: geo.size.width * 0.86, y: geo.size.height * 0.16, color: Theme.peach.opacity(0.34))
                bubble(size: 210, x: geo.size.width * 0.92, y: geo.size.height * 0.78, color: Theme.accentWarm.opacity(0.28))
                bubble(size: 74, x: geo.size.width * 0.18, y: geo.size.height * 0.72, color: .white.opacity(0.22))
                bubble(size: 128, x: geo.size.width * 0.48, y: geo.size.height * 0.94, color: Theme.peach.opacity(0.22))
                rippleArcs
                    .position(x: geo.size.width * 0.92, y: geo.size.height * 0.08)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }

    private func bubble(size: CGFloat, x: CGFloat, y: CGFloat, color: Color) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [Color.white.opacity(0.55), color, color.opacity(0.05)],
                    center: .topLeading,
                    startRadius: 4,
                    endRadius: size * 0.7
                )
            )
            .overlay {
                Circle()
                    .stroke(Color.white.opacity(0.45), lineWidth: 1.4)
            }
            .frame(width: size, height: size)
            .blur(radius: 0.4)
            .position(x: x, y: y)
            .allowsHitTesting(false)
    }

    private var rippleArcs: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .trim(from: 0.08, to: 0.42)
                    .stroke(Color.white.opacity(0.28 - Double(index) * 0.06), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .frame(width: 120 + CGFloat(index) * 36, height: 120 + CGFloat(index) * 36)
                    .rotationEffect(.degrees(-20))
            }
        }
        .allowsHitTesting(false)
    }
}

/// Glossy jelly glass card: translucent fill, top shine, bright rim, soft shadow.
struct JellyGlass: ViewModifier {
    var cornerRadius: CGFloat = 28

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Theme.jellyGlassFill)
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.72), .white.opacity(0.08), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .padding(1.5)
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.95), .white.opacity(0.28), Theme.tealDeep.opacity(0.28)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1.8
                    )
                    .allowsHitTesting(false)
            }
            .shadow(color: Theme.tealDeep.opacity(0.22), radius: 16, y: 8)
            .shadow(color: Theme.accent.opacity(0.12), radius: 18, y: 10)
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
                .fill(LinearGradient(colors: [.white.opacity(0.6), .clear], startPoint: .top, endPoint: .center))
                .padding(1.5)
                .allowsHitTesting(false)
        }
        .overlay {
            Capsule()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.95), Theme.tealDeep.opacity(0.28)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.5
                )
                .allowsHitTesting(false)
        }
        .shadow(color: Theme.tealDeep.opacity(0.22), radius: 8, y: 4)
    }
}

struct JellyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .background {
                Capsule().fill(Theme.peachGradient)
            }
            .overlay {
                Capsule()
                    .fill(LinearGradient(colors: [.white.opacity(0.58), .white.opacity(0)], startPoint: .top, endPoint: .center))
                    .padding(2)
                    .allowsHitTesting(false)
            }
            .overlay {
                Capsule()
                    .strokeBorder(.white.opacity(0.72), lineWidth: 1.6)
                    .allowsHitTesting(false)
            }
            .shadow(color: Theme.accent.opacity(0.48), radius: configuration.isPressed ? 4 : 12, y: configuration.isPressed ? 2 : 7)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

struct JellyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .background {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(Theme.jellyGlassFill)
            }
            .overlay {
                Capsule()
                    .fill(LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0)], startPoint: .top, endPoint: .center))
                    .padding(2)
                    .allowsHitTesting(false)
            }
            .overlay {
                Capsule()
                    .strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.95), Theme.tealDeep.opacity(0.32)], startPoint: .top, endPoint: .bottom),
                        lineWidth: 1.6
                    )
                    .allowsHitTesting(false)
            }
            .shadow(color: Theme.tealDeep.opacity(0.28), radius: configuration.isPressed ? 3 : 10, y: configuration.isPressed ? 2 : 6)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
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
                Theme.peachGradient
                    .overlay { ProgressView().tint(.white) }
            }
        }
    }
}

struct PeachMark: View {
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 1.00, green: 0.78, blue: 0.62),
                            Theme.peach,
                            Color(red: 0.92, green: 0.32, blue: 0.28),
                        ],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: size
                    )
                )
            Capsule()
                .fill(Color(red: 0.72, green: 0.22, blue: 0.18).opacity(0.35))
                .frame(width: size * 0.08, height: size * 0.42)
                .offset(y: size * 0.04)
            Circle()
                .fill(Color.white.opacity(0.55))
                .frame(width: size * 0.22, height: size * 0.16)
                .offset(x: -size * 0.16, y: -size * 0.18)
            Capsule()
                .fill(Color(red: 0.42, green: 0.24, blue: 0.12))
                .frame(width: size * 0.08, height: size * 0.16)
                .offset(y: -size * 0.42)
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.accent.opacity(0.35), radius: 6, y: 3)
    }
}

struct SlapPeachWordmark: View {
    var compact = false

    var body: some View {
        HStack(spacing: compact ? 8 : 10) {
            PeachMark(size: compact ? 28 : 36)
            Text("Slap Peach")
                .font(compact ? .headline.weight(.heavy) : .title2.weight(.heavy))
                .foregroundStyle(.white)
                .shadow(color: Theme.tealDeep.opacity(0.35), radius: 4, y: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Slap Peach")
    }
}

struct VoiceWaveform: View {
    var isPlaying = false
    var barCount = 18
    var tint: Color = Theme.accent

    var body: some View {
        TimelineView(.animation(minimumInterval: isPlaying ? 0.12 : 1.2, paused: false)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 3) {
                ForEach(0..<barCount, id: \.self) { index in
                    Capsule()
                        .fill(tint.opacity(0.9))
                        .frame(width: 3.5, height: barHeight(index: index, time: t))
                }
            }
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }

    private func barHeight(index: Int, time: TimeInterval) -> CGFloat {
        let wave = abs(sin(time * (isPlaying ? 6.2 : 1.4) + Double(index) * 0.55))
        let base: CGFloat = isPlaying ? 8 : 6
        return base + CGFloat(wave) * (isPlaying ? 20 : 12)
    }
}
