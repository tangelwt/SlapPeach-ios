import SwiftUI

struct DiscoverHubView: View {
    @Binding var tonightPeople: [Profile]?
    let showTonight: () -> Void
    var onOpenMatches: () -> Void = {}
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.pageSectionSpacing) {
                SlapPeachWordmark(tagline: "flirt a little.", style: .discover)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: Theme.pageHeaderHeight)
                    .padding(.horizontal, 18)
                    .padding(.top, Theme.pageTopPadding)
                DiscoverView(tonightPeople: $tonightPeople, showTonight: showTonight, onOpenMatches: onOpenMatches)
                    .id(session.me.map(AppSnapshots.Scope.init(profile:)))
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
    let snapshot: [Profile]?
    let quota: PeachQuota?
    private var people: [Profile] { snapshot ?? [] }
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
                Text("Pulse nearby").font(.subheadline.bold())
                if let label = quota?.passLabel {
                    Text(label).font(.caption.bold())
                } else if let quota {
                    Text("Slaps left today: \(quota.remaining)").font(.caption.bold())
                } else {
                    Text("Peach Hour • 8–9 PM").font(.caption)
                }
            }
            .lineLimit(2)
            .minimumScaleFactor(0.82)
            .layoutPriority(1)
            Spacer(minLength: 0)
            if snapshot == nil {
                Image(systemName: "chevron.right").font(.caption.bold())
            } else if !people.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 7) {
                        count
                        avatars
                    }
                    count
                }
            } else {
                count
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
    let revealing: Bool
    let pass: () -> Void
    let like: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: pass) {
                VStack(spacing: 2) {
                    Image(systemName: "hand.raised.fill").font(.title2.bold())
                    Text(verbatim: "Pass").font(.caption.bold())
                }
                .foregroundStyle(Theme.tealDeep)
                .frame(width: 92, height: 58)
                .background { ReactionGel(kiss: false) }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(verbatim: "Pass"))
            .accessibilityIdentifier("discover.pass")
            Spacer(minLength: 0)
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
                    Text(verbatim: revealing ? "Slap" : "Kiss").font(.title3.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.8)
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
            .accessibilityLabel(Text(verbatim: revealing ? "Slap" : "Kiss"))
            .accessibilityIdentifier("discover.kiss")
        }
        .buttonStyle(GelPressStyle())
    }
}

/// Raised edges and two narrow glints are reserved for Pass and Slap.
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
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var release: MobileRelease
    @Environment(\.dismiss) private var dismiss
    @Binding var tonightPeople: [Profile]?
    let showTonight: () -> Void
    var onOpenMatches: () -> Void = {}
    var introduction: Profile? = nil
    @State private var profiles: [Profile] = []
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.tabIsActive) private var tabIsActive
    @Environment(\.locationPending) private var locationPending
    @State private var hasLoaded = false
    @State private var loadRevision = 0
    @State private var refreshAfterReaction = false
    @State private var awaitingFullDeck = false
    @State private var quota: PeachQuota?
    @State private var restoredCache = false
    @State private var notice: String?
    @State private var charmTrigger = 0
    @State private var showingSlap = false
    @State private var sendingReaction = false
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var kissSentName: String?
    @State private var loading = false
    @State private var showSlowLoading = false

    private var isFindingPeople: Bool {
        introduction == nil && profiles.isEmpty && errorMessage == nil
            && (loading || !hasLoaded || locationPending || awaitingFullDeck)
    }

    private var photoURLsToWarm: [String] {
        guard introduction == nil, scenePhase == .active, tabIsActive else { return [] }
        return profiles.prefix(2).compactMap(\.avatarUrl)
    }

    var body: some View {
        ZStack {
            GeometryReader { geo in
                // Keep Pass / Slap / Kiss above the floating dock. The home
                // indicator inset alone is shorter than the tab bar.
                let dockClearance = introduction == nil ? max(geo.safeAreaInsets.bottom, 88) : 0
                let visibleHeight = max(0, geo.size.height - dockClearance)
                discoveryContent
                    .disabled(sendingReaction)
                    .padding(.vertical, 6)
                    .frame(width: geo.size.width, height: visibleHeight, alignment: .top)
            }
            .overlay(alignment: .topTrailing) {
                PeachCharm(trigger: charmTrigger, play: playCharm)
                    .padding(.top, 2)
                    .padding(.trailing, 10)
                    .allowsHitTesting(!sendingReaction)
            }
            .task(id: charmTrigger) {
                guard charmTrigger > 0 else { return }
                try? await Task.sleep(for: PeachCharm.duration)
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.16)) { showingSlap = false }
            }

            if let matched {
                Color.black.opacity(0.28).ignoresSafeArea()
                MatchBanner(profile: matched, onChat: {
                    self.matched = nil
                    if introduction != nil { dismiss() }
                    onOpenMatches()
                }) {
                    self.matched = nil
                    if introduction != nil { dismiss() }
                }
            }
        }
        .overlay(alignment: .top) {
            if let kissSentName {
                Text("Kiss sent to \(kissSentName)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .alert("Slap Peach", isPresented: Binding(
            get: { notice != nil }, set: { if !$0 { notice = nil } }
        )) {
            Button("OK") { notice = nil }
        } message: {
            Text(notice ?? "")
        }
        .task(id: kissSentName) {
            guard kissSentName != nil else { return }
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { kissSentName = nil }
        }
        .task(id: "\(tabIsActive)-\(locationPending)-\(scenePhase == .background)") {
            guard scenePhase != .background,
                  introduction != nil || tabIsActive || !hasLoaded else { return }
            await load()
        }
        .task(id: isFindingPeople) {
            showSlowLoading = false
            guard isFindingPeople else { return }
            let delay = release.config.peopleLoadingDelayMs
            do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
            if !Task.isCancelled && isFindingPeople { showSlowLoading = true }
        }
        .task(id: photoURLsToWarm) {
            for url in photoURLsToWarm {
                guard !Task.isCancelled else { return }
                _ = await PhotoDiskCache.shared.image(for: url)
            }
        }
        .onChange(of: sendingReaction) { _, sending in
            guard !sending, refreshAfterReaction else { return }
            refreshAfterReaction = false
            if tabIsActive { Task { await load() } }
        }
        .task(id: quota?.changesAt) {
            guard introduction == nil, let quota else { return }
            do {
                try await quota.waitForChange()
                if scenePhase == .active && tabIsActive { await load() }
            } catch { /* A newer response or a tab change cancelled this timer. */ }
        }
    }

    private func load() async {
        if let introduction {
            if !hasLoaded { profiles = [introduction] }
            hasLoaded = true
            loading = false
            return
        }
        guard !sendingReaction else { refreshAfterReaction = true; return }
        guard let account = session.me, let credential = session.token else { return }
        let scope = AppSnapshots.Scope(profile: account)
        let cache = AppSnapshots.shared
        if !restoredCache {
            restoredCache = true
            if let snapshot: (value: DiscoverResponse, savedAt: Date) = cache.read(.discover, for: account),
               PeachQuota.date(snapshot.value.quota?.resetsAt).map({ $0 > Date() }) ?? true {
                profiles = snapshot.value.profiles.filter { $0.age >= 18 }
                quota = snapshot.value.quota
            }
        }

        // Cached cards stay visible during network and location updates.
        loadRevision += 1
        let revision = loadRevision
        let previous = profiles
        let started = Date()
        let generation = cache.generation
        loading = true
        errorMessage = nil
        defer { if loadRevision == revision { loading = false } }
        do {
            let response = try await APIClient.shared.discoverDeck(mode: "swipe", locationPending: locationPending)
            guard !Task.isCancelled, revision == loadRevision, credential == session.token else { return }
            guard !sendingReaction else { refreshAfterReaction = true; return }
            // An unlock or a reaction may have finished during this fetch.
            // Never cover an already revealed face or reinsert a passed card.
            guard profiles == previous, cache.generation == generation else {
                if tabIsActive { Task { await load() } }
                return
            }
            var next = response.profiles.filter { $0.age >= 18 }
            if response.quota?.resetsAt == quota?.resetsAt, let id = profiles.first?.id,
               let index = next.firstIndex(where: { $0.id == id }) {
                let first = next.remove(at: index)
                next.insert(first, at: 0)
            }
            hasLoaded = true
            awaitingFullDeck = locationPending
            cache.save(DiscoverResponse(quota: response.quota, mode: response.mode, profiles: next),
                       as: .discover, for: scope, since: started)
            profiles = next
            tonightPeople = next
            quota = response.quota
            errorMessage = nil
        } catch {
            if !Task.isCancelled && revision == loadRevision && credential == session.token {
                errorMessage = error.localizedDescription
            }
        }
    }

    private var discoveryContent: some View {
        VStack(spacing: 10) {
            if isFindingPeople {
                if showSlowLoading {
                    ProgressView {
                        Text(verbatim: release.config.loadingCopy?.localized
                             ?? NSLocalizedString("Finding people", comment: "Discover loading label"))
                    }
                        .tint(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityHidden(true)
                }
            } else if let profile = profiles.first, profile.age < 18 {
                Text("This profile is hidden.")
                    .foregroundStyle(.white)
                    .onAppear { profiles.removeAll { $0.id == profile.id } }
            } else if let profile = profiles.first {
                discoverCard(profile)
            } else if introduction != nil {
                Button("Close") { dismiss() }.buttonStyle(.jelly)
            } else if let errorMessage {
                DiscoveryLoadError(message: errorMessage, retry: load)
            } else if let quota, quota.issued >= quota.peopleLimit {
                VStack(spacing: 12) {
                    Text("You’ve seen today’s picks").font(.headline)
                    Text("More people tomorrow. Your chats are still open.").font(.subheadline)
                    Button("Open matches", action: onOpenMatches).buttonStyle(.jellyPrimary)
                    Button("Refresh") { Task { await load() } }.buttonStyle(.jelly)
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.ink)
                .padding(22)
                .jellyGlass(cornerRadius: 24)
                .padding(.horizontal, 18)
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
                tonightPeople?.removeAll { $0.id == profile.id }
                profiles.removeAll { $0.id == profile.id }
                if introduction != nil { dismiss() }
            }
            .padding(.top, 18)
            Color.clear
                .frame(width: 78, height: 88)
                .anchorPreference(key: CharmAnchor.self, value: .bounds) { $0 }
                .offset(x: 15, y: -6)
                .allowsHitTesting(false)
        }
    }

    private func discoverCard(_ profile: Profile) -> some View {
        DiscoveryProfileCard(profile: profile, onLikeAttempt: playCharm, onPass: {
            react(.pass, to: profile)
        }, onLike: { swiped in
            react(.like, to: profile, swipe: swiped)
        }, onUnlock: {
            await unlock(profile)
        }) {
            nearbyBanner
        }
        .id(profile.id)
        .overlay(alignment: .topTrailing) { photoAccessories(for: profile) }
        .padding(.horizontal, 18)
    }

    @ViewBuilder private var nearbyBanner: some View {
        if introduction == nil {
            Button(action: showTonight) {
                TonightNearbyBanner(snapshot: locationPending || awaitingFullDeck ? nil : tonightPeople, quota: quota)
            }
            .buttonStyle(GelPressStyle())
        }
    }

    private func widenPreferences() async {
        do {
            // Only patch the age and radius. Never resubmit a stale gender selection.
            session.me = try await APIClient.shared.widenPreferences()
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
                errorMessage = nil
                if introduction == nil {
                    tonightPeople = profiles
                    quota = unlocked.quota
                }
            }
        } catch {
            notice = error.localizedDescription
            if introduction == nil, let fresh = try? await APIClient.shared.session(locationPending: locationPending) {
                quota = fresh.quota
            }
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
        // Show feedback for a Kiss. Passing never consumes a reveal.
        if reaction == .like { playCharm(); Haptics.peachSlap() }
        if reaction == .pass { PassSound.playOops() }

        // Start the request on tap, but keep the current card until the hand
        // and peach have settled. A slow response doesn't incur another delay.
        let clock = ContinuousClock()
        let finish = clock.now.advanced(by: reaction == .like && !swipe ? PeachCharm.duration : .zero)
        Task {
            defer { sendingReaction = false }
            do {
                var newMatch: Profile?
                switch reaction {
                case .like:
                    let result = try await APIClient.shared.like(userId: profile.id, targetType: introduction == nil ? "photo" : "mass")
                    if result.matched { newMatch = result.match?.profile ?? profile }
                case .pass:
                    try await APIClient.shared.pass(userId: profile.id)
                }
                try await clock.sleep(until: finish)
                guard profiles.first?.id == profile.id else { return }
                withAnimation(.spring) {
                    profiles.removeAll { $0.id == profile.id }
                    tonightPeople?.removeAll { $0.id == profile.id }
                }
                if let newMatch {
                    Haptics.matchSucceeded()
                    matched = newMatch
                } else if reaction == .like {
                    // A Kiss that is not mutual yet must still visibly land;
                    // silently advancing read as "nothing happened".
                    withAnimation(.spring) { kissSentName = profile.displayName }
                    if introduction != nil { dismiss() }
                } else if introduction != nil {
                    dismiss()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
