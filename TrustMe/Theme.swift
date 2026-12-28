import SwiftUI
import UIKit
import CryptoKit

enum Theme {
    /// Photo veil switch: false = voice-first veil on (photo stays
    /// blurred until the intro is heard to the end). True was a
    /// temporary UI-debug state and must stay off in normal builds.
    static let debugNoBlur = false
    /// Unified page opening standard for the five tabs (Tonight,
    /// M ass, Discover, Match, Me): same top padding, header row
    /// height and title size/line height, so switching tabs does
    /// not make the opening jump.
    static let pageTopPadding: CGFloat = 8
    static let pageHeaderHeight: CGFloat = 48
    static let pageTitleSize: CGFloat = 36
    static let pageTitleHeight: CGFloat = 44
    static let pageSubtitleHeight: CGFloat = 20
    static let pageSectionSpacing: CGFloat = 12
    static let tealDeep = Color(hex: 0x00787D)
    static let teal = Color(hex: 0x009B9D)
    static let tealMid = Color(hex: 0x00B7B1)
    static let tealLight = Color(hex: 0x72E8DA)
    static let lagoon = Color(hex: 0x005B62)
    static let glassShade = Color(hex: 0x7EC7C6)
    static let peach = Color(hex: 0xFF9576)
    static let peachSoft = Color(hex: 0xFFBF95)
    static let peachHighlight = Color(hex: 0xFFF1D9)
    static let peachDeep = Color(hex: 0xCB4D42)
    static let cherry = Color(hex: 0xFF738E)
    static let apricot = Color(hex: 0xFFC477)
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
                .init(color: Color(hex: 0xFF775F), location: 0.68),
                .init(color: cherry, location: 1),
            ],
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
    enum Page {
        case tonight, discover, muse, matches, profile, editor, neutral, premium

        var artwork: String {
            switch self {
            case .tonight: "TonightWater"
            case .muse, .premium: "MuseWater"
            case .discover: "DiscoverWater"
            case .matches: "MatchWater"
            case .editor, .profile, .neutral: "ProfileWater"
            }
        }
    }
    var page: Page = .neutral

    var body: some View {
        // Constrain the wallpaper to the viewport, including behind the dock.
        Theme.teal
            .overlay {
                Image(page.artwork)
                    .resizable()
                    .scaledToFill()
                    .overlay {
                        if page == .discover {
                            // Color samples from the design, feathered before the glass rim.
                            LinearGradient(stops: [
                                .init(color: Color(hex: 0x009597), location: 0.028),
                                .init(color: Color(hex: 0x00A6A5), location: 0.09),
                                .init(color: Color(hex: 0x01A7A8), location: 0.15),
                                .init(color: .clear, location: 0.28)
                            ], startPoint: .top, endPoint: .bottom)
                            .mask(LinearGradient(colors: [.white, .white, .clear],
                                                 startPoint: .leading, endPoint: UnitPoint(x: 0.60, y: 0.5)))
                        }
                    }
                    .scaleEffect(x: page == .premium || page == .neutral ? -1 : 1, y: 1)
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

enum JellyGlassTone: Equatable {
    case frosted
    case clear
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
                    lineWidth: width * 1.20
                )
                .blur(radius: width * 0.53)
                .clipShape(shape)
                shape.inset(by: width * 0.65).strokeBorder(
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
                    lineWidth: width * 0.59
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Plain ice for the everyday cards. Keep the center clear enough for
/// the wallpaper on white-text rows, and milkier behind dark text.
private struct GlassPanel: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let radius: CGFloat
    let tone: JellyGlassTone
    let rim: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            if reduceTransparency {
                shape.fill(tone == .frosted ? Theme.glassBright : Theme.tealDeep)
            } else {
                shape.fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .light)
                    .opacity(tone == .frosted ? 0.85 : 0.24)
                if tone == .frosted {
                    shape.fill(LinearGradient(
                        colors: [.white.opacity(0.72), Theme.glassBright.opacity(0.49)],
                        startPoint: .topLeading, endPoint: .bottomTrailing))
                } else {
                    shape.fill(LinearGradient(
                        colors: [.white.opacity(0.19), Theme.lagoon.opacity(0.12), .white.opacity(0.11)],
                        startPoint: .top, endPoint: .bottom))
                }
            }
            shape.strokeBorder(.white.opacity(0.26), lineWidth: rim * 1.9)
                .blur(radius: rim * 1.1)
                .clipShape(shape)
            GlassRim(shape: shape, width: rim)
        }
        .shadow(color: Theme.lagoon.opacity(0.09), radius: rim * 1.7, y: rim)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The multicolor reflection artwork belongs only to Tonight's clock.
struct CountdownPanel: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let radius: CGFloat = 36
    private let rim: CGFloat = 2.3

    private static let pixels = UIImage(named: "TonightGlass")?.cgImage?.cropping(
        to: CGRect(x: 56, y: 123, width: 1523, height: 708)
    )

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        ZStack {
            if reduceTransparency {
                shape.fill(Theme.tealDeep)
                GlassRim(shape: shape, width: rim)
            } else {
                shape.fill(.white.opacity(0.03))
                    .glassEffect(.clear, in: shape)
                    .environment(\.colorScheme, .light)
                if let pixels = Self.pixels {
                    GeometryReader { geo in
                        let scale = max(144 / radius, 452 / max(geo.size.height, 1), 768 / max(geo.size.width, 1))
                        Image(decorative: pixels, scale: scale)
                            .resizable(capInsets: EdgeInsets(top: 184 / scale, leading: 304 / scale,
                                                           bottom: 268 / scale, trailing: 464 / scale))
                            .mask { sunsetMask }
                    }
                    .clipShape(shape)
                } else {
                    GlassRim(shape: shape, width: rim)
                }
            }
        }
        .shadow(color: Theme.lagoon.opacity(0.15), radius: rim * 2.3, y: rim * 1.2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var sunsetMask: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: .white, location: 0.05),
                .init(color: .white.opacity(0.85), location: 0.15),
                .init(color: .white.opacity(0.18), location: 0.39),
                .init(color: .white.opacity(0.18), location: 0.83),
                .init(color: .white, location: 1)
            ], startPoint: .leading, endPoint: .trailing)
            LinearGradient(stops: [
                .init(color: .white, location: 0),
                .init(color: .clear, location: 0.11),
                .init(color: .clear, location: 0.85),
                .init(color: .white, location: 1)
            ], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [.white, .clear], center: UnitPoint(x: 0.93, y: 0.84),
                           startRadius: 42, endRadius: 112)
        }
    }
}

struct JellyGlassSurface<Surface: InsettableShape>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: Surface
    var tone: JellyGlassTone = .frosted
    var rim: CGFloat = 2.3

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
                        colors: [Theme.glassMilk.opacity(0.58), Theme.glassBright.opacity(0.58), Theme.glassBright.opacity(0.39)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                case .clear:
                    shape.fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .light)
                        .opacity(0.23)
                    shape.fill(LinearGradient(
                        colors: [.white.opacity(0.25), Theme.tealLight.opacity(0.04), Theme.glassBright.opacity(0.20)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                }
            }
            GlassRim(shape: shape, width: rim)
        }
        .shadow(color: Theme.tealDeep.opacity(0.08), radius: rim * 1.6, y: rim * 0.9)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct JellyGel<Surface: InsettableShape>: View {
    let shape: Surface
    var rim: CGFloat = 2.3

    var body: some View {
        ZStack {
            shape.fill(Theme.peachGradient)
                .shadow(color: Theme.peachDeep.opacity(0.17), radius: rim * 1.5, y: rim)
            shape.fill(EllipticalGradient(
                colors: [Theme.peachHighlight.opacity(0.78), .white.opacity(0.16), .clear],
                center: UnitPoint(x: 0.32, y: -0.18), endRadiusFraction: 0.67
            ))
            shape.fill(LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.40),
                    .init(color: Color(hex: 0xFF7B60).opacity(0.12), location: 0.71),
                    .init(color: Theme.apricot.opacity(0.56), location: 1)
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
                .opacity(0.68)
                .overlay { GlassRim(shape: Circle(), width: 2.1) }
                .shadow(color: Theme.peachDeep.opacity(0.14), radius: 4, y: 2)
            Circle()
                .strokeBorder(.white.opacity(0.72), lineWidth: 1)
                .padding(3)
            JellyGel(shape: Circle(), rim: 2.3)
                .padding(5)
            label
        }
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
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
    func jellyGlass(cornerRadius: CGFloat = 28, tone: JellyGlassTone = .frosted, rim: CGFloat = 2.3) -> some View {
        background { GlassPanel(radius: cornerRadius, tone: tone, rim: rim) }
    }

    func jellyPill(tone: JellyGlassTone = .clear) -> some View {
        background { JellyGlassSurface(shape: Capsule(), tone: tone, rim: 1.6) }
    }

    func jellyGel<Surface: InsettableShape>(in shape: Surface, rim: CGFloat = 2.3) -> some View {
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
            .shadow(color: Theme.peachDeep.opacity(0.36), radius: 1, y: 1)
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .jellyGel(in: Capsule(), rim: 2.5)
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
            .contentShape(Capsule())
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

/// Shared, scrollable layout for account and modal entry forms.
struct JellyForm<Content: View>: View {
    var page: ScreenBackground.Page = .neutral
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) { content }
                .padding(18)
        }
        .scrollDismissesKeyboard(.interactively)
        .fontDesign(.rounded)
        .foregroundStyle(Theme.ink)
        .background(ScreenBackground(page: page))
        .environment(\.colorScheme, .light)
    }
}

extension View {
    func jellyField() -> some View {
        self.textFieldStyle(.plain)
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.glassMilk.opacity(0.83), in: RoundedRectangle(cornerRadius: 14))
            .overlay { GlassRim(shape: RoundedRectangle(cornerRadius: 14), width: 1.4) }
    }
}

/// Let text selection and controls handle their own taps. A tap on any
/// other part of the scroll view dismisses the keyboard without eating taps.
struct DismissKeyboardOnBackgroundTap: UIGestureRecognizerRepresentable {
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let current = view {
                if current is UITextField || current is UITextView || current is UIControl { return false }
                view = current.superview
            }
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UITapGestureRecognizer {
        let tap = UITapGestureRecognizer()
        tap.cancelsTouchesInView = false
        tap.delegate = context.coordinator
        return tap
    }

    func handleUIGestureRecognizerAction(_ recognizer: UITapGestureRecognizer, context: Context) {
        recognizer.view?.window?.endEditing(true)
    }
}

/// Two-level photo cache: memory first, then files on disk under
/// Caches/PhotoDiskCache, then the network. A photo URL is downloaded
/// once and survives app restarts; it is only fetched again when the
/// URL itself changes (a new photo gets a new URL from the server).
final class PhotoDiskCache: @unchecked Sendable {
    static let shared = PhotoDiskCache()

    private let memory = NSCache<NSString, UIImage>()
    private let lock = NSLock()
    private var inFlight: [String: Task<UIImage?, Never>] = [:]
    private let session: URLSession
    private let directory: URL

    private init() {
        memory.countLimit = 200
        memory.totalCostLimit = 100 * 1024 * 1024
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        directory = caches.appendingPathComponent("PhotoDiskCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        session = URLSession(configuration: config)
    }

    func clear() {
        lock.withLock {
            inFlight.values.forEach { $0.cancel() }
            inFlight.removeAll()
            memory.removeAllObjects()
            try? FileManager.default.removeItem(at: directory)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    func removePhoto(at urlString: String) {
        lock.withLock {
            inFlight.removeValue(forKey: urlString)?.cancel()
            memory.removeObject(forKey: urlString as NSString)
            try? FileManager.default.removeItem(at: diskURL(for: urlString))
        }
    }

    func memoryImage(for urlString: String) -> UIImage? {
        memory.object(forKey: urlString as NSString)
    }

    func image(for urlString: String) async -> UIImage? {
        if let cached = memoryImage(for: urlString) { return cached }
        guard let url = APIConfig.mediaURL(urlString) else { return nil }
        let task: Task<UIImage?, Never> = lock.withLock {
            if let existing = inFlight[urlString] { return existing }
            let newTask = Task { await self.load(url: url, key: urlString) }
            inFlight[urlString] = newTask
            return newTask
        }
        let result = await task.value
        lock.withLock {
            if inFlight[urlString] == task { inFlight[urlString] = nil }
        }
        return result
    }

    private func load(url: URL, key: String) async -> UIImage? {
        let file = diskURL(for: key)
        if let data = try? Data(contentsOf: file), let image = UIImage(data: data) {
            lock.withLock { if !Task.isCancelled { store(image, for: key) } }
            return Task.isCancelled ? nil : image
        }
        let request = APIClient.shared.authorizedMediaRequest(url: url)
        guard !Task.isCancelled, let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let image = UIImage(data: data) else {
            return nil
        }
        lock.withLock {
            guard !Task.isCancelled else { return }
            try? data.write(to: file, options: .atomic)
            store(image, for: key)
        }
        pruneIfNeeded()
        return Task.isCancelled ? nil : image
    }

    private func store(_ image: UIImage, for key: String) {
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        memory.setObject(image, forKey: key as NSString, cost: cost)
    }

    private func diskURL(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(name)
    }

    /// Keep the on-disk cache under ~300 MB, oldest files first out.
    private func pruneIfNeeded() {
        let directory = self.directory
        Task.detached(priority: .background) {
            let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
            guard let files = try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: keys) else { return }
            var entries: [(url: URL, size: Int, date: Date)] = []
            var total = 0
            for file in files {
                let values = try? file.resourceValues(forKeys: Set(keys))
                let size = values?.fileSize ?? 0
                total += size
                entries.append((file, size, values?.contentModificationDate ?? .distantPast))
            }
            let limit = 300 * 1024 * 1024
            guard total > limit else { return }
            for entry in entries.sorted(by: { $0.date < $1.date }) {
                if total <= limit { break }
                try? FileManager.default.removeItem(at: entry.url)
                total -= entry.size
            }
        }
    }
}

struct RemotePhoto: View {
    let url: String
    var softenTopTrailing = false
    var fit = false
    var hitTesting = false
    @State private var uiImage: UIImage?
    @State private var failed = false

    init(url: String, softenTopTrailing: Bool = false, fit: Bool = false, hitTesting: Bool = false) {
        self.url = url
        self.softenTopTrailing = softenTopTrailing
        self.fit = fit
        self.hitTesting = hitTesting
        _uiImage = State(initialValue: PhotoDiskCache.shared.memoryImage(for: url))
    }

    var body: some View {
        Group {
            if let uiImage {
                let image = Image(uiImage: uiImage)
                if softenTopTrailing {
                    // Reuse the decoded image for the tiny out-of-focus area
                    // behind the charm. Keep the subject and overlays sharp.
                    GeometryReader { bounds in
                        let photo = image.resizable().scaledToFill()
                            .frame(width: bounds.size.width, height: bounds.size.height)
                        photo.overlay(alignment: .topTrailing) {
                            photo.frame(width: 110, height: 110, alignment: .topTrailing)
                                .clipped()
                                .blur(radius: 5, opaque: true)
                                .mask(RadialGradient(colors: [.white, .clear], center: .topTrailing,
                                                     startRadius: 42, endRadius: 108))
                        }
                    }
                } else if fit {
                    image.resizable().scaledToFit()
                } else {
                    image.resizable().scaledToFill()
                }
            } else if failed {
                Theme.peachGradient
                    .overlay { Image(systemName: "person.fill").font(.largeTitle).foregroundStyle(.white.opacity(0.85)) }
            } else {
                Theme.peachGradient.overlay { ProgressView().tint(.white) }
            }
        }
        .task(id: url) {
            if uiImage == nil {
                let loaded = await PhotoDiskCache.shared.image(for: url)
                if !Task.isCancelled {
                    uiImage = loaded
                    failed = loaded == nil
                }
            }
        }
        // A scaled-to-fill image can extend beyond its clipped frame.
        // Its enclosing button or photo card owns the hit target.
        .allowsHitTesting(hitTesting)
    }
}

struct PeachMark: View {
    var size: CGFloat = 36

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
                            colors: [.white, .white.opacity(0.22), Theme.peachSoft],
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
        .shadow(color: Theme.peachDeep.opacity(0.21), radius: size * 0.05, y: size * 0.044)
        .accessibilityHidden(true)
    }

    private func leaf(width: CGFloat, angle: Double) -> some View {
        Ellipse()
            .fill(LinearGradient(
                colors: [Theme.tealLight, Theme.teal, Theme.tealDeep],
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
    enum Style { case tonight, discover, matches, profile, editor }
    var compact = false
    var tagline: LocalizedStringKey? = nil
    let style: Style

    var body: some View {
        // One line on every tab so the wordmark row height matches.
        let layout = AnyLayout(HStackLayout(spacing: 1))
        HStack(spacing: 8) {
            symbol
            VStack(alignment: .leading, spacing: 1) {
                layout {
                    Text(verbatim: "Slap").foregroundStyle(.white)
                    Text(verbatim: "Peach")
                        .foregroundStyle(LinearGradient(colors: [Theme.peachHighlight, Theme.peach, Theme.cherry],
                                                       startPoint: .top, endPoint: .bottom))
                }
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .tracking(-0.6)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                if let tagline {
                    Text(tagline)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .tracking(style == .tonight ? 0.9 : 0.2)
                        .foregroundStyle(.white.opacity(0.94))
                }
            }
        }
        .frame(height: Theme.pageHeaderHeight)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Slap Peach")
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var symbol: some View {
        switch style {
        case .tonight:
            PeachMark(size: 41)
                .overlay {
                    HStack(spacing: 7) {
                        Ellipse().frame(width: 3.6, height: 7)
                        Image(systemName: "chevron.left").font(.system(size: 7, weight: .black))
                    }
                    .foregroundStyle(Color(hex: 0x882C30))
                    .offset(y: 2)
                }
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "sparkle").font(.caption.bold()).offset(x: 5, y: -2)
                        .foregroundStyle(.white)
                }
                .rotationEffect(.degrees(-7))
        case .discover:
            PeachMark(size: 34)
                .rotationEffect(.degrees(12))
                .overlay(alignment: .bottomLeading) {
                    Image(systemName: "wind").font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white).rotationEffect(.degrees(-25))
                }
                .frame(width: 44, height: 44)
                .jellyGlass(cornerRadius: 13, tone: .clear, rim: 2)
        case .matches:
            PeachMark(size: 38)
                .rotationEffect(.degrees(7))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "sparkles").font(.caption).foregroundStyle(.white)
                        .offset(x: 6, y: -3)
                }
        case .profile:
            PeachMark(size: 36)
                .rotationEffect(.degrees(-12))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "heart.fill").font(.system(size: 14))
                        .foregroundStyle(Theme.glassMilk)
                        .rotationEffect(.degrees(13))
                        .offset(x: 1, y: -2)
                }
        case .editor:
            PeachMark(size: 32)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(.white)
                        .font(.system(size: 15))
                        .rotationEffect(.degrees(33))
                }
                .frame(width: 40, height: 40)
                .jellyGlass(cornerRadius: 12, tone: .clear, rim: 2)
        }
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
        .contentShape(Circle())
    }
}
