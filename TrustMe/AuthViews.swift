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
                    Image(systemName: "waveform")
                        .font(.system(size: 44))
                        .foregroundStyle(Theme.accent)
                        .padding(28)
                        .glassEffect(.regular.interactive(), in: .circle)
                    VStack(spacing: 10) {
                        Text("Trust Me")
                            .font(.largeTitle.bold())
                        Text("Hear a short hello first. Photos unlock after you continue. Nearby people share one hour each night.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                    Text("18+ only")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .glassEffect()
                    Spacer()
                    VStack(spacing: 12) {
                        Button("Create account") { showSignUp = true }
                            .buttonStyle(.glassProminent)
                            .controlSize(.large)
                        Button("Sign in") { showSignIn = true }
                            .buttonStyle(.glass)
                            .controlSize(.large)
                    }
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
        Form {
            Section("Demo account") {
                Text("jordan@trustme.app")
                Text("TrustMe123!")
                    .foregroundStyle(.secondary)
            }
            Section("Sign in") {
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                SecureField("Password", text: $password)
            }
            if let errorMessage = session.errorMessage {
                Section { Text(errorMessage).foregroundStyle(.red) }
            }
            Section {
                Button(session.isBusy ? "Signing in…" : "Sign in") {
                    Task { await session.signIn(email: email, password: password) }
                }
                .disabled(session.isBusy)
            }
        }
        .navigationTitle("Sign in")
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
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
        Form {
            Section("Age check") {
                DatePicker("Birthdate", selection: $birthdate, in: ...Date(), displayedComponents: .date)
                Toggle("I confirm I am 18 or older", isOn: $confirmedAdult)
                if age < 18 {
                    Text("Trust Me is only for adults 18 and older.")
                        .foregroundStyle(.red)
                }
            }
            Section("Account") {
                TextField("First name", text: $displayName)
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                SecureField("Password (8+ characters)", text: $password)
            }
            Section("I am a") {
                Picker("Gender", selection: $gender) {
                    ForEach(GenderOption.allCases) { option in
                        Text(LocalizedStringKey(option.label)).tag(option.rawValue)
                    }
                }
            }
            Section("Interested in") {
                ForEach(GenderOption.allCases) { option in
                    Toggle(option.label, isOn: Binding(
                        get: { interestedIn.contains(option.rawValue) },
                        set: { on in
                            if on { interestedIn.insert(option.rawValue) }
                            else { interestedIn.remove(option.rawValue) }
                        }
                    ))
                }
            }
            if let errorMessage = session.errorMessage {
                Section { Text(errorMessage).foregroundStyle(.red) }
            }
            Section {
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
                .disabled(session.isBusy || age < 18 || !confirmedAdult || interestedIn.isEmpty)
            }
        }
        .navigationTitle("Join Trust Me")
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
    }
}
