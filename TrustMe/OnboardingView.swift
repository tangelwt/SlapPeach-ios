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
    @Environment(\.tabIsActive) private var tabIsActive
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
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var photoToDelete: Photo?
    @State private var confirmPhotoDeletion = false
    @State private var updatingPhotos = false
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
        _draft = State(initialValue: profile)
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
        let selectedInterests = (profile.interests ?? []).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }.filter { !$0.isEmpty }
        _interests = State(initialValue: Set(selectedInterests))
        _appearance = State(initialValue: profile.appearanceSelf ?? "")
        _showBasics = State(initialValue: embedded || (onboarding && profile.bio.isEmpty))
    }

    private var voiceURL: String? {
        recorder.fileURL?.absoluteString ?? (removeVoice ? nil : draft.voiceUrl)
    }

    private var completionPercent: Double {
        func filled(_ s: String?) -> Bool {
            !(s ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        var total = 0
        if filled(draft.displayName) && filled(draft.email) && filled(draft.birthdate) { total += 15 }
        let me = session.me ?? draft
        if filled(me.gender) && !me.interestedIn.isEmpty { total += 15 }
        if !draft.photos.isEmpty { total += 15 }
        if voiceURL != nil && !recorder.isRecording { total += 15 }
        if draft.photos.count > 1 { total += 10 }
        if filled(draft.bio) { total += 5 }
        if filled(answer) || filled(winAnswer) || draft.prompts.contains(where: {
            $0.id != mainPromptID && $0.question != "I'm looking for" &&
            $0.question != "The way to win me over" && filled($0.answer)
        }) { total += 5 }
        total += [0, 4, 7, 10][min(interests.count, 3)]
        if filled(draft.datingGoal) { total += 5 }
        if me.preferencesConfigured == true { total += 5 }
        return Double(total)
    }

    private var saveTitle: LocalizedStringKey {
        if !onboarding { return "Save" }
        return voiceURL == nil ? "Record a voice intro to finish" : "完成注册，开始匹配"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: Theme.pageSectionSpacing) {
                ProfileHeader(title: onboarding ? "3 / 3 · 照片和语音" : "Edit profile",
                              progressPercent: completionPercent, onboarding: onboarding,
                              showsClose: !embedded, showsPreferences: embedded) {
                    if onboarding {
                        Task { await session.signOut() }
                    } else {
                        dismiss()
                    }
                }
                .disabled(requestingMic)
                if onboarding {
                    photosCard
                    voiceCard
                    Text("A voice intro is required. Add at least 1 photo (up to 5) and record your voice intro to finish signing up. Without a voice intro you cannot join AI dating or be recommended.")
                        .font(.footnote.weight(.medium)).profileCard()
                } else {
                    if embedded && session.me?.canParticipate == true {
                        paidMatchesCard
                    }
                    if embedded, let membership = session.me?.founding {
                        FoundingPeachCard(member: membership, userID: draft.id)
                    }
                    if session.me?.canParticipate != true {
                        Text(draft.photos.isEmpty ? "体验中 · 至少需要一张照片和一段语音才能匹配。" : "体验中 · 录制语音并保存后即可参与匹配。")
                            .font(.subheadline.bold()).profileCard()
                        voiceCard
                        if recorder.fileURL != nil && !recorder.isRecording && !draft.photos.isEmpty {
                            Button("保存语音，开启匹配") { Task { await save() } }
                                .buttonStyle(.jellyPrimary)
                        }
                    }
                    photosCard
                    promptCard
                    ForEach(draft.prompts.filter {
                        $0.id != mainPromptID && $0.question != "I'm looking for" && $0.question != "The way to win me over"
                    }) { prompt in
                        PromptCard(prompt: prompt)
                    }
                    if session.me?.canParticipate == true { voiceCard }
                    basicsCard
                    if embedded {
                        lookingForCard
                        winMeOverCard
                    }
                }
                if let status {
                    Text(status)
                        .font(.footnote.bold())
                        .foregroundStyle(Theme.ink)
                        .padding(12)
                        .background { ProfileCloud() }
                }
                if !onboarding && completionPercent < 100 && session.me?.canParticipate == true {
                    DisclosureGroup("如何提高资料完成度？") {
                        Text("兴趣选 1 个得 4%，2 个共 7%，3 个及以上共 10%。\n第二张照片 +10% · 简介 +5% · 回答话题 +5% · 交友目的 +5% · 在偏好设置中保存年龄和距离 +5%")
                            .font(.caption).padding(.top, 5)
                    }.font(.subheadline.bold()).profileCard()
                }
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        if busy {
                            ProgressView().tint(.white)
                        } else {
                            Text(saveTitle)
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .frame(maxWidth: 194)
                }
                .buttonStyle(.jellyPrimary)
                .disabled(recorder.isRecording || requestingMic || draft.photos.isEmpty || (onboarding && voiceURL == nil))
                .padding(.top, 3)
            }
            .disabled(busy)
            .padding(.horizontal, 17)
            .padding(.top, Theme.pageTopPadding)
            // Clear the floating dock so Save can
            // always be scrolled fully above it and tapped.
            .padding(.bottom, embedded ? 110 : 24)
        }
        .background(ScreenBackground(page: embedded ? .profile : .editor))
        .scrollDismissesKeyboard(.interactively)
        .gesture(DismissKeyboardOnBackgroundTap())
        .fontDesign(.rounded)
        .environment(\.colorScheme, .light)
        .photosPicker(isPresented: $showLibrary, selection: $pickerItems,
                      maxSelectionCount: max(1, photoLimit - draft.photos.count),
                      selectionBehavior: .ordered, matching: .images)
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            pickerItems = []
            Task { await addPhotos(items) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            PhotoCamera { image in
                showCamera = false
                if let image { Task { await addPhotos([], cameraImage: image) } }
            }
            .ignoresSafeArea()
        }
        .alert("Delete this photo?", isPresented: $confirmPhotoDeletion, presenting: photoToDelete) { photo in
            Button("Delete", role: .destructive) {
                photoToDelete = nil
                Task { await deletePhoto(photo) }
            }
            Button("Cancel", role: .cancel) { photoToDelete = nil }
        } message: { photo in
            if draft.photos.count == 1 {
                Text(onboarding ? "删除后，需要重新添加至少 1 张照片才能完成注册。" : "删除最后一张照片将暂停匹配。语音和已有聊天会保留。")
            } else if draft.photos.first?.id == photo.id {
                Text("删除后，下一张照片将成为主图。")
            } else {
                Text("这张照片会立即从你的资料中删除。")
            }
        }
        .alert("Could not update photos", isPresented: Binding(
            get: { photoError != nil }, set: { if !$0 { photoError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(photoError ?? "") }
        .fullScreenCover(item: $preview, onDismiss: {
            if photoToDelete != nil { confirmPhotoDeletion = true }
        }) { photo in
            FullScreenPhotoViewer(photo: photo, onClose: { preview = nil }, onRemove: {
                photoToDelete = photo
                preview = nil
            })
        }
        .onChange(of: tabIsActive) { _, active in
            // A retained tab does not disappear. Never continue recording
            // off screen, including after a late microphone permission reply.
            guard !active else { return }
            requestingMic = false
            player.stop()
            if recorder.isRecording { recorder.stop() }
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

    /// Paid matches entry, first section of the Me tab.
    private var paidMatchesCard: some View {
        VStack(spacing: 8) {
            NavigationLink {
                PaidMatchView()
                    .toolbar(.hidden, for: .tabBar)
            } label: {
                meLinkRow(icon: "diamond.fill", title: "爱好对对碰",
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
                if updatingPhotos { ProgressView().controlSize(.small) }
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
                // A legacy sixth image is removable, never a new upload slot.
                if draft.photos.count > photoLimit {
                    photoSlot(photoLimit).frame(width: 54, height: 46)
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
                    .overlay { RemotePhoto(url: photo.url).id(photo.id) }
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
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View photo \(index + 1)")
            .overlay(alignment: .topTrailing) {
                Button {
                    photoToDelete = photo
                    confirmPhotoDeletion = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.bold())
                        .foregroundStyle(Theme.ink)
                        .frame(width: 22, height: 22)
                        .profileControl()
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .offset(x: 6, y: -6)
                .accessibilityLabel("Delete photo \(index + 1)")
            }
            .disabled(recorder.isRecording || requestingMic)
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
                            if index < photoLimit {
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
            .disabled(recorder.isRecording || requestingMic || draft.photos.count >= photoLimit)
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
                    Button { player.toggle(urlString: voiceURL, hintedSeconds: Double(voiceDuration)) } label: {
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
            if player.loadFailed {
                Text("语音暂时无法播放，请重试。").font(.caption).foregroundStyle(.red)
            }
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
                    guard requestingMic, tabIsActive else { return }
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

    private var appearanceChoices: [String] {
        if appearance.isEmpty || appearanceCatalog.contains(appearance) {
            return appearanceCatalog
        }
        return appearanceCatalog + [appearance]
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
                Text("交友目的").font(.subheadline)
                Spacer()
                Picker("交友目的", selection: Binding(
                    get: { draft.datingGoal ?? "" }, set: { draft.datingGoal = $0 }
                )) {
                    Text("暂不填写").tag("")
                    Text("认真恋爱").tag("relationship")
                    Text("轻松约会").tag("casual")
                    Text("认识朋友").tag("friends")
                    Text("顺其自然").tag("open")
                }.labelsHidden()
            }
            HStack {
                Text("How you describe your appearance").font(.subheadline)
                Spacer()
                Picker("How you describe your appearance", selection: $appearance) {
                    Text("暂不填写").tag("")
                    ForEach(appearanceChoices, id: \.self) { value in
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
        do {
            try await PhotoCamera.requestAccess()
            showCamera = true
        } catch {
            photoError = error.localizedDescription
        }
    }

    // Keep unsaved profile fields and recordings intact when the album changes.
    private func applyPhotos(_ update: PhotoUpdate) {
        guard var me = session.me, me.id == draft.id else { return }
        for old in draft.photos where !update.photos.contains(where: { $0.url == old.url }) {
            PhotoDiskCache.shared.removePhoto(at: old.url)
        }
        draft.photos = update.photos
        me.photos = update.photos
        // Older servers omit this list. Clear the old one so Profile
        // falls back to the photos and voice on the updated account.
        me.profileMissing = update.profileMissing
        draft.profileMissing = update.profileMissing
        if let founding = update.founding {
            me.founding = founding
            me.foundingBadge = founding.visible
        }
        if let complete = update.profileComplete { me.profileComplete = complete }
        if let onboarded = update.onboardingComplete { me.onboardingComplete = onboarded }
        session.me = me
    }

    private func syncPhotosAfterError() async {
        // A lost response can follow a successful write. Re-read before retrying.
        guard let me = try? await APIClient.shared.me(), me.id == draft.id else { return }
        applyPhotos(PhotoUpdate(photos: me.photos, founding: me.founding, profileComplete: me.profileComplete,
                                profileMissing: me.profileMissing, onboardingComplete: me.onboardingComplete))
    }

    private func uploadPhoto(_ image: UIImage) async throws {
        guard session.me?.id == draft.id else { throw CancellationError() }
        let jpeg = PhotoCamera.jpeg(from: image)
        let update = try await APIClient.shared.uploadPhoto(data: jpeg, mime: "image/jpeg")
        applyPhotos(update)
    }

    private func addPhotos(_ items: [PhotosPickerItem], cameraImage: UIImage? = nil) async {
        guard !busy, draft.photos.count < photoLimit else { return }
        busy = true
        updatingPhotos = true
        status = nil
        defer { busy = false; updatingPhotos = false }
        do {
            if let cameraImage {
                try await uploadPhoto(cameraImage)
                return
            }
            // Decode and send one at a time, preserving the order chosen in Photos.
            for item in items {
                guard draft.photos.count < photoLimit else { break }
                guard let data = try await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else {
                    throw APIClientError.message("Could not open this photo.")
                }
                try await uploadPhoto(image)
            }
        } catch {
            await syncPhotosAfterError()
            photoError = error.localizedDescription
        }
    }

    private func deletePhoto(_ photo: Photo) async {
        guard !busy, session.me?.id == draft.id, draft.photos.contains(where: { $0.id == photo.id }) else { return }
        busy = true
        updatingPhotos = true
        status = nil
        defer { busy = false; updatingPhotos = false }
        do {
            let update = try await APIClient.shared.deletePhoto(id: photo.id)
            applyPhotos(update)
        } catch {
            await syncPhotosAfterError()
            if draft.photos.contains(where: { $0.id == photo.id }) { photoError = error.localizedDescription }
        }
    }

    private func save() async {
        guard !busy, !recorder.isRecording, !requestingMic else { return }
        busy = true
        status = nil
        player.stop()
        defer { busy = false }
        do {
            guard !draft.photos.isEmpty else { status = "请先添加一张照片。"; return }
            if onboarding {
                let updated: Profile
                if let url = recorder.fileURL {
                    let data = try Data(contentsOf: url)
                    updated = try await APIClient.shared.uploadVoice(data: data, seconds: max(recorder.seconds, 1))
                } else if voiceURL != nil {
                    updated = try await APIClient.shared.updateProfile([:])
                } else {
                    status = String(localized: "A voice intro is required to finish signing up. Without it you cannot join AI dating or be recommended.")
                    return
                }
                guard updated.onboardingComplete == true else {
                    status = "注册还未完成，请检查照片和语音后重试。"
                    return
                }
                recorder.discard()
                session.me = updated
                return
            }
            if let url = recorder.fileURL {
                let data = try Data(contentsOf: url)
                let uploaded = try await APIClient.shared.uploadVoice(data: data, seconds: max(recorder.seconds, 1))
                removeVoice = false
                draft.voiceUrl = uploaded.voiceUrl
                draft.voiceSeconds = uploaded.voiceSeconds
                session.me = uploaded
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
                "datingGoal": draft.datingGoal ?? "",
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
            } else {
                dismiss()
            }
        } catch {
            status = error.localizedDescription
        }
    }
}

/// Apple Photos-style full-screen viewer: white background, image
/// centered, pinch to zoom, double-tap to toggle zoom, swipe down
/// (or the close button) to dismiss. Replaces the old partial sheet.
struct FullScreenPhotoViewer: View {
    let photo: Photo
    let onClose: () -> Void
    let onRemove: () -> Void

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

            RemotePhoto(url: photo.url, fit: true, hitTesting: true)
            .scaleEffect(scale)
            .offset(x: offset.width, y: offset.height + dragDown)
            .gesture(magnify)
            .simultaneousGesture(pan)
            .onTapGesture(count: 2) { toggleZoom() }

            VStack {
                HStack {
                    Button(action: onRemove) {
                        Image(systemName: "trash")
                            .font(.headline.bold())
                            .foregroundStyle(Theme.peachDeep)
                            .frame(width: 44, height: 44)
                            .jellyPill(tone: .frosted)
                            .contentShape(Circle())
                    }
                    .accessibilityLabel("Delete photo")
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
