import SwiftUI
import UserNotifications

struct TonightView: View {
    @State private var session: SessionResponse?
    @State private var index = 0
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true
    @State private var joined = false
    @State private var showAll = false
    @State private var showPreferences = false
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
                ScreenBackground(page: .tonight)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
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
                    .padding(.bottom, 16)
                }

                if let matched {
                    Color.black.opacity(0.28).ignoresSafeArea()
                    MatchBanner(profile: matched) { self.matched = nil }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await load() }
            .fullScreenCover(isPresented: $showPreferences, onDismiss: {
                Task { await load() }
            }) {
                PreferencesView()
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
                        joined = true
                    } else {
                        reminderOn.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        if session.open {
                            Label("I'm In — Show Me Tonight", systemImage: "hand.raised.fill")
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
                if nearbyPeople.count > 8 {
                    Button(showAll ? "Show less" : "See all") { showAll.toggle() }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .jellyPill()
                }
            }
            if nearbyPeople.isEmpty && !loading {
                Text("No nearby people are lined up for the next hour.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .jellyGlass(cornerRadius: 22, tone: .clear)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                    ForEach(nearbyPeople.prefix(showAll ? nearbyPeople.count : 8)) { person in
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
                .jellyGel(in: Capsule(), rim: 2)
        }
        .padding(12)
        .jellyGlass(cornerRadius: 24, tone: .clear)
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
        .jellyGlass(cornerRadius: 24, tone: .clear)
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
        LazyVStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(LocalizedStringKey(session?.phase == "before" ? "Who is lined up tonight" : "Replay: who was in the round"))
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            Text(LocalizedStringKey(session?.phase == "before" ? "These peaches are lined up for tonight. Hear their voices when the window opens." : "You missed this hour — replay their voice intros here, then catch the next window live."))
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
                    .jellyGlass(cornerRadius: 18, tone: .clear)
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
            index = 0
            errorMessage = nil
            if session?.open != true { joined = false }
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
