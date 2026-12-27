import SwiftUI

struct DiscoverHubView: View {
    @Binding var tonightPeople: [Profile]
    let showTonight: () -> Void
    @EnvironmentObject private var session: SessionStore
    @State private var showPrompts = false

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.pageSectionSpacing) {
                HStack(spacing: 9) {
                    SlapPeachWordmark(tagline: "flirt a little.", style: .discover)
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
                .frame(height: Theme.pageHeaderHeight)
                .padding(.horizontal, 18)
                .padding(.top, Theme.pageTopPadding)
                Group {
                    if showPrompts {
                        PromptsDiscoverView()
                    } else {
                        DiscoverView(tonightPeople: $tonightPeople, showTonight: showTonight)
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

private struct CharmAnchor: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

private struct PeachCharm: View {
    // The longest track ends at 600 ms. Leave a frame for the initial render.
    static let duration: Duration = .milliseconds(640)
    let trigger: Int
    let play: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Motion {
        var lift: CGFloat = 0
        var squash: CGFloat = 0
        var tilt: Double = 0
        var flash: CGFloat = 0
    }

    var body: some View {
        Button(action: play) {
            KeyframeAnimator(initialValue: Motion(), trigger: trigger) { motion in
                sticker(reduceMotion ? Motion(flash: motion.flash) : motion)
                    .sensoryFeedback(.impact(weight: .medium), trigger: motion.squash > 0.72) { _, hit in hit }
            } keyframes: { _ in
                KeyframeTrack(\.lift) {
                    CubicKeyframe(1, duration: 0.12)
                    LinearKeyframe(-0.35, duration: 0.07)
                    CubicKeyframe(0.26, duration: 0.10)
                    CubicKeyframe(0, duration: 0.19)
                }
                KeyframeTrack(\.squash) {
                    LinearKeyframe(0, duration: 0.17)
                    LinearKeyframe(1, duration: 0.045)
                    CubicKeyframe(-0.50, duration: 0.09)
                    CubicKeyframe(0.22, duration: 0.09)
                    CubicKeyframe(0, duration: 0.17)
                }
                KeyframeTrack(\.tilt) {
                    LinearKeyframe(0, duration: 0.17)
                    CubicKeyframe(10, duration: 0.07)
                    CubicKeyframe(-8, duration: 0.08)
                    CubicKeyframe(5, duration: 0.08)
                    CubicKeyframe(-2, duration: 0.07)
                    CubicKeyframe(0, duration: 0.13)
                }
                KeyframeTrack(\.flash) {
                    LinearKeyframe(0, duration: 0.17)
                    LinearKeyframe(1, duration: 0.05)
                    CubicKeyframe(0, duration: 0.24)
                }
            }
            .frame(width: 78, height: 88)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Tap the peach")
        .accessibilityHint("Plays an animation without sending a like.")
        .accessibilityIdentifier("discover.peachCharm")
    }

    private func sticker(_ motion: Motion) -> some View {
        ZStack {
            Image("CharmPeach")
                .resizable()
                .interpolation(.high)
                .frame(width: 64, height: 70)
                .scaleEffect(x: 1 + 0.14 * motion.squash, y: 1 - 0.17 * motion.squash)
                .rotationEffect(.degrees(motion.tilt), anchor: .top)
                .offset(x: 6 + motion.squash * 3, y: -8 - motion.squash * 3)
                .shadow(color: Theme.lagoon.opacity(0.22), radius: 4, y: 4)
            Image("CharmHand")
                .resizable()
                .interpolation(.high)
                .frame(width: 39, height: 38)
                .shadow(color: Theme.peachDeep.opacity(0.30), radius: 2 + 3 * motion.lift, y: 2)
                .scaleEffect(1 + motion.lift * 0.15)
                .rotationEffect(.degrees(Double(-16 * motion.lift)), anchor: .bottomLeading)
                .offset(x: 1 - 11 * motion.lift, y: 10 + 9 * motion.lift)
            accents
                .scaleEffect(reduceMotion ? 1 : 1 + 0.12 * motion.flash)
                .brightness(0.28 * motion.flash)
        }
    }

    private var accents: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                Capsule().fill(.white)
                    .frame(width: 2.1, height: index == 1 ? 19 : 13)
                    .rotationEffect(.degrees(Double(59 - index * 17)))
                    .offset(x: -31 + CGFloat(index * 6), y: 21 + CGFloat(index * 7))
            }
            Image(systemName: "sparkle").font(.caption).foregroundStyle(.white).offset(x: -21, y: -31)
            Image(systemName: "sparkle").font(.footnote).foregroundStyle(Theme.tealLight).offset(x: -30, y: 5)
            Circle().fill(Theme.peachSoft).frame(width: 5, height: 5).offset(x: 22, y: 32)
            Circle().fill(.white).frame(width: 4, height: 4).offset(x: 14, y: 39)
            Circle().fill(Theme.tealLight).frame(width: 4, height: 4).offset(x: -10, y: 41)
        }
    }
}

/// A light, flat ribbon between the voice player and the reactions.
private struct TonightNearbyBanner: View {
    let people: [Profile]
    private let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "moon.stars.fill")
                .font(.title3.bold())
                .frame(width: 36, height: 36)
                .background(.white.opacity(0.27), in: RoundedRectangle(cornerRadius: 14))
                .overlay { GlassRim(shape: RoundedRectangle(cornerRadius: 14), width: 2) }
            Rectangle().fill(.white.opacity(0.58)).frame(width: 1, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text("Tonight nearby").font(.subheadline.bold())
                Text("Free this evening • 1–2h").font(.caption)
            }
            .lineLimit(2)
            .minimumScaleFactor(0.82)
            .layoutPriority(1)
            Spacer(minLength: 0)
            if !people.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 7) {
                        count
                        avatars
                    }
                    count
                }
            } else {
                Image(systemName: "chevron.right").font(.caption.bold())
            }
        }
        .foregroundStyle(.white)
        .shadow(color: Theme.peachDeep.opacity(0.36), radius: 1, y: 1)
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .frame(minHeight: 54)
        .background {
            shape.fill(LinearGradient(
                colors: [Color(hex: 0xFFB183), Color(hex: 0xFF946C), Color(hex: 0xFF8990)],
                startPoint: .topLeading, endPoint: .bottomTrailing))
            shape.fill(EllipticalGradient(colors: [Theme.apricot.opacity(0.90), .clear],
                                          center: .bottomTrailing, endRadiusFraction: 0.38))
            shape.strokeBorder(.white.opacity(0.65), lineWidth: 1)
        }
        .contentShape(shape)
    }

    private var count: some View {
        HStack(spacing: 4) {
            if people.count == 1 {
                Text("1 person")
            } else {
                Text("\(people.count) people")
            }
            Image(systemName: "chevron.right").font(.caption2.bold())
        }
        .font(.caption.bold())
        .fixedSize()
    }

    private var avatars: some View {
        HStack(spacing: -7) {
            ForEach(people.prefix(3)) { person in
                Group {
                    if let url = person.avatarUrl {
                        RemotePhoto(url: url)
                            .blur(radius: person.isLocked && !Theme.debugNoBlur ? 4 : 0)
                    } else {
                        Theme.peachGradient.overlay { Text(String(person.displayName.prefix(1))).font(.caption.bold()) }
                    }
                }
                .frame(width: 26, height: 26)
                .clipShape(Circle())
                .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
            }
        }
        .accessibilityHidden(true)
    }
}

struct DiscoveryActions: View {
    let pass: () -> Void
    let like: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: pass) {
                VStack(spacing: 2) {
                    Image(systemName: "xmark").font(.title2.bold())
                    Text(verbatim: "Pass").font(.caption.bold())
                }
                .foregroundStyle(Theme.tealDeep)
                .frame(width: 78, height: 58)
                .background { ReactionGel(kiss: false) }
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("discover.pass")
            Spacer(minLength: 0)
            Button(action: like) {
                VStack(spacing: 2) {
                    Image(systemName: "bolt.fill")
                        .font(.title2.bold())
                        .foregroundStyle(LinearGradient(colors: [Theme.tealLight, Theme.teal],
                                                        startPoint: .top, endPoint: .bottom))
                        .frame(width: 42, height: 42)
                        .background { JellyGlassSurface(shape: Circle(), rim: 2.4) }
                        .overlay(alignment: .topTrailing) {
                            Circle().fill(Theme.peachGradient)
                                .frame(width: 11, height: 11)
                                .overlay { Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1) }
                        }
                    Text("Slap").font(.caption.weight(.medium)).foregroundStyle(Theme.ink)
                }
                .frame(minWidth: 44)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("discover.slap")
            Button(action: like) {
                HStack(spacing: 8) {
                    ZStack {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(LinearGradient(colors: [.white, Theme.glassMilk, Theme.peachSoft],
                                                            startPoint: .topLeading, endPoint: .bottomTrailing))
                        Image(systemName: "heart.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.peachGradient)
                    }
                    Text(verbatim: "Kiss").font(.title3.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.8)
                }
                .foregroundStyle(.white)
                .shadow(color: Theme.peachDeep.opacity(0.36), radius: 2, y: 2)
                .frame(minWidth: 108, maxWidth: 144, minHeight: 58)
                .background { ReactionGel(kiss: true) }
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "sparkle").font(.title3.bold())
                        .foregroundStyle(.white)
                        .offset(x: -8, y: -5)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .contentShape(Capsule())
            }
            .accessibilityIdentifier("discover.kiss")
        }
        .buttonStyle(GelPressStyle())
    }
}

/// Raised edges and two narrow glints are reserved for Pass and Kiss.
private struct ReactionGel: View {
    let kiss: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: kiss ? 30 : 25, style: .circular)
        let shadow = kiss ? Theme.peachDeep : Theme.tealDeep
        ZStack {
            if kiss {
                shape.fill(LinearGradient(
                    colors: [Color(hex: 0xFFC276), Color(hex: 0xFF894D), Color(hex: 0xFF6443)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
            } else {
                shape.fill(LinearGradient(
                    colors: [.white, Color(hex: 0xF8FCFB), Color(hex: 0xDBF1EE)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            shape.fill(EllipticalGradient(colors: [.white.opacity(0.60), .clear],
                                          center: UnitPoint(x: 0.26, y: -0.14), endRadiusFraction: 0.60))
            shape.fill(LinearGradient(stops: [
                .init(color: .clear, location: 0.58),
                .init(color: shadow.opacity(0.10), location: 0.83),
                .init(color: (kiss ? Theme.apricot : Color.white).opacity(0.75), location: 1)
            ], startPoint: .top, endPoint: .bottom))
            GlassRim(shape: shape, width: 4.4, warm: kiss)
        }
        .shadow(color: shadow.opacity(0.22), radius: 5, y: 4)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct DiscoverView: View {
    @Binding var tonightPeople: [Profile]
    let showTonight: () -> Void
    @State private var profiles: [Profile] = []
    @State private var drag = CGSize.zero
    @State private var charmTrigger = 0
    @State private var showingSlap = false
    @State private var sendingReaction = false
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true
    @StateObject private var player = VoicePlayer()

    var body: some View {
        ZStack {
            ScrollView {
                discoveryContent
                    .disabled(sendingReaction)
                    .padding(.vertical, 10)
            }
            .scrollIndicators(.hidden)
            .overlayPreferenceValue(CharmAnchor.self) { anchor in
                if let anchor {
                    GeometryReader { geometry in
                        let origin = geometry[anchor]
                        // Keep a single animator alive across the locked → unlocked transition.
                        // If the photo has scrolled offscreen, show the tap just below the header.
                        PeachCharm(trigger: charmTrigger, play: playCharm)
                            .position(x: origin.midX, y: showingSlap ? max(50, origin.midY) : origin.midY)
                            .allowsHitTesting(!sendingReaction)
                    }
                    .clipped()
                }
            }
            .task(id: charmTrigger) {
                guard charmTrigger > 0 else { return }
                try? await Task.sleep(for: PeachCharm.duration)
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.16)) { showingSlap = false }
            }

            if let matched {
                Color.black.opacity(0.28).ignoresSafeArea()
                MatchBanner(profile: matched) { self.matched = nil }
            }
        }
        .task { await load() }
        .refreshable { if !sendingReaction { await load() } }
        .onChange(of: profiles.first?.id) { player.stop() }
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
                tonightPeople.removeAll { $0.id == profile.id }
                profiles.removeAll { $0.id == profile.id }
            }
            .padding(.top, 18)
            Color.clear
                .frame(width: 78, height: 88)
                .anchorPreference(key: CharmAnchor.self, value: .bounds) { $0 }
                .offset(x: 15, y: -6)
                .allowsHitTesting(false)
        }
    }

    private func lockedDiscoverCard(_ profile: Profile) -> some View {
        VoiceFirstSquareCard(profile: profile, onLikeAttempt: playCharm, onPass: {
            react(.pass, to: profile)
        }, onUnlock: {
            await unlock(profile)
        }) {
            nearbyBanner
        }
        .id(profile.id)
        .overlay(alignment: .topTrailing) { photoAccessories(for: profile) }
        .padding(.horizontal, 18)
    }

    private var nearbyBanner: some View {
        Button(action: showTonight) {
            TonightNearbyBanner(people: tonightPeople)
        }
        .buttonStyle(GelPressStyle())
    }

    private func unlockedDiscoverCard(_ profile: Profile) -> some View {
        VStack(spacing: 8) {
            ProfileHeroCard(profile: profile)
                .id(profile.id)
                .overlay(alignment: .topTrailing) { photoAccessories(for: profile) }
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width / 18)))
                .simultaneousGesture(
                    DragGesture(minimumDistance: 18)
                        .onChanged { value in
                            guard !sendingReaction else { return }
                            let translation = value.translation
                            if abs(translation.width) > abs(translation.height) {
                                drag = CGSize(width: translation.width, height: 0)
                            }
                        }
                        .onEnded { value in
                            guard !sendingReaction else { return }
                            let translation = value.translation
                            if translation.width > 120, translation.width > abs(translation.height) {
                                react(.like, to: profile, swipe: true)
                            } else if translation.width < -120, -translation.width > abs(translation.height) {
                                react(.pass, to: profile, swipe: true)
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
                .padding(.top, -VoiceBar.overlap - 8)

            nearbyBanner
                .padding(.horizontal, 18)

            if !profile.bio.isEmpty {
                Text(profile.bio)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22)
            }

            DiscoveryActions(pass: { react(.pass, to: profile) },
                             like: { react(.like, to: profile) })
                .padding(.horizontal, 18)
                .padding(.top, 2)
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

    private func playCharm() {
        showingSlap = true
        charmTrigger &+= 1
    }

    private enum Reaction { case pass, like }

    private func react(_ reaction: Reaction, to profile: Profile, swipe: Bool = false) {
        guard !sendingReaction, profiles.first?.id == profile.id else { return }
        guard reaction == .pass || !profile.isLocked else { return }
        sendingReaction = true
        errorMessage = nil
        player.stop()
        if !swipe { playCharm() }
        if swipe && reaction == .like { Haptics.peachSlap() }

        // Start the request on tap, but keep the current card until the hand
        // and peach have settled. A slow response doesn't incur another delay.
        let clock = ContinuousClock()
        let finish = clock.now.advanced(by: swipe ? .zero : PeachCharm.duration)
        Task {
            defer { sendingReaction = false }
            do {
                var newMatch: Profile?
                switch reaction {
                case .like:
                    let result = try await APIClient.shared.like(userId: profile.id, targetType: "photo")
                    if result.matched { newMatch = result.match?.profile ?? profile }
                case .pass:
                    try await APIClient.shared.pass(userId: profile.id)
                    if swipe { Haptics.swipeAway() }
                }
                try await clock.sleep(until: finish)
                guard profiles.first?.id == profile.id else { return }
                withAnimation(.spring) {
                    drag = .zero
                    profiles.removeAll { $0.id == profile.id }
                }
                if let newMatch {
                    Haptics.matchSucceeded()
                    matched = newMatch
                }
            } catch {
                errorMessage = error.localizedDescription
                drag = .zero
            }
        }
    }
}
