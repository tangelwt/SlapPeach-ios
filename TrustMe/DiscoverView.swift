import SwiftUI

struct DiscoverHubView: View {
    @State private var mode = "Swipe"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if mode == "Swipe" {
                    DiscoverView(onPrompts: { mode = "Prompts" })
                } else {
                    VStack(spacing: 0) {
                        HStack {
                            SlapPeachWordmark(compact: true, tagline: "flirt a little.")
                            Spacer()
                            Button("Swipe") { mode = "Swipe" }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .jellyPill()
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 8)
                        PromptsDiscoverView()
                    }
                }
            }
            .background(ScreenBackground())
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct DiscoverView: View {
    var onPrompts: (() -> Void)? = nil
    @State private var profiles: [Profile] = []
    @State private var drag = CGSize.zero
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true
    @StateObject private var player = VoicePlayer()

    var body: some View {
        ZStack {
            ScreenBackground()
            VStack(spacing: 10) {
                HStack {
                    SlapPeachWordmark(compact: true, tagline: "flirt a little.")
                    Spacer()
                    if let onPrompts {
                        Button("Prompts", action: onPrompts)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .jellyPill()
                    }
                }
                .padding(.horizontal, 18)
                if loading {
                    ProgressView("Finding people")
                        .tint(.white)
                } else if let profile = profiles.first, profile.age < 18 {
                    Text("This profile is hidden.")
                        .foregroundStyle(.white)
                        .onAppear { profiles.removeAll { $0.id == profile.id } }
                } else if let profile = profiles.first, profile.isLocked {
                    lockedDiscoverCard(profile)
                } else if let profile = profiles.first {
                    unlockedDiscoverCard(profile)
                } else {
                    VStack(spacing: 8) {
                        Text("You're all caught up")
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                        Text("Check Prompts or Likes, or widen your preferences.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.ink.opacity(0.7))
                    }
                    .padding(22)
                    .jellyGlass(cornerRadius: 24)
                    .padding(.horizontal, 18)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.white).font(.footnote)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 8)
            .padding(.bottom, 128)

            if let matched {
                Color.black.opacity(0.28).ignoresSafeArea()
                MatchBanner(profile: matched) { self.matched = nil }
            }
        }
        .toolbar {
            if let profile = profiles.first {
                ToolbarItem(placement: .topBarTrailing) {
                    SafetyMenu(userId: profile.id) {
                        profiles.removeAll { $0.id == profile.id }
                    }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func lockedDiscoverCard(_ profile: Profile) -> some View {
        VoiceIntroCard(profile: profile) {
            Task { await unlock(profile) }
        }
        .padding(.horizontal, 18)
    }

    private func unlockedDiscoverCard(_ profile: Profile) -> some View {
        VStack(spacing: 10) {
            ProfileHeroCard(profile: profile, height: 356)
                .overlay(alignment: .topTrailing) {
                    SafetyMenu(userId: profile.id) {
                        profiles.removeAll { $0.id == profile.id }
                    }
                    .padding(16)
                }
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width / 18)))
                .gesture(
                    DragGesture()
                        .onChanged { drag = $0.translation }
                        .onEnded { value in
                            if value.translation.width > 120 {
                                Task { await like(profile) }
                            } else if value.translation.width < -120 {
                                Task { await pass(profile) }
                            } else {
                                withAnimation(.spring) { drag = .zero }
                            }
                        }
                )
                .overlay(alignment: .topLeading) {
                    if drag.width < -40 {
                        stamp("PASS", color: .white)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if drag.width > 40 {
                        stamp("KISS", color: Theme.accentWarm)
                    }
                }
                .padding(.horizontal, 18)

            Button {
                player.toggle(urlString: profile.voiceUrl)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Theme.peachGradient))
                    VoiceWaveform(isPlaying: player.isPlaying)
                    Text("0:\(String(format: "%02d", Int(profile.voiceSeconds ?? 15)))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .jellyGlass(cornerRadius: 24)
            .disabled(profile.voiceUrl == nil)
            .padding(.horizontal, 18)

            HStack(spacing: 10) {
                JellyOrb(icon: "moon.stars.fill", fill: true, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tonight nearby")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Free this evening • 1–2h")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.86))
                }
                Spacer()
                Text("3 people")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
            }
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.peachGradient)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.45), lineWidth: 1.2)
            }
            .padding(.horizontal, 18)

            if !profile.bio.isEmpty {
                Text(profile.bio)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
            }

            HStack(spacing: 14) {
                Button {
                    Task { await pass(profile) }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "xmark")
                            .font(.title2.bold())
                        Text("Pass")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(width: 86, height: 64)
                    .jellyGlass(cornerRadius: 22)
                }
                .buttonStyle(.plain)

                Button {
                    Task { await like(profile) }
                } label: {
                    VStack(spacing: 4) {
                        JellyOrb(icon: "bolt.fill", fill: false, size: 52)
                        Text("Slap")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
                .buttonStyle(.plain)

                Button {
                    Task { await like(profile) }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill")
                        Text("Kiss")
                    }
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 64)
                    .background(Capsule().fill(Theme.peachGradient))
                    .overlay {
                        Capsule()
                            .fill(LinearGradient(colors: [Theme.peachHighlight.opacity(0.7), .clear], startPoint: .top, endPoint: .center))
                            .padding(2)
                    }
                    .overlay { Capsule().stroke(Color.white.opacity(0.55), lineWidth: 1.3) }
                    .shadow(color: Theme.peachDeep.opacity(0.4), radius: 10, y: 6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
        }
    }

    private func actionOrb(title: LocalizedStringKey, icon: String, fill: Bool, size: CGFloat = 68, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                JellyOrb(icon: icon, fill: fill, size: size)
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .shadow(color: Theme.tealDeep.opacity(0.35), radius: 2, y: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func stamp(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.title.bold())
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(color)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color, lineWidth: 3))
            .padding(24)
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            profiles = try await APIClient.shared.discover(mode: "swipe").filter { $0.age >= 18 }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func unlock(_ profile: Profile) async {
        do {
            let unlocked = try await APIClient.shared.unlock(userId: profile.id)
            if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
                profiles[index] = unlocked
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func like(_ profile: Profile) async {
        Haptics.peachSlap()
        do {
            let result = try await APIClient.shared.like(userId: profile.id, targetType: "photo")
            withAnimation(.spring) {
                drag = .zero
                profiles.removeAll { $0.id == profile.id }
            }
            if result.matched {
                Haptics.matchSucceeded()
                matched = result.match?.profile ?? profile
            }
        } catch {
            errorMessage = error.localizedDescription
            drag = .zero
        }
    }

    private func pass(_ profile: Profile) async {
        do {
            try await APIClient.shared.pass(userId: profile.id)
            Haptics.swipeAway()
            withAnimation(.spring) {
                drag = .zero
                profiles.removeAll { $0.id == profile.id }
            }
        } catch {
            errorMessage = error.localizedDescription
            drag = .zero
        }
    }
}
