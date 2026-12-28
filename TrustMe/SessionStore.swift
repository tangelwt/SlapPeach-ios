import Foundation
import Security
import SwiftUI

@MainActor
final class SessionStore: ObservableObject {
    @Published var token: String?
    @Published var me: Profile?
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

    var isSignedIn: Bool { token != nil && me != nil }
    var canParticipate: Bool { me?.canParticipate == true }
    var needsOnboarding: Bool { (me?.onboardingComplete ?? me?.profileComplete) != true }

    init() {
        APIClient.shared.onSessionExpired = { [weak self] expired in
            guard let self, self.token == expired else { return }
            self.signOutLocally()
        }
    }

    func bootstrap() async {
        guard !isBusy, me == nil else { return }
        isBusy = true
        bootstrapped = false
        restoreError = nil
        defer {
            isBusy = false
            bootstrapped = true
        }
        do {
            // Remove the old plaintext value only after successful migration.
            if let existing = try LoginKeychain.read() {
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
            restoreError = error.localizedDescription
        }
    }

    func signIn(email: String, password: String) async {
        await authenticate {
            try await APIClient.shared.signIn(email: email, password: password)
        }
    }

    func signUp(email: String, password: String, displayName: String, birthdate: Date, gender: String, interestedIn: [String]) async {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        await authenticate {
            try await APIClient.shared.signUp(
                email: email,
                password: password,
                displayName: displayName,
                birthdate: formatter.string(from: birthdate),
                gender: gender,
                interestedIn: interestedIn
            )
        }
    }

    func oauthSignIn(provider: String, identityToken: String, displayName: String? = nil) async {
        // A fresh attempt supersedes any abandoned one.
        pendingOAuth = nil
        pendingLink = nil
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            switch try await APIClient.shared.oauthSignIn(
                provider: provider, identityToken: identityToken, displayName: displayName) {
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
            errorMessage = error.localizedDescription
        }
    }

    func linkOAuth(password: String) async {
        guard let pending = pendingLink else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let result = try await APIClient.shared.oauthSignIn(
                provider: pending.provider, identityToken: pending.identityToken,
                profile: ["linkPassword": password])
            if case .signedIn(let response) = result {
                pendingLink = nil
                try applyAuth(response)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Leaving the third-party sign-up flow abandons the pending identity;
    /// re-entering registration must start clean, not reuse a stale token.
    func cancelPendingOAuth() {
        pendingOAuth = nil
    }

    func cancelPendingLink() {
        pendingLink = nil
    }

    func completeOAuthSignUp(displayName: String, birthdate: Date, gender: String, interestedIn: [String]) async {
        guard let pending = pendingOAuth else { return }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let result = try await APIClient.shared.oauthSignIn(
                provider: pending.provider, identityToken: pending.identityToken,
                profile: ["displayName": displayName,
                          "birthdate": formatter.string(from: birthdate),
                          "gender": gender, "interestedIn": interestedIn])
            if case .signedIn(let response) = result {
                pendingOAuth = nil
                try applyAuth(response)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func applyAuth(_ response: AuthResponse) throws {
        try LoginKeychain.write(response.token)
        token = response.token
        me = response.user
        APIClient.shared.token = response.token
    }

    func refreshMe() async {
        do {
            me = try await APIClient.shared.me()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() async {
        await APIClient.shared.signOut()
        signOutLocally()
    }

    private func authenticate(_ work: () async throws -> AuthResponse) async {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            try applyAuth(try await work())
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func signOutLocally() {
        pendingOAuth = nil
        pendingLink = nil
        token = nil
        me = nil
        APIClient.shared.token = nil
        restoreError = nil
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

    static func write(_ token: String) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: Data(token.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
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
