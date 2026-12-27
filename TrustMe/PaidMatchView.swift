import SwiftUI

struct PaidMatchView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var wallet: WalletResponse?
    @State private var errorMessage: String?
    @State private var buying = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                walletCard
                NavigationLink {
                    AvatarMatchView()
                } label: {
                    featureCard(
                        title: "AI avatar match",
                        detail: "Looks at adult profile photos and suggests people to pair with. Cost is shown before any diamonds are charged.",
                        cost: wallet?.costs.avatarMatch ?? 12
                    )
                }
                .buttonStyle(.plain)

                NavigationLink {
                    PreferenceMatchView()
                } label: {
                    featureCard(
                        title: "Preference match",
                        detail: "爱好对对碰. Recommends adults from fields they filled in themselves, such as age, interests, and how they describe their own appearance.",
                        cost: wallet?.costs.preferenceMatch ?? 8
                    )
                }
                .buttonStyle(.plain)

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).font(.footnote)
                }
            }
            .padding(18)
            .padding(.bottom, 110)
        }
        .foregroundStyle(Theme.ink)
        .background(ScreenBackground(page: .premium))
        .environment(\.colorScheme, .light)
        .navigationTitle("Paid matches")
        .task { await load() }
        .refreshable { await load() }
    }

    private var walletCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                JellyOrb(icon: "diamond.fill", fill: true, size: 50)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Diamonds").font(.subheadline.bold())
                    Text("\(wallet?.diamonds ?? session.me?.diamonds ?? 0)")
                        .font(.largeTitle.bold())
                        .monospacedDigit()
                }
            }
            Text("Paid matches use diamonds. Demo packs add diamonds in this local app. No real payment is taken.")
                .font(.footnote)
                .foregroundStyle(Theme.ink.opacity(0.77))
            if let packs = wallet?.packs {
                ForEach(packs) { pack in
                    Button(buying ? "Adding…" : "Buy \(pack.label)") {
                        Task { await buy(pack) }
                    }
                    .buttonStyle(.jelly)
                    .disabled(buying)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 24)
    }

    private func featureCard(title: LocalizedStringKey, detail: LocalizedStringKey, cost: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.title3.bold())
                Spacer(minLength: 0)
                Text("\(cost) diamonds")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.peachDeep)
                    .editorTag()
                Image(systemName: "chevron.right").font(.caption.bold())
            }
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(Theme.ink.opacity(0.77))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 24)
    }

    private func load() async {
        do {
            wallet = try await APIClient.shared.wallet()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func buy(_ pack: DiamondPack) async {
        buying = true
        defer { buying = false }
        do {
            wallet = try await APIClient.shared.buyDiamonds(packId: pack.id)
            await session.refreshMe()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct AvatarMatchView: View {
    @State private var quote: PaidQuote?
    @State private var result: PaidMatchResponse?
    @State private var confirm = false
    @State private var errorMessage: String?
    @State private var running = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                quoteCard
                if quote?.locked == true {
                    lockedCard
                } else {
                    Button("Review cost") { confirm = true }
                        .buttonStyle(.jellyPrimary)
                        .disabled(quote == nil || running)
                }
                if let result {
                    resultList(result)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).font(.footnote)
                }
            }
            .padding(18)
            .padding(.bottom, 110)
        }
        .foregroundStyle(Theme.ink)
        .background(ScreenBackground(page: .premium))
        .environment(\.colorScheme, .light)
        .navigationTitle("AI avatar match")
        .task { await loadQuote() }
        .alert("Charge diamonds?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Confirm \(quote?.cost ?? 12) diamonds") {
                Task { await run() }
            }
        } message: {
            Text(LocalizedStringKey(quote?.message ?? "This paid action looks at profile photos. Cancel keeps your diamonds."))
        }
    }

    private var quoteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            EditorHeading("Cost before charging", icon: "diamond.fill")
            Text(LocalizedStringKey(quote?.message ?? "Loading diamond cost…"))
                .foregroundStyle(Theme.ink.opacity(0.77))
            Text("This compares adult profile photos for palette and lighting. It does not infer body type, marital status, or other sensitive traits.")
                .font(.footnote)
                .foregroundStyle(Theme.ink.opacity(0.77))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 24)
    }

    private var lockedCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Locked", systemImage: "lock.fill")
                .font(.headline)
            Text("Your diamond balance is too low for AI avatar match. Buy diamonds on Paid matches, then come back.")
                .foregroundStyle(Theme.ink.opacity(0.77))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 24)
    }

    private func loadQuote() async {
        do {
            quote = try await APIClient.shared.avatarQuote()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func run() async {
        running = true
        defer { running = false }
        do {
            result = try await APIClient.shared.runAvatarMatch()
            await loadQuote()
        } catch {
            errorMessage = error.localizedDescription
            await loadQuote()
        }
    }
}

struct PreferenceMatchView: View {
    @State private var wallet: WalletResponse?
    @State private var quote: PaidQuote?
    @State private var gender = "woman"
    @State private var minAge = 30.0
    @State private var maxAge = 40.0
    @State private var appearanceSelf = "slightly curvy"
    @State private var selectedInterests: Set<String> = []
    @State private var result: PaidMatchResponse?
    @State private var confirm = false
    @State private var errorMessage: String?
    @State private var running = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                quoteCard
                filters
                if quote?.locked == true {
                    lockedCard
                } else {
                    Button("Review cost") { confirm = true }
                        .buttonStyle(.jellyPrimary)
                        .disabled(quote == nil || running || Int(minAge) < 18)
                }
                if let result {
                    resultList(result)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).font(.footnote)
                }
            }
            .padding(18)
            .padding(.bottom, 110)
        }
        .foregroundStyle(Theme.ink)
        .background(ScreenBackground(page: .premium))
        .environment(\.colorScheme, .light)
        .navigationTitle("Preference match")
        .task { await load() }
        .alert("Charge diamonds?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Confirm \(quote?.cost ?? 8) diamonds") {
                Task { await run() }
            }
        } message: {
            Text(LocalizedStringKey(quote?.message ?? "This uses self-reported adult profile fields. Cancel keeps your diamonds."))
        }
    }

    private var quoteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            EditorHeading("爱好对对碰", icon: "heart.fill")
            Text(LocalizedStringKey(quote?.message ?? "Loading diamond cost…"))
                .foregroundStyle(Theme.ink.opacity(0.77))
            Text("Recommendations use only fields adults filled in themselves. Photos are not used to guess body type, marital status, or other sensitive traits. Ages stay 18 or older.")
                .font(.footnote)
                .foregroundStyle(Theme.ink.opacity(0.77))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 24)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Show me", selection: $gender) {
                ForEach(GenderOption.allCases) { option in
                    Text(LocalizedStringKey(option.label)).tag(option.rawValue)
                }
            }
            Text("Ages \(Int(minAge)) – \(Int(maxAge))")
            Slider(value: $minAge, in: 18...70, step: 1)
                .sensoryFeedback(.selection, trigger: Int(minAge))
            Slider(value: $maxAge, in: 18...70, step: 1)
                .sensoryFeedback(.selection, trigger: Int(maxAge))
            Picker("They describe themselves as", selection: $appearanceSelf) {
                Text("Any self-description").tag("")
                ForEach(wallet?.appearanceOptions ?? ["slightly curvy"], id: \.self) { option in
                    Text(LocalizedStringKey(option.capitalized)).tag(option)
                }
            }
            Text("Interests they listed")
                .font(.subheadline.weight(.semibold))
            ForEach(wallet?.interestOptions ?? [], id: \.self) { interest in
                Toggle(interest.capitalized, isOn: Binding(
                    get: { selectedInterests.contains(interest) },
                    set: { on in
                        if on { selectedInterests.insert(interest) }
                        else { selectedInterests.remove(interest) }
                    }
                ))
            }
        }
        .padding(18)
        .jellyGlass(cornerRadius: 24)
    }

    private var lockedCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Locked", systemImage: "lock.fill")
                .font(.headline)
            Text("Your diamond balance is too low for preference match. Buy diamonds on Paid matches, then come back.")
                .foregroundStyle(Theme.ink.opacity(0.77))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 24)
    }

    private func load() async {
        do {
            wallet = try await APIClient.shared.wallet()
            quote = try await APIClient.shared.preferenceQuote()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func run() async {
        running = true
        defer { running = false }
        do {
            result = try await APIClient.shared.runPreferenceMatch(
                gender: gender,
                minAge: Int(min(minAge, maxAge)),
                maxAge: Int(max(minAge, maxAge)),
                appearanceSelf: appearanceSelf,
                interests: Array(selectedInterests)
            )
            quote = try await APIClient.shared.preferenceQuote()
        } catch {
            errorMessage = error.localizedDescription
            quote = try? await APIClient.shared.preferenceQuote()
        }
    }
}

@ViewBuilder
private func resultList(_ result: PaidMatchResponse) -> some View {
    VStack(alignment: .leading, spacing: 12) {
        Text(LocalizedStringKey(result.note))
            .font(.footnote)
            .foregroundStyle(Theme.ink.opacity(0.77))
        Text("\(result.suggestions.count) adults · charged \(result.cost) diamonds · \(result.diamonds) left")
            .font(.subheadline.weight(.semibold))
        ForEach(result.suggestions) { suggestion in
            PaidSuggestionCard(suggestion: suggestion)
        }
    }
}

struct PaidSuggestionCard: View {
    let suggestion: PaidSuggestion
    @State private var profile: Profile

    init(suggestion: PaidSuggestion) {
        self.suggestion = suggestion
        _profile = State(initialValue: suggestion.profile)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if profile.isLocked {
                VoiceIntroCard(profile: profile) {
                    Task { await unlock() }
                }
            } else {
                HStack(spacing: 12) {
                    GlassAvatar(profile: profile, diameter: 70)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(profile.displayName), \(profile.age)")
                            .font(.headline)
                        Text(profile.city).foregroundStyle(Theme.ink.opacity(0.77))
                        if let appearance = profile.appearanceSelf, !appearance.isEmpty {
                            Text("Describes themselves as \(appearance)")
                                .font(.footnote)
                        }
                    }
                    Spacer()
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                EditorHeading("Why this match", icon: "sparkles")
                ForEach(suggestion.reasons, id: \.self) { reason in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Theme.accent)
                        Text(LocalizedStringKey(reason)).font(.footnote)
                    }
                }
                Text("You only pay when you confirm. Cancel keeps your diamonds.")
                    .font(.caption)
                    .foregroundStyle(Theme.ink.opacity(0.77))
            }
        }
        .padding(16)
        .jellyGlass(cornerRadius: 24)
    }

    private func unlock() async {
        if let unlocked = try? await APIClient.shared.unlock(userId: profile.id) {
            profile = unlocked
        }
    }
}
