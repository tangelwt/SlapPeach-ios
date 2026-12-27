import AVFoundation
import PhotosUI
import SwiftUI

private extension View {
    func profileInput() -> some View {
        background(Color(hex: 0xFBEBE1), in: RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(.white.opacity(0.68), lineWidth: 0.8)
                    .allowsHitTesting(false)
            }
    }

    func profileField() -> some View {
        textFieldStyle(.plain)
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 44)
            .profileInput()
    }

    func profileControl() -> some View {
        background(Color(hex: 0xFAFCF9), in: Capsule())
            .overlay { Capsule().strokeBorder(.white, lineWidth: 0.8).allowsHitTesting(false) }
            .shadow(color: Theme.tealDeep.opacity(0.08), radius: 2, y: 1)
    }
}

/// Profile setup and later edits use the same draft and the same controls.
struct ProfileEditor: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Profile
    @State private var question: String
    @State private var answer: String
    @State private var mainPromptID: String?
    @State private var lookingAnswer: String
    @State private var winAnswer: String
    @State private var interests: Set<String>
    @State private var appearance: String
    @State private var showBasics: Bool
    @State private var pickerItem: PhotosPickerItem?
    @State private var showPhotoSources = false
    @State private var showLibrary = false
    @State private var showCamera = false
    @State private var photoError: String?
    @State private var removeVoice = false
    @State private var confirmVoiceRemoval = false
    private let photoLimit = 5
    @State private var preview: Photo?
    @State private var status: String?
    @State private var busy = false
    @State private var requestingMic = false
    @StateObject private var recorder = VoiceRecorder()
    @StateObject private var player = VoicePlayer()
    @FocusState private var editingAnswer: Bool
    @FocusState private var editingLookingAnswer: Bool
    @FocusState private var editingWinAnswer: Bool

    let onboarding: Bool
    /// True when this editor is the Me tab itself: no close button, and the
    /// paid matches / preferences / safety / sign-out entries are integrated.
    let embedded: Bool

    init(profile: Profile, onboarding: Bool = false, embedded: Bool = false) {
        self.onboarding = onboarding
        self.embedded = embedded
        var initial = profile
        if onboarding && initial.city.isEmpty { initial.city = "New York, NY" }
        _draft = State(initialValue: initial)
        // Me tab order has "I'm looking for" and "The way to win me
        // over" as their own sections near the bottom, so the
        // answer-a-prompt card edits the first other prompt there
        // instead of duplicating either fixed section.
        let mainPrompt = embedded
            ? profile.prompts.first {
                $0.question != "I'm looking for" && $0.question != "The way to win me over"
            }
            : profile.prompts.first
        _question = State(initialValue: mainPrompt?.question ?? promptCatalog[0])
        _answer = State(initialValue: mainPrompt?.answer ?? "")
        _mainPromptID = State(initialValue: mainPrompt?.id)
        _lookingAnswer = State(initialValue: profile.prompts.first { $0.question == "I'm looking for" }?.answer ?? "")
        _winAnswer = State(initialValue: profile.prompts.first { $0.question == "The way to win me over" }?.answer ?? "")
        _interests = State(initialValue: Set(profile.interests ?? []))
        _appearance = State(initialValue: profile.appearanceSelf.flatMap { $0.isEmpty ? nil : $0 } ?? "average")
        _showBasics = State(initialValue: embedded || (onboarding && profile.bio.isEmpty))
    }

    private var voiceURL: String? {
        recorder.fileURL?.absoluteString ?? (removeVoice ? nil : draft.voiceUrl)
    }

    /// Profile completion as a percentage (0-100). Only the first
    /// four sections count, 25% each; "I'm looking for", "The way
    /// to win me over" and paid matches do not participate.
    /// - Photos: 5% each, capped at 5 photos (25%).
    /// - Answer a prompt: character count of the first prompt
    ///   answer, 60 characters = full 25%, proportional, capped.
    /// - Voice intro: 10 seconds = full 25%, proportional
    ///   (recording still caps at 15 seconds); no voice = 0.
    /// - About you: filled fields / total fields x 25%.
    /// All inputs are @State/@StateObject, so editing updates the
    /// percentage and bar in real time.
    private var completionPercent: Double {
        let photoScore = Double(min(draft.photos.count, 5)) * 5
        let answerCharacters = answer.trimmingCharacters(in: .whitespacesAndNewlines).count
        let answerScore = min(Double(answerCharacters) / 60, 1) * 25
        let voiceSeconds = recorder.fileURL == nil ? draft.voiceSeconds ?? 0 : recorder.seconds
        let voiceScore = voiceURL == nil ? 0 : min(max(voiceSeconds, 0) / 10, 1) * 25
        let aboutFields = [
            !draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !draft.job.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !draft.city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !draft.bio.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !appearance.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !interests.isEmpty,
        ]
        let aboutScore = Double(aboutFields.filter { $0 }.count) / Double(aboutFields.count) * 25
        return min(photoScore + answerScore + voiceScore + aboutScore, 100)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 9) {
                ProfileHeader(title: onboarding ? "Set up your profile" : "Edit profile",
                              progressPercent: completionPercent, onboarding: onboarding,
                              showsClose: !embedded, showsPreferences: embedded) {
                    if onboarding {
                        Task { await session.signOut() }
                    } else {
                        dismiss()
                    }
                }
                .disabled(requestingMic)
                // Me tab section order: photos, answer a prompt, voice
                // intro, about you, I'm looking for, the way to win me
                // over, paid matches. The two fixed prompt sections are
                // excluded from the extra prompt cards above so neither
                // title is duplicated on the Me tab.
                photosCard
                promptCard
                if embedded {
                    ForEach(draft.prompts.filter {
                        $0.id != mainPromptID
                            && $0.question != "I'm looking for"
                            && $0.question != "The way to win me over"
                    }) { prompt in
                        PromptCard(prompt: prompt)
                    }
                }
                voiceCard
                basicsCard
                if embedded {
                    lookingForCard
                    winMeOverCard
                    paidMatchesCard
                }
                if let status {
                    Text(status)
                        .font(.footnote.bold())
                        .foregroundStyle(Theme.ink)
                        .padding(12)
                        .background { ProfileCloud() }
                }
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        if busy {
                            ProgressView().tint(.white)
                        } else {
                            Text(LocalizedStringKey(onboarding ? "Continue" : "Save"))
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .frame(maxWidth: 194)
                }
                .buttonStyle(.jellyPrimary)
                .disabled(recorder.isRecording || requestingMic)
                .padding(.top, 3)
            }
            .disabled(busy)
            .padding(.horizontal, 17)
            .padding(.top, 5)
            // Clear the floating dock so Save can
            // always be scrolled fully above it and tapped.
            .padding(.bottom, embedded ? 110 : 24)
        }
        .background(ScreenBackground(page: embedded ? .profile : .editor))
        .scrollDismissesKeyboard(.interactively)
        .gesture(DismissKeyboardOnBackgroundTap())
        .fontDesign(.rounded)
        .environment(\.colorScheme, .light)
        .photosPicker(isPresented: $showLibrary, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            if let item { Task { await addPhoto(from: item) } }
        }
        .fullScreenCover(isPresented: $showCamera) {
            ProfileCamera { image in
                showCamera = false
                if let image { Task { await addPhoto(cameraImage: image) } }
            }
            .ignoresSafeArea()
        }
        .alert("Add a photo", isPresented: Binding(
            get: { photoError != nil }, set: { if !$0 { photoError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(photoError ?? "") }
        .fullScreenCover(item: $preview) { photo in
            FullScreenPhotoViewer(photo: photo) { preview = nil }
        }
        .onDisappear {
            requestingMic = false
            player.stop()
            if showCamera || preview != nil || showLibrary {
                if recorder.isRecording { recorder.stop() }
            } else {
                recorder.discard()
            }
        }
    }


    /// "I'm looking for" as its own editable section, between
    /// About you and "The way to win me over" on the Me tab.
    private var lookingForCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            EditorHeading("I'm looking for", icon: "heart.fill")
            VStack(alignment: .trailing, spacing: 0) {
                TextField("Your answer", text: $lookingAnswer, axis: .vertical)
                    .focused($editingLookingAnswer)
                    .lineLimit(2...5)
                    .font(.subheadline)
                HStack {
                    Text("\(lookingAnswer.count) characters")
                        .foregroundStyle(Theme.ink.opacity(0.7))
                    Spacer()
                    Button {
                        editingLookingAnswer.toggle()
                    } label: {
                        Label(editingLookingAnswer ? "Done" : "Edit", systemImage: editingLookingAnswer ? "checkmark" : "pencil")
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .foregroundStyle(Theme.ink)
                            .profileControl()
                    }
                }
                .font(.caption2.bold())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .profileInput()
        }
        .profileCard()
    }

    /// "The way to win me over" as its own editable section.
    private var winMeOverCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            EditorHeading("The way to win me over", icon: "sparkles")
            VStack(alignment: .trailing, spacing: 0) {
                TextField("Your answer", text: $winAnswer, axis: .vertical)
                    .focused($editingWinAnswer)
                    .lineLimit(2...5)
                    .font(.subheadline)
                HStack {
                    Text("\(winAnswer.count) characters")
                        .foregroundStyle(Theme.ink.opacity(0.7))
                    Spacer()
                    Button {
                        editingWinAnswer.toggle()
                    } label: {
                        Label(editingWinAnswer ? "Done" : "Edit", systemImage: editingWinAnswer ? "checkmark" : "pencil")
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .foregroundStyle(Theme.ink)
                            .profileControl()
                    }
                }
                .font(.caption2.bold())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .profileInput()
        }
        .profileCard()
    }

    /// Paid matches entry, last section of the Me tab.
    private var paidMatchesCard: some View {
        VStack(spacing: 8) {
            NavigationLink {
                PaidMatchView()
                    .toolbar(.hidden, for: .tabBar)
            } label: {
                meLinkRow(icon: "diamond.fill", title: "Paid matches",
                          detail: String(format: NSLocalizedString("%lld diamonds", comment: ""), session.me?.diamonds ?? draft.diamonds ?? 0))
            }
        }
        .buttonStyle(.plain)
        .profileCard()
    }

    private func meLinkRow(icon: String, title: LocalizedStringKey, detail: String?) -> some View {
        HStack(spacing: 10) {
            EditorIcon(icon: icon)
            Text(title).font(.headline.bold()).foregroundStyle(Theme.ink)
            Spacer()
            if let detail {
                Text(detail).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.peachDeep)
            }
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Theme.ink.opacity(0.55))
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }

    private var photosCard: some View {
        VStack(spacing: 7) {
            HStack {
                EditorHeading("Add photos", icon: "camera.fill")
                Spacer()
                Text("\(draft.photos.count) of \(max(photoLimit, draft.photos.count)) added")
                    .font(.caption2.bold())
                    .foregroundStyle(Theme.peachDeep)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(hex: 0xFBDDCA), in: Capsule())
                    .overlay { Capsule().strokeBorder(.white.opacity(0.8), lineWidth: 0.8) }
            }
            HStack(spacing: 8) {
                photoSlot(0)
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        photoSlot(1)
                        photoSlot(2)
                    }
                    HStack(spacing: 8) {
                        photoSlot(3)
                        photoSlot(4)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .frame(height: 144)
            HStack(spacing: 5) {
                Image(systemName: "lightbulb.fill").foregroundStyle(Theme.apricot)
                Text("Tip: Photos with you smiling get more slaps.")
                Spacer(minLength: 0)
                if draft.photos.count > photoLimit {
                    photoSlot(5).frame(width: 54, height: 46)
                }
            }
            .font(.caption2.weight(.medium))
            .foregroundStyle(Theme.tealDeep)
        }
        .profileCard()
        .confirmationDialog("Add a photo", isPresented: $showPhotoSources, titleVisibility: .visible) {
            Button("Choose from photos") { showLibrary = true }
            Button("Take a photo") { Task { await openCamera() } }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder
    private func photoSlot(_ index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: index == 0 ? 16 : 12)
        if draft.photos.indices.contains(index) {
            let photo = draft.photos[index]
            Button { preview = photo } label: {
                Color.clear
                    .overlay { RemotePhoto(url: photo.url) }
                    .clipShape(shape)
                    .contentShape(shape)
                    .overlay { shape.strokeBorder(.white.opacity(0.96), lineWidth: index == 0 ? 2.8 : 1.6) }
                    .overlay(alignment: .topLeading) {
                        if index == 0 {
                            Image(systemName: "checkmark.seal.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Theme.peachGradient)
                                .font(.title2.bold())
                                .shadow(color: Theme.peachDeep.opacity(0.4), radius: 3, y: 1)
                                .padding(8)
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if index == 0 {
                            Image(systemName: "ellipsis")
                                .font(.subheadline.bold())
                                .foregroundStyle(Theme.ink)
                                .frame(width: 26, height: 26)
                                .profileControl()
                                .padding(8)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View photo \(index + 1)")
        } else {
            Button { showPhotoSources = true } label: {
                shape.fill(LinearGradient(colors: [Color(hex: 0xDFF1ED), Color(hex: 0xC3E6DF)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay { shape.strokeBorder(.white.opacity(0.90), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])) }
                    .overlay {
                        VStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .frame(width: 28, height: 28)
                                .background {
                                    Circle().fill(RadialGradient(
                                        colors: [Color(hex: 0xFF8788), Color(hex: 0xFFAE90), Color(hex: 0xFFE6C7)],
                                        center: .center, startRadius: 2, endRadius: 14))
                                    GlassRim(shape: Circle(), width: 2)
                                }
                                .shadow(color: Theme.peachDeep.opacity(0.18), radius: 3, y: 2)
                            if index < 5 {
                                Text("Add photo")
                                    .font(.caption2.bold())
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .foregroundStyle(Theme.ink)
                            }
                        }
                    }
            }
            .buttonStyle(GelPressStyle())
            .accessibilityLabel("Add a photo")
            .disabled(recorder.isRecording || requestingMic)
        }
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                EditorHeading("Answer a prompt", icon: "bubble.left.fill")
                Spacer()
                Text("Required").editorTag()
            }
            Menu {
                ForEach(promptCatalog.filter { !embedded || ($0 != "I'm looking for" && $0 != "The way to win me over") }, id: \.self) { prompt in
                    Button(LocalizedStringKey(prompt)) { question = prompt }
                }
            } label: {
                HStack {
                    Text(LocalizedStringKey(question))
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .font(.subheadline.bold())
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(hex: 0xFCE5D5), in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.75), lineWidth: 0.8) }
            }
            VStack(alignment: .trailing, spacing: 0) {
                TextField("Your answer", text: $answer, axis: .vertical)
                    .focused($editingAnswer)
                    .lineLimit(2...5)
                    .font(.subheadline)
                HStack {
                    Text("\(answer.count) characters")
                        .foregroundStyle(Theme.ink.opacity(0.7))
                    Spacer()
                    Button {
                        editingAnswer.toggle()
                    } label: {
                        Label(editingAnswer ? "Done" : "Edit", systemImage: editingAnswer ? "checkmark" : "pencil")
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .foregroundStyle(Theme.ink)
                            .profileControl()
                    }
                }
                .font(.caption2.bold())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .profileInput()
            .padding(.top, -6)
        }
        .profileCard()
    }

    private var voiceCard: some View {
        VStack(spacing: 3) {
            HStack {
                EditorHeading("Add a voice intro", icon: "mic.fill")
                Spacer()
                Text("15 sec").editorTag()
            }
            Text("Let them hear your vibe in 15 seconds.")
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.tealDeep)
            VoiceWaveform(isPlaying: recorder.isRecording || player.isPlaying, barCount: 36, warm: true)
                .padding(.horizontal, 10)

            HStack(spacing: 0) {
                Text(verbatim: String(format: "0:%02d / 0:15", voiceDuration))
                    .font(.caption.bold().monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
                recordButton
                HStack(spacing: 4) {
                    if voiceURL != nil {
                        Button {
                            player.stop()
                            if recorder.fileURL != nil {
                                recorder.discard()
                            } else {
                                confirmVoiceRemoval = true
                            }
                        } label: {
                            Image(systemName: "trash").frame(width: 32, height: 32)
                        }
                        .accessibilityLabel(recorder.fileURL == nil ? "Delete voice intro" : "Discard recording")
                        .profileControl()
                    }
                    Button { player.toggle(urlString: voiceURL) } label: {
                        Label(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill")
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 7)
                            .frame(minHeight: 28)
                    }
                    .profileControl()
                    .disabled(voiceURL == nil)
                }
                .buttonStyle(.plain)
                .disabled(recorder.isRecording || requestingMic)
                .font(.caption.bold())
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 2)
            Text(LocalizedStringKey(recorder.isRecording ? "Tap to stop" : "Tap the mic to record or re-record"))
                .font(.caption2.weight(.semibold))
                .editorTag()
            if removeVoice && recorder.fileURL == nil {
                Button("Voice intro will be deleted on save. Undo") { removeVoice = false }
                    .font(.caption.bold()).tint(Theme.ink)
                    .padding(.top, 4)
            }
        }
        .profileCard()
        .alert("Delete voice intro?", isPresented: $confirmVoiceRemoval) {
            Button("Delete", role: .destructive) { removeVoice = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This takes effect when you save. Your profile will be hidden until you add a new intro.")
        }
    }

    private var voiceDuration: Int {
        guard voiceURL != nil else { return 0 }
        let seconds = recorder.fileURL == nil ? draft.voiceSeconds ?? 0 : recorder.seconds
        return min(15, max(0, Int(seconds.rounded())))
    }

    private var recordButton: some View {
        Button {
            if recorder.isRecording {
                recorder.stop()
            } else {
                player.stop()
                requestingMic = true
                Task {
                    defer { requestingMic = false }
                    guard await AVAudioApplication.requestRecordPermission() else {
                        status = String(localized: "Allow microphone access in Settings to record an intro.")
                        return
                    }
                    guard requestingMic else { return }
                    do {
                        try recorder.start()
                        status = nil
                    } catch {
                        status = error.localizedDescription
                    }
                }
            }
        } label: {
            GelMedallion(diameter: 62) {
                Image(systemName: recorder.isRecording ? "stop.fill" : "mic.fill")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
            }
            .background {
                Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1.2).padding(-5)
                Circle().strokeBorder(.white.opacity(0.36), lineWidth: 1.2).padding(-10)
            }
        }
        .buttonStyle(GelPressStyle())
        .disabled(requestingMic)
        .accessibilityLabel(recorder.isRecording ? "Stop recording" : "Record intro")
    }

    private var basicsCard: some View {
        DisclosureGroup(isExpanded: $showBasics) {
            VStack(spacing: 8) {
                TextField("Name", text: $draft.displayName).profileField()
                TextField("Job", text: $draft.job).profileField()
                TextField("City", text: $draft.city).profileField()
                TextField("Bio", text: $draft.bio, axis: .vertical).lineLimit(2...6).profileField()
            }
            HStack {
                Text("How you describe your appearance").font(.subheadline)
                Spacer()
                Picker("How you describe your appearance", selection: $appearance) {
                    ForEach(appearanceCatalog, id: \.self) { value in
                        Text(LocalizedStringKey(value.capitalized)).tag(value)
                    }
                }
                .labelsHidden()
            }
            Text("Interests you list").font(.subheadline.bold()).frame(maxWidth: .infinity, alignment: .leading)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: 8) {
                ForEach(interestCatalog, id: \.self) { interest in
                    SelectionPill(title: LocalizedStringKey(interest.capitalized), value: interest, selection: $interests)
                }
            }
        } label: {
            EditorHeading("About you", icon: "person.fill")
        }
        .tint(Theme.ink)
        .profileCard()
    }

    private func openCamera() async {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            photoError = String(localized: "Camera unavailable. Choose an existing photo.")
            return
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            photoError = String(localized: "Allow camera access in Settings to take a photo.")
            return
        }
        showCamera = true
    }

    private func addPhoto(from item: PhotosPickerItem? = nil, cameraImage: UIImage? = nil) async {
        guard !busy, draft.photos.count < photoLimit else { return }
        busy = true
        defer {
            busy = false
            pickerItem = nil
        }
        do {
            var image = cameraImage
            if let item, let data = try await item.loadTransferable(type: Data.self) {
                image = UIImage(data: data)
            }
            guard let image else {
                throw APIClientError.message("Could not open this photo.")
            }
            // Normalize orientation, strip capture metadata and fit the JSON upload limit.
            let ratio = min(1, 2048 / max(1, max(image.size.width, image.size.height)))
            let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.84) { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
            let photos = try await APIClient.shared.uploadPhoto(data: jpeg, mime: "image/jpeg")
            draft.photos = photos
            session.me?.photos = photos
        } catch {
            photoError = error.localizedDescription
        }
    }

    private func save() async {
        guard !busy, !recorder.isRecording, !requestingMic else { return }
        busy = true
        status = nil
        player.stop()
        defer { busy = false }
        do {
            if let url = recorder.fileURL {
                let data = try Data(contentsOf: url)
                let uploaded = try await APIClient.shared.uploadVoice(data: data, seconds: max(recorder.seconds, 1))
                removeVoice = false
                draft.voiceUrl = uploaded.voiceUrl
                draft.voiceSeconds = uploaded.voiceSeconds
                session.me?.voiceUrl = uploaded.voiceUrl
                session.me?.voiceSeconds = uploaded.voiceSeconds
                recorder.discard()
            }
            var prompts = draft.prompts.map { ["question": $0.question, "answer": $0.answer] }
            if !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let first = ["question": question, "answer": answer]
                if embedded, let index = prompts.firstIndex(where: {
                    $0["question"] != "I'm looking for" && $0["question"] != "The way to win me over"
                }) {
                    prompts[index] = first
                } else if prompts.isEmpty || embedded {
                    prompts.insert(first, at: 0)
                } else {
                    prompts[0] = first
                }
            }
            if embedded {
                let trimmedLooking = lookingAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmedLooking.isEmpty {
                    prompts.removeAll { $0["question"] == "I'm looking for" }
                } else if let index = prompts.firstIndex(where: { $0["question"] == "I'm looking for" }) {
                    prompts[index] = ["question": "I'm looking for", "answer": lookingAnswer]
                } else {
                    prompts.append(["question": "I'm looking for", "answer": lookingAnswer])
                }
                let trimmedWin = winAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmedWin.isEmpty {
                    prompts.removeAll { $0["question"] == "The way to win me over" }
                } else if let index = prompts.firstIndex(where: { $0["question"] == "The way to win me over" }) {
                    prompts[index] = ["question": "The way to win me over", "answer": winAnswer]
                } else {
                    prompts.append(["question": "The way to win me over", "answer": winAnswer])
                }
            }
            let updated = try await APIClient.shared.updateProfile([
                "displayName": draft.displayName,
                "bio": draft.bio,
                "job": draft.job,
                "city": draft.city,
                "prompts": prompts,
                "appearanceSelf": appearance,
                "interests": interests.sorted(),
                "removeVoice": removeVoice,
            ])
            if removeVoice && updated.voiceUrl != nil {
                throw APIClientError.message("The server could not delete this voice intro.")
            }
            removeVoice = false
            session.me = updated
            draft = updated
            if embedded {
                status = String(localized: "Saved")
            } else if !onboarding {
                dismiss()
            } else if updated.profileComplete != true {
                showBasics = true
                status = String(localized: "Add a voice intro, at least one photo, a short bio, and a prompt answer.")
            }
        } catch {
            status = error.localizedDescription
        }
    }
}

private struct ProfileCamera: UIViewControllerRepresentable {
    let completion: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(completion) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        camera.sourceType = .camera
        camera.cameraCaptureMode = .photo
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let completion: (UIImage?) -> Void

        init(_ completion: @escaping (UIImage?) -> Void) { self.completion = completion }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            completion(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { completion(nil) }
    }
}

/// Apple Photos-style full-screen viewer: white background, image
/// centered, pinch to zoom, double-tap to toggle zoom, swipe down
/// (or the close button) to dismiss. Replaces the old partial sheet.
struct FullScreenPhotoViewer: View {
    let photo: Photo
    let onClose: () -> Void

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var dragDown: CGFloat = 0

    var body: some View {
        ZStack {
            Color.white
                .opacity(1 - min(dragDown / 500, 0.6))
                .ignoresSafeArea()

            AsyncImage(url: URL(string: photo.url)) { image in
                image
                    .resizable()
                    .scaledToFit()
            } placeholder: {
                ProgressView()
                    .tint(Theme.tealDeep)
            }
            .scaleEffect(scale)
            .offset(x: offset.width, y: offset.height + dragDown)
            .gesture(magnify)
            .simultaneousGesture(pan)
            .onTapGesture(count: 2) { toggleZoom() }

            VStack {
                HStack {
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.headline.bold())
                            .foregroundStyle(Theme.ink)
                            .frame(width: 44, height: 44)
                            .jellyPill(tone: .frosted)
                            .contentShape(Circle())
                    }
                    .accessibilityLabel("Close")
                }
                Spacer()
            }
            .padding()
            .opacity(dragDown > 40 ? 0 : 1)
        }
        .statusBarHidden(true)
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(max(lastScale * value.magnification, 1), 5)
            }
            .onEnded { _ in
                lastScale = scale
                if scale <= 1 { reset() }
            }
    }

    private var pan: some Gesture {
        DragGesture()
            .onChanged { value in
                if scale > 1 {
                    offset = CGSize(
                        width: lastOffset.width + value.translation.width,
                        height: lastOffset.height + value.translation.height
                    )
                } else {
                    // Swipe down to dismiss, like Apple Photos.
                    dragDown = max(value.translation.height, 0)
                }
            }
            .onEnded { value in
                if scale > 1 {
                    lastOffset = offset
                } else if value.translation.height > 120 {
                    onClose()
                } else {
                    withAnimation(.spring(duration: 0.3)) { dragDown = 0 }
                }
            }
    }

    private func toggleZoom() {
        withAnimation(.spring(duration: 0.3)) {
            if scale > 1 {
                reset()
            } else {
                scale = 2.5
                lastScale = 2.5
            }
        }
    }

    private func reset() {
        scale = 1
        lastScale = 1
        offset = .zero
        lastOffset = .zero
        dragDown = 0
    }
}
