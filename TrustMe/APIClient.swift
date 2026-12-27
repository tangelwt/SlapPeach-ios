import Foundation

enum APIClientError: LocalizedError {
    case message(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .message(let text): return NSLocalizedString(text, comment: "")
        case .invalidResponse: return String(localized: "The server returned an unexpected response.")
        }
    }
}

final class APIClient {
    static let shared = APIClient()
    var token: String?

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    func signUp(email: String, password: String, displayName: String, birthdate: String, gender: String, interestedIn: [String]) async throws -> AuthResponse {
        try await post("/auth/signup", body: [
            "email": email,
            "password": password,
            "displayName": displayName,
            "birthdate": birthdate,
            "gender": gender,
            "interestedIn": interestedIn,
        ])
    }

    func signIn(email: String, password: String) async throws -> AuthResponse {
        try await post("/auth/signin", body: ["email": email, "password": password])
    }

    func signOut() async {
        _ = try? await post("/auth/signout", body: [:] as [String: String]) as EmptyResponse
        token = nil
    }

    func me() async throws -> Profile {
        try await get("/me")
    }

    func updateProfile(_ payload: [String: Any]) async throws -> Profile {
        try await patch("/me", body: payload)
    }

    func updatePreferences(_ preferences: Preferences) async throws -> Profile {
        try await patch("/me/preferences", body: [
            "minAge": preferences.minAge,
            "maxAge": preferences.maxAge,
            "maxDistanceMiles": preferences.maxDistanceMiles,
            "interestedIn": preferences.interestedIn,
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

    func uploadPhoto(data: Data, mime: String) async throws -> [Photo] {
        struct PhotoUploadResponse: Codable { let photos: [Photo] }
        let response: PhotoUploadResponse = try await post("/me/photos", body: [
            "data": data.base64EncodedString(),
            "mime": mime,
        ])
        return response.photos
    }

    func uploadVoice(data: Data, seconds: Double) async throws -> Profile {
        try await post("/me/voice", body: [
            "data": data.base64EncodedString(),
            "seconds": seconds,
        ])
    }

    func session() async throws -> SessionResponse {
        try await get("/session")
    }

    /// Fetch the intro file first so the backend can record the listen,
    /// then unlock. Call this only after playback has finished.
    func unlock(userId: String, voiceUrl: String?) async throws -> Profile {
        try await requestVoiceIntro(voiceUrl)
        return try await post("/users/\(userId)/unlock", body: [:] as [String: String])
    }

    /// Loads `voiceUrl` exactly as returned, including any `?access=` query.
    func requestVoiceIntro(_ urlString: String?) async throws {
        guard let urlString, let url = APIConfig.mediaURL(urlString) else {
            throw APIClientError.message(String(localized: "Listen to their intro before unlocking"))
        }
        var request = authorizedMediaRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(data, response)
    }

    /// Photo and voice files are fetched with the signed-in session so
    /// the app keeps working if the backend requires auth for media.
    func authorizedMediaRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    func mediaHeaders() -> [String: String] {
        guard let token else { return [:] }
        return ["Authorization": "Bearer \(token)"]
    }

    func sessionLike(userId: String) async throws -> LikeResponse {
        try await post("/session/\(userId)/like", body: ["targetType": "voice"])
    }

    func sessionPass(userId: String) async throws {
        let _: OkResponse = try await post("/session/\(userId)/pass", body: [:] as [String: String])
    }

    func discover(mode: String) async throws -> [Profile] {
        let response: DiscoverResponse = try await get("/discover?mode=\(mode)")
        return response.profiles
    }

    func like(userId: String, comment: String? = nil, targetType: String? = nil, targetId: String? = nil) async throws -> LikeResponse {
        var body: [String: Any] = [:]
        if let comment, !comment.isEmpty { body["comment"] = comment }
        if let targetType { body["targetType"] = targetType }
        if let targetId { body["targetId"] = targetId }
        return try await post("/discover/\(userId)/like", body: body)
    }

    func pass(userId: String) async throws {
        let _: OkResponse = try await post("/discover/\(userId)/pass", body: [:] as [String: String])
    }

    func likes() async throws -> [IncomingLike] {
        let response: LikesResponse = try await get("/likes")
        return response.likes
    }

    func matches() async throws -> [MatchSummary] {
        let response: MatchesResponse = try await get("/matches")
        return response.matches
    }

    func chat(matchId: String) async throws -> ChatResponse {
        try await get("/matches/\(matchId)/messages")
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
        try validate(result, response)
        return try decoder.decode(ChatMessage.self, from: result)
    }

    func attachment(matchId: String, messageId: String) async throws -> Data {
        var request = try makeRequest(path: "/matches/\(matchId)/attachments/\(messageId)", method: "GET")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(data, response)
        return data
    }

    func unmatch(matchId: String) async throws {
        let _: OkResponse = try await post("/matches/\(matchId)/unmatch", body: [:] as [String: String])
    }

    func block(userId: String) async throws {
        let _: OkResponse = try await post("/users/\(userId)/block", body: [:] as [String: String])
    }

    func billingConfig() async throws -> BillingConfig {
        try await get("/billing/config")
    }

    func wallet() async throws -> WalletResponse {
        try await get("/wallet")
    }

    func buyDiamonds(packId: String) async throws -> WalletResponse {
        try await post("/wallet/buy", body: ["packId": packId])
    }

    func preferenceQuote() async throws -> PaidQuote {
        try await get("/paid/preference/quote")
    }

    func runPreferenceMatch(gender: String, minAge: Int, maxAge: Int, appearanceSelf: String, interests: [String]) async throws -> PaidMatchResponse {
        try await post("/paid/preference/run", body: [
            "confirm": true,
            "gender": gender,
            "minAge": minAge,
            "maxAge": maxAge,
            "appearanceSelf": appearanceSelf,
            "interests": interests,
        ])
    }

    func report(userId: String, reason: String, details: String) async throws {
        let _: OkResponse = try await post("/users/\(userId)/report", body: [
            "reason": reason,
            "details": details,
        ])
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
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func validate(_ data: Data, _ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw APIClientError.invalidResponse }
        if !(200...299).contains(http.statusCode) {
            if let apiError = try? decoder.decode(APIErrorBody.self, from: data) {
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
        try validate(data, response)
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

private struct OkResponse: Codable { let ok: Bool? }
private struct EmptyResponse: Codable {}
