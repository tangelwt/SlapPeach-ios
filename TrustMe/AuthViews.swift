import SwiftUI
import AuthenticationServices
import CryptoKit

private func authCopy(_ en: String, _ zh: String) -> String {
    Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true ? zh : en
}

/// Email verification code field with a 60-second resend countdown.
/// Used by email signup, password reset and email-code sign-in;
/// Apple/Google paths skip it. The countdown is backed by SessionStore's
/// last-send record, so rebuilding this view (toggling sign-in mode,
/// leaving the screen) cannot reset it and allow an early resend.
struct EmailCodeField: View {
    @EnvironmentObject private var session: SessionStore
    @Binding var email: String
    @Binding var code: String
    let purpose: String
    @State private var countdown = 0
    @State private var sent = false
    @State private var sending = false
    @State private var countdownTask: Task<Void, Never>?

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                TextField(authCopy("6-digit code", "6 位验证码"), text: $code)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .autocorrectionDisabled()
                    .jellyField()
                    .onChange(of: code) { _, newValue in
                        let digits = String(newValue.filter(\.isNumber).prefix(6))
                        if digits != newValue { code = digits }
                    }
                Button(countdown > 0
                       ? authCopy("Resend in \(countdown)s", "\(countdown) 秒后重发")
                       : authCopy("Send code", "发送验证码")) {
                    sending = true
                    Task {
                        let ok = await session.sendEmailCode(email: trimmedEmail, purpose: purpose)
                        sending = false
                        if ok {
                            sent = true
                            startCountdown(60)
                        } else {
                            // Refused as a duplicate (in flight or still
                            // cooling down): mirror the real countdown.
                            syncCooldown()
                        }
                    }
                }
                .buttonStyle(.jelly)
                .disabled(sending || countdown > 0 || !trimmedEmail.contains("@"))
            }
            if sent {
                Text(authCopy("Code sent. It expires in 10 minutes; check spam if you don't see it.",
                              "验证码已发送，10 分钟内有效，没收到看看垃圾箱。"))
                    .font(.caption).foregroundStyle(Theme.tealDeep)
            }
        }
        .onAppear { syncCooldown() }
        .onChange(of: email) { _, _ in syncCooldown() }
        .onChange(of: session.emailCodeSentAt) { _, _ in syncCooldown() }
        .onDisappear { countdownTask?.cancel() }
    }

    private func startCountdown(_ seconds: Int) {
        countdownTask?.cancel()
        countdown = seconds
        guard seconds > 0 else { return }
        countdownTask = Task {
            while countdown > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                countdown -= 1
            }
        }
    }

    /// Adopts SessionStore's remaining cooldown for the current email, e.g.
    /// after this view was rebuilt mid-countdown or the email was edited.
    private func syncCooldown() {
        let remaining = session.emailCodeCooldown(email: trimmedEmail, purpose: purpose)
        if remaining > 0 {
            sent = true
            if countdown < remaining { startCountdown(remaining) }
        } else {
            // No cooldown for this email (never sent, expired, or the
            // email was edited after sending): clear any stale timer so
            // a corrected address can request its own code immediately.
            countdownTask?.cancel()
            countdown = 0
            sent = false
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
                GeometryReader { bounds in
                    ScrollView(showsIndicators: false) {
                        welcomeContent.frame(minHeight: bounds.size.height)
                    }
                }
            }
            .navigationDestination(isPresented: $showSignIn) { SignInView() }
            .navigationDestination(isPresented: $showSignUp) { SignUpView() }
            .onChange(of: session.pendingOAuth != nil) { _, pending in
                if pending { showSignUp = true }
            }
        }
    }

    private var welcomeContent: some View {
        VStack(spacing: 20) {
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
                LegalLinks()
            }
            .padding(19)
            .jellyGlass(cornerRadius: 30, tone: .clear, rim: 3)
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
        }
    }
}

struct SignInView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var showSignUp = false
    @State private var showForgotPassword = false
    @State private var email = ""
    @State private var password = ""
    @State private var emailCode = ""
    /// false = email + password (the original path), true = email code.
    @State private var useEmailCode = false

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var validEmailCode: Bool {
        trimmedEmail.contains("@") && emailCode.count == 6 && emailCode.allSatisfy(\.isNumber)
    }

    var body: some View {
        JellyForm {
            SlapPeachWordmark(style: .profile)
            SocialSignInButtons()
            VStack(alignment: .leading, spacing: 12) {
                EditorHeading("Sign in", icon: "key.fill")
                Picker(selection: $useEmailCode) {
                    Text(authCopy("Password", "密码登录")).tag(false)
                    Text(authCopy("Email code", "验证码登录")).tag(true)
                } label: {
                    Text(authCopy("Sign-in method", "登录方式"))
                }
                .pickerStyle(.segmented)
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .autocorrectionDisabled()
                    .jellyField()
                if useEmailCode {
                    EmailCodeField(email: $email, code: $emailCode, purpose: "login")
                    Text(authCopy("No account yet? Create one first, then sign in with a code.",
                                  "还没有账号？请先注册，再用验证码登录。"))
                        .font(.footnote).foregroundStyle(Theme.tealDeep)
                    Button(authCopy("Create account", "创建账号")) { showSignUp = true }
                        .font(.footnote.bold())
                        .buttonStyle(.plain)
                        .frame(minHeight: 40, alignment: .leading)
                } else {
                    SecureField("Password", text: $password)
                        .textContentType(.password)
                        .jellyField()
                }
            }
            .editorCard()
            if let errorMessage = session.errorMessage {
                Text(errorMessage).font(.footnote.bold()).editorCard()
            }
            // LocalizedStringKey keeps the existing "Sign in" / "Signing in…"
            // translations; the code-mode title is already bilingual.
            Button(session.isBusy
                   ? LocalizedStringKey("Signing in…")
                   : (useEmailCode
                      ? LocalizedStringKey(authCopy("Sign in with code", "验证码登录"))
                      : LocalizedStringKey("Sign in"))) {
                Task {
                    if useEmailCode {
                        await session.signInWithEmailCode(email: trimmedEmail, code: emailCode)
                    } else {
                        await session.signIn(email: email, password: password)
                    }
                }
            }
            .buttonStyle(.jellyPrimary)
            .disabled(session.isBusy || (useEmailCode && !validEmailCode))
            if !useEmailCode {
                Button(authCopy("Forgot password?", "忘记密码？")) { showForgotPassword = true }
                    .buttonStyle(.jelly)
            }
            LegalLinks()
        }
        .navigationTitle("Sign in")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showSignUp) { SignUpView() }
        .sheet(isPresented: $showForgotPassword) { ForgotPasswordView(initialEmail: email) }
        .onChange(of: useEmailCode) { _, _ in session.errorMessage = nil }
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
                    EditorHeading(LocalizedStringKey(authCopy("Reset password", "重置密码")), icon: "key.fill")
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
    @State private var review = ReviewInput()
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
                review = ReviewInput()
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
            LegalLinks()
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
        ReviewFields(input: $review)
        Button(session.isBusy ? "Creating…" : "下一步") {
            guard let birthdate, let gender, validAccount, !interestedIn.isEmpty, let legal = review.choice else { return }
            Task {
                if oauth {
                    await session.completeOAuthSignUp(displayName: displayName, birthdate: birthdate,
                                                      gender: gender, interestedIn: interestedIn.sorted(), legal: legal)
                } else {
                    await session.signUp(email: email, password: password, emailCode: emailCode, displayName: displayName,
                                         birthdate: birthdate, gender: gender, interestedIn: interestedIn.sorted(), legal: legal)
                }
            }
        }
        .buttonStyle(.jellyPrimary)
        .disabled(session.isBusy || gender == nil || interestedIn.isEmpty || review.choice == nil)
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

// Public pages use the same host as the API and never include credentials.
struct LegalLinks: View {
    var version: String? = nil

    static func url(_ path: String, version: String? = nil, section: String? = nil) -> URL {
        var url = APIConfig.baseURL.appendingPathComponent(path)
        url.append(queryItems: [URLQueryItem(name: "lang", value: authCopy("en", "zh"))])
        if let version { url.append(queryItems: [URLQueryItem(name: "v", value: version)]) }
        guard let section, var parts = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return url }
        parts.fragment = section
        return parts.url ?? url
    }

    var body: some View {
        HStack(spacing: 18) {
            Link(destination: Self.url("terms", version: version)) {
                Text(authCopy("Terms of Use", "用户协议")).underline()
            }
            Link(destination: Self.url("privacy", version: version)) {
                Text(authCopy("Privacy Policy", "隐私政策")).underline()
            }
        }
        .font(.subheadline.bold())
        .foregroundStyle(Theme.ink)
        .tint(Theme.ink)
        .frame(minHeight: 40)
    }
}

private struct ReviewInput {
    var version: String?
    var agreed = false
    var matching = false
    var choice: LegalChoice? {
        guard let version, agreed, matching else { return nil }
        return LegalChoice(version: version, agreed: agreed, matching: matching)
    }
}

private struct ReviewFields: View {
    @EnvironmentObject private var session: SessionStore
    @Binding var input: ReviewInput
    @State private var failed = false
    @State private var loading = false

    private func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let release = try await APIClient.shared.legalRelease()
            if release.version != input.version { input = ReviewInput(version: release.version) }
            failed = false
        } catch {
            input = ReviewInput()
            failed = true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LegalLinks(version: input.version)
            if let version = input.version {
                Text(authCopy("Version \(version) · Save a copy on either page.", "版本 \(version) · 打开任一文件即可保存副本。"))
                    .font(.caption)
                Toggle(isOn: $input.agreed) {
                    Text(authCopy("I agree to the Terms of Use and acknowledge that I have read the Privacy Policy.",
                                  "我同意《用户协议》，并确认已阅读《隐私政策》。"))
                }
                Divider()
                Toggle(isOn: $input.matching) {
                    Text(authCopy("I explicitly consent to using my gender and who I want to meet for mutual matching.",
                                  "我明确同意使用我的性别和「想认识谁」进行双向匹配。"))
                }
                Text(authCopy("These choices may reveal sexual orientation. Your gender is visible. Your preference list stays private. Withdraw in Preferences. Connecting a personal AI needs separate permission.",
                              "这些选择可能透露性取向。性别会展示，偏好列表保密。可在偏好设置撤回。连接个人 AI 需另外授权。"))
                    .font(.footnote)
            } else if failed {
                Button(authCopy("Couldn’t load terms. Retry", "未能获取协议版本，点此重试")) {
                    Task { await load() }
                }.buttonStyle(.jelly)
            } else {
                ProgressView()
            }
        }
        .font(.subheadline)
        .editorCard()
        .disabled(session.isBusy || loading)
        .task { await load() }
        .onChange(of: session.errorMessage) { _, message in
            if message != nil { Task { await load() } }
        }
    }
}

struct LegalReviewScreen: View {
    @EnvironmentObject private var session: SessionStore
    @State private var input = ReviewInput()

    var body: some View {
        JellyForm {
            SlapPeachWordmark(style: .profile)
            Text(authCopy("Review before continuing", "继续前，请确认以下事项"))
                .font(.title2.bold())
            ReviewFields(input: $input)
            if let error = session.errorMessage {
                Text(error).font(.footnote.bold()).editorCard()
            }
            HStack(spacing: 12) {
                Button {
                    Task { await session.signOut() }
                } label: {
                    Text(authCopy("Decline", "不同意"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.jelly).disabled(session.isBusy)
                Button {
                    guard let choice = input.choice else { return }
                    Task { await session.updateLegal(choice) }
                } label: {
                    Text(authCopy("Agree and continue", "同意并继续"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.jellyPrimary).disabled(session.isBusy || input.choice == nil)
            }
            LegalContact()
        }
    }
}

private struct LegalContact: View {
    var body: some View {
        VStack(spacing: 6) {
            Text(authCopy("Privacy requests or account deletion", "隐私请求或申请注销账号"))
            Link("slappeach.app@gmail.com", destination: URL(string: "mailto:slappeach.app@gmail.com")!)
                .underline().tint(Theme.ink)
        }.font(.subheadline).editorCard()
    }
}

struct LegalSettings: View {
    @EnvironmentObject private var session: SessionStore
    @State private var confirming = false
    @State private var submitting = false
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LegalLinks(version: session.me?.legal?.version)
            Link(authCopy("Safer dating tips", "安全交友指南"), destination: LegalLinks.url("terms", section: "section-4"))
                .font(.subheadline.bold()).tint(Theme.ink)
            Button(authCopy("Withdraw matching consent", "撤回匹配授权")) { confirming = true }
                .buttonStyle(.jelly).disabled(submitting)
            if let failure { Text(failure).font(.footnote) }
            LegalContact()
        }
        .alert(authCopy("Withdraw consent?", "撤回匹配授权？"), isPresented: $confirming) {
            Button(authCopy("Cancel", "取消"), role: .cancel) {}
            Button(authCopy("Withdraw", "确认撤回"), role: .destructive) {
                submitting = true
                Task {
                    defer { submitting = false }
                    do { try await session.withdrawMatching() }
                    catch { failure = error.localizedDescription }
                }
            }
        } message: {
            Text(authCopy("New matching will stop. Saved coordinates, the AI key and introduction will be cleared. Existing records remain. You’ll have to consent again to continue.",
                          "将停止新匹配，清除保存的坐标、AI 密钥和介绍，结束未完成的 AI 对聊。账号和既有记录保留，继续使用需要重新同意。"))
        }
    }
}
