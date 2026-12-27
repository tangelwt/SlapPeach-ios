import SwiftUI
import UIKit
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var nearbyPeople: [Profile] {
        (session?.people ?? []).filter { $0.age >= 18 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.teal
                    .overlay { Image("TonightWater").resizable().scaledToFill() }
                    .clipped()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        header
                        titleBlock
                        windowCard
                        if let session {
                            avatarRow
                            // Always show the people list below nearby avatars,
                            // open or closed, so it can be seen while polishing UI.
                            closedPeople
                            if let errorMessage {
                                Text(errorMessage).foregroundStyle(.white).font(.footnote)
                            }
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
        VStack(spacing: 5) {
            if let session {
                windowLabels(session)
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
        .background { TonightCountdownGlass() }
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
                    Label("Start slapping", systemImage: "hand.raised.fill")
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

    private func countdown(_ remaining: Int, open: Bool) -> some View {
        let fraction = min(1, CGFloat(remaining) / (open ? 3600 : 86400))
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
            Text(LocalizedStringKey(session?.phase == "open" ? "Who is in tonight" : session?.phase == "before" ? "Who is lined up tonight" : "Replay: who was in the round"))
                .font(.headline)
                .foregroundStyle(.white)
            Text(LocalizedStringKey(session?.phase == "open" ? "These peaches are nearby tonight. Hear their voices, then start slapping." : session?.phase == "before" ? "These peaches are lined up for tonight. Hear their voices when the window opens." : "You missed this hour — replay their voice intros here, then catch the next window live."))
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

/// Keep the art outside the per-second timeline. The center lets the
/// scrolling backdrop show through while the corners retain their highlights.
private struct TonightCountdownGlass: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let shape = RoundedRectangle(cornerRadius: 36, style: .circular)

    // The approved 1635 × 962 artwork includes a margin of wallpaper.
    // Sample only the inside of the rim, once, at four source pixels per point.
    // Nine-slice caps protect the top-left glint and the lower-right wave.
    private static let reflections: Image? = {
        let panel = CGRect(x: 56, y: 123, width: 1523, height: 708)
        guard let pixels = UIImage(named: "TonightGlass")?.cgImage?.cropping(to: panel) else {
            return nil
        }
        return Image(decorative: pixels, scale: 4)
            .resizable(capInsets: EdgeInsets(top: 46, leading: 76, bottom: 67, trailing: 116))
    }()

    var body: some View {
        ZStack {
            if reduceTransparency {
                shape.fill(Theme.tealDeep)
                GlassRim(shape: shape, width: 2)
            } else {
                shape.fill(.white.opacity(0.03))
                    .glassEffect(.clear, in: shape)
                    .environment(\.colorScheme, .light)
                if let reflections = Self.reflections {
                    reflections
                        .mask { reflectionMask }
                        .clipShape(shape)
                }
            }
        }
        .shadow(color: Theme.lagoon.opacity(0.15), radius: 8, y: 5)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var reflectionMask: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: .white, location: 0.05),
                .init(color: .white.opacity(0.85), location: 0.15),
                .init(color: .white.opacity(0.18), location: 0.39),
                .init(color: .white.opacity(0.18), location: 0.83),
                .init(color: .white, location: 1)
            ], startPoint: .leading, endPoint: .trailing)
            LinearGradient(stops: [
                .init(color: .white, location: 0),
                .init(color: .clear, location: 0.11),
                .init(color: .clear, location: 0.85),
                .init(color: .white, location: 1)
            ], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [.white, .clear], center: UnitPoint(x: 0.93, y: 0.84),
                           startRadius: 42, endRadius: 112)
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
