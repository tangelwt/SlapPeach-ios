import Foundation
import SwiftUI

@MainActor
final class SessionStore: ObservableObject {
    @Published var token: String?
    @Published var me: Profile?
    @Published var isBusy = false
    @Published var errorMessage: String?
    @Published var bootstrapped = false

    private let tokenKey = "trustme.token"

    var isSignedIn: Bool { token != nil && me != nil }
    var needsOnboarding: Bool { me?.profileComplete != true }

    init() {
        token = UserDefaults.standard.string(forKey: tokenKey)
        APIClient.shared.token = token
    }

    func bootstrap() async {
        defer { bootstrapped = true }
        guard token != nil else { return }
        do {
            me = try await APIClient.shared.me()
        } catch {
            signOutLocally()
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
            token = response.token
            me = response.user
            APIClient.shared.token = response.token
            UserDefaults.standard.set(response.token, forKey: tokenKey)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func signOutLocally() {
        token = nil
        me = nil
        APIClient.shared.token = nil
        UserDefaults.standard.removeObject(forKey: tokenKey)
    }
}
