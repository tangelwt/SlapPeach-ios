import PhotosUI
import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var bio = ""
    @State private var job = ""
    @State private var city = "New York, NY"
    @State private var promptQuestion = promptCatalog[0]
    @State private var promptAnswer = ""
    @State private var appearanceSelf = "average"
    @State private var selectedInterests: Set<String> = ["books"]
    @State private var pickerItem: PhotosPickerItem?
    @State private var status: String?
    @State private var saving = false
    @StateObject private var recorder = VoiceRecorder()
    @StateObject private var player = VoicePlayer()

    var body: some View {
        NavigationStack {
            Form {
                Section("Voice intro") {
                    Text("Record about 15 seconds. People hear this before they see your photos.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if session.me?.voiceUrl != nil {
                        Button("Play saved intro") {
                            player.toggle(urlString: session.me?.voiceUrl)
                        }
                    }
                    Button(recorder.isRecording ? "Stop recording" : "Record intro") {
                        Task { await toggleRecord() }
                    }
                    if recorder.fileURL != nil && !recorder.isRecording {
                        Button("Save intro") { Task { await saveVoice() } }
                    }
                }
                Section("Photos") {
                    if let photos = session.me?.photos, !photos.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(photos) { photo in
                                    RemotePhoto(url: photo.url)
                                        .frame(width: 92, height: 120)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                }
                            }
                        }
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Add a photo", systemImage: "photo.badge.plus")
                    }
                }
                Section("About you") {
                    TextField("Job", text: $job)
                    TextField("City", text: $city)
                    TextField("Bio", text: $bio, axis: .vertical)
                        .lineLimit(3...6)
                    Picker("How you describe your appearance", selection: $appearanceSelf) {
                        ForEach(appearanceCatalog, id: \.self) { Text($0.capitalized).tag($0) }
                    }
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
                Section("A prompt") {
                    Picker("Prompt", selection: $promptQuestion) {
                        ForEach(promptCatalog, id: \.self) { Text($0) }
                    }
                    TextField("Your answer", text: $promptAnswer, axis: .vertical)
                }
                if let status {
                    Section { Text(status).foregroundStyle(.secondary) }
                }
                Section {
                    Button(saving ? "Saving…" : "Finish profile") {
                        Task { await save() }
                    }
                    .disabled(saving)
                }
            }
            .navigationTitle("Build your profile")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Sign out") { Task { await session.signOut() } }
                }
            }
            .onChange(of: pickerItem) { _, item in
                Task { await upload(item) }
            }
            .onAppear {
                bio = session.me?.bio ?? ""
                job = session.me?.job ?? ""
                city = session.me?.city.isEmpty == false ? session.me!.city : "New York, NY"
                appearanceSelf = session.me?.appearanceSelf?.isEmpty == false ? session.me!.appearanceSelf! : "average"
                if let interests = session.me?.interests, !interests.isEmpty {
                    selectedInterests = Set(interests)
                }
            }
        }
    }

    private func toggleRecord() async {
        do {
            if recorder.isRecording {
                recorder.stop()
            } else {
                try recorder.start()
            }
        } catch {
            status = error.localizedDescription
        }
    }

    private func saveVoice() async {
        guard let url = recorder.fileURL, let data = try? Data(contentsOf: url) else { return }
        do {
            session.me = try await APIClient.shared.uploadVoice(data: data, seconds: max(recorder.seconds, 1))
        } catch {
            status = error.localizedDescription
        }
    }

    private func upload(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            try await APIClient.shared.uploadPhoto(data: data, mime: "image/jpeg")
            await session.refreshMe()
        } catch {
            status = error.localizedDescription
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        do {
            let updated = try await APIClient.shared.updateProfile([
                "bio": bio,
                "job": job,
                "city": city,
                "prompts": [["question": promptQuestion, "answer": promptAnswer]],
                "appearanceSelf": appearanceSelf,
                "interests": Array(selectedInterests),
            ])
            session.me = updated
            if updated.profileComplete != true {
                status = "Add a voice intro, at least one photo, a short bio, and a prompt answer."
            }
        } catch {
            status = error.localizedDescription
        }
    }
}
