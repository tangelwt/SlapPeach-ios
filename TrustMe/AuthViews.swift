import SwiftUI
import AuthenticationServices
import CryptoKit

private func authCopy(_ en: String, _ zh: String) -> String {
    Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true ? zh : en
}

/// Email verification code field with a 60-second resend countdown.
/// Used by email signup and password reset; Apple/Google paths skip it.
struct EmailCodeField: View {
    @EnvironmentObject private var session: SessionStore
    @Binding var email: String
    @Binding var code: String
    let purpose: String
    @State private var countdown = 0
    @State private var sent = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                TextField(authCopy("6-digit code", "6 位验证码"), text: $code)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .autocorrectionDisabled()
                    .jellyField()
                Button(countdown > 0
                       ? authCopy("Resend in \(countdown)s", "\(countdown) 秒后重发")
                       : authCopy("Send code", "发送验证码")) {
                    Task {
                        if await session.sendEmailCode(email: email, purpose: purpose) {
                            sent = true
                            countdown = 60
                            while countdown > 0 {
                                try? await Task.sleep(nanoseconds: 1_000_000_000)
                                countdown -= 1
                            }
                        }
                    }
                }
                .buttonStyle(.jelly)
                .disabled(countdown > 0 || !email.contains("@"))
            }
            if sent {
                Text(authCopy("Code sent. It expires in 10 minutes; check spam if you don't see it.",
                              "验证码已发送，10 分钟内有效，没收到看看垃圾箱。"))
                    .font(.caption).foregroundStyle(Theme.tealDeep)
            }
        }
    }
}

struct WelcomeView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var showSignIn = false
    @State private var showSignUp = false

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground()
                VStack(spacing: 28) {
                    Spacer()
                    Image("PeachButton")
                        .resizable()
                        .frame(width: 110, height: 110)
                        .shadow(color: Theme.lagoon.opacity(0.18), radius: 9, y: 7)
                        .accessibilityHidden(true)
                    VStack(spacing: 10) {
                        Text("Slap Peach")
                            .font(.system(size: 42, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                        Text(authCopy("Hear the vibe. Reveal the face.", "先听感觉，再见真容。"))
                            .font(.body)
                            .foregroundStyle(.white.opacity(0.88))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                    Text("18+ only")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .jellyPill(tone: .frosted)
                    Spacer()
                    VStack(spacing: 12) {
                        SocialSignInButtons()
                        Button { showSignUp = true } label: {
                            Text("Create account").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.jellyPrimary)
                        Button { showSignIn = true } label: {
                            Text("Sign in").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.jelly)
                    }
                    .padding(19)
                    .jellyGlass(cornerRadius: 30, tone: .clear, rim: 3)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 28)
                }
            }
            .navigationDestination(isPresented: $showSignIn) { SignInView() }
            .navigationDestination(isPresented: $showSignUp) { SignUpView() }
            .onChange(of: session.pendingOAuth != nil) { _, pending in
                if pending { showSignUp = true }
            }
        }
    }
}

struct SignInView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var showSignUp = false
    @State private var showForgotPassword = false
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        JellyForm {
            SlapPeachWordmark(style: .profile)
            SocialSignInButtons()
            VStack(alignment: .leading, spacing: 12) {
                EditorHeading("Sign in", icon: "key.fill")
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                    .jellyField()
                SecureField("Password", text: $password)
                    .textContentType(.password)
                    .jellyField()
            }
            .editorCard()
            if let errorMessage = session.errorMessage {
                Text(errorMessage).font(.footnote.bold()).editorCard()
            }
            Button(session.isBusy ? "Signing in…" : "Sign in") {
                Task { await session.signIn(email: email, password: password) }
            }
            .buttonStyle(.jellyPrimary)
            .disabled(session.isBusy)
            Button(authCopy("Forgot password?", "忘记密码？")) { showForgotPassword = true }
                .buttonStyle(.jelly)
        }
        .navigationTitle("Sign in")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showSignUp) { SignUpView() }
        .sheet(isPresented: $showForgotPassword) { ForgotPasswordView(initialEmail: email) }
        .onChange(of: session.pendingOAuth != nil) { _, pending in
            if pending { showSignUp = true }
        }
    }
}

struct ForgotPasswordView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var email: String
    @State private var code = ""
    @State private var newPassword = ""
    @State private var done = false

    init(initialEmail: String) { _email = State(initialValue: initialEmail) }

    var body: some View {
        NavigationStack {
            JellyForm {
                VStack(alignment: .leading, spacing: 12) {
                    EditorHeading(authCopy("Reset password", "重置密码"), icon: "key.fill")
                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never).keyboardType(.emailAddress)
                        .autocorrectionDisabled().jellyField()
                    EmailCodeField(email: $email, code: $code, purpose: "reset")
                    SecureField(authCopy("New password (8+ characters)", "新密码（至少 8 位）"),
                                text: $newPassword)
                        .textContentType(.newPassword).jellyField()
                    if done {
                        Text(authCopy("Password updated. Sign in with your new password.",
                                      "密码已更新，请用新密码登录。"))
                            .font(.footnote.bold()).foregroundStyle(Theme.tealDeep)
                    }
                    if let errorMessage = session.errorMessage {
                        Text(errorMessage).font(.footnote.bold()).foregroundStyle(.red)
                    }
                }
                .editorCard()
                Button(authCopy("Reset password", "重置密码")) {
                    Task {
                        if await session.resetPassword(email: email, code: code, newPassword: newPassword) {
                            done = true
                            try? await Task.sleep(nanoseconds: 1_200_000_000)
                            dismiss()
                        }
                    }
                }
                .buttonStyle(.jellyPrimary)
                .disabled(!email.contains("@") || code.count != 6 || newPassword.count < 8)
            }
            .navigationTitle(authCopy("Forgot password", "忘记密码"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct MeetingChoices: View {
    @Binding var selection: Set<String>
    private let options = GenderOption.allCases
    private var everyone: Set<String> { Set(options.map(\.rawValue)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                EditorHeading("Show me", icon: "heart.fill")
                Spacer()
                Button(selection == everyone ? "取消全选" : "所有人") {
                    selection = selection == everyone ? [] : everyone
                }
                .font(.footnote.bold()).buttonStyle(.plain)
            }
            HStack(spacing: 7) {
                ForEach(options) { option in
                    SelectionPill(title: LocalizedStringKey(option.label), value: option.rawValue, selection: $selection)
                }
            }
            Label("可多选，仅自己可见。双方的选择都符合才会推荐。", systemImage: "lock.fill")
                .font(.caption).foregroundStyle(Theme.tealDeep)
        }
    }
}

struct SignUpView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var emailCode = ""
    @State private var birthdate: Date?
    @State private var dateSelection = Date()
    @State private var choosingDate = false
    @State private var gender: String?
    @State private var interestedIn: Set<String> = []
    @State private var confirmedAdult = false
    @State private var choosingPreferences = false
    private let calendar = Calendar(identifier: .gregorian)

    private var adult: Bool {
        guard let birthdate else { return false }
        return (calendar.dateComponents([.year], from: birthdate, to: Date()).year ?? 0) >= 18
    }

    private var oauth: Bool { session.pendingOAuth != nil }

    private var validAccount: Bool {
        displayName.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 &&
        (oauth || (email.contains("@") && password.count >= 8 && emailCode.count == 6)) && adult && confirmedAdult
    }

    var body: some View {
        JellyForm {
            SlapPeachWordmark(style: .profile)
            Text(choosingPreferences ? "2 / 3 · 想认识谁" : "1 / 3 · 基础信息")
                .font(.title2.bold()).foregroundStyle(.white)
            if choosingPreferences {
                preferenceStep
            } else {
                accountStep
            }
            if let errorMessage = session.errorMessage {
                Text(errorMessage).font(.footnote.bold()).editorCard()
            }
        }
        .navigationTitle("Join Slap Peach")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if displayName.isEmpty, let pending = session.pendingOAuth {
                displayName = pending.displayName
                email = pending.email
            }
        }
        .onDisappear {
            // Backing out abandons a pending Apple/Google identity (its
            // token may expire anyway); a later registration starts clean
            // instead of silently reusing the old authorization. After a
            // successful sign-up pendingOAuth is already nil and the local
            // reset is harmless.
            if session.pendingOAuth != nil {
                session.cancelPendingOAuth()
                displayName = ""
                email = ""
                password = ""
                birthdate = nil
                gender = nil
                interestedIn = []
                confirmedAdult = false
                choosingPreferences = false
            }
        }
        .sheet(isPresented: $choosingDate) {
            NavigationStack {
                DatePicker("Birthdate", selection: $dateSelection, in: ...Date(), displayedComponents: .date)
                    .datePickerStyle(.wheel).labelsHidden()
                    .environment(\.calendar, calendar)
                    .navigationTitle("选择出生日期")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("取消") { choosingDate = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("确认") {
                                birthdate = dateSelection
                                confirmedAdult = false
                                choosingDate = false
                            }
                        }
                    }
            }
            .presentationDetents([.medium])
        }
    }

    @ViewBuilder private var accountStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorHeading("Account", icon: "person.fill")
            TextField("First name", text: $displayName).textContentType(.givenName).jellyField()
            Button {
                // Only the confirmation button copies the wheel position into birthdate.
                dateSelection = birthdate ?? calendar.date(from: DateComponents(year: 2002, month: 1, day: 1)) ?? Date()
                choosingDate = true
            } label: {
                HStack {
                    Label("Birthdate", systemImage: "birthday.cake.fill")
                    Spacer()
                    if let birthdate { Text(birthdate, style: .date) }
                    else { Text("请选择") }
                    Image(systemName: "chevron.right")
                }.jellyField()
            }.buttonStyle(.plain)
            if birthdate != nil && !adult {
                Text("Slap Peach is only for adults 18 and older.").foregroundStyle(.red)
            }
            if oauth {
                Label(session.pendingOAuth?.provider == "apple" ? "已用 Apple 验证" : "已用 Google 验证",
                      systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Theme.tealDeep)
            } else {
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never).keyboardType(.emailAddress)
                    .autocorrectionDisabled().jellyField()
                SecureField("Password (8+ characters)", text: $password)
                    .textContentType(.newPassword).jellyField()
                EmailCodeField(email: $email, code: $emailCode, purpose: "signup")
            }
            Toggle("I confirm I am 18 or older", isOn: $confirmedAdult).disabled(!adult)
        }
        .editorCard()
        Button("下一步") {
            session.errorMessage = nil
            choosingPreferences = true
        }.buttonStyle(.jellyPrimary).disabled(!validAccount)
    }

    @ViewBuilder private var preferenceStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            EditorHeading("I am a", icon: "person.crop.circle")
            HStack(spacing: 7) {
                ForEach(GenderOption.allCases) { option in
                    Button {
                        gender = option.rawValue
                    } label: {
                        Text(LocalizedStringKey(option.label))
                            .font(.subheadline.bold())
                            .foregroundStyle(gender == option.rawValue ? .white : Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background {
                                if gender == option.rawValue { JellyGel(shape: Capsule(), rim: 1.5) }
                                else { Capsule().fill(Color.white.opacity(0.8)) }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(gender == option.rawValue ? .isSelected : [])
                }
            }
        }.editorCard()
        MeetingChoices(selection: $interestedIn).editorCard()
        Button(session.isBusy ? "Creating…" : "下一步") {
            guard let birthdate, let gender, validAccount, !interestedIn.isEmpty else { return }
            Task {
                if oauth {
                    await session.completeOAuthSignUp(displayName: displayName, birthdate: birthdate,
                                                      gender: gender, interestedIn: interestedIn.sorted())
                } else {
                    await session.signUp(email: email, password: password, emailCode: emailCode, displayName: displayName,
                                         birthdate: birthdate, gender: gender, interestedIn: interestedIn.sorted())
                }
            }
        }
        .buttonStyle(.jellyPrimary)
        .disabled(session.isBusy || gender == nil || interestedIn.isEmpty)
        Button("上一步") { choosingPreferences = false }.buttonStyle(.jelly).disabled(session.isBusy)
    }
}


/// Apple + Google sign-in. Apple uses the system button; Google uses a web
/// auth session (no third-party SDK). Google needs GOOGLE_IOS_CLIENT_ID and
/// GOOGLE_REVERSED_CLIENT_ID in Info.plist, from the Google Cloud console
/// iOS OAuth client for app.trustme.TrustMe; until then it reports 待配置.
struct SocialSignInButtons: View {
    @EnvironmentObject private var session: SessionStore
    @State private var google = GoogleSignIn()

    var body: some View {
        VStack(spacing: 12) {
            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                switch result {
                case .success(let authorization):
                    guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                          let tokenData = credential.identityToken,
                          let token = String(data: tokenData, encoding: .utf8) else {
                        session.errorMessage = "Apple 登录失败，请重试。"
                        return
                    }
                    // Apple returns fullName only on first authorization and
                    // the id_token carries no name claim; capture it now or
                    // it is gone and the user has to type it again. First
                    // name only: this becomes the public display name on a
                    // dating app, so never prefill the surname -- the user
                    // can add it themselves in the First name field.
                    let name = credential.fullName?.givenName?
                        .trimmingCharacters(in: .whitespaces) ?? ""
                    Task {
                        await session.oauthSignIn(provider: "apple", identityToken: token,
                                                  displayName: name.isEmpty ? nil : name)
                    }
                case .failure(let error):
                    if (error as? ASAuthorizationError)?.code != .canceled {
                        session.errorMessage = "Apple 登录失败，请重试。"
                    }
                }
            }
            .signInWithAppleButtonStyle(.black)
            .frame(height: 50)
            .clipShape(Capsule())
            .disabled(session.isBusy)

            Button {
                google.signIn { result in
                    switch result {
                    case .success(let idToken):
                        Task { await session.oauthSignIn(provider: "google", identityToken: idToken) }
                    case .failure(let error):
                        session.errorMessage = error.localizedDescription
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image("GoogleG").resizable().scaledToFit().frame(width: 20, height: 20)
                    Text("使用 Google 登录").font(.body.weight(.semibold))
                }
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Capsule().fill(Color.white))
                .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .disabled(session.isBusy)

            if let errorMessage = session.errorMessage {
                Text(errorMessage).font(.footnote.bold())
            }
        }
    }
}

/// Verified email already owns a password account: prove ownership with the
/// original password instead of merging on email alone. Presented once from
/// RootView; a wrong password keeps the form open for retry.
struct OAuthLinkSheet: View {
    @EnvironmentObject private var session: SessionStore
    @State private var linkPassword = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("绑定已有账号").font(.title2.bold())
            Text("\(session.pendingLink?.email ?? "") 已有账号。输入原账号密码后，今后可直接用此方式登录，无需重新填写资料。")
                .font(.body)
            SecureField("原账号密码", text: $linkPassword)
                .textContentType(.password)
                .jellyField()
            if let errorMessage = session.errorMessage {
                Text(errorMessage).font(.footnote.bold()).foregroundStyle(.red)
            }
            Button(session.isBusy ? "绑定中…" : "绑定并登录") {
                let password = linkPassword
                linkPassword = ""
                Task { await session.linkOAuth(password: password) }
            }
            .buttonStyle(.jellyPrimary)
            .disabled(linkPassword.isEmpty || session.isBusy)
            Button("取消") {
                linkPassword = ""
                session.cancelPendingLink()
            }
            .buttonStyle(.jelly)
            Spacer()
        }
        .padding(24)
        .presentationDetents([.medium])
    }
}

final class GoogleSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    func signIn(completion: @escaping (Result<String, Error>) -> Void) {
        let info = Bundle.main.infoDictionary
        let clientId = (info?["GOOGLE_IOS_CLIENT_ID"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        let reversed = (info?["GOOGLE_REVERSED_CLIENT_ID"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        guard !clientId.isEmpty, !reversed.isEmpty, !clientId.hasPrefix("REPLACE") else {
            completion(.failure(APIClientError.message("Google 登录尚未配置，请先用 Apple 或邮箱登录。")))
            return
        }
        // Authorization code + PKCE (Google rejects response_type=id_token for iOS clients).
        let verifier = Self.randomURLSafe(64)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncodedString()
        let redirectURI = "\(reversed):/oauth2redirect"
        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        let auth = ASWebAuthenticationSession(url: components.url!, callbackURLScheme: reversed) { url, error in
            if let error {
                if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { return }
                completion(.failure(APIClientError.message("Google 登录失败，请重试。")))
                return
            }
            let code = url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
                .queryItems?.first { $0.name == "code" }?.value
            guard let code, !code.isEmpty else {
                completion(.failure(APIClientError.message("Google 登录失败，请重试。")))
                return
            }
            Self.exchange(code: code, verifier: verifier, clientId: clientId, redirectURI: redirectURI, completion: completion)
        }
        auth.presentationContextProvider = self
        auth.prefersEphemeralWebBrowserSession = false
        session = auth
        auth.start()
    }

    private static func exchange(code: String, verifier: String, clientId: String, redirectURI: String,
                                 completion: @escaping (Result<String, Error>) -> Void) {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let params = ["code": code, "client_id": clientId, "redirect_uri": redirectURI,
                      "grant_type": "authorization_code", "code_verifier": verifier]
        request.httpBody = params.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? $0.value)" }
            .joined(separator: "&").data(using: .utf8)
        URLSession.shared.dataTask(with: request) { data, _, _ in
            let token = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }?["id_token"] as? String
            DispatchQueue.main.async {
                if let token, !token.isEmpty { completion(.success(token)) }
                else { completion(.failure(APIClientError.message("Google 登录失败，请重试。"))) }
            }
        }.resume()
    }

    private static func randomURLSafe(_ count: Int) -> String {
        let chars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return String((0..<count).map { _ in chars[Int.random(in: 0..<chars.count)] })
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
