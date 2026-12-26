import SwiftUI

struct DiscoverHubView: View {
    @State private var mode = "Swipe"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    SlapPeachWordmark(compact: true)
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                Picker("Discover mode", selection: $mode) {
                    Text("Swipe").tag("Swipe")
                    Text("Prompts").tag("Prompts")
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 18)
                .padding(.top, 8)
                if mode == "Swipe" {
                    DiscoverView()
                } else {
                    PromptsDiscoverView()
                }
            }
            .background(ScreenBackground())
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct DiscoverView: View {
    @State private var profiles: [Profile] = []
    @State private var drag = CGSize.zero
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true
    @StateObject private var player = VoicePlayer()

    var body: some View {
        ZStack {
            ScreenBackground()
            VStack(spacing: 16) {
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
            .padding(.bottom, 108)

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
        VStack(spacing: 16) {
            ProfileHeroCard(profile: profile, height: 424)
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
                        stamp("SLAP", color: Theme.accentWarm)
                    }
                }
                .padding(.horizontal, 18)

            Button {
                player.toggle(urlString: profile.voiceUrl)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .foregroundStyle(.white)
                    VoiceWaveform(isPlaying: player.isPlaying, tint: .white)
                    Text("\(Int(profile.voiceSeconds ?? 15))s")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .jellyPill()
            .disabled(profile.voiceUrl == nil)

            HStack(spacing: 22) {
                actionOrb(title: "Pass", icon: "xmark", fill: false) {
                    Task { await pass(profile) }
                }
                actionOrb(title: "Slap", icon: "hand.raised.fill", fill: true) {
                    Task { await like(profile) }
                }
                actionOrb(title: "Kiss", icon: "heart.fill", fill: true) {
                    Task { await like(profile) }
                }
            }
        }
    }

    private func actionOrb(title: LocalizedStringKey, icon: String, fill: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                    Image(systemName: icon)
                    .font(.title2.bold())
                    .foregroundStyle(fill ? .white : Theme.ink)
                    .frame(width: 60, height: 60)
                    .background {
                        Circle().fill(fill ? AnyShapeStyle(Theme.peachGradient) : AnyShapeStyle(Theme.jellyGlassFill))
                    }
                    .overlay {
                        Circle()
                            .fill(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center))
                            .padding(3)
                    }
                    .overlay {
                        Circle().stroke(Color.white.opacity(0.8), lineWidth: 1.6)
                    }
                    .shadow(color: (fill ? Theme.accent : Theme.tealDeep).opacity(0.35), radius: 10, y: 5)
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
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
