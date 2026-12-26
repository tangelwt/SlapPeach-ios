import SwiftUI

struct DiscoverHubView: View {
    @State private var mode = "Swipe"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    ForEach(["Swipe", "Prompts"], id: \.self) { item in
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { mode = item }
                        } label: {
                            Text(LocalizedStringKey(item))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(mode == item ? .white : Theme.ink.opacity(0.75))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background {
                                    if mode == item {
                                        Capsule().fill(Theme.peachGradient)
                                            .shadow(color: Theme.accent.opacity(0.4), radius: 7, y: 3)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(5)
                .jellyPill()
                .padding(.horizontal, 18)
                .padding(.top, 8)
                if mode == "Swipe" {
                    DiscoverView()
                } else {
                    PromptsDiscoverView()
                }
            }
            .background(ScreenBackground())
            .navigationTitle("Discover")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct DiscoverView: View {
    @State private var profiles: [Profile] = []
    @State private var drag = CGSize.zero
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true

    var body: some View {
        ZStack {
            ScreenBackground()
            VStack(spacing: 18) {
                    if loading {
                        ProgressView("Finding people")
                    } else if let profile = profiles.first, profile.isLocked {
                        VoiceIntroCard(profile: profile) {
                            Task { await unlock(profile) }
                        }
                        .padding(.horizontal, 18)
                    } else if let profile = profiles.first {
                        ProfileHeroCard(profile: profile)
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
                                    stamp("PASS", color: .gray)
                                }
                            }
                            .overlay(alignment: .topTrailing) {
                                if drag.width > 40 {
                                    stamp("LIKE", color: Theme.accent)
                                }
                            }
                            .padding(.horizontal, 18)

                        if !profile.isLocked {
                            GlassEffectContainer(spacing: 28) {
                                HStack(spacing: 28) {
                                    Button {
                                        Task { await pass(profile) }
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.title.bold())
                                            .frame(width: 68, height: 68)
                                    }
                                    .buttonStyle(.jelly)
                                    .accessibilityLabel("Pass")

                                    Button {
                                        Task { await like(profile) }
                                    } label: {
                                        Image(systemName: "heart.fill")
                                            .font(.title.bold())
                                            .frame(width: 76, height: 76)
                                    }
                                    .buttonStyle(.jellyPrimary)
                                    .accessibilityLabel("Like")
                                }
                            }
                        }
                    } else {
                        ContentUnavailableView(
                            "You're all caught up",
                            systemImage: "sparkles",
                            description: Text("Check Prompts or Likes, or widen your preferences.")
                        )
                    }
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red).font(.footnote)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 8)

                if let matched {
                    Color.black.opacity(0.28).ignoresSafeArea()
                    MatchBanner(profile: matched) { self.matched = nil }
                }
            }
            .navigationTitle("Discover")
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
            profiles = try await APIClient.shared.discover(mode: "swipe")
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
