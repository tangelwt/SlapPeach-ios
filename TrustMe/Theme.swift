import SwiftUI

/// Slap Peach visual identity: saturated teal jelly glass with peach
/// pink-orange accents, matching the app icon.
enum Theme {
    /// Peach pink, primary accent for buttons and highlights.
    static let accent = Color(red: 1.00, green: 0.36, blue: 0.45)
    /// Peach orange, paired with `accent` in gradients.
    static let accentWarm = Color(red: 1.00, green: 0.55, blue: 0.30)
    /// Deep teal ink for text on light glass.
    static let ink = Color(red: 0.02, green: 0.23, blue: 0.25)
    /// Saturated teal, the icon background color.
    static let teal = Color(red: 0.16, green: 0.85, blue: 0.80)
    static let tealDeep = Color(red: 0.00, green: 0.62, blue: 0.66)
    static let paper = Color(red: 0.93, green: 1.00, blue: 0.98)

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
                Color(red: 0.35, green: 0.95, blue: 0.88),
                teal,
                tealDeep,
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Full-screen saturated teal backdrop with soft peach/teal jelly blobs
/// and liquid-glass ripple arcs, so glass cards refract real color.
struct ScreenBackground: View {
    var body: some View {
        ZStack {
            Theme.backgroundGradient

            // Jelly color blobs for the glass to refract.
            Circle()
                .fill(Theme.accent.opacity(0.55))
                .frame(width: 340, height: 340)
                .blur(radius: 70)
                .offset(x: -150, y: -320)
            Circle()
                .fill(Theme.accentWarm.opacity(0.50))
                .frame(width: 300, height: 300)
                .blur(radius: 80)
                .offset(x: 170, y: 330)
            Circle()
                .fill(Color.white.opacity(0.35))
                .frame(width: 240, height: 240)
                .blur(radius: 60)
                .offset(x: 160, y: -260)

            // Liquid-glass ripple arcs, echoing the icon.
            RippleArcs()
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.85), .white.opacity(0.15)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    style: StrokeStyle(lineWidth: 14, lineCap: .round)
                )
                .frame(width: 520, height: 520)
                .offset(x: 210, y: -300)
                .opacity(0.5)
            RippleArcs()
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.7), .white.opacity(0.1)],
                        startPoint: .bottom,
                        endPoint: .top
                    ),
                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                )
                .frame(width: 460, height: 460)
                .rotationEffect(.degrees(180))
                .offset(x: -220, y: 340)
                .opacity(0.45)
        }
        .ignoresSafeArea()
    }
}

/// Three concentric open arcs, like the diffusion ripples on the icon.
private struct RippleArcs: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.minX, y: rect.midY)
        for fraction in [0.42, 0.62, 0.82] {
            let radius = rect.width * fraction
            path.addArc(
                center: center,
                radius: radius,
                startAngle: .degrees(-52),
                endAngle: .degrees(52),
                clockwise: false
            )
        }
        return path
    }
}

/// Thick jelly liquid-glass card: native glass effect plus a bright
/// specular rim and a soft saturated shadow for the 3D feel.
struct JellyGlass: ViewModifier {
    var cornerRadius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.95),
                                .white.opacity(0.25),
                                Theme.accent.opacity(0.35),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.6
                    )
            }
            .shadow(color: Theme.tealDeep.opacity(0.35), radius: 18, y: 10)
            .shadow(color: Theme.accent.opacity(0.18), radius: 26, y: 14)
    }
}

extension View {
    func jellyGlass(cornerRadius: CGFloat = 24) -> some View {
        modifier(JellyGlass(cornerRadius: cornerRadius))
    }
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
