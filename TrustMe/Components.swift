import AVFoundation
import SwiftUI

/// Both stages of the voice introduction share a fixed portrait viewport.
/// Oversized aspect-fill images cannot change where the caption is laid out.
struct ProfileHeroCard: View {
    let profile: Profile
    var introFinished = false
    // Only Discover has a Slap step. Other photo cards unlock on playback.
    var slapReady: Bool? = nil
    /// Width / height. Discover uses a taller portrait than a square.
    var aspectRatio: CGFloat = 1
    var keepIntroCrop = false
    var captionInset: CGFloat = 0
    @State private var photoIndex = 0
    private let frameShape = RoundedRectangle(cornerRadius: 26, style: .continuous)
    private var canBrowse: Bool { !profile.isLocked && profile.photos.count > 1 }
    private var veiled: Bool { profile.isLocked && !introFinished && !Theme.debugNoBlur }

    var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            // Keep the fitted height, but give the photo and rim the full
            // voice-bar width even when the stack has little height left.
            .frame(minWidth: 0, maxWidth: .infinity)
            .overlay {
                photo
                    .blur(radius: veiled ? 9 : 0)
                    // Preserve the same overscan on Discover when the blur is removed.
                    .scaleEffect(keepIntroCrop || veiled ? 1.05 : 1)
            }
            .overlay(alignment: .bottomLeading) { caption }
            .clipShape(frameShape)
            .overlay {
                frameShape.strokeBorder(.white.opacity(0.84), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .topLeading) { badge }
            .overlay { gallery }
            .shadow(color: Theme.lagoon.opacity(0.08), radius: 4, y: 2)
            .layoutPriority(1)
    }

    @ViewBuilder
    private var photo: some View {
        if profile.photos.indices.contains(photoIndex) {
            RemotePhoto(url: profile.photos[photoIndex].url, softenTopTrailing: true)
                .id(profile.photos[photoIndex].id)
        } else {
            LinearGradient(colors: [Theme.tealLight, Theme.tealMid, Theme.glass],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay {
                    Image(systemName: "person.fill")
                        .font(.system(size: 150))
                        .foregroundStyle(.white.opacity(0.8))
                }
        }
    }

    private var subtitle: String {
        let components = profile.isLocked ? [profile.city] : [profile.city, profile.job]
        return components.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 6) {
            if profile.foundingBadge == true {
                Label("Founding Peach", systemImage: "rosette")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(LinearGradient(colors: [Theme.apricot, Theme.peachSoft],
                                               startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                    .overlay { Capsule().strokeBorder(.white.opacity(0.8), lineWidth: 0.8) }
                    .accessibilityIdentifier("profile.foundingBadge")
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(profile.displayName)
                    .font(.system(.title, design: .rounded, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(verbatim: String(max(profile.age, 18)))
                    .font(.title2.weight(.medium))
                    .foregroundStyle(Theme.ink)
                Image(systemName: "heart.fill")
                    .font(.subheadline)
                    .foregroundStyle(Theme.peach)
                Spacer(minLength: 0)
                if profile.isLocked {
                    Group {
                        if let miles = profile.distanceMiles { Text("\(miles) mi") }
                        else { Text("距离未知") }
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
            if !subtitle.isEmpty {
                Label(subtitle, systemImage: "mappin.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
            if !profile.isLocked, let interests = profile.interests, !interests.isEmpty {
                HStack(spacing: 5) {
                    ForEach(Array(interests.prefix(3).enumerated()), id: \.offset) { _, interest in
                        Text(LocalizedStringKey(interest.capitalized))
                            .font(.caption2.bold())
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(.white.opacity(0.79), in: Capsule())
                    }
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.bottom, VoiceBar.overlap + 9 + captionInset)
        .background {
            // A soft pool of light beneath the text, fading into the photo.
            ZStack {
                LinearGradient(colors: [.clear, Theme.glassMilk.opacity(0.52), Theme.glassBright.opacity(0.68)],
                               startPoint: .top, endPoint: .bottom)
                EllipticalGradient(colors: [Color(hex: 0xFFF7EC), .clear],
                                   center: UnitPoint(x: 0.23, y: 0.64), endRadiusFraction: 0.64)
            }
            .padding(.top, -54)
        }
    }

    private var listeningTitle: LocalizedStringKey {
        guard let slapReady else { return "Listen to unlock the photo" }
        if slapReady { return "Feeling it? Slap to see" }
        if VoicePlayer.isShortIntro(profile.voiceSeconds) { return "Listen to their voice" }
        return "Listen for three seconds"
    }

    @ViewBuilder
    private var badge: some View {
        if profile.isLocked {
            HStack(spacing: 5) {
                Image(systemName: slapReady == true ? "hand.tap.fill" : "lock.fill")
                    .font(.caption2.bold())
                Text(listeningTitle)
                    .font(.caption2.weight(.bold))
                    .contentTransition(.opacity)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .jellyPill(tone: .frosted)
            .padding(.top, 15)
            .padding(.leading, 12)
            .padding(.trailing, 108)
        } else {
            Label {
                if let miles = profile.distanceMiles { Text("\(miles) mi away") }
                else { Text("距离未知") }
            } icon: { Image(systemName: "mappin.circle.fill") }
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .jellyPill(tone: .frosted)
                .padding(.horizontal, 14)
                .padding(.top, canBrowse ? 24 : 14)
        }
    }

    @ViewBuilder
    private var gallery: some View {
        if canBrowse {
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture {
                    photoIndex = max(0, photoIndex - 1)
                }
                Color.clear.contentShape(Rectangle()).onTapGesture {
                    photoIndex = min(profile.photos.count - 1, photoIndex + 1)
                }
            }
            .overlay(alignment: .top) {
                HStack(spacing: 6) {
                    ForEach(profile.photos.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == photoIndex ? Color.white : Color.white.opacity(0.4))
                            .frame(height: 3)
                    }
                }
                .padding(.top, 11)
                .padding(.horizontal, 22)
                .allowsHitTesting(false)
            }
        }
    }
}

struct PromptCard: View {
    let prompt: Prompt
    var onLike: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey(prompt.question))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.ink.opacity(0.7))
            Text(prompt.answer)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
            if let onLike {
                Button("Like this prompt", systemImage: "heart") { onLike() }
                    .buttonStyle(.jelly)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background { ProfileCloud() }
    }
}

struct SafetyMenu: View {
    let userId: String
    var matchId: String?
    var onChanged: () -> Void
    @State private var showReport = false
    @State private var reason = "Inappropriate photos"
    @State private var details = ""
    @State private var errorMessage: String?

    private enum Action { case block, unmatch }
    @State private var failedAction: Action?
    @State private var processing = false

    @MainActor
    private func perform(_ action: Action) async {
        guard !processing else { return }
        processing = true
        defer { processing = false }
        do {
            switch action {
            case .unmatch:
                guard let matchId else { return }
                try await APIClient.shared.unmatch(matchId: matchId)
            case .block:
                try await APIClient.shared.block(userId: userId)
            }
            onChanged()
        } catch {
            errorMessage = error.localizedDescription
            failedAction = action
        }
    }

    private let reasons = [
        "Inappropriate photos",
        "Harassment",
        "Fake profile",
        "Underage concern",
        "Spam or scam",
        "Other",
    ]

    var body: some View {
        Menu {
            if matchId != nil {
                Button("Unmatch", role: .destructive) { Task { await perform(.unmatch) } }
            }
            Button("Block", role: .destructive) { Task { await perform(.block) } }
            Button("Report") { errorMessage = nil; showReport = true }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .padding(10)
                .jellyPill(tone: .frosted)
        }
        .disabled(processing)
        .alert(failedAction == .block ? "拉黑未确认" : "解除匹配未确认",
               isPresented: Binding(get: { failedAction != nil }, set: { if !$0 { failedAction = nil } }),
               presenting: failedAction) { action in
            Button("重试") { Task { await perform(action) } }
            Button("取消", role: .cancel) {}
        } message: { _ in
            Text(errorMessage ?? "请检查网络后重试。")
        }
        .sheet(isPresented: $showReport) {
            NavigationStack {
                JellyForm(page: .discover) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Reporting also blocks this person and ends any match.")
                            .font(.footnote)
                            .foregroundStyle(Theme.ink)
                        Picker("Reason", selection: $reason) {
                            ForEach(reasons, id: \.self) { Text(LocalizedStringKey($0)) }
                        }
                        TextField("Details", text: $details, axis: .vertical)
                            .jellyField()
                        if let errorMessage {
                            Text(errorMessage).foregroundStyle(.red)
                        }
                    }
                    .editorCard()
                }
                .navigationTitle("Report")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showReport = false }.disabled(processing)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Submit") {
                            guard !processing else { return }
                            processing = true
                            errorMessage = nil
                            Task {
                                defer { processing = false }
                                do {
                                    try await APIClient.shared.report(userId: userId, reason: reason, details: details)
                                    showReport = false
                                    onChanged()
                                } catch {
                                    errorMessage = error.localizedDescription
                                }
                            }
                        }
                        .disabled(processing)
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .interactiveDismissDisabled(processing)
        }
    }
}

struct MatchBanner: View {
    let profile: Profile
    var onChat: (() -> Void)? = nil
    var onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            PeachMark(size: 44)
            Text("It's a match")
                .font(.largeTitle.bold())
                .foregroundStyle(Theme.ink)
            Text("You and \(profile.displayName) liked each other.")
                .foregroundStyle(Theme.ink.opacity(0.7))
            GlassAvatar(profile: profile, diameter: 124)
            if let onChat {
                Button("Start chatting") { onChat() }
                    .buttonStyle(.jellyPrimary)
                Button("Keep browsing") { onClose() }
                    .buttonStyle(.jelly)
            } else {
                Button("Keep browsing") { onClose() }
                    .buttonStyle(.jellyPrimary)
            }
        }
        .padding(28)
        .jellyGlass(cornerRadius: 32)
        .padding()
    }
}

/// Use the same glass ring at every avatar size. The photo fills the
/// opening, with its edge just under the inner highlight of the ring.
struct GlassAvatar: View {
    let profile: Profile
    let diameter: CGFloat
    var showsDot = false
    var blurred = false

    var body: some View {
        ZStack {
            Group {
                if let url = profile.avatarUrl {
                    RemotePhoto(url: url)
                        .scaleEffect(blurred && !Theme.debugNoBlur ? 1.18 : 1)
                        .blur(radius: blurred && !Theme.debugNoBlur ? 6 : 0)
                } else {
                    Theme.peachGradient
                        .overlay {
                            Text(String(profile.displayName.prefix(1)))
                                .font(.system(size: diameter * 0.37, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                        }
                }
            }
            .frame(width: diameter * 0.9, height: diameter * 0.9)
            .clipShape(Circle())
            Image("PeachRing")
                .resizable()
                .frame(width: diameter * 1.08, height: diameter * 1.08)
                .offset(x: diameter * 0.006)
                .allowsHitTesting(false)
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: Theme.tealDeep.opacity(0.17), radius: 3, y: 2)
        .overlay(alignment: .bottomTrailing) {
            if showsDot {
                Circle().fill(Color(hex: 0x41DF95))
                    .frame(width: diameter * 0.21, height: diameter * 0.21)
                    .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
                    .padding(diameter * 0.025)
            }
        }
        .accessibilityHidden(true)
    }
}

struct NearbyAvatarBubble: View {
    let profile: Profile

    var body: some View {
        VStack(spacing: 6) {
            GlassAvatar(profile: profile, diameter: 62, showsDot: false, blurred: profile.isLocked)
            Text("\(profile.displayName.split(separator: " ").first.map(String.init) ?? profile.displayName), \(max(profile.age, 18))")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Group {
                if let miles = profile.distanceMiles {
                    Label("\(miles) mi", systemImage: "location.fill")
                } else {
                    Text("距离未知")
                }
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.white.opacity(0.91))
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .shadow(color: Theme.lagoon.opacity(0.30), radius: 1, y: 1)
    }
}

struct PhotoCamera: UIViewControllerRepresentable {
    let completion: (UIImage?) -> Void

    static func requestAccess() async throws {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            throw APIClientError.message("Camera unavailable. Choose an existing photo.")
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            throw APIClientError.message("Allow camera access in Settings to take a photo.")
        }
    }

    static func jpeg(from image: UIImage) -> Data {
        // Normalize orientation, strip capture metadata and fit the JSON upload limit.
        let ratio = min(1, 2048 / max(1, max(image.size.width, image.size.height)))
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.84) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(completion) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        camera.sourceType = .camera
        camera.cameraCaptureMode = .photo
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let completion: (UIImage?) -> Void

        init(_ completion: @escaping (UIImage?) -> Void) { self.completion = completion }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            completion(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { completion(nil) }
    }
}
