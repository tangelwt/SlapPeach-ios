import SwiftUI
import UserNotifications

struct TonightView: View {
    /// Jumps to the Discover swipe deck (the peach tab). Tonight only
    /// owns the clock; picking people happens one card at a time there.
    var onStartSlapping: () -> Void = {}
    @State private var session: SessionResponse?
    @State private var errorMessage: String?
    @State private var loading = true
    @State private var showPreferences = false
    @State private var loadedAt = Date()
    @AppStorage("tonightReminder") private var reminderOn = false

    private var nearbyPeople: [Profile] {
        (session?.people ?? []).filter { $0.age >= 18 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground(page: .tonight)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        header
                        titleBlock
                        windowCard
                        avatarRow
                        if session != nil, session?.open != true {
                            // Closed window: replay + reminder stay
                            // reachable without joining first.
                            closedPeople
                        }
                        if let errorMessage {
                            Text(errorMessage).foregroundStyle(.white).font(.footnote)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 110)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await load() }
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
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                Text("Tonight")
                    .font(.system(size: 37, weight: .heavy, design: .rounded))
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
        }
        .foregroundStyle(.white)
        .shadow(color: Theme.tealDeep.opacity(0.35), radius: 1, y: 1)
    }

    private var windowCard: some View {
        VStack(spacing: 7) {
            HStack(spacing: 4) {
                Label(session?.open == true ? "Ends in" : "Starts in", systemImage: "clock.fill")
                    .textCase(.uppercase)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .jellyPill()
                Spacer(minLength: 0)
                if let label = session?.label {
                    Text(label)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .jellyPill()
                }
            }
            .font(.caption.bold())
            .minimumScaleFactor(0.75)
            .lineLimit(1)

            if let session {
                let deadline = session.open
                    ? loadedAt.addingTimeInterval(Double(session.remainingSeconds))
                    : nextWindowStart()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = max(0, Int(ceil(deadline?.timeIntervalSince(context.date) ?? 0)))
                    countdown(remaining, open: session.open)
                        .onChange(of: remaining == 0) { _, expired in
                            if expired && !loading { Task { await load() } }
                        }
                }
                Text(LocalizedStringKey(session.open ? "Listen to an intro to get started." : "Peaches nearby unlock when the hour starts."))
                    .font(.caption.weight(.semibold))
                    .multilineTextAlignment(.center)
                Button {
                    if session.open {
                        onStartSlapping()
                    } else {
                        reminderOn.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        if session.open {
                            Label("Start slapping", systemImage: "hand.raised.fill")
                        } else {
                            Label(reminderOn ? "Reminder on" : "Remind me", systemImage: reminderOn ? "bell.badge.fill" : "bell.fill")
                        }
                        Spacer(minLength: 0)
                        Image(systemName: reminderOn && !session.open ? "checkmark" : "chevron.right")
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                }
                .buttonStyle(.jellyPrimary)
                .padding(.horizontal, 9)
            } else if loading {
                ProgressView("Loading tonight's hour")
                    .tint(.white)
                    .frame(height: 100)
            }
        }
        .foregroundStyle(.white)
        .padding(.vertical, 13)
        .padding(.horizontal, 16)
        .jellyGlass(cornerRadius: 28, tone: .sunset, rim: 3.3)
    }

    private func countdown(_ remaining: Int, open: Bool) -> some View {
        let fraction = min(1, CGFloat(remaining) / (open ? 3600 : 86400))
        return VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                countdownUnit(remaining / 3600, label: "HRS")
                Text(verbatim: ":").foregroundStyle(Theme.peachSoft)
                countdownUnit((remaining % 3600) / 60, label: "MIN")
                Text(verbatim: ":").foregroundStyle(Theme.peachSoft)
                countdownUnit(remaining % 60, label: "SEC")
            }
            .font(.system(size: 56, weight: .heavy, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.60)
            .monospacedDigit()
            .shadow(color: Theme.tealDeep.opacity(0.24), radius: 2, y: 2)
            GeometryReader { geo in
                let filled = max(0, geo.size.width - 12) * fraction
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.17))
                        .overlay { Capsule().strokeBorder(.white.opacity(0.52)) }
                    JellyGel(shape: Capsule(), rim: 1.1)
                        .frame(width: filled + 6)
                    Circle().fill(.white)
                        .frame(width: 12, height: 12)
                        .offset(x: filled)
                        .shadow(color: Theme.peachDeep.opacity(0.34), radius: 3, y: 1)
                }
                .frame(height: 9)
            }
            .frame(height: 10)
            .padding(.horizontal, 13)
        }
    }

    private func countdownUnit(_ value: Int, label: LocalizedStringKey) -> some View {
        VStack(spacing: -2) {
            Text(verbatim: String(format: "%02d", value))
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
                TonightReplayRow(profile: person) {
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
        do {
            let unlocked = try await APIClient.shared.unlock(userId: profile.id)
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
    var onUnlock: () -> Void = {}
    @StateObject private var player = VoicePlayer()

    var body: some View {
        HStack(spacing: 12) {
            avatar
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
            if profile.isLocked {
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
                        player.toggle(urlString: profile.voiceUrl)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.caption.bold())
                            Text(verbatim: "0:\(String(format: "%02d", Int(profile.voiceSeconds ?? 15)))")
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
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.tealLight)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .jellyGlass(cornerRadius: 18, tone: .clear)
        .onDisappear { player.stop() }
    }

    @ViewBuilder
    private var avatar: some View {
        if let photo = profile.avatarUrl {
            RemotePhoto(url: photo)
                .frame(width: 42, height: 42)
                .clipShape(Circle())
                .overlay { Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1) }
        } else {
            Text(String(profile.displayName.prefix(1)))
                .font(.headline.weight(.heavy))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .jellyGel(in: Circle(), rim: 2)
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
