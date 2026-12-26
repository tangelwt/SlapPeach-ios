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
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SlapPeachWordmark()
                            Spacer()
                            Button("Sign out") { Task { await session.signOut() } }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .jellyPill()
                            Text("18+ only")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .jellyPill()
                        }
                        progressBar
                        VStack(spacing: 4) {
                            Text("Set up your profile")
                                .font(.system(size: 28, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Add a few fun details so people can get to know the real you.")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.86))
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)

                        photosCard
                        promptCard
                        voiceCard
                        Button {
                            Task { await save() }
                        } label: {
                            HStack {
                                Text(saving ? "Saving…" : "Continue")
                                Spacer()
                                Image(systemName: "arrow.right")
                            }
                            .padding(.horizontal, 8)
                        }
                        .buttonStyle(.jellyPrimary)
                        .disabled(saving)

                        aboutCard

                        if let status {
                            Text(status)
                                .font(.footnote)
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 36)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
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

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.lagoon.opacity(0.35))
                    .overlay { Capsule().strokeBorder(.white.opacity(0.38), lineWidth: 1) }
                JellyGel(shape: Capsule(), rim: 1.4)
                    .frame(width: geo.size.width * 0.66)
            }
        }
        .frame(height: 8)
    }

    private var photosCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Add photos", systemImage: "camera.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("\((session.me?.photos ?? []).count) of 6 added")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.peachDeep)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.glassMilk, in: Capsule())
            }
            HStack(alignment: .top, spacing: 10) {
                photoSlot(0, tall: true)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(1..<5, id: \.self) { index in
                        photoSlot(index, tall: false)
                    }
                }
            }
            Text("Tip: Photos with you smiling get more slaps.")
                .font(.caption)
                .foregroundStyle(Theme.ink.opacity(0.75))
        }
        .padding(12)
        .jellyGlass(cornerRadius: 26, rim: 4)
    }

    @ViewBuilder
    private func photoSlot(_ index: Int, tall: Bool) -> some View {
        let photos = session.me?.photos ?? []
        PhotosPicker(selection: $pickerItem, matching: .images) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.glassBright.opacity(0.55))
                if photos.indices.contains(index) {
                    RemotePhoto(url: photos[index].url)
                } else {
                    VStack(spacing: 6) {
                        JellyOrb(icon: "plus", fill: true, size: 28)
                        if !tall {
                            Text("Add photo")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Theme.ink)
                        }
                    }
                }
            }
            .frame(maxWidth: tall ? 120 : .infinity)
            .frame(height: tall ? 132 : 62)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                if photos.indices.contains(index) {
                    GlassRim(shape: RoundedRectangle(cornerRadius: 18), width: 3)
                } else {
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
                }
            }
        }
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Answer a prompt", systemImage: "text.bubble.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("Required")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.teal)
            }
            Picker("Prompt", selection: $promptQuestion) {
                ForEach(promptCatalog, id: \.self) { Text($0) }
            }
            .tint(Theme.peach)
            TextField("Your answer", text: $promptAnswer, axis: .vertical)
                .lineLimit(2...3)
                .padding(10)
                .background(Theme.glassMilk.opacity(0.9), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .foregroundStyle(Theme.ink)
        }
        .padding(12)
        .jellyGlass(cornerRadius: 26, rim: 4)
    }

    private var voiceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Add a voice intro", systemImage: "mic.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("Optional")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.teal)
            }
            Text("Let them hear your vibe in 15 seconds.")
                .font(.footnote)
                .foregroundStyle(Theme.ink.opacity(0.75))
            VoiceWaveform(isPlaying: recorder.isRecording || player.isPlaying, barCount: 28, warm: true)
                .frame(maxWidth: .infinity)
            HStack(spacing: 12) {
                Text(recorder.isRecording ? String(format: "0:%02d / 0:15", Int(recorder.seconds)) : "0:07 / 0:15")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Button {
                    player.toggle(urlString: session.me?.voiceUrl)
                } label: {
                    Label("Play", systemImage: "play.fill")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.jelly)
                .disabled(session.me?.voiceUrl == nil && !recorder.isRecording)
                Button {
                    Task { await toggleRecord() }
                } label: {
                    JellyOrb(icon: recorder.isRecording ? "stop.fill" : "mic.fill", fill: true, size: 52)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(recorder.isRecording ? "Tap to stop" : "Tap to record")
            }
            if recorder.fileURL != nil && !recorder.isRecording {
                Button("Save intro") { Task { await saveVoice() } }
                    .buttonStyle(.jellyPrimary)
            }
        }
        .padding(12)
        .jellyGlass(cornerRadius: 26, rim: 4)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("About you")
                .font(.headline.weight(.bold))
                .foregroundStyle(Theme.ink)
            TextField("Job", text: $job)
            TextField("City", text: $city)
            TextField("Bio", text: $bio, axis: .vertical)
                .lineLimit(3...6)
            Picker("How you describe your appearance", selection: $appearanceSelf) {
                ForEach(appearanceCatalog, id: \.self) { Text($0.capitalized).tag($0) }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(interestCatalog, id: \.self) { interest in
                    Toggle(interest.capitalized, isOn: Binding(
                        get: { selectedInterests.contains(interest) },
                        set: { on in
                            if on { selectedInterests.insert(interest) }
                            else { selectedInterests.remove(interest) }
                        }
                    ))
                    .tint(Theme.peach)
                    .font(.footnote.weight(.semibold))
                }
            }
        }
        .padding(16)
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
