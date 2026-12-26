import SwiftUI
import UserNotifications

struct TonightView: View {
    @State private var session: SessionResponse?
    @State private var index = 0
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true
    @State private var joined = false
    @State private var loadedAt = Date()
    @AppStorage("tonightReminder") private var reminderOn = false

    private var current: Profile? {
        guard let people = session?.people, people.indices.contains(index) else { return nil }
        return people[index]
    }

    private var nearbyPeople: [Profile] {
        (session?.people ?? []).filter { $0.age >= 18 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 8) {
                        header
                        titleBlock
                        windowCard
                        nearbyGrid
                        slapVibeBar
                        if joined, loading {
                            ProgressView("Loading tonight's hour")
                                .tint(.white)
                                .frame(maxWidth: .infinity)
                        } else if joined, session?.open == true, let profile = current {
                            if profile.isLocked {
                                VoiceIntroCard(profile: profile) {
                                    Task { await unlock(profile) }
                                }
                            } else {
                                unlockedCard(profile)
                            }
                        } else if joined, session?.open == true {
                            emptyHour
                        } else if session != nil, session?.open != true {
                            // Closed window: replay + reminder stay reachable
                            // without joining first.
                            closedPeople
                        }
                        if let errorMessage {
                            Text(errorMessage).foregroundStyle(.white).font(.footnote)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 176)
                }

                if let matched {
                    Color.black.opacity(0.28).ignoresSafeArea()
                    MatchBanner(profile: matched) { self.matched = nil }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await load() }
            .onChange(of: reminderOn) { _, on in
                Task { await updateReminder(enabled: on) }
            }
            .refreshable { await load() }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            SlapPeachWordmark(tagline: "tonight • nearby • real")
            Spacer()
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                Text("Tonight")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                if session?.open == true {
                    HStack(spacing: 5) {
                        Image(systemName: "bolt.fill")
                        Text("LIVE")
                    }
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.peachGradient))
                    .overlay { Capsule().stroke(Color.white.opacity(0.55), lineWidth: 1.2) }
                    .shadow(color: Theme.peachDeep.opacity(0.4), radius: 8, y: 4)
                }
            }
            Text(session?.open == true ? "Your 1-hour nearby window is open." : (session?.closedMessage ?? "Come back when the next window opens."))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.9))
        }
    }

    private var windowCard: some View {
        VStack(spacing: 8) {
            HStack {
                Label("TONIGHT'S WINDOW ENDS IN", systemImage: "clock.fill")
                    .font(.caption2.weight(.heavy))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.glassShade.opacity(0.35)))
                    .lineLimit(1)
                Spacer()
                Text(session?.label ?? "8:00 – 9:00 PM")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .jellyPill()
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let parts = countdownParts(now: context.date)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    countdownUnit(parts.0, label: "HRS")
                    Text(":")
                        .font(.system(size: 36, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.peachSoft)
                    countdownUnit(parts.1, label: "MIN")
                    Text(":")
                        .font(.system(size: 36, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.peachSoft)
                    countdownUnit(parts.2, label: "SEC")
                }
                .frame(maxWidth: .infinity)
            }
            GeometryReader { geo in
                let progress = countdownProgress
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.glassShade.opacity(0.28))
                    Capsule()
                        .fill(Theme.peachGradient)
                        .frame(width: max(18, geo.size.width * progress))
                    Circle()
                        .fill(Theme.glassBright)
                        .frame(width: 16, height: 16)
                        .offset(x: max(0, geo.size.width * progress - 16))
                        .shadow(color: Theme.peachDeep.opacity(0.35), radius: 4, y: 2)
                }
            }
            .frame(height: 12)
            Text("Peaches nearby unlock at 8 PM sharp")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white.opacity(0.88))
            Button {
                joined = true
            } label: {
                HStack {
                    Image(systemName: "hand.raised.fill")
                    Text(session?.open == true ? "I'm In — Show Me Tonight" : "I'm In when it opens")
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .padding(.horizontal, 6)
            }
            .buttonStyle(.jellyPrimary)
            .disabled(session?.open != true)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .jellyGlass(cornerRadius: 30)
    }

    private var nearbyGrid: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Near you")
                        .font(.title2.weight(.heavy))
                        .foregroundStyle(.white)
                    Text("\(nearbyPeople.count) people nearby • tonight only")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.82))
                }
                Spacer()
                Text("See all")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .jellyPill()
            }
            if nearbyPeople.isEmpty {
                Text("No nearby people are lined up for the next hour.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .jellyGlass(cornerRadius: 22)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                    ForEach(nearbyPeople.prefix(8)) { person in
                        NearbyAvatarBubble(profile: person)
                    }
                }
            }
        }
    }

    private var slapVibeBar: some View {
        HStack(spacing: 12) {
            JellyOrb(icon: "bolt.fill", fill: true, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text("Slap if you vibe")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text("Mutual slaps match instantly tonight")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.82))
            }
            Spacer()
            Text("Slap")
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Theme.peachGradient))
                .overlay { Capsule().stroke(Color.white.opacity(0.55), lineWidth: 1.2) }
        }
        .padding(12)
        .jellyGlass(cornerRadius: 24)
    }

    private var emptyHour: some View {
        VStack(spacing: 8) {
            Text("Nobody left in this hour")
                .font(.headline)
                .foregroundStyle(.white)
            Text("You have seen everyone who is nearby tonight.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .jellyGlass(cornerRadius: 24)
    }

    private func countdownParts(now: Date) -> (String, String, String) {
        if session?.open != true {
            // Preview countdown to the next window.
            let target = parseDate(session?.nextStartsAt) ?? parseDate(session?.startsAt)
            let seconds = max(0, Int((target ?? now).timeIntervalSince(now)))
            return (
                String(format: "%02d", seconds / 3600),
                String(format: "%02d", (seconds % 3600) / 60),
                String(format: "%02d", seconds % 60)
            )
        }
        let elapsed = Int(now.timeIntervalSince(loadedAt))
        let seconds = max(0, (session?.remainingSeconds ?? 0) - elapsed)
        let value = seconds == 0 ? 3600 : seconds
        return (
            String(format: "%02d", value / 3600),
            String(format: "%02d", (value % 3600) / 60),
            String(format: "%02d", value % 60)
        )
    }

    private var countdownProgress: CGFloat {
        let elapsed = Int(Date().timeIntervalSince(loadedAt))
        let seconds = max(0, (session?.remainingSeconds ?? 0) - elapsed)
        return CGFloat(min(1, max(0, Double(seconds) / 3600)))
    }

    private func countdownUnit(_ value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 36, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()
                .shadow(color: Theme.glassShade.opacity(0.35), radius: 2, y: 1)
            Text(label)
                .font(.caption2.weight(.heavy))
                .foregroundStyle(.white.opacity(0.8))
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
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(session?.phase == "before" ? "Who is lined up tonight" : "Replay: who was in the round")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Toggle("Remind me", isOn: $reminderOn)
                    .labelsHidden()
                    .tint(Theme.accent)
                Text("Remind me")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
            }
            Text(session?.phase == "before"
                 ? "These peaches are lined up for tonight. Hear their voices when the window opens."
                 : "You missed this hour — replay their voice intros here, then catch the next window live.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
            ForEach(nearbyPeople) { person in
                if person.isLocked {
                    VoiceIntroCard(profile: person, continueTitle: "See profile") {
                        Task { await unlock(person) }
                    }
                } else {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(person.displayName), \(person.age)")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(person.city).foregroundStyle(.white.opacity(0.75))
                        }
                        Spacer()
                    }
                    .padding(14)
                    .jellyGlass(cornerRadius: 18)
                }
            }
        }
    }

    private func unlockedCard(_ profile: Profile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ProfileHeroCard(profile: profile, height: 360)
            HStack {
                Button("Pass") { Task { await pass(profile) } }
                    .buttonStyle(.jelly)
                Spacer()
                Button("Slap") { Task { await like(profile) } }
                    .buttonStyle(.jellyPrimary)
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
                errorMessage = "Notifications are off for Slap Peach. Turn them on in Settings to get the Tonight reminder."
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
            index = 0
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

    private func like(_ profile: Profile) async {
        do {
            let result = try await APIClient.shared.sessionLike(userId: profile.id)
            session = try await APIClient.shared.session()
            loadedAt = Date()
            index = 0
            if result.matched {
                Haptics.matchSucceeded()
                matched = result.match?.profile ?? profile
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func pass(_ profile: Profile) async {
        do {
            try await APIClient.shared.sessionPass(userId: profile.id)
            Haptics.swipeAway()
            session = try await APIClient.shared.session()
            loadedAt = Date()
            index = 0
        } catch {
            errorMessage = error.localizedDescription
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
        content.title = "Slap Peach — Tonight"
        content.body = "Swipe less, slap more. Tonight, only one hour — your nearby window opens in 15 minutes."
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
