import SwiftUI
import UserNotifications

struct TonightView: View {
    /// Jumps to the Discover swipe deck (the peach tab). Tonight only
    /// owns the clock; picking people happens one card at a time there.
    var onStartSlapping: () -> Void = {}
    var onNearbyLoaded: ([Profile]) -> Void = { _ in }
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.tabIsActive) private var tabIsActive
    @Environment(\.locationPending) private var locationPending
    @State private var loadRevision = 0
    @State private var awaitingFullDeck = false
    @EnvironmentObject private var account: SessionStore
    @EnvironmentObject private var release: MobileRelease
    var onRecord: () -> Void = {}
    @State private var session: SessionResponse?
    @State private var errorMessage: String?
    @State private var loading = true
    @State private var showPreferences = false
    @State private var loadedAt = Date()
    @AppStorage("tonightReminder") private var reminderOn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var nearbyPeople: [Profile] {
        (session?.people ?? []).filter { $0.age >= 18 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground(page: .tonight)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.pageSectionSpacing) {
                        header
                        titleBlock
                        windowCard
                        if release.config.showPeachDrop && session?.dropAvailable == true { PeachDropEntry() }
                        if session != nil {
                            if account.canParticipate {
                                avatarRow
                                if let quota = session?.quota { dailySummary(quota) }
                            } else {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("体验模式").font(.headline)
                                    Text("可以查看倒计时和开启提醒。照片和语音都保存后，你的资料才会进入推荐。")
                                        .font(.subheadline)
                                    Button(account.me?.photos.isEmpty == true ? "去添加照片" : "去录语音", action: onRecord)
                                        .buttonStyle(.jellyPrimary)
                                    Button("开始交友", action: onStartSlapping).buttonStyle(.jelly)
                                }.profileCard()
                            }
                            if let errorMessage {
                                Text(errorMessage).foregroundStyle(.white).font(.footnote)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, Theme.pageTopPadding)
                    .padding(.bottom, 110)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task(id: "\(scenePhase)-\(tabIsActive)-\(locationPending)-\(account.canParticipate)") {
                if scenePhase == .active && (tabIsActive || session == nil || awaitingFullDeck) {
                    await load()
                }
            }
            .task(id: session?.quota?.changesAt) {
                // A midnight refresh replenishes the deck even though the next
                // Peach Hour starts later in the day.
                guard let quota = session?.quota else { return }
                do {
                    try await quota.waitForChange()
                    if scenePhase == .active && tabIsActive { await load() }
                } catch { /* cancelled on a new period or tab change */ }
            }
            .fullScreenCover(isPresented: $showPreferences, onDismiss: {
                Task { await load() }
            }) {
                NavigationStack { PreferencesView(showsCloseButton: true) }
            }
            .onChange(of: reminderOn) { _, on in
                Task { await updateReminder(enabled: on) }
            }
            .refreshable { await load() }
        }
    }

    private var header: some View {
        HStack(spacing: 9) {
            SlapPeachWordmark(tagline: "pulse • nearby • real", style: .tonight)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Spacer(minLength: 0)
            Button { showPreferences = true } label: {
                JellyOrb(icon: "location.fill", fill: false, size: 40)
            }
            .accessibilityLabel("Preferences")
            Button { reminderOn.toggle() } label: {
                JellyOrb(icon: reminderOn ? "bell.fill" : "bell", fill: reminderOn, size: 40)
            }
            .accessibilityLabel(reminderOn ? "Turn off reminder" : "Remind me")
        }
        .buttonStyle(GelPressStyle())
        .frame(height: Theme.pageHeaderHeight)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                Text("Pulse")
                    .font(.system(size: Theme.pageTitleSize, weight: .heavy, design: .rounded))
                    .frame(height: Theme.pageTitleHeight)
                if session?.open == true {
                    Label("LIVE", systemImage: "bolt.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .jellyGel(in: Capsule(), rim: 1.8)
                }
            }
            Text("Meet anytime. Get 5 extra Slaps during Peach Hour.")
                .font(.subheadline.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
            if let copy = release.config.pulseAnnouncement {
                Text(verbatim: copy.localized)
                    .font(.footnote.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
        .shadow(color: Theme.tealDeep.opacity(0.35), radius: 1, y: 1)
    }

    private var windowCard: some View {
        VStack(spacing: 5) {
            if let session {
                windowLabels(session)
                let serverNow = PeachQuota.date(session.serverNow) ?? loadedAt
                let boundary = PeachQuota.date(session.open ? session.endsAt : session.nextStartsAt) ?? serverNow
                let deadline = loadedAt.addingTimeInterval(boundary.timeIntervalSince(serverNow))
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = max(0, Int(ceil(deadline.timeIntervalSince(context.date))))
                    countdown(remaining, session: session)
                        .onChange(of: remaining == 0) { _, expired in
                            if expired && session.quota == nil && !loading { Task { await load() } }
                        }
                }
                allowanceLine(session)
                    .font(.caption.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .shadow(color: Theme.lagoon.opacity(0.44), radius: 1, y: 1)
                windowAction
            } else if loading {
                ProgressView("Loading Peach Hour")
                    .tint(.white)
            } else if let errorMessage {
                Text(errorMessage).font(.footnote.bold()).multilineTextAlignment(.center)
                Button("Try again") { Task { await load() } }
                    .buttonStyle(.jellyPrimary)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: 166)
        .padding(.vertical, 13)
        .padding(.horizontal, 18)
        .background { CountdownPanel() }
    }

    private func windowLabels(_ session: SessionResponse) -> some View {
        HStack(spacing: 6) {
            Label(LocalizedStringKey(session.open ? "Peach Hour ends in" : "Peach Hour starts in"), systemImage: "clock.fill")
                .textCase(.uppercase)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Theme.ink.opacity(0.12), in: Capsule())
                .jellyPill()
            Spacer(minLength: 0)
            Text(session.label)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Theme.ink.opacity(0.12), in: Capsule())
                .jellyPill()
        }
        .font(.caption.bold())
        .minimumScaleFactor(0.75)
        .lineLimit(1)
    }

    @ViewBuilder private func allowanceLine(_ data: SessionResponse) -> some View {
        if let q = data.quota, account.canParticipate {
            if let label = q.passLabel {
                Text(label)
            } else if data.open {
                Text("\(q.remaining) Slaps left • \(q.bonusLeft) bonus until 9 PM")
            } else {
                Text("Slaps left today: \(q.remaining)")
            }
        } else if account.canParticipate {
            Text("Listen for three seconds, then Slap to reveal.")
        } else {
            Text("Save a photo and voice intro to join matching.")
        }
    }

    private var windowAction: some View {
        Button(action: onStartSlapping) {
            Group {
                if account.canParticipate {
                    Label("Discover people", systemImage: "hand.raised.fill")
                } else {
                    Label("Complete my profile", systemImage: "person.crop.circle.badge.exclamationmark")
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .trailing) {
                Image(systemName: "chevron.right").font(.subheadline.bold())
            }
        }
        .buttonStyle(.jellyPrimary)
        .padding(.horizontal, 12)
    }

    private func dailySummary(_ quota: PeachQuota) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Today’s Slaps", systemImage: "hand.tap.fill")
                    .font(.headline.bold())
                Spacer()
                Text(quota.passLabel == nil ? LocalizedStringKey("\(quota.remaining) left") : "∞")
                    .font(.headline.bold().monospacedDigit())
                    .foregroundStyle(Theme.tealDeep)
            }
            Text("\(quota.dailyLimit) free each day • Up to \(quota.peopleLimit) people")
            if let label = quota.passLabel {
                Label(label, systemImage: "ticket.fill").bold()
            } else {
                if quota.welcomeBonus > 0 {
                    Label("First day • +\(quota.welcomeBonus) Slaps", systemImage: "gift.fill")
                }
                Text("Bonus Slaps go first and expire at 9 PM. Listening, Pass and Kiss are free.")
                if quota.remaining == 0 {
                    Text("No Slaps left. You can still listen, pass or chat.").bold()
                }
            }
        }
        .font(.subheadline.weight(.medium))
        .fixedSize(horizontal: false, vertical: true)
        .profileCard()
    }

    private func countdown(_ remaining: Int, session: SessionResponse) -> some View {
        // Local evenings are not always 24 hours apart on DST weekends.
        let total = max(1, session.intervalSeconds ?? (session.open ? 3600 : 23 * 3600))
        let fraction = min(1, max(0, 1 - CGFloat(remaining) / CGFloat(total)))
        return VStack(spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                countdownUnit(remaining / 3600, label: "HRS")
                Text(verbatim: ":").foregroundStyle(Theme.peach)
                countdownUnit((remaining % 3600) / 60, label: "MIN")
                Text(verbatim: ":").foregroundStyle(Theme.peach)
                countdownUnit(remaining % 60, label: "SEC")
            }
            .font(.system(size: 55, weight: .heavy, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.60)
            .monospacedDigit()
            .shadow(color: Theme.lagoon.opacity(0.28), radius: 2, y: 2)
            GeometryReader { geo in
                let filled = max(0, geo.size.width - 12) * fraction
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.lagoon.opacity(0.12))
                        .overlay { Capsule().strokeBorder(.white.opacity(0.56), lineWidth: 0.8) }
                    Capsule()
                        .fill(LinearGradient(colors: [Theme.peachSoft, Theme.cherry, Theme.peach, Theme.apricot],
                                             startPoint: .leading, endPoint: .trailing))
                        .overlay { GlassRim(shape: Capsule(), width: 1.8, warm: true) }
                        .frame(width: filled + 6)
                    Circle()
                        .fill(RadialGradient(colors: [.white, Theme.peachHighlight, Theme.peachSoft],
                                             center: .topLeading, startRadius: 3, endRadius: 12))
                        .overlay { Circle().strokeBorder(.white, lineWidth: 1) }
                        .frame(width: 12, height: 12)
                        .offset(x: filled)
                        .shadow(color: Theme.peachDeep.opacity(0.34), radius: 3, y: 1)
                }
                .frame(height: 9)
            }
            .frame(height: 10)
            .padding(.horizontal, 13)
            .accessibilityHidden(true)
        }
    }

    private func countdownUnit(_ value: Int, label: LocalizedStringKey) -> some View {
        VStack(spacing: -4) {
            Text(verbatim: String(format: "%02d", value))
                .contentTransition(.numericText(countsDown: true))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: value)
            Text(label).font(.caption2.bold())
        }
    }

    /// Who is in tonight, as one compact avatar row. No big cards
    /// here: swiping people one by one lives on the peach tab.
    private var avatarRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("Near you")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(.white)
                Spacer()
                Group {
                    if locationPending || awaitingFullDeck {
                        Text("Finding people")
                    } else {
                        Text("\(nearbyPeople.count) people in today’s deck")
                    }
                }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.82))
            }
            if (loading || locationPending || awaitingFullDeck) && nearbyPeople.isEmpty {
                ProgressView("Loading Peach Hour")
                    .tint(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else if nearbyPeople.isEmpty {
                Text("No more nearby picks right now.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .jellyGlass(cornerRadius: 22, tone: .clear)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(nearbyPeople) { person in
                            NearbyAvatarBubble(profile: person)
                                .frame(width: 72)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func updateReminder(enabled: Bool) async {
        if enabled {
            let granted = await TonightReminder.requestAuthorization()
            if granted {
                await TonightReminder.schedule()
            } else {
                reminderOn = false
                errorMessage = String(localized: "Notifications are off for Slap Peach. Turn them on in Settings to get the Pulse reminder.")
            }
        } else {
            TonightReminder.cancel()
        }
    }

    private func load() async {
        let cache = AppSnapshots.shared
        let profile = account.me
        let started = Date()
        let generation = cache.generation
        if session == nil, let cached: (value: SessionResponse, savedAt: Date) = cache.read(.pulse, for: profile),
           PeachQuota.date(cached.value.resetsAt).map({ $0 > started }) ?? true {
            session = cached.value
            loadedAt = cached.savedAt
            onNearbyLoaded(nearbyPeople)
        }
        // Cached content stays on screen while refreshing.
        loadRevision += 1
        let revision = loadRevision
        loading = session == nil
        defer { if loadRevision == revision { loading = false } }
        do {
            let fresh = try await APIClient.shared.session(locationPending: locationPending)
            guard !Task.isCancelled, revision == loadRevision else { return }
            if let profile, cache.generation == generation {
                cache.save(fresh, as: .pulse, for: AppSnapshots.Scope(profile: profile), since: started)
            }
            awaitingFullDeck = locationPending
            session = fresh
            onNearbyLoaded(nearbyPeople)
            loadedAt = Date()
            errorMessage = nil
            if reminderOn {
                await TonightReminder.schedule()
            }
        } catch {
            guard !Task.isCancelled, revision == loadRevision else { return }
            awaitingFullDeck = false
            errorMessage = error.localizedDescription
        }
    }

}

// A repeating wall-clock reminder follows daylight saving and local time.
enum TonightReminder {
    static let identifier = "slappeach.tonight.reminder"

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    static func schedule() async {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Slap Peach — Peach Hour")
        content.body = String(localized: "Peach Hour starts in 15 minutes. Enjoy 5 extra Slaps until 9 PM.")
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(hour: 19, minute: 45), repeats: true
        )
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }

    static func cancel() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
