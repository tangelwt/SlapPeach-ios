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
            let response = try await work()
            try LoginKeychain.write(response.token)
            token = response.token
            me = response.user
            APIClient.shared.token = response.token
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func signOutLocally() {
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
