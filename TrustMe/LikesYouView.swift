import SwiftUI

struct LikesYouView: View {
    @EnvironmentObject private var account: SessionStore
    @State private var likes: [IncomingLike] = []
    @State private var matched: Profile?
    @State private var errorMessage: String?
    @State private var loading = true

    var body: some View {
        ZStack {
            ScreenBackground(page: .matches)
            if loading {
                ProgressView()
            } else if likes.isEmpty {
                VStack(spacing: 12) {
                    JellyOrb(icon: "heart.fill", fill: true, size: 54)
                    Text("No likes yet").font(.title2.bold())
                    Text("When someone likes you, they show up here.")
                        .font(.subheadline).multilineTextAlignment(.center)
                }
                .foregroundStyle(Theme.ink)
                .padding(24)
                .jellyGlass(cornerRadius: 28)
                .padding(18)
            } else {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(likes) { like in
                            if like.profile.isLocked {
                                VoiceIntroCard(profile: like.profile, continueTitle: "Slap to reveal • 1 Slap") {
                                    Task { await unlock(like) }
                                }
                                .overlay(alignment: .topTrailing) {
                                    safety(for: like).padding(12)
                                }
                            } else {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack(spacing: 12) {
                                        GlassAvatar(profile: like.profile, diameter: 68)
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
                                        safety(for: like)
                                    }
                                    HStack {
                                        Button("Pass") { Task { await pass(like) } }
                                            .buttonStyle(.jelly)
                                        Button("Kiss") { Task { await likeBack(like) } }
                                            .buttonStyle(.jellyPrimary)
                                    }
                                }
                                .padding(16)
                                .foregroundStyle(Theme.ink)
                                .jellyGlass(cornerRadius: 24)
                            }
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

    private func safety(for like: IncomingLike) -> some View {
        SafetyMenu(userId: like.profile.id) {
            likes.removeAll { $0.id == like.id }
        }
    }

    private func load() async {
        let cache = AppSnapshots.shared
        let profile = account.me
        let generation = cache.generation
        let started = Date()
        if loading, let cached: (value: [IncomingLike], savedAt: Date) = cache.read(.likes, for: profile) {
            likes = cached.value
            loading = false
        }
        defer { loading = false }
        do {
            let fresh = try await APIClient.shared.likes()
            guard !Task.isCancelled, cache.generation == generation else { return }
            if let profile { cache.save(fresh, as: .likes, for: AppSnapshots.Scope(profile: profile), since: started) }
            likes = fresh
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
