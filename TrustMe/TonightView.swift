import SwiftUI
import UserNotifications

struct TonightView: View {
    /// Jumps to the Discover swipe deck (the peach tab). Tonight only
    /// owns the clock; picking people happens one card at a time there.
    var onStartSlapping: () -> Void = {}
    var onNearbyLoaded: ([Profile]) -> Void = { _ in }
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var account: SessionStore
    var onRecord: () -> Void = {}
    @State private var presentedProfile: Profile?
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
                        if session != nil {
                            if account.canParticipate {
                                avatarRow
                                if session?.open != true { closedPeople }
                            } else {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("体验模式").font(.headline)
                                    Text("可以查看倒计时和开启提醒。照片和语音都保存后，你的资料才会进入推荐。")
                                        .font(.subheadline)
                                    Button(account.me?.photos.isEmpty == true ? "去添加照片" : "去录语音", action: onRecord)
                                        .buttonStyle(.jellyPrimary)
                                    Button("听示例语音", action: onStartSlapping).buttonStyle(.jelly)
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
            .task(id: scenePhase) {
                if scenePhase == .active { await load() }
            }
            .sheet(item: $presentedProfile) { person in
                ReplayProfile(profile: person)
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
            SlapPeachWordmark(tagline: "tonight • nearby • real", style: .tonight)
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
                Text("Tonight")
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
            Text(LocalizedStringKey(session?.open == true ? "Your 1-hour nearby window is open." : "Meet people nearby for one hour each night."))
                .font(.subheadline.weight(.medium))
                .frame(height: Theme.pageSubtitleHeight)
        }
        .foregroundStyle(.white)
        .shadow(color: Theme.tealDeep.opacity(0.35), radius: 1, y: 1)
    }

    private var windowCard: some View {
        VStack(spacing: 5) {
            if let session {
                windowLabels(session)
                let deadline = session.open
                    ? loadedAt.addingTimeInterval(Double(session.remainingSeconds))
                    : nextWindowStart()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = max(0, Int(ceil(deadline?.timeIntervalSince(context.date) ?? 0)))
                    countdown(remaining, session: session)
                        .onChange(of: remaining == 0) { _, expired in
                            if expired && !loading { Task { await load() } }
                        }
                }
                Text(LocalizedStringKey(account.canParticipate ? (session.open ? "Listen to an intro to get started." : "Peaches nearby unlock when the hour starts.") : "保存照片和语音后即可参与匹配。"))
                    .font(.caption.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .shadow(color: Theme.lagoon.opacity(0.44), radius: 1, y: 1)
                windowAction(open: session.open)
            } else if loading {
                ProgressView("Loading tonight's hour")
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
            Label(LocalizedStringKey(session.open ? "Ends in" : "Starts in"), systemImage: "clock.fill")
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

    private func windowAction(open: Bool) -> some View {
        Button {
            if open {
                onStartSlapping()
            } else {
                reminderOn.toggle()
            }
        } label: {
            Group {
                if open {
                    if account.canParticipate {
                        Label("Start slapping", systemImage: "hand.raised.fill")
                    } else {
                        Label("听示例语音", systemImage: "play.fill")
                    }
                } else {
                    Label(LocalizedStringKey(reminderOn ? "Reminder on" : "Remind me"),
                          systemImage: reminderOn ? "bell.badge.fill" : "bell.fill")
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .trailing) {
                Image(systemName: reminderOn && !open ? "checkmark" : "chevron.right")
                    .font(.subheadline.bold())
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.jellyPrimary)
        .padding(.horizontal, 12)
    }

    private func countdown(_ remaining: Int, session: SessionResponse) -> some View {
        // Progress fills as the milestone approaches: while closed it
        // is elapsed share of the 23h wait (window end -> next start),
        // while open the elapsed share of the 1h window. Remaining
        // 19:44 of a 23h wait therefore shows ~14% filled, not full.
        let total: Double
        if session.open, let start = parseDate(session.startsAt), let end = parseDate(session.endsAt) {
            total = max(1, end.timeIntervalSince(start))
        } else if let end = parseDate(session.endsAt), let next = parseDate(session.nextStartsAt),
                  next.timeIntervalSince(end) > 0 {
            total = next.timeIntervalSince(end)
        } else {
            total = session.open ? 3600 : 23 * 3600
        }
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
                Text("\(nearbyPeople.count) people nearby • tonight only")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.82))
            }
            if loading && nearbyPeople.isEmpty {
                ProgressView("Loading tonight's hour")
                    .tint(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else if nearbyPeople.isEmpty {
                Text("No nearby people are lined up for the next hour.")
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

    private func parseDate(_ value: String?) -> Date? {
        guard let value else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: value) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value)
    }

    private var closedPeople: some View {
        LazyVStack(alignment: .leading, spacing: 8) {
            Text(LocalizedStringKey(session?.phase == "before" ? "Who is lined up tonight" : "Replay: who was in the round"))
                .font(.headline)
                .foregroundStyle(.white)
            Text(LocalizedStringKey(session?.phase == "before" ? "These peaches are lined up for tonight. Hear their voices when the window opens." : "You missed this hour — replay their voice intros here, then catch the next window live."))
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
            ForEach(nearbyPeople) { person in
                TonightReplayRow(profile: person, isReplay: session?.phase == "after") {
                    Task { await unlock(person) }
                }
            }
        }
    }

    private func nextWindowStart() -> Date? {
        if session?.open == true {
            return parseDate(session?.nextStartsAt)
        }
        return parseDate(session?.nextStartsAt) ?? parseDate(session?.startsAt)
    }

    private func updateReminder(enabled: Bool) async {
        if enabled {
            let granted = await TonightReminder.requestAuthorization()
            if granted {
                await TonightReminder.schedule(nextStart: nextWindowStart())
            } else {
                reminderOn = false
                errorMessage = String(localized: "Notifications are off for Slap Peach. Turn them on in Settings to get the Tonight reminder.")
            }
        } else {
            TonightReminder.cancel()
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            session = try await APIClient.shared.session()
            onNearbyLoaded(nearbyPeople)
            loadedAt = Date()
            errorMessage = nil
            if reminderOn {
                await TonightReminder.schedule(nextStart: nextWindowStart())
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func unlock(_ profile: Profile) async {
        guard session?.phase == "after" else { return }
        if !profile.isLocked {
            presentedProfile = profile
            return
        }
        do {
            let unlocked = try await APIClient.shared.unlock(userId: profile.id)
            guard session?.phase == "after", !unlocked.isLocked else { return }
            presentedProfile = unlocked
            if let current = session, let idx = current.people.firstIndex(where: { $0.id == profile.id }) {
                var people = current.people
                people[idx] = unlocked
                session = SessionResponse(
                    open: current.open,
                    phase: current.phase,
                    timezone: current.timezone,
                    label: current.label,
                    startsAt: current.startsAt,
                    endsAt: current.endsAt,
                    nextStartsAt: current.nextStartsAt,
                    remainingSeconds: current.remainingSeconds,
                    people: people,
                    closedMessage: current.closedMessage
                )
                onNearbyLoaded(people)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

}

/// One compact replay row: avatar, name, voice play, and See profile
/// once the intro has been heard to the end.
private struct TonightReplayRow: View {
    let profile: Profile
    let isReplay: Bool
    var onUnlock: () -> Void = {}
    @StateObject private var player = VoicePlayer()

    var body: some View {
        HStack(spacing: 12) {
            GlassAvatar(profile: profile, diameter: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(profile.displayName), \(max(profile.age, 18))")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(profile.city)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if !isReplay {
                Label("开场后可听", systemImage: "clock").font(.caption.bold()).foregroundStyle(.white)
            } else if profile.isLocked {
                if player.didPlay {
                    Button("See profile") {
                        player.stop()
                        onUnlock()
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .jellyGel(in: Capsule(), rim: 1.8)
                    .buttonStyle(GelPressStyle())
                } else {
                    Button {
                        player.toggle(urlString: profile.voiceUrl, hintedSeconds: profile.voiceSeconds)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.caption.bold())
                            Text(verbatim: "0:\(String(format: "%02d", tonightVoiceSeconds(profile)))")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .jellyPill(tone: .frosted)
                    }
                    .buttonStyle(GelPressStyle())
                    .disabled(profile.voiceUrl == nil)
                    .accessibilityLabel(player.isPlaying ? "Pause intro for \(profile.displayName)" : "Play intro for \(profile.displayName)")
                }
            } else {
                Button("See profile") { onUnlock() }
                    .buttonStyle(.jelly)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .jellyGlass(cornerRadius: 18, tone: .clear)
        .onChange(of: isReplay) { _, replay in if !replay { player.stop() } }
        .onDisappear { player.stop() }
    }

    private func tonightVoiceSeconds(_ profile: Profile) -> Int {
        player.displayedSeconds(totalHint: max(1, Int((profile.voiceSeconds ?? 15).rounded())))
    }
}

private struct ReplayProfile: View {
    let profile: Profile
    @Environment(\.dismiss) private var dismiss
    @StateObject private var player = VoicePlayer()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ProfileHeroCard(profile: profile, introFinished: true, aspectRatio: 0.86)
                    if profile.voiceUrl != nil {
                        VoiceBar(player: player, profile: profile)
                    }
                    if !profile.bio.isEmpty {
                        Text(profile.bio).padding().frame(maxWidth: .infinity, alignment: .leading)
                            .jellyGlass(cornerRadius: 20)
                    }
                    ForEach(profile.prompts) { prompt in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(prompt.question).font(.headline)
                            Text(prompt.answer)
                        }
                        .padding().frame(maxWidth: .infinity, alignment: .leading)
                        .jellyGlass(cornerRadius: 20)
                    }
                }
                .foregroundStyle(Theme.ink)
                .padding()
            }
            .background(ScreenBackground(page: .tonight))
            .navigationTitle(profile.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onDisappear { player.stop() }
        }
    }
}

/// Local notification for the next Tonight window (15 minutes before).
/// APNs push is not wired yet; this works on-device without a server.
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

    static func schedule(nextStart: Date?) async {
        cancel()
        guard let nextStart else { return }
        var fireDate = nextStart.addingTimeInterval(-15 * 60)
        if fireDate <= Date() {
            // Window already open or starting soon: remind for tomorrow.
            fireDate = fireDate.addingTimeInterval(24 * 60 * 60)
            if fireDate <= Date() { return }
        }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Slap Peach — Tonight")
        content.body = String(localized: "Tonight starts in 15 minutes.")
        content.sound = .default
        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }

    static func cancel() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
