import SwiftUI

/// Prompts feed, design-mockup layout: title + subtitle, topic filter
/// chips, then a stream of answer cards. Each card is a small blurred
/// avatar (original photo under a light Gaussian veil), name/age/
/// distance as text, the prompt question, the written answer, and
/// like/comment actions with real counts from the backend. No voice bar.
struct PromptsDiscoverView: View {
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
            profile.prompts
                .filter { selectedTopic == nil || $0.question == selectedTopic }
                .map { PromptEntry(profile: profile, prompt: $0) }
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
        .sheet(item: $pending) { entry in
            NavigationStack {
                Form {
                    Text(LocalizedStringKey(entry.prompt.question)).font(.headline)
                    Text(entry.prompt.answer)
                    TextField("Add a comment", text: $comment, axis: .vertical)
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
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Prompts")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: Theme.lagoon.opacity(0.35), radius: 2, y: 1)
            Text("Real answers. Real chemistry.")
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
        loading = true
        defer { loading = false }
        // See DiscoverView.load(): coarse location first, silently
        // degrading to the backend fallback distance on any failure.
        _ = await LocationManager.shared.reportLocationIfNeeded()
        do {
            profiles = try await APIClient.shared.discover(mode: "prompts")
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func like(_ entry: PromptEntry, comment: String?) async {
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
            // A like swipes the person, so all of their answer cards leave
            // the feed, same as liking from Discover.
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

/// One answer card: blurred avatar, name/age/distance, question,
/// answer, like/comment counts and actions. No voice bar.
private struct PromptAnswerCard: View {
    let entry: PromptsDiscoverView.PromptEntry
    let isLiking: Bool
    let onLike: () -> Void
    let onReply: () -> Void
    let onBlocked: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                blurredAvatar
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(entry.profile.displayName), \(max(entry.profile.age, 18))")
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(Theme.ink)
                    HStack(spacing: 4) {
                        Image(systemName: "location.fill")
                            .font(.caption2)
                        if let miles = entry.profile.distanceMiles {
                            Text("\(miles) mi away")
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
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 28)
    }

    /// Small round avatar: the original photo under a light Gaussian
    /// veil (frontend blur layer only — no blurred image files).
    /// Slightly scaled so the blur does not fade the circle's edge.
    private var blurredAvatar: some View {
        Group {
            if let photo = entry.profile.avatarUrl {
                RemotePhoto(url: photo)
                    .scaleEffect(1.18)
                    .blur(radius: 6)
            } else {
                Theme.peachGradient
                    .overlay {
                        Text(String(entry.profile.displayName.prefix(1)))
                            .font(.title3.weight(.heavy))
                            .foregroundStyle(.white)
                    }
            }
        }
        .frame(width: 52, height: 52)
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(.white.opacity(0.88), lineWidth: 1.5) }
        .shadow(color: Theme.tealDeep.opacity(0.14), radius: 3, y: 2)
        .accessibilityHidden(true)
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
