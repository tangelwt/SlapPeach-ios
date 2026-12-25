import SwiftUI

struct LikesYouView: View {
    @State private var likes: [IncomingLike] = []
    @State private var matched: Profile?
    @State private var errorMessage: String?
    @State private var loading = true

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground()
                if loading {
                    ProgressView()
                } else if likes.isEmpty {
                    ContentUnavailableView(
                        "No likes yet",
                        systemImage: "heart",
                        description: Text("When someone likes you, they show up here.")
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(likes) { like in
                                VStack(alignment: .leading, spacing: 12) {
                                    if like.profile.isLocked {
                                        VoiceIntroCard(profile: like.profile, continueTitle: "See profile") {
                                            Task { await unlock(like) }
                                        }
                                    } else {
                                        HStack(spacing: 12) {
                                            if let photo = like.profile.photos.first {
                                                RemotePhoto(url: photo.url)
                                                    .frame(width: 72, height: 92)
                                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("\(like.profile.displayName), \(like.profile.age)")
                                                    .font(.headline)
                                                Text(like.profile.city)
                                                    .foregroundStyle(.secondary)
                                                if let comment = like.comment, !comment.isEmpty {
                                                    Text("“\(comment)”")
                                                        .font(.footnote)
                                                }
                                            }
                                            Spacer()
                                        }
                                        HStack {
                                            Button("Pass") { Task { await pass(like) } }
                                                .buttonStyle(.glass)
                                            Button("Like back") { Task { await likeBack(like) } }
                                                .buttonStyle(.glassProminent)
                                        }
                                    }
                                }
                                .padding(16)
                                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                            }
                        }
                        .padding(18)
                        .padding(.bottom, 110)
                    }
                }

                if let matched {
                    Color.black.opacity(0.28).ignoresSafeArea()
                    MatchBanner(profile: matched) { self.matched = nil }
                }
            }
            .navigationTitle("Likes")
            .task { await load() }
            .refreshable { await load() }
            .safeAreaInset(edge: .bottom) {
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).padding(.bottom, 8)
                }
            }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            likes = try await APIClient.shared.likes()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func unlock(_ like: IncomingLike) async {
        do {
            let unlocked = try await APIClient.shared.unlock(userId: like.profile.id)
            if let idx = likes.firstIndex(where: { $0.id == like.id }) {
                likes[idx] = IncomingLike(profile: unlocked, comment: like.comment, targetType: like.targetType)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func likeBack(_ like: IncomingLike) async {
        do {
            let result = try await APIClient.shared.like(userId: like.profile.id, targetType: "like")
            likes.removeAll { $0.id == like.id }
            if result.matched {
                Haptics.matchSucceeded()
                matched = result.match?.profile ?? like.profile
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func pass(_ like: IncomingLike) async {
        do {
            try await APIClient.shared.pass(userId: like.profile.id)
            Haptics.swipeAway()
            likes.removeAll { $0.id == like.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
