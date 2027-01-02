import Foundation

enum APIClientError: LocalizedError {
    case message(String)
    case invalidResponse
    case sessionExpired
    case rejectedMatch(String)

    var errorDescription: String? {
        switch self {
        case .message(let text): return NSLocalizedString(text, comment: "")
        case .rejectedMatch(let text): return text
        case .sessionExpired: return "登录已失效，请重新登录。"
        case .invalidResponse: return String(localized: "The server returned an unexpected response.")
        }
    }
}

struct PhotoUpdate: Decodable {
    let photos: [Photo]
    // Older versions of the upload endpoint only return photos.
    let profileComplete: Bool?
    let profileMissing: [String]?
    let onboardingComplete: Bool?
}

final class APIClient {
    static let shared = APIClient()
    private let tokenLock = NSLock()
    private var credential: String?
    var token: String? {
        get { tokenLock.withLock { credential } }
        set { tokenLock.withLock { credential = newValue } }
    }
    @MainActor var onSessionExpired: ((String) -> Void)?
    @MainActor var onReviewRequired: ((String) -> Void)?

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    func legalRelease() async throws -> LegalRelease {
        try await get("/legal")
    }

    func submitLegal(_ choice: LegalChoice) async throws -> LegalReceipt {
        try await post("/me/legal", body: choice.payload)
    }

    func withdrawMatching() async throws -> LegalReceipt {
        try await post("/me/legal/withdraw", body: ["confirm": true])
    }

    func signUp(email: String, password: String, emailCode: String, displayName: String, birthdate: String, gender: String, interestedIn: [String], legal: LegalChoice) async throws -> AuthResponse {
        try await post("/auth/signup", body: [
            "legal": legal.payload,
            "email": email,
            "password": password,
            "emailCode": emailCode,
            "displayName": displayName,
            "birthdate": birthdate,
            "gender": gender,
            "interestedIn": interestedIn,
        ])
    }

    func signIn(email: String, password: String) async throws -> AuthResponse {
        try await post("/auth/signin", body: ["email": email, "password": password])
    }

    /// Email verification-code sign-in for an existing account. Returns the
    /// same session response as password sign-in, so the legal-review gate
    /// in RootView applies identically. An unregistered email or a wrong
    /// code surfaces as the server's error message.
    func emailLogin(email: String, code: String) async throws -> AuthResponse {
        try await post("/auth/email-login", body: ["email": email, "code": code])
    }

    /// Sends a 6-digit verification code ("signup", "reset", "delete" or
    /// "login" purpose). For "login", an unregistered email returns an
    /// error telling the user to create an account first.
    func sendEmailCode(email: String, purpose: String) async throws {
        let _: EmptyResponse = try await post("/auth/email-code",
                                              body: ["email": email, "purpose": purpose])
    }

    func resetPassword(email: String, code: String, newPassword: String) async throws {
        let _: EmptyResponse = try await post("/auth/reset-password", body: [
            "email": email, "code": code, "newPassword": newPassword,
        ])
    }

    /// Apple/Google identity-token sign-in. A first-time identity returns
    /// `.needsProfile`; resubmit with the profile fields to create the account.
    func oauthSignIn(provider: String, identityToken: String, displayName: String? = nil,
                     profile: [String: Any]? = nil) async throws -> OAuthSignInResult {
        var body: [String: Any] = ["identityToken": identityToken]
        // Apple only returns fullName on first authorization and its
        // id_token has no name claim, so the app forwards it explicitly.
        if let displayName, !displayName.isEmpty { body["displayName"] = displayName }
        if let profile { body.merge(profile) { _, new in new } }
        var request = try makeRequest(path: "/auth/\(provider)", method: "POST")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIClientError.invalidResponse }
        if http.statusCode == 428,
           let pending = try? decoder.decode(OAuthNeedsProfile.self, from: data) {
            return .needsProfile(email: pending.email, displayName: pending.displayName)
        }
        // The verified email already owns a password account. The server
        // never merges on email alone; the user proves ownership with the
        // original password, then we resubmit with linkPassword.
        if http.statusCode == 409,
           let pending = try? decoder.decode(OAuthNeedsLink.self, from: data), pending.needsLink {
            return .needsLink(email: pending.email)
        }
        try await validate(data, response, request: request)
        do { return .signedIn(try decoder.decode(AuthResponse.self, from: data)) }
        catch { throw APIClientError.invalidResponse }
    }

    func signOut() async {
        _ = try? await post("/auth/signout", body: [:] as [String: String]) as EmptyResponse
    }

    /// Permanently deletes the signed-in account (Apple requires an
    /// in-app deletion flow). Password accounts confirm with `password`;
    /// passwordless Apple/Google accounts confirm with the 6-digit email
    /// `code` sent for the "delete" purpose. Exactly one is sent.
    func deleteAccount(password: String?, code: String?) async throws {
        var body: [String: String] = [:]
        if let password, !password.isEmpty { body["password"] = password }
        if let code, !code.isEmpty { body["code"] = code }
        let _: EmptyResponse = try await send(path: "/me/account", method: "DELETE", body: body)
    }

    func me() async throws -> Profile {
        try await get("/me")
    }

    func updateProfile(_ payload: [String: Any]) async throws -> Profile {
        try await patch("/me", body: payload)
    }

    func widenPreferences() async throws -> Profile {
        try await patch("/me/preferences", body: [
            "minAge": 18, "maxAge": 99, "maxDistanceMiles": 100,
            "confirmRanges": false,
        ] as [String: Any])
    }

    func updatePreferences(_ preferences: Preferences) async throws -> Profile {
        try await patch("/me/preferences", body: [
            "minAge": preferences.minAge,
            "maxAge": preferences.maxAge,
            "maxDistanceMiles": preferences.maxDistanceMiles,
            "interestedIn": preferences.interestedIn,
            "confirmRanges": true,
        ])
    }

    /// Uploads a coarse location (rounded to ~100 m by the caller) so
    /// the backend can compute real distances. The response body is
    /// unused, so any 2xx body shape is accepted.
    func updateLocation(latitude: Double, longitude: Double) async throws {
        let _: EmptyResponse = try await post("/me/location", body: [
            "latitude": latitude,
            "longitude": longitude,
        ])
    }

    func uploadPhoto(data: Data, mime: String) async throws -> PhotoUpdate {
        try await post("/me/photos", body: [
            "data": data.base64EncodedString(),
            "mime": mime,
        ])
    }

    func deletePhoto(id: String) async throws -> PhotoUpdate {
        let update: PhotoUpdate = try await send(path: "/me/photos/\(id)", method: "DELETE", body: nil)
        guard !update.photos.contains(where: { $0.id == id }) else {
            throw APIClientError.invalidResponse
        }
        return update
    }

    func uploadVoice(data: Data, seconds: Double) async throws -> Profile {
        try await post("/me/voice", body: [
            "data": data.base64EncodedString(),
            "seconds": seconds,
        ])
    }

    func session(locationPending: Bool = false, prefetch: Bool = false) async throws -> SessionResponse {
        if prefetch { return try await get("/prefetch/session") }
        return try await get(locationPending ? "/session?locationPending=1" : "/session")
    }

    // Playback has already downloaded the intro using the current session.
    func unlock(userId: String, requestId: String? = nil) async throws -> Profile {
        let body = requestId.map { ["requestId": $0] } ?? [:]
        return try await post("/users/\(userId)/unlock", body: body)
    }

    func authorizedMediaRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let origin = APIConfig.baseURL
        if url.host == origin.host, url.scheme == origin.scheme, url.port == origin.port, let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    func presence(foreground: Bool) async throws {
        let _: OkResponse = try await post("/presence", body: ["foreground": foreground])
    }

    func sessionLike(userId: String) async throws -> LikeResponse {
        try await post("/session/\(userId)/like", body: ["targetType": "voice"])
    }

    func sessionPass(userId: String) async throws {
        let _: OkResponse = try await post("/session/\(userId)/pass", body: [:] as [String: String])
    }

    func discoverDeck(mode: String, locationPending: Bool = false) async throws -> DiscoverResponse {
        let suffix = locationPending ? "&locationPending=1" : ""
        return try await get("/discover?mode=\(mode)\(suffix)")
    }

    func discover(mode: String) async throws -> [Profile] {
        let response = try await discoverDeck(mode: mode)
        return response.profiles
    }

    func like(userId: String, comment: String? = nil, targetType: String? = nil, targetId: String? = nil) async throws -> LikeResponse {
        var body: [String: Any] = [:]
        if let comment, !comment.isEmpty { body["comment"] = comment }
        if let targetType { body["targetType"] = targetType }
        if let targetId { body["targetId"] = targetId }
        let login = token
        let response: LikeResponse = try await post("/discover/\(userId)/like", body: body)
        await MainActor.run {
            if self.token == login { AppSnapshots.shared.removePerson(userId) }
        }
        return response
    }

    func pass(userId: String) async throws {
        let login = token
        let _: OkResponse = try await post("/discover/\(userId)/pass", body: [:] as [String: String])
        await MainActor.run {
            if self.token == login { AppSnapshots.shared.removePerson(userId) }
        }
    }

    func likes() async throws -> [IncomingLike] {
        let response: LikesResponse = try await get("/likes")
        return response.likes
    }

    func matches() async throws -> [MatchSummary] {
        let response: MatchesResponse = try await get("/matches")
        return response.matches
    }

    func chat(matchId: String, after: String?, recent: Bool = false) async throws -> ChatResponse {
        if recent { return try await get("/prefetch/matches/\(matchId)/messages") }
        let query = after.map { "?after=\($0)" } ?? ""
        return try await get("/matches/\(matchId)/messages\(query)")
    }

    func acknowledge(matchId: String, through id: String) async throws {
        let _: OkResponse = try await post("/matches/\(matchId)/read", body: ["through": id])
    }

    func deleteMessage(matchId: String, messageId: String) async throws {
        let login = token
        let _: EmptyResponse = try await send(
            path: "/matches/\(matchId)/messages/\(messageId)", method: "DELETE", body: nil)
        await MainActor.run {
            if self.token == login { AppSnapshots.shared.invalidate(.chat(matchId), .matches) }
        }
    }

    func sendMessage(matchId: String, body: String) async throws -> ChatMessage {
        try await post("/matches/\(matchId)/messages", body: ["body": body])
    }

    func sendAttachment(matchId: String, filename: String, data: Data, caption: String? = nil) async throws -> ChatMessage {
        var request = try makeRequest(path: "/matches/\(matchId)/attachments", method: "POST")
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.setValue(String(data.count), forHTTPHeaderField: "Content-Length")
        request.setValue(filename.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
                         forHTTPHeaderField: "X-File-Name")
        if let caption, !caption.isEmpty {
            request.setValue(caption.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
                             forHTTPHeaderField: "X-Caption")
        }
        let (result, response) = try await URLSession.shared.upload(for: request, from: data)
        try await validate(result, response, request: request)
        return try decoder.decode(ChatMessage.self, from: result)
    }

    func attachment(matchId: String, messageId: String) async throws -> Data {
        var request = try makeRequest(path: "/matches/\(matchId)/attachments/\(messageId)", method: "GET")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        try await validate(data, response, request: request)
        return data
    }

    func unmatch(matchId: String) async throws {
        let login = token
        let _: OkResponse = try await post("/matches/\(matchId)/unmatch", body: [:] as [String: String])
        await MainActor.run {
            if self.token == login { AppSnapshots.shared.clear() }
        }
    }

    func block(userId: String) async throws {
        let login = token
        let _: OkResponse = try await post("/users/\(userId)/block", body: [:] as [String: String])
        await MainActor.run {
            if self.token == login { AppSnapshots.shared.clear() }
        }
    }

    func billingConfig() async throws -> BillingConfig {
        try await get("/billing/config")
    }

    func wallet(prefetch: Bool = false) async throws -> WalletResponse {
        try await get(prefetch ? "/prefetch/wallet" : "/wallet")
    }

    /// The read-only snapshot may be cached. State, watch and key responses
    /// go through a different path and never write private credentials to disk.
    func massSnapshot() async throws -> Data {
        guard let credential = token else { throw APIClientError.sessionExpired }
        var request = try makeRequest(path: "/mass", method: "POST")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["action": "snapshot", "version": 2])
        let (data, response) = try await URLSession.shared.data(for: request)
        try await validate(data, response, request: request)
        let snapshot = try decoder.decode(MassState.self, from: data)
        guard token == credential, snapshot.key == nil else {
            throw APIClientError.invalidResponse
        }
        return data
    }

    func peachPass(_ action: String, id: String? = nil) async throws -> PeachQuota {
        var body = ["action": action]
        body["offerId"] = id
        return try await post("/peach/pass", body: body)
    }

    func peachDrop(_ input: [String: String]) async throws -> DropState {
        try await post("/peach/drop", body: input)
    }

    func mass(_ action: String, _ fields: [String: Any] = [:]) async throws -> MassState {
        guard let session = token else { throw APIClientError.sessionExpired }
        let response: MassState = try await massResponse(action, fields)
        guard token == session else { throw APIClientError.sessionExpired }
        return response
    }

    func massThread(_ room: String, before: String?) async throws -> MassThreadPage {
        guard let session = token else { throw APIClientError.sessionExpired }
        var fields: [String: Any] = ["room": room]
        if let before { fields["before"] = before }
        let page: MassThreadPage = try await massResponse("thread", fields)
        try Task.checkCancellation()
        guard token == session else { throw APIClientError.sessionExpired }
        return page
    }

    // A scene response is never applied as MassState.
    func openIsland(_ town: TownCapability) async throws -> TownScene {
        struct Entry: Decodable { let placeRef: String }
        guard town.islandPreview, let session = token else { throw APIClientError.invalidResponse }
        let entry: Entry = try await massResponse("town_open", ["townVersion": 1])
        try Task.checkCancellation()
        guard token == session,
              let camera = try await townScene(town, placeRef: entry.placeRef),
              let frame = camera.frame(), frame.scene.environmentId == "peach_island",
              token == session else { throw APIClientError.invalidResponse }
        return frame.scene
    }

    func townScene(_ town: TownCapability?, placeRef: String) async throws -> TownCamera? {
        guard let fields = town?.sceneFields(placeRef: placeRef), let session = token else { return nil }
        let scene: TownScene = try await massResponse("town_scene", fields)
        guard token == session else { return nil }
        return TownCamera(scene: scene, placeRef: placeRef)
    }

    // The local island can only call these actions with its own active place reference.
    func islandAction(_ action: String, fields: [String: Any], scene: TownScene) async throws -> String {
        let permitted = ["town_join", "town_home", "town_edit", "town_restore", "town_consent", "town_propose",
                         "town_cancel", "town_review", "town_queue", "town_district", "town_avatar"]
        guard permitted.contains(action), scene.isCurrent(at: Date()), let session = token,
              JSONSerialization.isValidJSONObject(fields) else { throw APIClientError.invalidResponse }
        var body = fields
        body["action"] = action
        body["version"] = 2
        body["townVersion"] = 1
        body["placeRef"] = scene.placeRef
        var request = try makeRequest(path: "/mass", method: "POST")
        guard request.value(forHTTPHeaderField: "Authorization") == "Bearer " + session else {
            throw APIClientError.sessionExpired
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        try Task.checkCancellation()
        guard token == session, scene.isCurrent(at: Date()) else { throw APIClientError.sessionExpired }
        do {
            try await validate(data, response, request: request)
        } catch {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 503
            return "{\"error\":\(status)}"
        }
        return "{\"result\":" + String(decoding: data, as: UTF8.self) + "}"
    }

    private func massResponse<T: Decodable>(_ action: String, _ fields: [String: Any]) async throws -> T {
        var body = fields
        body["action"] = action
        body["version"] = 2
        return try await post("/mass", body: body)
    }

    func buyDiamonds(packId: String) async throws -> WalletResponse {
        try await post("/wallet/buy", body: ["packId": packId])
    }

    func preferenceQuote() async throws -> PaidQuote {
        try await get("/paid/preference/quote")
    }

    func runPreferenceMatch(requestId: String, interestedIn: [String], minAge: Int, maxAge: Int, maxDistanceMiles: Int, appearanceSelf: String, interests: [String]) async throws -> PaidMatchResponse {
        try await post("/paid/preference/run", body: [
            "confirm": true,
            "requestId": requestId,
            "interestedIn": interestedIn,
            "maxDistanceMiles": maxDistanceMiles,
            "minAge": minAge,
            "maxAge": maxAge,
            "appearanceSelf": appearanceSelf,
            "interests": interests,
        ])
    }

    func report(userId: String, reason: String, details: String) async throws {
        let login = token
        let _: OkResponse = try await post("/users/\(userId)/report", body: [
            "reason": reason,
            "details": details,
        ])
        await MainActor.run {
            if self.token == login { AppSnapshots.shared.clear() }
        }
    }

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try await send(path: path, method: "GET", body: nil)
    }

    private func post<T: Decodable>(_ path: String, body: Any) async throws -> T {
        try await send(path: path, method: "POST", body: body)
    }

    private func patch<T: Decodable>(_ path: String, body: Any) async throws -> T {
        try await send(path: path, method: "PATCH", body: body)
    }

    private func makeRequest(path: String, method: String) throws -> URLRequest {
        guard let url = URL(string: path, relativeTo: APIConfig.baseURL) else {
            throw APIClientError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(TimeZone.autoupdatingCurrent.identifier, forHTTPHeaderField: "X-Time-Zone")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        // Sign-out must carry the session token or the server cannot revoke
        // it; other /auth/ calls are unauthenticated by design.
        if (!path.hasPrefix("/auth/") || path == "/auth/signout"), let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func validate(_ data: Data, _ response: URLResponse, request: URLRequest) async throws {
        guard let http = response as? HTTPURLResponse else { throw APIClientError.invalidResponse }
        if !(200...299).contains(http.statusCode) {
            if let apiError = try? decoder.decode(APIErrorBody.self, from: data) {
                if http.statusCode == 428, request.url?.path != "/me",
                   let auth = request.value(forHTTPHeaderField: "Authorization"), auth.hasPrefix("Bearer ") {
                    let token = String(auth.dropFirst(7))
                    await MainActor.run { self.onReviewRequired?(token) }
                }
                // An expired authenticated request, never a proxy/network error
                // or a failed login attempt. Discard stale responses after a switch.
                if http.statusCode == 401, apiError.error == "Sign in required",
                   let auth = request.value(forHTTPHeaderField: "Authorization"),
                   auth.hasPrefix("Bearer ") {
                    let expired = String(auth.dropFirst(7))
                    await MainActor.run { self.onSessionExpired?(expired) }
                    throw APIClientError.sessionExpired
                }
                if request.url?.path == "/paid/preference/run", [400, 402, 409].contains(http.statusCode) {
                    throw APIClientError.rejectedMatch(apiError.error)
                }
                throw APIClientError.message(apiError.error)
            }
            throw APIClientError.message(String(localized: "Request failed (\(http.statusCode))."))
        }
    }

    private func send<T: Decodable>(path: String, method: String, body: Any?) async throws -> T {
        var request = try makeRequest(path: path, method: method)
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        try await validate(data, response, request: request)
        if T.self == EmptyResponse.self {
            return EmptyResponse() as! T
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIClientError.invalidResponse
        }
    }
}

private struct OkResponse: Decodable {
    private enum CodingKeys: CodingKey { case ok }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        guard try values.decode(Bool.self, forKey: .ok) else {
            throw APIClientError.invalidResponse
        }
    }
}
private struct EmptyResponse: Codable {}

enum OAuthSignInResult {
    case signedIn(AuthResponse)
    case needsProfile(email: String, displayName: String)
    case needsLink(email: String)
}

private struct OAuthNeedsProfile: Decodable {
    let needsProfile: Bool
    let email: String
    let displayName: String
}

private struct OAuthNeedsLink: Decodable {
    let needsLink: Bool
    let email: String
}
