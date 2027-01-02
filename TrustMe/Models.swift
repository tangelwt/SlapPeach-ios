import Foundation

struct Photo: Codable, Identifiable, Hashable {
    let id: String
    let url: String
    let position: Int
}

struct Prompt: Codable, Identifiable, Hashable {
    let id: String
    let question: String
    let answer: String
    let position: Int
    /// Real counts from prompt likes on the backend; nil on old payloads.
    var likeCount: Int? = nil
    var commentCount: Int? = nil
}

struct Preferences: Codable, Hashable {
    var minAge: Int
    var maxAge: Int
    var maxDistanceMiles: Int
    var interestedIn: [String]
}

struct LegalRelease: Decodable {
    let version: String
}

struct LegalStatus: Codable, Hashable {
    let version: String
    let accepted: Bool
}

struct LegalReceipt: Decodable {
    let legal: LegalStatus
}

struct LegalChoice {
    let version: String
    let agreed: Bool
    let matching: Bool
    var payload: [String: Any] {
        ["version": version, "termsAccepted": agreed, "privacyAcknowledged": agreed,
         "matchingConsent": matching]
    }
}

struct Profile: Codable, Identifiable, Hashable {
    let id: String
    var quota: PeachQuota?
    var legal: LegalStatus?
    var displayName: String
    var age: Int
    var gender: String
    var interestedIn: [String]
    var bio: String
    var job: String
    var city: String
    var distanceMiles: Int?
    var photos: [Photo]
    var prompts: [Prompt]
    var email: String?
    var birthdate: String?
    var profileComplete: Bool?
    var profileMissing: [String]?
    var onboardingComplete: Bool?
    var preferencesConfigured: Bool?
    var datingGoal: String?
    var canParticipate: Bool {
        profileComplete == true && voiceUrl != nil && !photos.isEmpty && (profileMissing?.isEmpty ?? true)
    }
    var missingProfileItems: [String] {
        if let profileMissing { return profileMissing }
        var missing: [String] = []
        if displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { missing.append("name") }
        if birthdate == nil || age < 18 { missing.append("birthdate") }
        if !["woman", "man", "nonbinary"].contains(gender) { missing.append("gender") }
        if interestedIn.isEmpty { missing.append("interestedIn") }
        if photos.isEmpty { missing.append("photo") }
        if voiceUrl == nil { missing.append("voice") }
        return missing
    }
    func completionHint(missing: [String]? = nil) -> String {
        let chinese = Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true
        let photo = photos.isEmpty ? (chinese ? "照片" : "photo") :
            (chinese ? "首张照片不可用，请删除后更换" : "first photo unavailable, please replace it")
        let labels = ["name": chinese ? "名字" : "name",
                      "birthdate": chinese ? "出生日期" : "birthdate",
                      "gender": chinese ? "性别" : "gender",
                      "interestedIn": chinese ? "想认识谁" : "who you want to meet",
                      "photo": photo, "voice": chinese ? "语音介绍" : "voice intro"]
        let items = (missing ?? missingProfileItems).map { labels[$0] ?? $0 }
        guard !items.isEmpty else {
            return chinese ? "请检查资料、首张照片和语音介绍，保存后再试。" :
                "Check your profile, first photo and voice intro, then save and try again."
        }
        let text = items.joined(separator: chinese ? "、" : ", ")
        return chinese ? "开始交友前还需补齐：\(text)" : "Before you start, please check: \(text)"
    }
    var preferences: Preferences?
    var locked: Bool?
    var voiceUrl: String?
    var voiceSeconds: Double?
    var diamonds: Int?
    var subscription: SubscriptionState?
    var appearanceSelf: String?
    var interests: [String]?

    var isLocked: Bool { locked == true }

    /// Unified avatar URL: always the original first photo. The
    /// voice-first veil is a client-side gaussian layer over the
    /// original on the big card only; small avatars show it as-is.
    var avatarUrl: String? { photos.first?.url }
}

struct AuthResponse: Codable {
    let token: String
    let user: Profile
}

// Only the server issues allowances. Optional during a staggered upgrade.
struct PeachQuota: Codable, Hashable {
    var passUntil: String?
    var passAvailable: Bool?
    var offerId: String?
    let dailyLimit: Int
    let welcomeBonus: Int
    let bonusLeft: Int
    let hourBonus: Int
    let remaining: Int
    let peopleLimit: Int
    let issued: Int
    let hourActive: Bool
    let serverNow: String
    let changesAt: String
    let resetsAt: String

    static func date(_ string: String?) -> Date? {
        guard let string else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }

    func waitForChange() async throws {
        guard let start = Self.date(serverNow), let end = Self.date(changesAt) else { return }
        try await Task.sleep(for: .seconds(max(1, end.timeIntervalSince(start) + 0.25)))
    }
}

struct DiscoverResponse: Codable {
    var quota: PeachQuota?
    let mode: String
    let profiles: [Profile]
}

struct LikeResponse: Codable {
    let matched: Bool
    let match: MatchSummary?
}

struct MatchSummary: Codable, Identifiable, Hashable {
    let id: String
    let profile: Profile
    var createdAt: String?
    var lastMessage: LastMessage?
    var online: Bool?
    var unreadCount: Int?
}

struct LastMessage: Codable, Hashable {
    let body: String
    let createdAt: String
    let fromMe: Bool
}

struct MatchesResponse: Codable {
    let matches: [MatchSummary]
}

struct IncomingLike: Codable, Identifiable, Hashable {
    var id: String { profile.id }
    let profile: Profile
    let comment: String?
    let targetType: String?
}

struct LikesResponse: Codable {
    let likes: [IncomingLike]
}

struct ChatMessage: Codable, Identifiable, Hashable {
    let id: String
    var attachmentBytes: Int?
    var caption: String?
    let body: String
    let createdAt: String
    let fromMe: Bool
}

struct ChatResponse: Codable {
    let matchId: String
    let profile: Profile
    let messages: [ChatMessage]
    var deletedIds: [String]?
}

struct SessionResponse: Codable {
    var dropAvailable: Bool?
    var quota: PeachQuota?
    var serverNow: String?
    var intervalSeconds: Int?
    var resetsAt: String?
    let open: Bool
    let phase: String?
    let timezone: String
    let label: String
    let startsAt: String
    let endsAt: String
    let nextStartsAt: String
    let remainingSeconds: Int
    let people: [Profile]
    let closedMessage: String
}

struct DiamondPack: Codable, Identifiable, Hashable {
    let id: String
    let diamonds: Int
    let label: String
    var priceUSD: Double? = nil
    var productId: String? = nil
}

/// Billing hooks: placeholder pricing and free-period entitlements.
/// Real Apple In-App Purchase is not wired up yet.
struct SubscriptionState: Codable, Hashable {
    let status: String
    var plan: String? = nil
    var productId: String? = nil
    var expiresAt: String? = nil
}

struct SubscriptionPlan: Codable, Identifiable, Hashable {
    let id: String
    let productId: String
    let priceUSD: Double
    let period: String
    let monthlyEquivalentUSD: Double
}

struct BillingSubscription: Codable, Hashable {
    let status: String
    var plan: String? = nil
    var productId: String? = nil
    var expiresAt: String? = nil
    let plans: [SubscriptionPlan]
}

struct Entitlements: Codable, Hashable {
    let seeWhoLikesYou: Bool
    let filters: Bool
    let tonightPriority: Bool
}

struct BillingConfig: Codable, Hashable {
    let currency: String
    let realPaymentsEnabled: Bool
    let freePeriod: Bool
    let subscription: BillingSubscription
    let entitlements: Entitlements
    let diamondPacks: [DiamondPack]
    let costs: PaidCosts
}

struct PaidCosts: Codable, Hashable {
    let preferenceMatch: Int
}

struct WalletResponse: Codable {
    var passEnabled: Bool?
    var passQuota: PeachQuota?
    let diamonds: Int
    let costs: PaidCosts
    let packs: [DiamondPack]
    let appearanceOptions: [String]
    let interestOptions: [String]
    let demoPurchase: Bool?
    let purchased: Int?
    var billing: BillingConfig? = nil
}

struct PaidQuote: Codable {
    let kind: String
    let cost: Int
    let diamonds: Int
    let canAfford: Bool
    let locked: Bool
    let message: String
}

struct PaidScoreBreakdown: Codable, Hashable {
    let interests: Double
    let distance: Double
    let profileCompleteness: Double
    let age: Double
}

struct PaidSuggestion: Codable, Identifiable, Hashable {
    var id: String { profile.id }
    let profile: Profile
    let score: Double?
    let scoreBreakdown: PaidScoreBreakdown?
    let commonInterests: [String]?
    let distanceMiles: Int?
    let profileCompletenessPercent: Int?
    let reasons: [String]
}

struct PaidMatchResponse: Codable {
    var requestId: String?
    let kind: String
    let cost: Int
    let diamonds: Int
    let note: String
    let suggestions: [PaidSuggestion]
}

struct APIErrorBody: Codable {
    let error: String
    let locked: Bool?
    let cost: Int?
    let diamonds: Int?
}

enum GenderOption: String, CaseIterable, Identifiable {
    case woman, man, nonbinary
    var id: String { rawValue }
    var label: String {
        switch self {
        case .woman: return "Woman"
        case .man: return "Man"
        case .nonbinary: return "Nonbinary"
        }
    }
}

enum APIConfig {
    // Debug stays on the local backend. Release and phone builds use
    // TRUSTME_API_BASE_URL in Info.plist (https://slappeach.dyxyz.top).
    // TestFlight can still override that key at archive time (see TESTFLIGHT.md).
    static let liveBaseURL = URL(string: "https://slappeach.dyxyz.top")!
    static let localDebugBaseURL = URL(string: "http://127.0.0.1:8787")!

    static let baseURL: URL = {
        #if DEBUG
        return localDebugBaseURL
        #else
        if let raw = Bundle.main.object(forInfoDictionaryKey: "TRUSTME_API_BASE_URL") as? String,
           let url = URL(string: raw), url.scheme == "https" {
            return url
        }
        return liveBaseURL
        #endif
    }()

    /// Photo and voice payloads may be absolute HTTPS URLs or paths.
    static func mediaURL(_ raw: String) -> URL? {
        if let url = URL(string: raw), url.scheme != nil {
            return url
        }
        return URL(string: raw, relativeTo: baseURL)?.absoluteURL
    }
}

let appearanceCatalog = [
    "petite",
    "slim",
    "athletic",
    "average",
    "curvy",
    "broad",
]

let interestCatalog = [
    "cooking",
    "hiking",
    "museums",
    "live music",
    "books",
    "fitness",
    "travel",
    "photography",
    "food",
    "trivia",
]

let promptCatalog = [
    "A perfect Sunday",
    "I'm looking for",
    "The way to win me over",
    "Typical Saturday",
    "I geek out on",
]
