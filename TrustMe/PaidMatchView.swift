import SwiftUI
import CryptoKit

struct PaidMatchView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var wallet: WalletResponse?
    @State private var errorMessage: String?
    @State private var buying = false
    // Plus subscription pricing hidden for now; billing config kept for later.
    private let showSubscriptionCard = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if showSubscriptionCard {
                    subscriptionCard
                }
                NavigationLink {
                    PreferenceMatchView()
                } label: {
                    featureCard(
                        title: "Match by preferences",
                        detail: "Recommends adults from fields they filled in themselves, such as age, interests, and how they describe their own appearance.",
                        cost: wallet?.costs.preferenceMatch ?? 8
                    )
                }
                .buttonStyle(.plain)

                if wallet?.passEnabled == true {
                    PeachPassCard(quota: wallet?.passQuota) { updated in
                        wallet?.passQuota = updated
                    }
                }
                walletCard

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
        .navigationTitle("Love Match")
        .task { await load() }
        .task(id: wallet?.passQuota?.changesAt) {
            guard let quota = wallet?.passQuota else { return }
            do {
                try await quota.waitForChange()
                if !Task.isCancelled { await load() }
            } catch { /* Leaving the page cancels the refresh. */ }
        }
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
                    Button(buying ? "Adding…" : packButtonTitle(pack)) {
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

    private var subscriptionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Slap Peach Plus").font(.title3.bold())
                Spacer(minLength: 0)
                Text("Free during launch")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.peachDeep)
                    .editorTag()
            }
            Text("Likes and filters are free at launch. Peach Hour gives everyone 5 extra Slaps. No real payment is taken.")
                .font(.footnote)
                .foregroundStyle(Theme.ink.opacity(0.77))
            ForEach(wallet?.billing?.subscription.plans ?? []) { plan in
                HStack {
                    Text(LocalizedStringKey(plan.id == "yearly" ? "Yearly" : "Monthly")).font(.subheadline.bold())
                    Spacer(minLength: 0)
                    if plan.id == "yearly" {
                        Text("$\(String(format: "%.2f", plan.monthlyEquivalentUSD))/mo · $\(String(format: "%.2f", plan.priceUSD))/yr")
                            .font(.subheadline.weight(.semibold))
                    } else {
                        Text("$\(String(format: "%.2f", plan.priceUSD))/mo")
                            .font(.subheadline.weight(.semibold))
                    }
                    Text("Coming soon")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.ink.opacity(0.6))
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 24)
    }

    private func packButtonTitle(_ pack: DiamondPack) -> String {
        if let price = pack.priceUSD {
            return "\(pack.label) · $\(String(format: "%.2f", price)) · free demo"
        }
        return "Buy \(pack.label)"
    }

    private func load() async {
        let cache = AppSnapshots.shared
        let profile = session.me
        let generation = cache.generation
        let started = Date()
        if wallet == nil, let cached: (value: WalletResponse, savedAt: Date) = cache.read(.wallet, for: profile) {
            wallet = cached.value
        }
        do {
            let fresh = try await APIClient.shared.wallet()
            guard !Task.isCancelled, cache.generation == generation else { return }
            if let profile { cache.save(fresh, as: .wallet, for: AppSnapshots.Scope(profile: profile), since: started) }
            wallet = fresh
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

struct PreferenceMatchView: View {
    @EnvironmentObject private var session: SessionStore
    // Keep the operation ID through a timeout or restart, even when the
    // first request used up the balance. Do not persist profile fields.
    private var pendingKey: String {
        let fields = [session.me?.id ?? "", interestedIn.sorted().joined(separator: ","),
                      String(Int(minAge)), String(Int(maxAge)), String(Int(distance)), appearanceSelf]
                      + selectedInterests.sorted()
        let digest = SHA256.hash(data: Data(fields.joined(separator: "|").utf8))
        return "preference.pending." + Data(digest).base64EncodedString()
    }

    @State private var wallet: WalletResponse?
    @State private var quote: PaidQuote?
    @State private var interestedIn: Set<String> = []
    @State private var minAge = 18.0
    @State private var maxAge = 99.0
    @State private var distance = 25.0
    @State private var initialized = false
    @State private var appearanceSelf = ""
    @State private var selectedInterests: Set<String> = []
    @State private var result: PaidMatchResponse?
    @State private var confirm = false
    @State private var errorMessage: String?
    @State private var running = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                quoteCard
                if initialized { filters.disabled(running) }
                if UserDefaults.standard.string(forKey: pendingKey) != nil {
                    Button("重试上次匹配，不重复扣钻") { Task { await run() } }
                        .buttonStyle(.jellyPrimary)
                        .disabled(running)
                } else if quote?.locked == true {
                    lockedCard
                } else {
                    Button("Review cost") { confirm = true }
                        .buttonStyle(.jellyPrimary)
                        .disabled(quote == nil || running || !initialized || interestedIn.isEmpty || !session.canParticipate)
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
        .navigationTitle("Match by preferences")
        .task { await load() }
        .alert("Charge diamonds?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Confirm \(quote?.cost ?? 8) diamonds") {
                Task { await run() }
            }
        } message: {
            Text(PaidMatchCopy.display(quote?.message ?? "This uses self-reported adult profile fields. Cancel keeps your diamonds."))
        }
    }

    private var quoteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            EditorHeading("Match by preferences", icon: "heart.fill")
            Text("已带入你的偏好。调整只对本次有效，不影响日常推荐。双方都有定位才推荐，没有结果不扣钻。")
                .font(.footnote)
            Text(PaidMatchCopy.display(quote?.message ?? "Loading diamond cost…"))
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
            MeetingChoices(selection: $interestedIn)
            Text("Ages \(Int(minAge)) – \(Int(maxAge))")
            PreferenceTrack(bounds: 18...99, lower: $minAge, upper: $maxAge)
            HStack {
                Text("Distance")
                Spacer()
                Text("\(Int(distance)) miles").editorTag()
            }
            PreferenceTrack(bounds: 1...100, upper: $distance)
            Button("恢复我的偏好") { inheritPreferences() }
                .font(.footnote.bold())
            Picker("They describe themselves as", selection: $appearanceSelf) {
                Text("Any self-description").tag("")
                ForEach(wallet?.appearanceOptions ?? appearanceCatalog, id: \.self) { option in
                    Text(LocalizedStringKey(option.capitalized)).tag(option)
                }
            }
            Text("Interests they listed")
                .font(.subheadline.weight(.semibold))
            ForEach(wallet?.interestOptions ?? [], id: \.self) { interest in
                Toggle(isOn: Binding(
                    get: { selectedInterests.contains(interest) },
                    set: { on in
                        if on { selectedInterests.insert(interest) }
                        else { selectedInterests.remove(interest) }
                    }
                )) {
                    Text(LocalizedStringKey(interest.capitalized))
                }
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

    private func inheritPreferences() {
        guard let me = session.me, let prefs = me.preferences else { return }
        interestedIn = Set(prefs.interestedIn)
        minAge = Double(prefs.minAge)
        maxAge = Double(prefs.maxAge)
        distance = Double(prefs.maxDistanceMiles)
        selectedInterests = Set(me.interests ?? [])
        appearanceSelf = ""
        initialized = true
    }

    private func load() async {
        if !initialized { inheritPreferences() }
        let cache = AppSnapshots.shared
        let profile = session.me
        let generation = cache.generation
        let started = Date()
        if wallet == nil, let cached: (value: WalletResponse, savedAt: Date) = cache.read(.wallet, for: profile) {
            wallet = cached.value
        }
        do {
            let fresh = try await APIClient.shared.wallet()
            guard !Task.isCancelled, cache.generation == generation else { return }
            if let profile { cache.save(fresh, as: .wallet, for: AppSnapshots.Scope(profile: profile), since: started) }
            wallet = fresh
            quote = try await APIClient.shared.preferenceQuote()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func run() async {
        guard !running, initialized, !interestedIn.isEmpty, session.canParticipate else { return }
        running = true
        errorMessage = nil
        result = nil
        defer { running = false }
        let key = pendingKey
        let requestID = UserDefaults.standard.string(forKey: key) ?? UUID().uuidString
        UserDefaults.standard.set(requestID, forKey: key)
        do {
            let response = try await APIClient.shared.runPreferenceMatch(
                requestId: requestID,
                interestedIn: interestedIn.sorted(),
                minAge: Int(min(minAge, maxAge)),
                maxAge: Int(max(minAge, maxAge)),
                maxDistanceMiles: Int(distance),
                appearanceSelf: appearanceSelf,
                interests: selectedInterests.sorted()
            )
            UserDefaults.standard.removeObject(forKey: key)
            result = response
            session.me?.diamonds = response.diamonds
        } catch {
            if case APIClientError.rejectedMatch(_) = error {
                // A rejected confirmation (e.g. insufficient funds) must be
                // confirmed anew. Transport errors keep the same ID.
                UserDefaults.standard.removeObject(forKey: key)
            }
            errorMessage = error.localizedDescription
        }
        if let freshQuote = try? await APIClient.shared.preferenceQuote() { quote = freshQuote }
    }
}

@ViewBuilder
private func resultList(_ result: PaidMatchResponse) -> some View {
    VStack(alignment: .leading, spacing: 12) {
        Text(PaidMatchCopy.display(result.note))
            .font(.footnote)
            .foregroundStyle(Theme.ink.opacity(0.77))
        Text(String(format: String(localized: "%lld adults · charged %lld diamonds · %lld left"),
                    result.suggestions.count, result.cost, result.diamonds))
            .font(.subheadline.weight(.semibold))
        if result.suggestions.isEmpty {
            Text(result.cost == 0 ? "没有符合条件的人，本次未扣钻。可以调整条件或检查定位权限。" : "上次推荐的人已不可见，本次未重复扣钻。")
                .font(.footnote)
        }
        ForEach(result.suggestions) { suggestion in
            PaidSuggestionCard(suggestion: suggestion, requestId: result.requestId)
        }
    }
}

struct PaidSuggestionCard: View {
    let suggestion: PaidSuggestion
    let requestId: String?
    @State private var profile: Profile
    @StateObject private var player = VoicePlayer()
    @State private var unlockError: String?
    @State private var removed = false

    init(suggestion: PaidSuggestion, requestId: String?) {
        self.requestId = requestId
        self.suggestion = suggestion
        _profile = State(initialValue: suggestion.profile)
    }

    var body: some View {
        if !removed { suggestionCard }
    }

    private var suggestionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ProfileHeroCard(profile: profile, introFinished: !profile.isLocked, aspectRatio: 0.78)
            VoiceBar(player: player, profile: profile)
                .padding(.top, -VoiceBar.overlap)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    EditorHeading("Why this match", icon: "sparkles")
                    Spacer(minLength: 0)
                    SafetyMenu(userId: profile.id) {
                        player.stop()
                        removed = true
                    }
                    if let score = suggestion.score {
                        Text("契合度 \(Int(score.rounded()))")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Theme.peachDeep)
                            .editorTag()
                    }
                }
                ForEach(suggestion.reasons, id: \.self) { reason in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Theme.accent)
                        Text(PaidMatchCopy.display(reason)).font(.footnote)
                    }
                }
                if let unlockError {
                    Text(unlockError).foregroundStyle(.red).font(.footnote)
                    Button("重试解锁") { Task { await unlock() } }
                }
                Text("没有匹配结果不扣钻。")
                    .font(.caption)
                    .foregroundStyle(Theme.ink.opacity(0.77))
            }
        }
        .padding(16)
        .jellyGlass(cornerRadius: 24)
        .onChange(of: player.didPlay) { _, finished in
            if finished { Task { await unlock() } }
        }
        .onDisappear { player.stop() }
    }

    private func unlock() async {
        guard profile.isLocked else { return }
        do {
            profile = try await APIClient.shared.unlock(userId: profile.id, requestId: requestId)
            unlockError = nil
        } catch {
            unlockError = error.localizedDescription
        }
    }
}

enum PaidMatchCopy {
    static func display(_ text: String) -> String {
        if text.range(of: #"[\u4e00-\u9fff]"#, options: .regularExpression) != nil {
            return text
        }
        if text == "Recommendations use only adult profile fields people filled in themselves, such as age, interests, and how they describe their own appearance. Photos are not used. Scores weigh common interests, distance, profile completeness, and age closeness." {
            return "推荐只使用对方自己填写的成人资料，例如年龄、兴趣和外形自述。不使用照片。分数综合共同兴趣、距离、资料完整度和年龄接近程度。"
        }
        if text == "This uses self-reported adult profile fields. Cancel keeps your diamonds." {
            return String(localized: "This uses self-reported adult profile fields. Cancel keeps your diamonds.")
        }
        if text == "Loading diamond cost…" {
            return String(localized: "Loading diamond cost…")
        }
        if let translated = translateQuote(text) { return translated }
        if let translated = translateReason(text) { return translated }
        return text
    }

    private static func translateQuote(_ text: String) -> String? {
        let pattern = #"This action costs (\d+) diamonds\. You have (\d+)\. (Confirm to charge, or cancel to keep your diamonds\.|Not enough diamonds.*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges >= 4,
              let costRange = Range(match.range(at: 1), in: text),
              let haveRange = Range(match.range(at: 2), in: text) else { return nil }
        let cost = text[costRange]
        let have = text[haveRange]
        if text.contains("Confirm to charge") {
            return "本次需要 \(cost) 颗钻石。你现有 \(have) 颗。确认后扣费，取消则不扣。"
        }
        return "本次需要 \(cost) 颗钻石。你现有 \(have) 颗。钻石不足，请先补充。"
    }

    private static func translateReason(_ text: String) -> String? {
        let pairs: [(String, String)] = [
            ("Fit score ", "契合度 "),
            (" common interests: ", " 个："),
            ("Common interests: ", "共同兴趣："),
            ("No interests selected", "未选兴趣，兴趣项按中间分计算"),
            ("Distance unknown", "距离未知，距离项按中间分计算"),
            ("Profile completeness ", "资料完整度 "),
            ("Describes themselves as ", "外形自述："),
        ]
        var output = text
        var changed = false
        if output.hasPrefix("Fit score ") {
            output = output.replacingOccurrences(of: "Fit score ", with: "契合度 ")
            changed = true
        }
        if output.contains("common interest") {
            output = output.replacingOccurrences(of: "common interests", with: "共同兴趣")
            output = output.replacingOccurrences(of: "common interest", with: "共同兴趣")
            changed = true
        }
        for (english, chinese) in pairs where output.contains(english) {
            output = output.replacingOccurrences(of: english, with: chinese)
            changed = true
        }
        return changed ? output : nil
    }
}
