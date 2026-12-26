import SwiftUI
import UserNotifications

struct TonightView: View {
    @State private var session: SessionResponse?
    @State private var index = 0
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true
    @AppStorage("tonightReminder") private var reminderOn = false

    private var current: Profile? {
        guard let people = session?.people, people.indices.contains(index) else { return nil }
        return people[index]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        windowCard
                        if loading {
                            ProgressView("Loading tonight's hour")
                                .frame(maxWidth: .infinity)
                                .padding(.top, 40)
                        } else if session?.open == true, let profile = current {
                            if profile.isLocked {
                                VoiceIntroCard(profile: profile) {
                                    Task { await unlock(profile) }
                                }
                            } else {
                                unlockedCard(profile)
                            }
                        } else if session?.open == true {
                            ContentUnavailableView(
                                "Nobody left in this hour",
                                systemImage: "moon.stars",
                                description: Text("You have seen everyone who is nearby tonight.")
                            )
                        } else if session != nil {
                            // Closed window: replay + reminder stay reachable.
                            closedPeople
                        }
                        if let errorMessage {
                            Text(errorMessage).foregroundStyle(.red).font(.footnote)
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 120)
                }

                if let matched {
                    Color.black.opacity(0.28).ignoresSafeArea()
                    MatchBanner(profile: matched) { self.matched = nil }
                }
            }
            .navigationTitle("Tonight")
            .task { await load() }
            .onChange(of: reminderOn) { _, on in
                Task { await updateReminder(enabled: on) }
            }
            .refreshable { await load() }
        }
    }

    private var windowCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(LocalizedStringKey(session?.open == true ? "The hour is open" : "The hour is closed"))
                .font(.headline)
            Text("Nearby people share one hour every day: \(session?.label ?? "8:00–9:00 PM ET").")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if session?.open == true {
                Text("\(session?.people.count ?? 0) people in this round · \(remainingText)")
                    .font(.footnote)
            } else {
                Text(LocalizedStringKey(session?.closedMessage ?? "Come back when the next window opens."))
                    .font(.footnote)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(previewCountdownText(now: context.date))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }

    private var remainingText: String {
        let seconds = session?.remainingSeconds ?? 0
        if seconds <= 0 { return "Open for this demo hour" }
        return "\(seconds / 60)m left"
    }

    private func previewCountdownText(now: Date) -> String {
        let target = parseDate(session?.nextStartsAt) ?? parseDate(session?.startsAt)
        let seconds = max(0, Int((target ?? now).timeIntervalSince(now)))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, secs)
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
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(LocalizedStringKey(session?.phase == "before" ? "Who is lined up tonight" : "Replay: who was in the round"))
                    .font(.headline)
                Spacer()
                Toggle("Remind me", isOn: $reminderOn)
                    .labelsHidden()
                    .tint(Theme.accent)
                Text("Remind me")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(LocalizedStringKey(session?.phase == "before" ? "These peaches are lined up for tonight. Hear their voices when the window opens." : "You missed this hour — replay their voice intros here, then catch the next window live."))
                .font(.footnote)
                .foregroundStyle(.secondary)
            if let people = session?.people, !people.isEmpty {
                ForEach(people) { person in
                    if person.isLocked {
                        VoiceIntroCard(profile: person, continueTitle: "See profile") {
                            Task { await unlock(person) }
                        }
                    } else {
                        HStack {
                            VStack(alignment: .leading) {
                                Text("\(person.displayName), \(person.age)")
                                    .font(.headline)
                                Text(person.city).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(14)
                        .glassEffect(.regular, in: .rect(cornerRadius: 18))
                    }
                }
            } else {
                Text("No nearby people are lined up for the next hour.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func unlockedCard(_ profile: Profile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ProfileHeroCard(profile: profile, height: 400)
            HStack {
                Button("Pass") { Task { await pass(profile) } }
                    .buttonStyle(.glass)
                Spacer()
                Button("Like") { Task { await like(profile) } }
                    .buttonStyle(.glassProminent)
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
            if var current = session {
                if let idx = current.people.firstIndex(where: { $0.id == profile.id }) {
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
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func like(_ profile: Profile) async {
        do {
            let result = try await APIClient.shared.sessionLike(userId: profile.id)
            session = try await APIClient.shared.session()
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
