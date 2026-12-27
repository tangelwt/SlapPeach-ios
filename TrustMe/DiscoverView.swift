import SwiftUI

struct DiscoverHubView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var showPrompts = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                HStack(spacing: 9) {
                    SlapPeachWordmark(compact: true, tagline: "flirt a little.", style: .discover)
                    Spacer(minLength: 0)
                    Button {
                        showPrompts.toggle()
                    } label: {
                        Label(LocalizedStringKey(showPrompts ? "Swipe" : "Prompts"),
                              systemImage: showPrompts ? "rectangle.stack" : "quote.bubble.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .jellyPill(tone: .frosted)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("discover.mode")
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 18)
                .padding(.top, 4)
                Group {
                    if showPrompts {
                        PromptsDiscoverView()
                    } else {
                        DiscoverView()
                    }
                }
                .id(session.me?.preferences)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(ScreenBackground(page: .discover))
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct DiscoveryLoadError: View {
    let message: String
    let retry: () async -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(LocalizedStringKey(message)).foregroundStyle(Theme.ink)
            Button("Try again") { Task { await retry() } }.buttonStyle(.jellyPrimary)
        }
        .padding(22)
        .jellyGlass(cornerRadius: 24)
        .padding(.horizontal, 18)
    }
}

private struct PeachCharm: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            PeachMark(size: 54).rotationEffect(.degrees(13))
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 29, weight: .medium))
                .foregroundStyle(.white)
                .shadow(color: Theme.peachDeep.opacity(0.32), radius: 2, y: 2)
                .rotationEffect(.degrees(36))
                .offset(x: -7, y: 13)
            ForEach(0..<3, id: \.self) { index in
                Capsule().fill(.white)
                    .frame(width: 2, height: index == 1 ? 14 : 8)
                    .rotationEffect(.degrees(Double(62 - index * 17)))
                    .offset(x: -34 + CGFloat(index * 7), y: 22 + CGFloat(index * 5))
            }
            Image(systemName: "sparkle").font(.footnote).foregroundStyle(.white).offset(x: -26, y: -18)
            Circle().fill(Theme.peachSoft).frame(width: 4, height: 4).offset(x: 20, y: 29)
        }
        .frame(width: 60, height: 64)
        .shadow(color: Theme.peachDeep.opacity(0.16), radius: 5, y: 3)
        .phaseAnimator(reduceMotion ? [false] : [false, true]) { content, raised in
            content
                .rotationEffect(.degrees(raised ? 5 : -4), anchor: .top)
                .offset(y: raised ? -2 : 1)
        } animation: { _ in .easeInOut(duration: 1.65) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
            ScrollView {
                discoveryContent
                    .padding(.vertical, 10)
            }
            .scrollIndicators(.hidden)

            if let matched {
                Color.black.opacity(0.28).ignoresSafeArea()
                MatchBanner(profile: matched) { self.matched = nil }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .onDisappear { player.stop() }
    }

    private var discoveryContent: some View {
        VStack(spacing: 10) {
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
            } else if let errorMessage {
                DiscoveryLoadError(message: errorMessage, retry: load)
            } else {
                VStack(spacing: 10) {
                    Text("No one nearby right now")
                        .font(.headline)
                        .foregroundStyle(Theme.ink)
                    Text("Your age or distance preferences may be filtering everyone out. Widen them to see more people.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink.opacity(0.7))
                        .multilineTextAlignment(.center)
                    Button("Widen preferences") {
                        Task { await widenPreferences() }
                    }
                    .buttonStyle(.jellyPrimary)
                    Button("Try again") { Task { await load() } }
                        .buttonStyle(.jelly)
                }
                .padding(22)
                .jellyGlass(cornerRadius: 24)
                .padding(.horizontal, 18)
            }
            if let errorMessage, !profiles.isEmpty {
                Text(errorMessage).foregroundStyle(.white).font(.footnote)
            }
        }
    }

    private func photoAccessories(for profile: Profile) -> some View {
        HStack(alignment: .top, spacing: 2) {
            SafetyMenu(userId: profile.id) {
                profiles.removeAll { $0.id == profile.id }
            }
            .padding(.top, 18)
            PeachCharm().offset(x: 11, y: -8)
        }
    }

    private func lockedDiscoverCard(_ profile: Profile) -> some View {
        VoiceFirstSquareCard(profile: profile) {
            Task { await unlock(profile) }
        }
        .id(profile.id)
        .overlay(alignment: .topTrailing) { photoAccessories(for: profile) }
        .padding(.horizontal, 18)
    }

    private func unlockedDiscoverCard(_ profile: Profile) -> some View {
        VStack(spacing: 10) {
            ProfileHeroCard(profile: profile, square: true)
                .id(profile.id)
                .overlay(alignment: .topTrailing) { photoAccessories(for: profile) }
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width / 18)))
                .simultaneousGesture(
                    DragGesture(minimumDistance: 18)
                        .onChanged { value in
                            let translation = value.translation
                            if abs(translation.width) > abs(translation.height) {
                                drag = CGSize(width: translation.width, height: 0)
                            }
                        }
                        .onEnded { value in
                            let translation = value.translation
                            if translation.width > 120, translation.width > abs(translation.height) {
                                Task { await like(profile) }
                            } else if translation.width < -120, -translation.width > abs(translation.height) {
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

            VoiceBar(player: player, profile: profile)
                .padding(.horizontal, 18)
                .padding(.top, -15)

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
            .shadow(color: Theme.peachDeep.opacity(0.32), radius: 1, y: 1)
            .jellyGel(in: RoundedRectangle(cornerRadius: 20))
            .padding(.horizontal, 18)

            if !profile.bio.isEmpty {
                Text(profile.bio)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
                    .contentShape(Rectangle())
                }
                .buttonStyle(GelPressStyle())

                Button {
                    Task { await like(profile) }
                } label: {
                    VStack(spacing: 4) {
                        JellyOrb(icon: "bolt.fill", fill: false, size: 52)
                        Text("Slap")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Theme.ink)
                    }
                }
                .buttonStyle(GelPressStyle())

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
                    .frame(height: 60)
                    .shadow(color: Theme.peachDeep.opacity(0.32), radius: 1, y: 1)
                    .jellyGel(in: Capsule(), rim: 2.5)
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "sparkle")
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                            .offset(x: -8, y: -5)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(GelPressStyle())
            }
            .padding(.horizontal, 18)
        }
    }

    private func stamp(_ text: LocalizedStringKey, color: Color) -> some View {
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
        errorMessage = nil
        defer { loading = false }
        // Report the coarse location first (once per session) so the
        // distances below already reflect it; any failure silently
        // keeps the backend fallback distance.
        _ = await LocationManager.shared.reportLocationIfNeeded()
        do {
            profiles = try await APIClient.shared.discover(mode: "swipe").filter { $0.age >= 18 }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func widenPreferences() async {
        do {
            _ = try await APIClient.shared.updatePreferences(
                Preferences(minAge: 18, maxAge: 99, maxDistanceMiles: 100,
                            interestedIn: ["woman", "man", "nonbinary"])
            )
            await load()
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
