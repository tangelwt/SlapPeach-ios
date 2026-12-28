import SwiftUI
import AuthenticationServices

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
                        Text("Swipe less, slap more. Tonight, only one hour.")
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
    @State private var email = "jordan@trustme.app"
    @State private var password = "TrustMe123!"

    var body: some View {
        JellyForm {
            SlapPeachWordmark(style: .profile)
            SocialSignInButtons()
            VStack(alignment: .leading, spacing: 6) {
                EditorHeading("Demo account", icon: "person.crop.circle")
                Text("jordan@trustme.app")
                Text("TrustMe123!")
                    .foregroundStyle(.secondary)
            }
            .editorCard()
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
        }
        .navigationTitle("Sign in")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showSignUp) { SignUpView() }
        .onChange(of: session.pendingOAuth != nil) { _, pending in
            if pending { showSignUp = true }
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
        (oauth || (email.contains("@") && password.count >= 8)) && adult && confirmedAdult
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
            .presentationDetents([.height(330)])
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
                    await session.signUp(email: email, password: password, displayName: displayName,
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
                    Task { await session.oauthSignIn(provider: "apple", identityToken: token) }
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
                    Text("G").font(.headline.weight(.heavy)).foregroundStyle(Color(red: 0.26, green: 0.52, blue: 0.96))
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

final class GoogleSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    func signIn(completion: @escaping (Result<String, Error>) -> Void) {
        let info = Bundle.main.infoDictionary
        let clientId = (info?["GOOGLE_IOS_CLIENT_ID"] as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
        let reversed = (info?["GOOGLE_REVERSED_CLIENT_ID"] as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
        guard !clientId.isEmpty, !reversed.isEmpty, !clientId.hasPrefix("REPLACE") else {
            completion(.failure(APIClientError.message("Google 登录尚未配置，请先用 Apple 或邮箱登录。")))
            return
        }
        let nonce = UUID().uuidString
        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: "\(reversed):/oauth2redirect"),
            URLQueryItem(name: "response_type", value: "id_token"),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "nonce", value: nonce),
        ]
        let auth = ASWebAuthenticationSession(url: components.url!, callbackURLScheme: reversed) { url, error in
            if let error {
                if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { return }
                completion(.failure(APIClientError.message("Google 登录失败，请重试。")))
                return
            }
            // id_token comes back in the URL fragment.
            let fragment = url?.fragment ?? ""
            let token = fragment.split(separator: "&")
                .first { $0.hasPrefix("id_token=") }
                .map { String($0.dropFirst("id_token=".count)) }
                .flatMap { $0.removingPercentEncoding }
            if let token, !token.isEmpty {
                completion(.success(token))
            } else {
                completion(.failure(APIClientError.message("Google 登录失败，请重试。")))
            }
        }
        auth.presentationContextProvider = self
        auth.prefersEphemeralWebBrowserSession = false
        session = auth
        auth.start()
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}
