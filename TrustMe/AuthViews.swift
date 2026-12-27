import SwiftUI

struct WelcomeView: View {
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
        }
    }
}

struct SignInView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var email = "jordan@trustme.app"
    @State private var password = "TrustMe123!"

    var body: some View {
        JellyForm {
            SlapPeachWordmark(style: .profile)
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
    }
}

struct SignUpView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var birthdate = Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()
    @State private var gender = GenderOption.woman.rawValue
    @State private var interestedIn: Set<String> = ["man"]
    @State private var confirmedAdult = false

    private var age: Int {
        Calendar.current.dateComponents([.year], from: birthdate, to: Date()).year ?? 0
    }

    var body: some View {
        JellyForm {
            SlapPeachWordmark(style: .profile)
            VStack(alignment: .leading, spacing: 12) {
                EditorHeading("Age check", icon: "birthday.cake.fill")
                DatePicker("Birthdate", selection: $birthdate, in: ...Date(), displayedComponents: .date)
                Toggle("I confirm I am 18 or older", isOn: $confirmedAdult)
                if age < 18 {
                    Text("Slap Peach is only for adults 18 and older.")
                        .foregroundStyle(.red)
                }
            }
            .editorCard()
            VStack(alignment: .leading, spacing: 12) {
                EditorHeading("Account", icon: "person.fill")
                TextField("First name", text: $displayName)
                    .textContentType(.givenName)
                    .jellyField()
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                    .jellyField()
                SecureField("Password (8+ characters)", text: $password)
                    .textContentType(.newPassword)
                    .jellyField()
            }
            .editorCard()
            VStack(alignment: .leading, spacing: 12) {
                EditorHeading("I am a", icon: "person.crop.circle")
                Picker("Gender", selection: $gender) {
                    ForEach(GenderOption.allCases) { option in
                        Text(LocalizedStringKey(option.label)).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }
            .editorCard()
            VStack(alignment: .leading, spacing: 12) {
                EditorHeading("Interested in", icon: "heart.fill")
                ForEach(GenderOption.allCases) { option in
                    Toggle(LocalizedStringKey(option.label), isOn: Binding(
                        get: { interestedIn.contains(option.rawValue) },
                        set: { on in
                            if on { interestedIn.insert(option.rawValue) }
                            else { interestedIn.remove(option.rawValue) }
                        }
                    ))
                }
            }
            .editorCard()
            if let errorMessage = session.errorMessage {
                Text(errorMessage).font(.footnote.bold()).editorCard()
            }
            Button(session.isBusy ? "Creating…" : "Create account") {
                Task {
                    await session.signUp(
                        email: email,
                        password: password,
                        displayName: displayName,
                        birthdate: birthdate,
                        gender: gender,
                        interestedIn: Array(interestedIn)
                    )
                }
            }
            .buttonStyle(.jellyPrimary)
            .disabled(session.isBusy || age < 18 || !confirmedAdult || interestedIn.isEmpty)
        }
        .navigationTitle("Join Slap Peach")
        .navigationBarTitleDisplayMode(.inline)
    }
}
