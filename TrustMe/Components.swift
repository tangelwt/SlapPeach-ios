import SwiftUI

struct ProfileHeroCard: View {
    let profile: Profile
    var height: CGFloat = 520
    /// Design-mockup square photo card (height follows the width).
    var square = false
    @State private var photoIndex = 0

    var body: some View {
        if square {
            card.aspectRatio(1, contentMode: .fit)
        } else {
            card.frame(height: height)
        }
    }

    private var card: some View {
        ZStack(alignment: .bottomLeading) {
            if profile.photos.indices.contains(photoIndex) {
                RemotePhoto(url: profile.photos[photoIndex].url)
            } else {
                Color.gray.opacity(0.2)
            }

            LinearGradient(colors: [.clear, .black.opacity(0.72)], startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(profile.displayName), \(profile.age)")
                        .font(.title.bold())
                    Spacer()
                    if let miles = profile.distanceMiles {
                        Text("\(miles) mi")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                Text([profile.job, profile.city].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline)
                Text(profile.bio)
                    .font(.footnote)
                    .lineLimit(3)
            }
            .foregroundStyle(.white)
            .padding(18)
            .glassEffect(.regular, in: .rect(cornerRadius: 22))
            .padding(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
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
        .shadow(color: .black.opacity(0.18), radius: 18, y: 10)
    }
}

struct PromptCard: View {
    let prompt: Prompt
    var onLike: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(prompt.question.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(prompt.answer)
                .font(.title3.weight(.semibold))
            if let onLike {
                Button("Like this prompt", systemImage: "heart") { onLike() }
                    .buttonStyle(.glass)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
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
                .padding(10)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .sheet(isPresented: $showReport) {
            NavigationStack {
                Form {
                    Picker("Reason", selection: $reason) {
                        ForEach(reasons, id: \.self) { Text(LocalizedStringKey($0)) }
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
            Text("It's a match")
                .font(.largeTitle.bold())
            Text("You and \(profile.displayName) liked each other.")
                .foregroundStyle(.secondary)
            if let photo = profile.photos.first {
                RemotePhoto(url: photo.url)
                    .frame(width: 140, height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            Button("Keep browsing") { onClose() }
                .buttonStyle(.glassProminent)
        }
        .padding(28)
        .glassEffect(.regular, in: .rect(cornerRadius: 32))
        .padding()
    }
}
