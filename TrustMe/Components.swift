import SwiftUI

struct ProfileHeroCard: View {
    let profile: Profile
    var height: CGFloat = 520
    /// Design-mockup square photo card (height follows the width).
    var square = false
    @State private var photoIndex = 0
    private let frameShape = RoundedRectangle(cornerRadius: 30)

    var body: some View {
        if square {
            card.aspectRatio(1, contentMode: .fit)
        } else {
            card.frame(height: height)
        }
    }

    private var card: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottomLeading) {
                Group {
                    if profile.photos.indices.contains(photoIndex) {
                        RemotePhoto(url: profile.photos[photoIndex].url)
                    } else {
                        Theme.peachGradient
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()

                LinearGradient(
                    colors: [.clear, Theme.glassMilk.opacity(0.66), Theme.glassBright.opacity(0.94)],
                    startPoint: UnitPoint(x: 0.5, y: 0.46),
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 6) {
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
                        Spacer()
                    }
                    if !profile.city.isEmpty || !profile.job.isEmpty {
                        Label([profile.city, profile.job].filter { !$0.isEmpty }.joined(separator: " · "),
                              systemImage: "mappin.circle.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                    }
                    if let interests = profile.interests, !interests.isEmpty {
                        HStack(spacing: 5) {
                            ForEach(Array(interests.prefix(3).enumerated()), id: \.offset) { _, interest in
                                Text(LocalizedStringKey(interest.capitalized))
                                    .font(.caption2.bold())
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .jellyPill(tone: .frosted)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .clipShape(frameShape)
        .overlay(alignment: .topLeading) {
            if let miles = profile.distanceMiles {
                Label("\(miles) mi away", systemImage: "mappin.circle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .jellyPill(tone: .frosted)
                    .padding(.horizontal, 14)
                    .padding(.top, profile.photos.count > 1 ? 24 : 14)
            }
        }
        .overlay { GlassRim(shape: frameShape, width: 2.8) }
        .overlay(alignment: .top) {
            if profile.photos.count > 1 {
                HStack(spacing: 6) {
                    ForEach(profile.photos.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == photoIndex ? Color.white : Color.white.opacity(0.4))
                            .frame(height: 4)
                    }
                }
                .padding(.top, 12)
                .padding(.leading, 22)
                .padding(.trailing, 75)
            }
        }
        .overlay {
            if profile.photos.count > 1 {
                HStack(spacing: 0) {
                    Color.clear.contentShape(Rectangle()).onTapGesture {
                        photoIndex = max(0, photoIndex - 1)
                    }
                    Color.clear.contentShape(Rectangle()).onTapGesture {
                        photoIndex = min(profile.photos.count - 1, photoIndex + 1)
                    }
                }
            }
        }
        .shadow(color: Theme.tealDeep.opacity(0.12), radius: 10, y: 5)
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
        .jellyGlass(cornerRadius: 24)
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
            if let matchId {
                Button("Unmatch", role: .destructive) {
                    Task {
                        try? await APIClient.shared.unmatch(matchId: matchId)
                        onChanged()
                    }
                }
            }
            Button("Block", role: .destructive) {
                Task {
                    try? await APIClient.shared.block(userId: userId)
                    onChanged()
                }
            }
            Button("Report") { showReport = true }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .padding(10)
                .jellyPill(tone: .frosted)
        }
        .sheet(isPresented: $showReport) {
            NavigationStack {
                JellyForm(page: .discover) {
                    VStack(alignment: .leading, spacing: 12) {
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
                        Button("Cancel") { showReport = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Submit") {
                            Task {
                                do {
                                    try await APIClient.shared.report(userId: userId, reason: reason, details: details)
                                    showReport = false
                                    onChanged()
                                } catch {
                                    errorMessage = error.localizedDescription
                                }
                            }
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

struct MatchBanner: View {
    let profile: Profile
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
            Button("Keep browsing") { onClose() }
                .buttonStyle(.jellyPrimary)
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
            GlassAvatar(profile: profile, diameter: 62, showsDot: true)
            Text("\(profile.displayName.split(separator: " ").first.map(String.init) ?? profile.displayName), \(max(profile.age, 18))")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Group {
                if let miles = profile.distanceMiles {
                    Label("\(miles) mi", systemImage: "location.fill")
                } else {
                    Text(profile.city.split(separator: ",").first.map(String.init) ?? profile.city)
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
