import SwiftUI

struct TonightView: View {
    @State private var session: SessionResponse?
    @State private var index = 0
    @State private var errorMessage: String?
    @State private var matched: Profile?
    @State private var loading = true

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
                        } else {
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
            .refreshable { await load() }
        }
    }

    private var windowCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(session?.open == true ? "The hour is open" : "The hour is closed")
                .font(.headline)
            Text("Nearby people share one hour every day: \(session?.label ?? "8:00–9:00 PM ET").")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if session?.open == true {
                Text("\(session?.people.count ?? 0) people in this round · \(remainingText)")
                    .font(.footnote)
            } else {
                Text(session?.closedMessage ?? "Come back when the next window opens.")
                    .font(.footnote)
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

    private var closedPeople: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(session?.phase == "before" ? "Who is lined up tonight" : "Who was in the round")
                .font(.headline)
            if let people = session?.people, !people.isEmpty {
                ForEach(people) { person in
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

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            session = try await APIClient.shared.session()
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
