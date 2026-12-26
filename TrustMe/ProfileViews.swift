import PhotosUI
import SwiftUI

struct ProfileHomeView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var pickerItem: PhotosPickerItem?
    @State private var status: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let me = session.me {
                        if let photo = me.photos.first {
                            RemotePhoto(url: photo.url)
                                .frame(height: 240)
                                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        }
                        Text("\(me.displayName), \(me.age)")
                            .font(.largeTitle.bold())
                        Text([me.job, me.city].filter { !$0.isEmpty }.joined(separator: " · "))
                            .foregroundStyle(.secondary)
                        NavigationLink {
                            PaidMatchView()
                                .toolbar(.hidden, for: .tabBar)
                        } label: {
                            HStack {
                                Text("\(me.diamonds ?? 0) diamonds")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("Paid matches")
                                    .foregroundStyle(Theme.accent)
                            }
                            .padding(16)
                            .glassEffect(.regular, in: .rect(cornerRadius: 20))
                        }
                        .buttonStyle(.plain)
                        if let appearance = me.appearanceSelf, !appearance.isEmpty {
                            Text("You describe your appearance as \(appearance)")
                                .foregroundStyle(.secondary)
                        }
                        if let interests = me.interests, !interests.isEmpty {
                            Text(interests.joined(separator: " · "))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if me.voiceUrl != nil {
                            VoiceIntroCard(profile: me, showsContinue: false, compact: true)
                        }
                        Text(me.bio)
                        ForEach(me.prompts) { prompt in
                            PromptCard(prompt: prompt)
                        }
                    }
                    if let status {
                        Text(status).foregroundStyle(.secondary)
                    }
                    NavigationLink {
                        SafetyView()
                            .toolbar(.hidden, for: .tabBar)
                    } label: {
                        HStack {
                            Image(systemName: "checkmark.shield.fill")
                            Text("Safety center")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .font(.subheadline.weight(.semibold))
                        .padding(16)
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                    }
                    .buttonStyle(.plain)
                    Button("Sign out") { Task { await session.signOut() } }
                        .buttonStyle(.glass)
                        .padding(.top, 8)
                }
                .padding(18)
                .padding(.bottom, 110)
            }
            .background(ScreenBackground())
            .navigationTitle("Profile")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink("Edit") {
                        EditProfileView()
                            .toolbar(.hidden, for: .tabBar)
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink("Preferences") {
                        PreferencesView()
                            .toolbar(.hidden, for: .tabBar)
                    }
                }
            }
        }
    }
}

struct EditProfileView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var displayName = ""
    @State private var bio = ""
    @State private var job = ""
    @State private var city = ""
    @State private var promptQuestion = promptCatalog[0]
    @State private var promptAnswer = ""
    @State private var appearanceSelf = "average"
    @State private var selectedInterests: Set<String> = []
    @State private var pickerItem: PhotosPickerItem?
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section("Photos") {
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Add a photo", systemImage: "photo")
                }
            }
            Section("Basics") {
                TextField("Name", text: $displayName)
                TextField("Job", text: $job)
                TextField("City", text: $city)
                TextField("Bio", text: $bio, axis: .vertical)
                Picker("How you describe your appearance", selection: $appearanceSelf) {
                    ForEach(appearanceCatalog, id: \.self) { Text($0.capitalized).tag($0) }
                }
            }
            Section("Interests you list") {
                ForEach(interestCatalog, id: \.self) { interest in
                    Toggle(interest.capitalized, isOn: Binding(
                        get: { selectedInterests.contains(interest) },
                        set: { on in
                            if on { selectedInterests.insert(interest) }
                            else { selectedInterests.remove(interest) }
                        }
                    ))
                }
            }
            Section("Prompt") {
                Picker("Prompt", selection: $promptQuestion) {
                    ForEach(promptCatalog, id: \.self) { Text($0) }
                }
                TextField("Answer", text: $promptAnswer, axis: .vertical)
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }
        }
        .navigationTitle("Edit profile")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
            }
        }
        .onAppear {
            displayName = session.me?.displayName ?? ""
            bio = session.me?.bio ?? ""
            job = session.me?.job ?? ""
            city = session.me?.city ?? ""
            appearanceSelf = session.me?.appearanceSelf?.isEmpty == false ? session.me!.appearanceSelf! : "average"
            selectedInterests = Set(session.me?.interests ?? [])
            if let first = session.me?.prompts.first {
                promptQuestion = first.question
                promptAnswer = first.answer
            }
        }
        .onChange(of: pickerItem) { _, item in
            Task { await upload(item) }
        }
    }

    private func upload(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            try await APIClient.shared.uploadPhoto(data: data, mime: "image/jpeg")
            await session.refreshMe()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save() async {
        do {
            var prompts = session.me?.prompts.map { ["question": $0.question, "answer": $0.answer] } ?? []
            if !promptAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if prompts.isEmpty {
                    prompts = [["question": promptQuestion, "answer": promptAnswer]]
                } else {
                    prompts[0] = ["question": promptQuestion, "answer": promptAnswer]
                }
            }
            let updated = try await APIClient.shared.updateProfile([
                "displayName": displayName,
                "bio": bio,
                "job": job,
                "city": city,
                "prompts": prompts,
                "appearanceSelf": appearanceSelf,
                "interests": Array(selectedInterests),
            ])
            session.me = updated
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct PreferencesView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var minAge = 21.0
    @State private var maxAge = 40.0
    @State private var distance = 25.0
    @State private var interestedIn: Set<String> = []
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section("Age range") {
                Text("\(Int(minAge)) – \(Int(maxAge))")
                Slider(value: $minAge, in: 18...70, step: 1)
                Slider(value: $maxAge, in: 18...70, step: 1)
            }
            Section("Distance") {
                Text("\(Int(distance)) miles")
                Slider(value: $distance, in: 1...100, step: 1)
            }
            Section("Show me") {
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
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }
            Button("Save preferences") { Task { await save() } }
        }
        .navigationTitle("Preferences")
        .onAppear {
            if let prefs = session.me?.preferences {
                minAge = Double(prefs.minAge)
                maxAge = Double(prefs.maxAge)
                distance = Double(prefs.maxDistanceMiles)
                interestedIn = Set(prefs.interestedIn)
            }
        }
    }

    private func save() async {
        let prefs = Preferences(
            minAge: Int(min(minAge, maxAge)),
            maxAge: Int(max(minAge, maxAge)),
            maxDistanceMiles: Int(distance),
            interestedIn: Array(interestedIn)
        )
        do {
            session.me = try await APIClient.shared.updatePreferences(prefs)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Safety center: verification, reporting and women-first protection,
/// stated plainly instead of buried in settings.
struct SafetyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                safetyCard(
                    icon: "checkmark.shield.fill",
                    title: "Adults only, verified",
                    detail: "Slap Peach is 18+ only. Birthdate is checked at signup, and profiles that look underage are hidden and reviewed."
                )
                safetyCard(
                    icon: "person.badge.shield.checkmark.fill",
                    title: "Real people first",
                    detail: "Every profile starts with a voice intro. Hearing a real voice before photos makes fake profiles much harder to hide behind."
                )
                safetyCard(
                    icon: "flag.fill",
                    title: "Report and block, fast",
                    detail: "Tap the menu on any profile to block or report. Reports are reviewed, and blocked people can never see you again."
                )
                safetyCard(
                    icon: "heart.fill",
                    title: "Women set the pace",
                    detail: "Photos unlock only after your voice is heard, matches need both sides to slap, and you can pause or hide your profile any time."
                )
                safetyCard(
                    icon: "lock.fill",
                    title: "Your data stays yours",
                    detail: "Paid matching only uses fields you filled in yourself. We never infer body type, marital status, or other sensitive traits from photos."
                )
            }
            .padding(18)
            .padding(.bottom, 110)
        }
        .background(ScreenBackground())
        .navigationTitle("Safety")
    }

    private func safetyCard(icon: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(Theme.accent)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Color(.tertiarySystemFill)))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}
