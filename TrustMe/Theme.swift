import SwiftUI

/// Slap Peach visual identity: saturated teal jelly UI with peach
/// pink-orange accents, matching the app icon. No Apple liquid glass:
/// every surface is a custom jelly shape with a glossy top highlight,
/// a thick rim and a soft colored shadow for the 3D feel.
enum Theme {
    static let accent = Color(red: 1.00, green: 0.36, blue: 0.45)
    static let accentWarm = Color(red: 1.00, green: 0.55, blue: 0.30)
    static let ink = Color(red: 0.02, green: 0.23, blue: 0.25)
    static let teal = Color(red: 0.16, green: 0.85, blue: 0.80)
    static let tealDeep = Color(red: 0.00, green: 0.62, blue: 0.66)
    static let paper = Color(red: 0.93, green: 1.00, blue: 0.98)

    static var peachGradient: LinearGradient {
        LinearGradient(colors: [accent, accentWarm], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.35, green: 0.95, blue: 0.88), teal, tealDeep],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Jelly card fill: bright mint at the top, saturated teal below.
    static var jellyFill: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.82, green: 1.00, blue: 0.97),
                Color(red: 0.45, green: 0.97, blue: 0.92),
                Color(red: 0.20, green: 0.88, blue: 0.84),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// Full-screen saturated teal backdrop. Sized to the screen and clipped,
/// so decorative blobs can never push content off-screen.
struct ScreenBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.backgroundGradient
                Circle()
                    .fill(Theme.accent.opacity(0.45))
                    .frame(width: 320, height: 320)
                    .blur(radius: 80)
                    .position(x: geo.size.width * 0.08, y: geo.size.height * 0.06)
                Circle()
                    .fill(Theme.accentWarm.opacity(0.40))
                    .frame(width: 280, height: 280)
                    .blur(radius: 85)
                    .position(x: geo.size.width * 0.95, y: geo.size.height * 0.92)
                Circle()
                    .fill(Color.white.opacity(0.30))
                    .frame(width: 220, height: 220)
                    .blur(radius: 70)
                    .position(x: geo.size.width * 0.92, y: geo.size.height * 0.10)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }
}

/// Thick jelly card: gradient fill, glossy top highlight, bright rim,
/// inner bottom shade and a soft saturated shadow.
struct JellyGlass: ViewModifier {
    var cornerRadius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.jellyFill)
            }
            .overlay {
                // Glossy top highlight, the jelly shine.
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.75), .white.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .padding(2)
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.95), .white.opacity(0.35), Theme.tealDeep.opacity(0.45)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 2
                    )
                    .allowsHitTesting(false)
            }
            .shadow(color: Theme.tealDeep.opacity(0.35), radius: 14, y: 8)
            .shadow(color: Theme.accent.opacity(0.16), radius: 22, y: 12)
    }
}

extension View {
    func jellyGlass(cornerRadius: CGFloat = 24) -> some View {
        modifier(JellyGlass(cornerRadius: cornerRadius))
    }

    /// Small jelly pill/circle surface, replacing glass chips.
    func jellyPill() -> some View {
        background {
            Capsule().fill(Theme.jellyFill)
        }
        .overlay {
            Capsule()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.95), Theme.tealDeep.opacity(0.4)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.6
                )
                .allowsHitTesting(false)
        }
        .shadow(color: Theme.tealDeep.opacity(0.3), radius: 8, y: 4)
    }
}

/// Primary jelly button: peach gradient, glossy, squishes when pressed.
struct JellyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .padding(.vertical, 13)
            .background {
                Capsule().fill(Theme.peachGradient)
            }
            .overlay {
                Capsule()
                    .fill(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0)], startPoint: .top, endPoint: .center))
                    .padding(2)
                    .allowsHitTesting(false)
            }
            .overlay {
                Capsule()
                    .strokeBorder(.white.opacity(0.7), lineWidth: 1.6)
                    .allowsHitTesting(false)
            }
            .shadow(color: Theme.accent.opacity(0.45), radius: configuration.isPressed ? 4 : 12, y: configuration.isPressed ? 2 : 7)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

/// Secondary jelly button: mint jelly with teal ink text.
struct JellyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 22)
            .padding(.vertical, 13)
            .background {
                Capsule().fill(Theme.jellyFill)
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
                        LinearGradient(colors: [.white.opacity(0.95), Theme.tealDeep.opacity(0.4)], startPoint: .top, endPoint: .bottom),
                        lineWidth: 1.6
                    )
                    .allowsHitTesting(false)
            }
            .shadow(color: Theme.tealDeep.opacity(0.35), radius: configuration.isPressed ? 3 : 10, y: configuration.isPressed ? 2 : 6)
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
