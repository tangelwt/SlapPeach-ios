import SwiftUI

struct TonightView: View {
    @State private var session: SessionResponse?
    @State private var index = 0
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true
    @State private var joined = false
    @State private var loadedAt = Date()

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
                        header
                        windowCard
                        nearbyRow
                        if !joined {
                            Button {
                                joined = true
                            } label: {
                                Text(session?.open == true ? "I'm In" : "I'm In when it opens")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.jellyPrimary)
                            .disabled(session?.open != true)
                        } else if loading {
                            ProgressView("Loading tonight's hour")
                                .tint(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 20)
                        } else if session?.open == true, let profile = current {
                            if profile.isLocked {
                                VoiceIntroCard(profile: profile) {
                                    Task { await unlock(profile) }
                                }
                            } else {
                                unlockedCard(profile)
                            }
                        } else if session?.open == true {
                            emptyHour
                        } else {
                            closedPeople
                        }
                        if let errorMessage {
                            Text(errorMessage).foregroundStyle(.white).font(.footnote)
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
            .toolbar(.hidden, for: .navigationBar)
            .task { await load() }
            .refreshable { await load() }
        }
    }

    private var header: some View {
        HStack {
            SlapPeachWordmark()
            Spacer()
            if session?.open == true {
                Text("LIVE")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.peachGradient))
                    .overlay { Capsule().stroke(Color.white.opacity(0.7), lineWidth: 1.2) }
                    .shadow(color: Theme.accent.opacity(0.45), radius: 8, y: 3)
            }
        }
    }

    private var windowCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nearby hour")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Nearby people share one hour every day: \(session?.label ?? "8:00–9:00 PM ET")")
                .font(.subheadline)
                .foregroundStyle(Theme.ink.opacity(0.72))
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(countdownText(now: context.date))
                    .font(.system(size: 52, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity)
            }
            Group {
                if session?.open == true {
                    Text("\(session?.people.count ?? 0) people nearby tonight")
                } else {
                    Text(session?.closedMessage ?? "Come back when the next window opens.")
                }
            }
            .font(.footnote)
            .foregroundStyle(Theme.ink.opacity(0.7))
            .frame(maxWidth: .infinity)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 28)
    }

    private var nearbyRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nearby tonight")
                .font(.headline)
                .foregroundStyle(.white)
            if let people = session?.people, !people.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(people.filter { $0.age >= 18 }) { person in
                            NearbyAvatarBubble(profile: person)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } else {
                Text("No nearby people are lined up for the next hour.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    private var emptyHour: some View {
        VStack(spacing: 8) {
            Text("Nobody left in this hour")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("You have seen everyone who is nearby tonight.")
                .font(.subheadline)
                .foregroundStyle(Theme.ink.opacity(0.7))
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .jellyGlass(cornerRadius: 24)
    }

    private func countdownText(now: Date) -> String {
        let elapsed = Int(now.timeIntervalSince(loadedAt))
        let seconds = max(0, (session?.remainingSeconds ?? 0) - elapsed)
        if session?.open != true {
            return session?.label ?? "8:00 PM"
        }
        if seconds <= 0 { return "60:00" }
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private var closedPeople: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(session?.phase == "before" ? "Who is lined up tonight" : "Who was in the round")
                .font(.headline)
                .foregroundStyle(.white)
            if let people = session?.people, !people.isEmpty {
                ForEach(people.filter { $0.age >= 18 }) { person in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(person.displayName), \(person.age)")
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                            Text(person.city).foregroundStyle(Theme.ink.opacity(0.7))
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
            ProfileHeroCard(profile: profile, height: 400)
            HStack {
                Button("Pass") { Task { await pass(profile) } }
                    .buttonStyle(.jelly)
                Spacer()
                Button("Slap") { Task { await like(profile) } }
                    .buttonStyle(.jellyPrimary)
            }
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
