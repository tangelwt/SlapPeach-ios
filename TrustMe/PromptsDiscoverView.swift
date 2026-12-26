import SwiftUI

struct PromptsDiscoverView: View {
    @State private var profiles: [Profile] = []
    @State private var index = 0
    @State private var comment = ""
    @State private var pendingPrompt: Prompt?
    @State private var pendingPhoto: Photo?
    @State private var matched: Profile?
    @State private var errorMessage: String?
    @State private var loading = true

    private var current: Profile? {
        profiles.indices.contains(index) ? profiles[index] : nil
    }

    var body: some View {
            ZStack {
                if loading {
                    ProgressView("Loading prompts")
                } else if let profile = current, profile.isLocked {
                    ScrollView {
                        VoiceIntroCard(profile: profile) {
                            Task { await unlock(profile) }
                        }
                        .id(profile.id)
                        .padding(18)
                    }
                } else if let profile = current {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("\(profile.displayName), \(profile.age)")
                                        .font(.largeTitle.bold())
                                    Text([profile.job, profile.city].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                SafetyMenu(userId: profile.id) {
                                    profiles.removeAll { $0.id == profile.id }
                                    index = min(index, max(0, profiles.count - 1))
                                }
                            }

                            if profile.photos.isEmpty, let avatar = profile.avatarUrl {
                                RemotePhoto(url: avatar)
                                    .frame(height: 420)
                                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            }
                            ForEach(Array(profile.photos.enumerated()), id: \.element.id) { offset, photo in
                                RemotePhoto(url: photo.url)
                                    .frame(height: 420)
                                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                                    .overlay(alignment: .bottomTrailing) {
                                        Button {
                                            pendingPhoto = photo
                                            pendingPrompt = nil
                                        } label: {
                                            Image(systemName: "heart.fill")
                                                .padding(12)
                                        }
                                        .buttonStyle(.jellyPrimary)
                                        .padding(14)
                                    }
                                if offset < profile.prompts.count {
                                    PromptCard(prompt: profile.prompts[offset]) {
                                        pendingPrompt = profile.prompts[offset]
                                        pendingPhoto = nil
                                    }
                                }
                            }

                            ForEach(profile.prompts.dropFirst(profile.photos.count)) { prompt in
                                PromptCard(prompt: prompt) {
                                    pendingPrompt = prompt
                                    pendingPhoto = nil
                                }
                            }

                            Text(profile.bio)
                                .padding(18)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .jellyGlass(cornerRadius: 24)

                            HStack {
                                Button("Pass") { Task { await pass(profile) } }
                                    .buttonStyle(.jelly)
                                Spacer()
                                Button("Next profile") {
                                    index = min(index + 1, max(0, profiles.count - 1))
                                }
                                .buttonStyle(.jelly)
                            }
                            .padding(.bottom, 24)
                        }
                        .padding(18)
                        .padding(.bottom, 128)
                    }
                } else if let errorMessage {
                    DiscoveryLoadError(message: errorMessage, retry: load)
                } else {
                    ContentUnavailableView("No more prompt profiles", systemImage: "text.quote")
                }

                if let matched {
                    Color.black.opacity(0.28).ignoresSafeArea()
                    MatchBanner(profile: matched) { self.matched = nil }
                }
            }
            .sheet(isPresented: Binding(
                get: { pendingPrompt != nil || pendingPhoto != nil },
                set: { if !$0 { pendingPrompt = nil; pendingPhoto = nil; comment = "" } }
            )) {
                NavigationStack {
                    Form {
                        if let pendingPrompt {
                            Text(LocalizedStringKey(pendingPrompt.question)).font(.headline)
                            Text(pendingPrompt.answer)
                        } else {
                            Text("Like this photo")
                        }
                        TextField("Add a comment", text: $comment, axis: .vertical)
                    }
                    .navigationTitle("Send a like")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") {
                                pendingPrompt = nil
                                pendingPhoto = nil
                            }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Like") {
                                Task { await sendLike() }
                            }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
            .task { await load() }
    }

    private func unlock(_ profile: Profile) async {
        do {
            let unlocked = try await APIClient.shared.unlock(userId: profile.id)
            if let idx = profiles.firstIndex(where: { $0.id == profile.id }) {
                profiles[idx] = unlocked
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        // See DiscoverView.load(): coarse location first, silently
        // degrading to the backend fallback distance on any failure.
        _ = await LocationManager.shared.reportLocationIfNeeded()
        do {
            profiles = try await APIClient.shared.discover(mode: "prompts")
            index = 0
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func sendLike() async {
        guard let profile = current else { return }
        do {
            let result = try await APIClient.shared.like(
                userId: profile.id,
                comment: comment,
                targetType: pendingPrompt == nil ? "photo" : "prompt",
                targetId: pendingPrompt?.id ?? pendingPhoto?.id
            )
            pendingPrompt = nil
            pendingPhoto = nil
            comment = ""
            profiles.removeAll { $0.id == profile.id }
            index = min(index, max(0, profiles.count - 1))
            if result.matched {
                Haptics.matchSucceeded()
                matched = result.match?.profile ?? profile
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func pass(_ profile: Profile) async {
        do {
            try await APIClient.shared.pass(userId: profile.id)
            Haptics.swipeAway()
            profiles.removeAll { $0.id == profile.id }
            index = min(index, max(0, profiles.count - 1))
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
