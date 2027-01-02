import BackgroundTasks
import Foundation

enum SnapshotResource: Hashable {
    case discover, pulse, matches, likes, wallet, mass, drop
    case chat(String)

    var key: String {
        switch self {
        case .discover: return "discover"
        case .pulse: return "pulse"
        case .matches: return "matches"
        case .likes: return "likes"
        case .wallet: return "wallet"
        case .mass: return "mass"
        case .drop: return "drop"
        case .chat(let id): return "chat/" + id
        }
    }
}

@MainActor
final class AppSnapshots {
    static let shared = AppSnapshots()

    struct Scope: Codable, Hashable {
        let userID: String
        let preferences: Preferences?
        let legalVersion: String?
        let timezone: String
        let server: URL

        init(profile: Profile) {
            userID = profile.id
            preferences = profile.preferences
            legalVersion = profile.legal?.version
            timezone = TimeZone.autoupdatingCurrent.identifier
            server = APIConfig.baseURL
        }
    }

    private struct Entry: Codable {
        let data: Data
        let savedAt: Date
    }

    private struct Store: Codable {
        let scope: Scope
        var entries: [String: Entry] = [:]
    }

    private let file: URL
    private var store: Store?
    private(set) var generation = 0

    private init() {
        let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        file = directory.appendingPathComponent("slappeach-snapshots-v1.json")
        if let bytes = try? Data(contentsOf: file) {
            store = try? JSONDecoder().decode(Store.self, from: bytes)
        }
        // The old Discover cache was neither account-scoped nor time-limited.
        try? FileManager.default.removeItem(at: directory.appendingPathComponent("peach-deck-cache.json"))
    }

    func read<Value: Decodable>(_ resource: SnapshotResource, for profile: Profile?) -> (value: Value, savedAt: Date)? {
        let now = Date()
        guard let profile, profile.legal?.accepted == true,
              let store, store.scope == Scope(profile: profile),
              let entry = store.entries[resource.key],
              entry.savedAt <= now, now.timeIntervalSince(entry.savedAt) < 1_800,
              let value = try? JSONDecoder().decode(Value.self, from: entry.data) else { return nil }
        return (value, entry.savedAt)
    }

    func save<Value: Encodable>(_ value: Value, as resource: SnapshotResource,
                                for scope: Scope, since start: Date) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        saveData(data, as: resource, for: scope, since: start)
    }

    func saveData(_ data: Data, as resource: SnapshotResource, for scope: Scope, since start: Date) {
        guard data.count < 1_000_000 else { return }
        var current = store ?? Store(scope: scope)
        if current.scope != scope { current = Store(scope: scope) }
        if let old = current.entries[resource.key] {
            guard old.savedAt <= start else { return }
            if old.data == data, start.timeIntervalSince(old.savedAt) < 60 { return }
        }
        current.entries[resource.key] = Entry(data: data, savedAt: start)
        current.entries = current.entries.filter { Date().timeIntervalSince($0.value.savedAt) < 1_800 }
        let chats = current.entries.filter { $0.key.hasPrefix("chat/") }
            .sorted { $0.value.savedAt > $1.value.savedAt }
        for chat in chats.dropFirst(3) { current.entries.removeValue(forKey: chat.key) }
        store = current
        persist()
    }

    func removePerson(_ id: String) {
        generation += 1
        if let entry = store?.entries[SnapshotResource.discover.key],
           let deck = try? JSONDecoder().decode(DiscoverResponse.self, from: entry.data),
           let data = try? JSONEncoder().encode(DiscoverResponse(
               quota: deck.quota, mode: deck.mode, profiles: deck.profiles.filter { $0.id != id })) {
            store?.entries[SnapshotResource.discover.key] = Entry(data: data, savedAt: entry.savedAt)
        }
        store?.entries.removeValue(forKey: SnapshotResource.pulse.key)
        store?.entries.removeValue(forKey: SnapshotResource.likes.key)
        persist()
    }

    func invalidate(_ resources: SnapshotResource...) {
        generation += 1
        for resource in resources { store?.entries.removeValue(forKey: resource.key) }
        persist()
    }

    func clear() {
        generation += 1
        store = nil
        try? FileManager.default.removeItem(at: file)
    }

    private func persist() {
        guard let store, let data = try? JSONEncoder().encode(store) else { return }
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

@MainActor
enum SlapPeachRefresh {
    static let identifier = "app.trustme.TrustMe.refresh"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date().addingTimeInterval(15 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // Disabled Background App Refresh and scheduling limits are handled
            // by the same cache-first, foreground refresh on the next launch.
        }
    }

    static func cancel() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
    }

    static func run(session: SessionStore) async {
        guard let credential = session.token, let account = session.me,
              account.legal?.accepted == true else { return }
        schedule()

        let api = APIClient.shared
        let cache = AppSnapshots.shared
        let generation = cache.generation
        let start = Date()
        guard let refreshed = try? await api.me(), !Task.isCancelled,
              session.token == credential, session.me == account,
              cache.generation == generation, refreshed.id == account.id else { return }
        session.me = refreshed
        guard refreshed.legal?.accepted == true else { return }

        let scope = AppSnapshots.Scope(profile: refreshed)
        let writeGeneration = cache.generation
        async let pulseRead = try? api.session(prefetch: true)
        async let matchesRead = try? api.matches()
        async let likesRead = try? api.likes()
        async let walletRead = try? api.wallet(prefetch: true)
        async let massRead = try? api.massSnapshot()
        let (pulse, matches, likes, wallet, mass) = await (pulseRead, matchesRead, likesRead, walletRead, massRead)

        func valid() -> Bool {
            !Task.isCancelled && session.token == credential && cache.generation == writeGeneration
                && session.me.map(AppSnapshots.Scope.init(profile:)) == scope
        }
        guard valid() else { return }
        if let pulse {
            cache.save(pulse, as: .pulse, for: scope, since: start)
            if refreshed.canParticipate {
                cache.save(DiscoverResponse(quota: pulse.quota, mode: "swipe", profiles: pulse.people),
                           as: .discover, for: scope, since: start)
            }
        }
        if let matches { cache.save(matches, as: .matches, for: scope, since: start) }
        if let likes { cache.save(likes, as: .likes, for: scope, since: start) }
        if let wallet { cache.save(wallet, as: .wallet, for: scope, since: start) }
        if let mass { cache.saveData(mass, as: .mass, for: scope, since: start) }

        // Load text snapshots before media within the system's refresh budget.
        // Polling here never acknowledges messages.
        let recent = (matches ?? []).filter { $0.lastMessage != nil }
            .sorted { ($0.lastMessage?.createdAt ?? "") > ($1.lastMessage?.createdAt ?? "") }
        for match in recent.prefix(2) {
            guard valid() else { return }
            if let chat = try? await api.chat(matchId: match.id, after: nil, recent: true), valid() {
                cache.save(chat, as: .chat(match.id), for: scope, since: start)
            }
        }
        if pulse?.dropAvailable == true, valid(),
           let drop = try? await api.peachDrop(["action": "snapshot"]), valid(), drop.audio == nil {
            cache.save(drop, as: .drop, for: scope, since: start)
        }
        if let cover = pulse?.people.first?.avatarUrl, valid() {
            _ = await PhotoDiskCache.shared.image(for: cover)
        }
    }
}
