import SwiftUI

/// Prompts feed: topic chips, then answer cards. Voice comes first.
/// A locked person keeps the photo veiled, hides the written answer,
/// and cannot be liked from topics until the intro has finished and
/// the profile is unlocked.
struct PromptsDiscoverView: View {
    @Environment(\.locationPending) private var locationPending
    @Environment(\.tabIsActive) private var tabIsActive
    @State private var hasLoaded = false
    @State private var profiles: [Profile] = []
    @State private var selectedTopic: String?
    @State private var comment = ""
    @State private var pending: PromptEntry?
    @State private var matched: Profile?
    @State private var errorMessage: String?
    @State private var loading = true
    @State private var likingIds: Set<String> = []

    private struct Topic: Identifiable {
        let question: String?
        let label: LocalizedStringKey
        let icon: String
        var id: String { question ?? "all" }
    }

    private let topics: [Topic] = [
        Topic(question: nil, label: "All", icon: "sparkles"),
        Topic(question: "A perfect Sunday", label: "Perfect Sunday", icon: "sun.max.fill"),
        Topic(question: "I'm looking for", label: "Looking for", icon: "heart.fill"),
        Topic(question: "The way to win me over", label: "Win me over", icon: "gift.fill"),
    ]

    struct PromptEntry: Identifiable {
        let profile: Profile
        let prompt: Prompt
        var id: String { prompt.id }
    }

    private var entries: [PromptEntry] {
        profiles.flatMap { profile in
            let matching = profile.prompts.filter { selectedTopic == nil || $0.question == selectedTopic }
            if profile.isLocked {
                guard selectedTopic == nil || !matching.isEmpty || profile.prompts.isEmpty else { return [PromptEntry]() }
                return [PromptEntry(
                    profile: profile,
                    prompt: Prompt(id: "locked-\(profile.id)", question: "Voice first", answer: "", position: 0)
                )]
            }
            return matching.map { PromptEntry(profile: profile, prompt: $0) }
        }
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    topicChips
                    if loading {
                        ProgressView("Loading prompts")
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    } else if let errorMessage, entries.isEmpty {
                        DiscoveryLoadError(message: errorMessage, retry: load)
                    } else if entries.isEmpty {
                        ContentUnavailableView("No answers for this topic yet", systemImage: "text.quote")
                            .padding(.top, 40)
                    } else {
                        ForEach(entries) { entry in
                            PromptAnswerCard(
                                entry: entry,
                                isLiking: likingIds.contains(entry.id),
                                onLike: { Task { await like(entry, comment: nil) } },
                                onReply: { pending = entry },
                                onUnlock: { await unlock(entry.profile) },
                                onBlocked: {
                                    profiles.removeAll { $0.id == entry.profile.id }
                                }
                            )
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
                .padding(.bottom, 128)
            }
            .scrollIndicators(.hidden)
            .refreshable { await load() }

            if let matched {
                Color.black.opacity(0.28).ignoresSafeArea()
                MatchBanner(profile: matched) { self.matched = nil }
            }
        }
        .alert("Please try again", isPresented: Binding(
            get: { errorMessage != nil && !entries.isEmpty },
            set: { if !$0 { errorMessage = nil } }
        )) { Button("OK") { errorMessage = nil } } message: {
            Text(errorMessage ?? "")
        }
        .sheet(item: $pending) { entry in
            NavigationStack {
                JellyForm(page: .discover) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(LocalizedStringKey(entry.prompt.question)).font(.headline)
                        Text(entry.prompt.answer)
                        TextField("Add a comment", text: $comment, axis: .vertical)
                            .jellyField()
                    }
                    .editorCard()
                }
                .navigationTitle("Send a like")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { pending = nil; comment = "" }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Like") {
                            let text = comment
                            pending = nil
                            comment = ""
                            Task { await like(entry, comment: text) }
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .task(id: "\(tabIsActive)-\(locationPending)") {
            if tabIsActive { await load() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Prompts")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: Theme.lagoon.opacity(0.35), radius: 2, y: 1)
            Text("Hear the voice first. Then read the answer.")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.92))
        }
    }

    private var topicChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(topics) { topic in
                    let isSelected = selectedTopic == topic.question
                    Button {
                        selectedTopic = topic.question
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: topic.icon)
                                .font(.caption.bold())
                            Text(topic.label)
                                .font(.subheadline.bold())
                                .lineLimit(1)
                        }
                        .foregroundStyle(isSelected ? .white : Theme.ink)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background {
                            if isSelected {
                                Capsule().fill(Theme.peachGradient)
                                GlassRim(shape: Capsule(), width: 1.8, warm: true)
                            }
                        }
                        .jellyPill(tone: isSelected ? .clear : .frosted)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func load() async {
        loading = !hasLoaded
        defer { if !Task.isCancelled { loading = false } }
        let previous = profiles
        do {
            let response = try await APIClient.shared.discoverDeck(mode: "prompts", locationPending: locationPending)
            guard !Task.isCancelled, profiles == previous else { return }
            profiles = response.profiles
            hasLoaded = true
            errorMessage = nil
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    private func unlock(_ profile: Profile) async {
        do {
            let unlocked = try await APIClient.shared.unlock(userId: profile.id)
            if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
                profiles[index] = unlocked
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func like(_ entry: PromptEntry, comment: String?) async {
        guard !entry.profile.isLocked else {
            errorMessage = String(localized: "Listen to the intro before liking this answer.")
            return
        }
        guard !likingIds.contains(entry.id) else { return }
        likingIds.insert(entry.id)
        defer { likingIds.remove(entry.id) }
        do {
            let result = try await APIClient.shared.like(
                userId: entry.profile.id,
                comment: comment,
                targetType: "prompt",
                targetId: entry.prompt.id
            )
            profiles.removeAll { $0.id == entry.profile.id }
            if result.matched {
                Haptics.matchSucceeded()
                matched = result.match?.profile ?? entry.profile
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// One answer card. Locked people show a voice gate instead of the
/// written answer and like actions.
private struct PromptAnswerCard: View {
    let entry: PromptsDiscoverView.PromptEntry
    let isLiking: Bool
    let onLike: () -> Void
    let onReply: () -> Void
    let onUnlock: () async -> Void
    let onBlocked: () -> Void
    @StateObject private var player = VoicePlayer()
    @State private var unlocking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                GlassAvatar(profile: entry.profile, diameter: 52, blurred: entry.profile.isLocked)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(entry.profile.displayName), \(max(entry.profile.age, 18))")
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(Theme.ink)
                    HStack(spacing: 4) {
                        Image(systemName: "location.fill")
                            .font(.caption2)
                        if let miles = entry.profile.distanceMiles {
                            Text("\(miles) mi away")
                        } else {
                            Text("距离未知")
                        }
                        if !entry.profile.city.isEmpty {
                            Text(entry.profile.city)
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.ink.opacity(0.65))
                }
                Spacer()
                SafetyMenu(userId: entry.profile.id, onChanged: onBlocked)
            }

            if entry.profile.isLocked {
                lockedGate
            } else {
                unlockedAnswer
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 28)
        .onDisappear { player.stop() }
    }

    private var lockedGate: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Listen for three seconds, then Slap to reveal.")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)
            VoiceBar(player: player, profile: entry.profile)
            Button("Slap to reveal • 1 Slap") { Task { await finishListen() } }
                .buttonStyle(.jellyPrimary)
                .disabled(!player.canSlap || unlocking)
            if unlocking {
                ProgressView()
                    .tint(Theme.peachDeep)
            }
        }
    }

    private var unlockedAnswer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(LocalizedStringKey(entry.prompt.question))
                .font(.caption.weight(.heavy))
                .tracking(0.6)
                .textCase(.uppercase)
                .foregroundStyle(Theme.peachDeep)

            Text(entry.prompt.answer)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 10) {
                countPill(icon: "heart.fill", count: entry.prompt.likeCount ?? 0, warm: true)
                countPill(icon: "bubble.left", count: entry.prompt.commentCount ?? 0, warm: false)
                Spacer()
                Button(action: onReply) {
                    HStack(spacing: 5) {
                        Image(systemName: "heart")
                        Text("Tap to reply")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink.opacity(0.75))
                }
                .buttonStyle(.plain)
                Button(action: onLike) {
                    HStack(spacing: 5) {
                        Image(systemName: "heart.fill")
                        Text("Like")
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
                .disabled(isLiking)
                .opacity(isLiking ? 0.5 : 1)
            }
        }
    }

    private func finishListen() async {
        guard player.canSlap, !unlocking, entry.profile.isLocked else { return }
        unlocking = true
        await onUnlock()
        unlocking = false
    }

    private func countPill(icon: String, count: Int, warm: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(warm ? Theme.accent : Theme.ink.opacity(0.7))
            Text(verbatim: "\(count)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
        .jellyPill(tone: .frosted)
    }
}
