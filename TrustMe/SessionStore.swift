import Foundation
import Security
import SwiftUI

@MainActor
final class SessionStore: ObservableObject {
    @Published var token: String?
    @Published var me: Profile? {
        didSet {
            Self.cacheProfile(me)
            if oldValue?.id != me?.id || oldValue?.preferences != me?.preferences
                || oldValue?.legal != me?.legal || oldValue?.canParticipate != me?.canParticipate {
                AppSnapshots.shared.clear()
            }
            if me?.legal?.accepted != true { SlapPeachRefresh.cancel() }
        }
    }
    @Published var isBusy = false
    @Published var errorMessage: String?
    @Published var bootstrapped = false

    @Published var restoreError: String?
    /// Set when Apple/Google verified a new identity that still needs the
    /// birthdate/gender/preference steps before the account is created.
    @Published var pendingOAuth: PendingOAuth?
    /// Set when the verified Apple/Google email already owns a password
    /// account; linking needs the original password as ownership proof.
    @Published var pendingLink: PendingLink?

    struct PendingOAuth {
        let provider: String
        let identityToken: String
        let email: String
        let displayName: String
    }

    struct PendingLink {
        let provider: String
        let identityToken: String
        let email: String
    }
    private let tokenKey = "trustme.token"
    private static let profileCacheKey = "trustme.cachedProfile"

    private static func cacheProfile(_ profile: Profile?) {
        if let profile, let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: profileCacheKey)
        } else if profile == nil {
            UserDefaults.standard.removeObject(forKey: profileCacheKey)
        }
    }
    /// Generation of the current auth attempt. Cancelling (backing out of
    /// sign-up, dismissing the link sheet) bumps it, so a request that was
    /// already in flight cannot sign the user in after they cancelled:
    /// its late result is stale and dropped.
    private var authGeneration = 0

    private func beginAuthAttempt() -> Int {
        authGeneration += 1
        return authGeneration
    }

    private func isCurrentAttempt(_ generation: Int) -> Bool {
        generation == authGeneration
    }

    var isSignedIn: Bool { token != nil && me != nil }
    var canParticipate: Bool { me?.canParticipate == true }
    var needsOnboarding: Bool { (me?.onboardingComplete ?? me?.profileComplete) != true }

    init() {
        // Restore the local session synchronously so launch goes straight
        // home (or straight to sign-in) with no loading spinner; the
        // server confirmation runs in the background via bootstrap().
        if let existing = try? LoginKeychain.read() {
            token = existing
        } else {
            token = UserDefaults.standard.string(forKey: tokenKey)
        }
        if token != nil {
            APIClient.shared.token = token
            if let data = UserDefaults.standard.data(forKey: Self.profileCacheKey) {
                me = try? JSONDecoder().decode(Profile.self, from: data)
            }
        }
        bootstrapped = true
        APIClient.shared.onReviewRequired = { [weak self] credential in
            guard let self, self.token == credential else { return }
            self.me?.legal = nil
        }
        APIClient.shared.onSessionExpired = { [weak self] expired in
            guard let self, self.token == expired else { return }
            self.signOutLocally()
        }
    }

    func bootstrap() async {
        guard !isBusy else { return }
        isBusy = true
        restoreError = nil
        defer { isBusy = false }
        do {
            // Remove the old plaintext value only after successful migration.
            if let existing = try LoginKeychain.read() {
                // Migrate the existing device-only item once the user unlocks.
                try? LoginKeychain.enableBackgroundAccess()
                token = existing
            } else if let legacy = UserDefaults.standard.string(forKey: tokenKey) {
                try LoginKeychain.write(legacy)
                token = legacy
            }
            UserDefaults.standard.removeObject(forKey: tokenKey)
            guard let token else { return }
            APIClient.shared.token = token
            let current = try await APIClient.shared.me()
            guard token == self.token else { return }
            me = current
        } catch APIClientError.sessionExpired {
            // The API client has already invalidated the matching session.
        } catch {
            // Auth failure already signed out via onSessionExpired and
            // RootView falls back to sign-in. A transient network error
            // keeps the cached home screen; only surface the retry
            // screen when there is no cached profile to show.
            if me == nil { restoreError = error.localizedDescription }
        }
    }

    func signIn(email: String, password: String) async {
        await authenticate {
            try await APIClient.shared.signIn(email: email, password: password)
        }
    }

    /// Email verification-code sign-in. Goes through the same authenticate
    /// path as password sign-in, so token storage and the legal-review
    /// gate behave identically.
    func signInWithEmailCode(email: String, code: String) async {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        await authenticate {
            try await APIClient.shared.emailLogin(email: email, code: code)
        }
    }

    /// Last successful code send per "purpose|email". Kept here (not in the
    /// code field's local state) so the 60-second resend countdown survives
    /// toggling sign-in mode or leaving and re-entering the screen.
    @Published private(set) var emailCodeSentAt: [String: Date] = [:]
    private var emailCodeInFlight: Set<String> = []

    private func emailCodeKey(email: String, purpose: String) -> String {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return "\(purpose)|\(normalized)"
    }

    /// Seconds left before another code may be sent to this email.
    func emailCodeCooldown(email: String, purpose: String) -> Int {
        guard let sentAt = emailCodeSentAt[emailCodeKey(email: email, purpose: purpose)] else { return 0 }
        return max(0, 60 - Int(Date().timeIntervalSince(sentAt)))
    }

    /// Returns true when the code was sent; errorMessage explains failures.
    /// A second send for the same email/purpose is refused while one is in
    /// flight and for 60 seconds after a successful send, even if the
    /// caller is a freshly rebuilt view with no local countdown state.
    func sendEmailCode(email: String, purpose: String) async -> Bool {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = emailCodeKey(email: email, purpose: purpose)
        guard !emailCodeInFlight.contains(key),
              emailCodeCooldown(email: email, purpose: purpose) == 0 else { return false }
        emailCodeInFlight.insert(key)
        defer { emailCodeInFlight.remove(key) }
        errorMessage = nil
        do {
            try await APIClient.shared.sendEmailCode(email: email, purpose: purpose)
            emailCodeSentAt[key] = Date()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func resetPassword(email: String, code: String, newPassword: String) async -> Bool {
        errorMessage = nil
        do {
            try await APIClient.shared.resetPassword(email: email, code: code, newPassword: newPassword)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func signUp(email: String, password: String, emailCode: String, displayName: String, birthdate: Date, gender: String, interestedIn: [String], legal: LegalChoice) async {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        await authenticate {
            try await APIClient.shared.signUp(
                email: email,
                password: password,
                emailCode: emailCode,
                displayName: displayName,
                birthdate: formatter.string(from: birthdate),
                gender: gender,
                interestedIn: interestedIn, legal: legal
            )
        }
    }

    func oauthSignIn(provider: String, identityToken: String, displayName: String? = nil) async {
        // A fresh attempt supersedes any abandoned one.
        let generation = beginAuthAttempt()
        pendingOAuth = nil
        pendingLink = nil
        isBusy = true
        errorMessage = nil
        defer { if isCurrentAttempt(generation) { isBusy = false } }
        do {
            let result = try await APIClient.shared.oauthSignIn(
                provider: provider, identityToken: identityToken, displayName: displayName)
            guard isCurrentAttempt(generation) else { return }
            switch result {
            case .signedIn(let response):
                try applyAuth(response)
            case .needsProfile(let email, let name):
                pendingOAuth = PendingOAuth(provider: provider, identityToken: identityToken,
                                            email: email, displayName: name)
            case .needsLink(let email):
                pendingLink = PendingLink(provider: provider, identityToken: identityToken,
                                          email: email)
            }
        } catch {
            if isCurrentAttempt(generation) {
                errorMessage = error.localizedDescription
            }
        }
    }

    func linkOAuth(password: String) async {
        guard let pending = pendingLink else { return }
        let generation = beginAuthAttempt()
        isBusy = true
        errorMessage = nil
        defer { if isCurrentAttempt(generation) { isBusy = false } }
        do {
            let result = try await APIClient.shared.oauthSignIn(
                provider: pending.provider, identityToken: pending.identityToken,
                profile: ["linkPassword": password])
            // Cancelled while the bind request was in flight: the late
            // success must not sign the user in anyway.
            guard isCurrentAttempt(generation) else { return }
            if case .signedIn(let response) = result {
                pendingLink = nil
                try applyAuth(response)
            }
        } catch {
            if isCurrentAttempt(generation) {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// Leaving the third-party sign-up flow abandons the pending identity;
    /// re-entering registration must start clean, not reuse a stale token.
    func cancelPendingOAuth() {
        // Invalidate any in-flight auth request first: its late result
        // (even a success) belongs to the abandoned attempt.
        authGeneration += 1
        pendingOAuth = nil
        isBusy = false
    }

    func cancelPendingLink() {
        authGeneration += 1
        pendingLink = nil
        isBusy = false
    }

    func completeOAuthSignUp(displayName: String, birthdate: Date, gender: String, interestedIn: [String], legal: LegalChoice) async {
        guard let pending = pendingOAuth else { return }
        let generation = beginAuthAttempt()
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        isBusy = true
        errorMessage = nil
        defer { if isCurrentAttempt(generation) { isBusy = false } }
        do {
            let result = try await APIClient.shared.oauthSignIn(
                provider: pending.provider, identityToken: pending.identityToken,
                profile: ["displayName": displayName,
                          "birthdate": formatter.string(from: birthdate),
                          "gender": gender, "interestedIn": interestedIn, "legal": legal.payload])
            // Backed out while the create request was in flight: drop the
            // late result instead of completing sign-in after cancellation.
            guard isCurrentAttempt(generation) else { return }
            if case .signedIn(let response) = result {
                pendingOAuth = nil
                try applyAuth(response)
            }
        } catch {
            if isCurrentAttempt(generation) {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func applyAuth(_ response: AuthResponse) throws {
        try LoginKeychain.write(response.token)
        token = response.token
        me = response.user
        APIClient.shared.token = response.token
    }

    func updateLegal(_ choice: LegalChoice) async {
        guard let token, !isBusy, choice.agreed, choice.matching else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let receipt = try await APIClient.shared.submitLegal(choice)
            guard token == self.token else { return }
            me?.legal = receipt.legal
        } catch {
            if token == self.token { errorMessage = error.localizedDescription }
        }
    }

    func withdrawMatching() async throws {
        guard let token else { throw APIClientError.sessionExpired }
        let receipt = try await APIClient.shared.withdrawMatching()
        guard token == self.token else { return }
        LocationManager.shared.reset()
        errorMessage = nil
        me?.legal = receipt.legal
    }

    func refreshMe() async {
        do {
            let currentToken = token
            let profile = try await APIClient.shared.me()
            if token == currentToken { me = profile }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() async {
        await APIClient.shared.signOut()
        signOutLocally()
    }

    /// Deletes the account on the server, then clears the local session
    /// (token, profile, caches) so the app returns to the welcome screen.
    /// Throws with the server's message when confirmation fails, leaving
    /// the session untouched.
    func deleteAccount(password: String?, code: String?) async throws {
        guard let token else { throw APIClientError.sessionExpired }
        try await APIClient.shared.deleteAccount(password: password, code: code)
        guard token == self.token else { return }
        errorMessage = nil
        signOutLocally()
    }

    private func authenticate(_ work: () async throws -> AuthResponse) async {
        let generation = beginAuthAttempt()
        isBusy = true
        errorMessage = nil
        defer { if isCurrentAttempt(generation) { isBusy = false } }
        do {
            let response = try await work()
            guard isCurrentAttempt(generation) else { return }
            try applyAuth(response)
        } catch {
            if isCurrentAttempt(generation) {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func signOutLocally() {
        TonightReminder.cancel()
        UserDefaults.standard.set(false, forKey: "tonightReminder")
        authGeneration += 1
        pendingOAuth = nil
        pendingLink = nil
        token = nil
        me = nil
        APIClient.shared.token = nil
        restoreError = nil
        PendingMassKey.clear()
        LoginKeychain.delete()
        PhotoDiskCache.shared.clear()
        LocationManager.shared.reset()
        UserDefaults.standard.removeObject(forKey: tokenKey)
    }
}

private enum LoginKeychain {
    static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: Bundle.main.bundleIdentifier ?? "SlapPeach",
         kSecAttrAccount as String: "trustme.token"]
    }

    static func read() throws -> String? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data,
              let token = String(data: data, encoding: .utf8) else {
            throw APIClientError.message("无法读取登录信息，请解锁设备后重试。")
        }
        return token
    }

    static func enableBackgroundAccess() throws {
        let attributes = [kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status != errSecSuccess {
            throw APIClientError.message("无法更新后台登录权限。")
        }
    }

    static func write(_ token: String) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: Data(token.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let item = query.merging(attributes) { _, new in new }
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            throw APIClientError.message("无法安全保存登录信息，请重试。")
        }
    }

    static func delete() {
        SecItemDelete(query as CFDictionary)
    }
}

// This is a device-local draft, never a second copy in preferences or cloud backup.
// Match the authenticated owner's current issuance before ever displaying it.
struct PendingMassKey: Codable {
    let owner: String
    let issuance: String
    let deadline: Double
    let value: String

    private static var query: [String: Any] {
        var item = LoginKeychain.query
        item[kSecAttrAccount as String] = "slappeach.mass.pending"
        return item
    }

    static func clear() {
        SecItemDelete(query as CFDictionary)
    }

    func save() -> Bool {
        guard let data = try? JSONEncoder().encode(self) else { return false }
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemUpdate(Self.query as CFDictionary, attributes as CFDictionary)
        if status != errSecItemNotFound { return status == errSecSuccess }
        let item = Self.query.merging(attributes) { _, new in new }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func restore(owner: String, issuance: String) -> String? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        guard let draft = try? JSONDecoder().decode(Self.self, from: data),
              draft.owner == owner, draft.issuance == issuance,
              draft.deadline > Date().timeIntervalSince1970 * 1000 else {
            clear()
            return nil
        }
        return draft.value
    }
}
