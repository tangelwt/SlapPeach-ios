import SwiftUI
import UserNotifications

struct TonightView: View {
    /// Jumps to the Discover swipe deck. Tonight only owns the clock;
    /// picking people happens one card at a time there.
    var onStartSlapping: () -> Void = {}
    @State private var session: SessionResponse?
    @State private var errorMessage: String?
    @State private var loading = true
    @AppStorage("tonightReminder") private var reminderOn = false

    private var nearbyPeople: [Profile] {
        (session?.people ?? []).filter { $0.age >= 18 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        windowCard
                        avatarRow
                        if session != nil, session?.open != true {
                            // Closed window: replay + reminder stay
                            // reachable without joining first.
                            closedPeople
                        }
                        if let errorMessage {
                            Text(errorMessage).foregroundStyle(.red).font(.footnote)
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 120)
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
            if session?.open == true {
                Button {
                    onStartSlapping()
                } label: {
                    Label("Start slapping", systemImage: "hand.raised.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
            } else if session != nil {
                Button {
                    reminderOn.toggle()
                } label: {
                    Label(reminderOn ? "Reminder on" : "Remind me",
                          systemImage: reminderOn ? "bell.badge.fill" : "bell.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)
                .controlSize(.large)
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

    /// Who is in tonight, as one compact avatar row. No big cards
    /// here: swiping people one by one lives on Discover.
    private var avatarRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Near you").font(.headline)
                Spacer()
                Text("\(nearbyPeople.count) people nearby • tonight only")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if loading && nearbyPeople.isEmpty {
                ProgressView("Loading tonight's hour")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else if nearbyPeople.isEmpty {
                Text("No nearby people are lined up for the next hour.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(nearbyPeople) { person in
                            VStack(spacing: 5) {
                                if let photo = person.photos.first {
                                    RemotePhoto(url: photo.url)
                                        .frame(width: 54, height: 54)
                                        .clipShape(Circle())
                                } else {
                                    Text(String(person.displayName.prefix(1)))
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 54, height: 54)
                                        .background(Circle().fill(Theme.accent))
                                }
                                Text("\(person.displayName.split(separator: " ").first.map(String.init) ?? person.displayName), \(max(person.age, 18))")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                            }
                            .frame(width: 68)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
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
            if !nearbyPeople.isEmpty {
                ForEach(nearbyPeople) { person in
                    TonightReplayRow(profile: person) {
                        Task { await unlock(person) }
                    }
                }
            } else {
                Text("No nearby people are lined up for the next hour.")
                    .foregroundStyle(.secondary)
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
                    .lineLimit(1)
                Text(profile.city)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if profile.isLocked {
                if player.didPlay {
                    Button("See profile") {
                        player.stop()
                        onUnlock()
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.small)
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
                    }
                    .buttonStyle(.glass)
                    .disabled(profile.voiceUrl == nil)
                    .accessibilityLabel(player.isPlaying ? "Pause intro for \(profile.displayName)" : "Play intro for \(profile.displayName)")
                }
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .onDisappear { player.stop() }
    }

    @ViewBuilder
    private var avatar: some View {
        if let photo = profile.photos.first {
            RemotePhoto(url: photo.url)
                .frame(width: 42, height: 42)
                .clipShape(Circle())
        } else {
            Text(String(profile.displayName.prefix(1)))
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Theme.accent))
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
