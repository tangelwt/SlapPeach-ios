import SwiftUI

struct ProfileHeroCard: View {
    let profile: Profile
    var height: CGFloat = 520
    @State private var photoIndex = 0

    var body: some View {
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
                    colors: [.clear, Theme.glassBright.opacity(0.35), Theme.glassBright.opacity(0.94)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(profile.displayName), \(max(profile.age, 18))")
                            .font(.title.bold())
                            .foregroundStyle(Theme.ink)
                        Image(systemName: "heart.fill")
                            .font(.subheadline)
                            .foregroundStyle(Theme.peach)
                        Spacer()
                        if let miles = profile.distanceMiles {
                            Text("\(miles) mi")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.teal)
                        }
                    }
                    Text([profile.job, profile.city].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink.opacity(0.8))
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(alignment: .topLeading) {
            if let miles = profile.distanceMiles {
                Text("\(miles) mi away")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .jellyPill()
                    .padding(14)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.85), Theme.peach.opacity(0.45)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 2
                )
        }
        .overlay(alignment: .top) {
            if profile.photos.count > 1 {
                HStack(spacing: 6) {
                    ForEach(profile.photos.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == photoIndex ? Color.white : Color.white.opacity(0.4))
                            .frame(height: 4)
                    }
                }
                .padding(14)
            }
        }
        .overlay {
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture {
                    photoIndex = max(0, photoIndex - 1)
                }
                Color.clear.contentShape(Rectangle()).onTapGesture {
                    photoIndex = min(profile.photos.count - 1, photoIndex + 1)
                }
            }
        }
        .shadow(color: Theme.tealDeep.opacity(0.28), radius: 18, y: 10)
    }
}

struct PromptCard: View {
    let prompt: Prompt
    var onLike: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(prompt.question.uppercased())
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
                .jellyPill()
        }
        .sheet(isPresented: $showReport) {
            NavigationStack {
                Form {
                    Picker("Reason", selection: $reason) {
                        ForEach(reasons, id: \.self) { Text($0) }
                    }
                    TextField("Details", text: $details, axis: .vertical)
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red)
                    }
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
            if let photo = profile.photos.first {
                RemotePhoto(url: photo.url)
                    .frame(width: 140, height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            Button("Keep browsing") { onClose() }
                .buttonStyle(.jellyPrimary)
        }
        .padding(28)
        .jellyGlass(cornerRadius: 32)
        .padding()
    }
}

struct NearbyAvatarBubble: View {
    let profile: Profile

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .stroke(
                        AngularGradient(
                            colors: [Theme.peachSoft, Theme.peach, Theme.tealLight, Theme.peachBlob, Theme.peachSoft],
                            center: .center
                        ),
                        lineWidth: 3.5
                    )
                    .frame(width: 54, height: 54)
                    .shadow(color: Theme.peachDeep.opacity(0.28), radius: 6, y: 3)
                if let photo = profile.photos.first {
                    RemotePhoto(url: photo.url)
                        .frame(width: 46, height: 46)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Theme.peachGradient)
                        .frame(width: 46, height: 46)
                        .overlay {
                            Text(String(profile.displayName.prefix(1)))
                                .font(.title2.weight(.heavy))
                                .foregroundStyle(.white)
                        }
                }
                Circle()
                    .fill(Theme.tealLight)
                    .frame(width: 12, height: 12)
                    .overlay { Circle().stroke(Color.white, lineWidth: 1.5) }
                    .offset(x: 1, y: 1)
            }
            Text("\(profile.displayName.split(separator: " ").first.map(String.init) ?? profile.displayName), \(max(profile.age, 18))")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Text(profile.distanceMiles.map { "\($0) mi" } ?? (profile.city.split(separator: ",").first.map(String.init) ?? profile.city))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.78))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}
