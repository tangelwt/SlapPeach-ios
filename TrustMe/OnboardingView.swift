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
            ZStack {
                ScreenBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        SlapPeachWordmark()
                        Text("Build your profile")
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)
                        Text("18+ only")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .jellyPill()

                        photosCard
                        promptCard
                        voiceCard
                        aboutCard

                        if let status {
                            Text(status)
                                .font(.footnote)
                                .foregroundStyle(.white)
                        }

                        Button {
                            Task { await save() }
                        } label: {
                            Text(saving ? "Saving…" : "Finish profile")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.jellyPrimary)
                        .disabled(saving)
                    }
                    .padding(18)
                    .padding(.bottom, 40)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Sign out") { Task { await session.signOut() } }
                        .foregroundStyle(.white)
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

    private var photosCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Photos")
                .font(.headline)
                .foregroundStyle(Theme.ink)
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
            } else {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.white.opacity(0.28))
                            .frame(width: 92, height: 120)
                            .overlay {
                                Image(systemName: "plus")
                                    .foregroundStyle(Theme.ink.opacity(0.6))
                            }
                    }
                }
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label("Add a photo", systemImage: "photo.badge.plus")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .jellyPill()
        }
        .padding(18)
        .jellyGlass(cornerRadius: 26)
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("A prompt")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Picker("Prompt", selection: $promptQuestion) {
                ForEach(promptCatalog, id: \.self) { Text($0) }
            }
            .tint(Theme.accent)
            TextField("Your answer", text: $promptAnswer, axis: .vertical)
                .padding(12)
                .background(Color.white.opacity(0.35), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(18)
        .jellyGlass(cornerRadius: 26)
    }

    private var voiceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Voice intro")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Text("Record about 15 seconds. People hear this before they see your photos.")
                .font(.footnote)
                .foregroundStyle(Theme.ink.opacity(0.7))
            HStack {
                VoiceWaveform(isPlaying: recorder.isRecording || player.isPlaying)
                Spacer()
                Text(recorder.isRecording ? "\(Int(recorder.seconds))s" : "15s")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.ink)
            }
            if session.me?.voiceUrl != nil {
                Button("Play saved intro") {
                    player.toggle(urlString: session.me?.voiceUrl)
                }
                .buttonStyle(.jelly)
            }
            Button(recorder.isRecording ? "Stop recording" : "Record intro") {
                Task { await toggleRecord() }
            }
            .buttonStyle(.jellyPrimary)
            if recorder.fileURL != nil && !recorder.isRecording {
                Button("Save intro") { Task { await saveVoice() } }
                    .buttonStyle(.jelly)
            }
        }
        .padding(18)
        .jellyGlass(cornerRadius: 26)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("About you")
                .font(.headline)
                .foregroundStyle(Theme.ink)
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
                .tint(Theme.accent)
            }
        }
        .padding(18)
        .jellyGlass(cornerRadius: 26)
        .foregroundStyle(Theme.ink)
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
