import SwiftUI
import UIKit
import PhotosUI
import QuickLook
import UniformTypeIdentifiers

struct MatchesListView: View {
    @EnvironmentObject private var session: SessionStore
    /// Set while a chat is pushed so MainTabView hides the dock and
    /// the chat input bar is not covered by it.
    @Binding var dockHidden: Bool
    init(dockHidden: Binding<Bool> = .constant(false)) {
        _dockHidden = dockHidden
    }

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.tabIsActive) private var tabIsActive
    @State private var matches: [MatchSummary] = []
    @State private var errorMessage: String?
    @State private var loading = true
    @State private var showLikes = false
    @State private var filter = "All"

    private var adultMatches: [MatchSummary] {
        matches.filter { $0.profile.age >= 18 }
    }

    private var conversations: [MatchSummary] {
        switch filter {
        case "Unread": return adultMatches.filter { ($0.unreadCount ?? 0) > 0 }
        case "Online": return adultMatches.filter { $0.online == true }
        default: return adultMatches
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground(page: .matches)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.pageSectionSpacing) {
                        SlapPeachWordmark(style: .matches)
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Matches")
                                    .font(.system(size: Theme.pageTitleSize, weight: .heavy, design: .rounded))
                                    .frame(height: Theme.pageTitleHeight)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .foregroundStyle(.white)
                                Text("Matches: \(adultMatches.count)")
                                    .font(.subheadline.weight(.medium))
                                    .frame(height: Theme.pageSubtitleHeight)
                                    .foregroundStyle(.white.opacity(0.86))
                            }
                            Spacer()
                        }

                        if !session.canParticipate {
                            Text("体验模式下保留已有聊天。请在「我的」补齐照片和语音，开启新匹配。")
                                .font(.footnote).profileCard()
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("New Matches")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Button("See all") { showLikes = true }
                                    .disabled(!session.canParticipate)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    Button { showLikes = true } label: {
                                        VStack(spacing: 6) {
                                            ZStack {
                                                JellyGel(shape: Circle(), rim: 2.5)
                                                    .frame(width: 57, height: 57)
                                                Image(systemName: "plus")
                                                    .font(.title2.weight(.bold))
                                                    .foregroundStyle(.white)
                                            }
                                            .frame(width: 64, height: 64)
                                            .overlay { Circle().stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, dash: [5])) }
                                            Text("You")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!session.canParticipate)
                                    ForEach(adultMatches) { match in
                                        NavigationLink(value: match) {
                                            VStack(spacing: 6) {
                                                GlassAvatar(profile: match.profile, diameter: 64, showsDot: match.online == true)
                                                Text("\(match.profile.displayName.split(separator: " ").first.map(String.init) ?? match.profile.displayName), \(match.profile.age)")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(.white)
                                                    .lineLimit(1)
                                            }
                                            .frame(width: 78)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Messages")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Text("All Chats")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .jellyPill()
                            }
                            HStack(spacing: 8) {
                                filterChip("All")
                                filterChip("Unread")
                                filterChip("Online")
                            }
                            if loading && matches.isEmpty {
                                ProgressView().tint(.white)
                            } else if conversations.isEmpty {
                                Text(LocalizedStringKey(filter == "Unread" ? "暂无未读消息" : filter == "Online" ? "暂无在线匹配" : "No matches yet"))
                                    .font(.subheadline)
                                    .foregroundStyle(.white)
                                    .padding(16)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .jellyGlass(cornerRadius: 16, tone: .clear, rim: 2)
                            } else {
                                ForEach(conversations) { match in
                                    NavigationLink(value: match) {
                                        HStack(spacing: 12) {
                                            GlassAvatar(profile: match.profile, diameter: 48, showsDot: match.online == true)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text("\(match.profile.displayName), \(match.profile.age)")
                                                    .font(.headline.weight(.bold))
                                                    .foregroundStyle(.white)
                                                Text(match.lastMessage?.body ?? String(localized: "Say hello"))
                                                    .font(.subheadline)
                                                    .foregroundStyle(.white.opacity(0.82))
                                                    .lineLimit(1)
                                            }
                                            Spacer()
                                            if let count = match.unreadCount, count > 0 {
                                                Text(verbatim: String(count)).font(.caption.bold())
                                                    .foregroundStyle(.white)
                                                    .padding(7).background(Theme.peach, in: Capsule())
                                            } else {
                                                Image(systemName: "heart.fill")
                                                    .foregroundStyle(Theme.peachSoft)
                                            }
                                        }
                                        .shadow(color: Theme.lagoon.opacity(0.33), radius: 1, y: 1)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .jellyGlass(cornerRadius: 16, tone: .clear, rim: 1.9)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, Theme.pageTopPadding)
                    .padding(.bottom, 16)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MatchSummary.self) { match in
                ChatView(match: match, dockHidden: $dockHidden) {
                    Task { await load() }
                }
            }
            .navigationDestination(isPresented: $showLikes) {
                LikesYouView()
            }
            .task {
                restoreMatches()
                if !tabIsActive && loading { await load() }
            }
            .task(id: scenePhase == .active && tabIsActive && !dockHidden && !showLikes) {
                guard scenePhase == .active, tabIsActive, !dockHidden, !showLikes else { return }
                while !Task.isCancelled {
                    await load()
                    try? await Task.sleep(for: .seconds(8))
                }
            }
            .refreshable { await load() }
            .safeAreaInset(edge: .bottom) {
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.white).padding(.bottom, 8)
                }
            }
        }
    }

    private func filterChip(_ title: String) -> some View {
        Button {
            filter = title
        } label: {
            Text(LocalizedStringKey(title))
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background {
                    if filter == title {
                        JellyGel(shape: Capsule(), rim: 1.5)
                    } else {
                        JellyGlassSurface(shape: Capsule(), tone: .clear, rim: 1.5)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private func restoreMatches() {
        guard loading,
              let cached: (value: [MatchSummary], savedAt: Date) = AppSnapshots.shared.read(.matches, for: session.me)
        else { return }
        matches = cached.value.map { match in
            var cachedMatch = match
            cachedMatch.online = nil
            return cachedMatch
        }
        loading = false
    }

    private func load() async {
        restoreMatches()
        let cache = AppSnapshots.shared
        let profile = session.me
        let generation = cache.generation
        let started = Date()
        defer { loading = false }
        do {
            let updated = try await APIClient.shared.matches()
            guard !Task.isCancelled, cache.generation == generation else { return }
            if let profile { cache.save(updated, as: .matches, for: AppSnapshots.Scope(profile: profile), since: started) }
            matches = updated
            errorMessage = nil
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }
}

private struct ChatUpload: Transferable {
    let name: String
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { file in
            try ChatUpload(url: file.file)
        }
        FileRepresentation(importedContentType: .movie) { file in
            try ChatUpload(url: file.file)
        }
    }

    @MainActor init(capture: UIImage) {
        name = "Photo.jpg"
        data = PhotoCamera.jpeg(from: capture)
    }

    init(url: URL) throws {
        let maximum = 25 * 1024 * 1024
        let attributes = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard attributes.isRegularFile == true, let size = attributes.fileSize, size > 0 else {
            throw APIClientError.message("Choose a non-empty file.")
        }
        guard size <= maximum else { throw APIClientError.message("Attachments must be 25 MB or smaller.") }
        name = url.lastPathComponent
        data = try Data(contentsOf: url)
        guard data.count <= maximum else { throw APIClientError.message("Attachments must be 25 MB or smaller.") }
    }

    static func document(_ url: URL) async throws -> Self {
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        return try Self(url: url)
    }
}

private struct AttachmentPicker: View {
    /// Picked file waits above the input bar until the user taps Send.
    @Binding var pending: ChatUpload?
    @Binding var errorMessage: String?
    @State private var showingMedia = false
    @State private var showingCamera = false
    @State private var capture: UIImage?
    @State private var showingFiles = false
    @State private var item: PhotosPickerItem?
    @State private var loading = false

    var body: some View {
        Menu {
            Button("Take a photo", systemImage: "camera") { Task { await takePhoto() } }
            Button("Photos", systemImage: "photo.on.rectangle") { showingMedia = true }
            Button("File", systemImage: "doc") { showingFiles = true }
        } label: {
            Group {
                if loading {
                    ProgressView().tint(Theme.ink)
                } else {
                    Image(systemName: "plus").font(.title3.bold()).foregroundStyle(Theme.ink)
                }
            }
            .frame(width: 42, height: 42)
            .background { JellyGlassSurface(shape: Circle()) }
            .contentShape(Circle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Add attachment")
        .accessibilityIdentifier("chat.attachment")
        .disabled(loading)
        .fullScreenCover(isPresented: $showingCamera, onDismiss: {
            // Wait until the camera has closed, then park the photo
            // above the input bar as a pending attachment.
            if let capture {
                pending = ChatUpload(capture: capture)
                self.capture = nil
            }
        }) {
            PhotoCamera { image in
                capture = image
                showingCamera = false
            }
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showingMedia, selection: $item,
                      matching: .any(of: [.images, .videos]), preferredItemEncoding: .current)
        .onChange(of: item) { _, value in
            guard let value else { return }
            Task {
                defer { item = nil }
                await prepare {
                    guard let file = try await value.loadTransferable(type: ChatUpload.self) else {
                        throw APIClientError.message("Could not open the attachment.")
                    }
                    return file
                }
            }
        }
        .fileImporter(isPresented: $showingFiles, allowedContentTypes: [.data]) { result in
            Task { await prepare { try await ChatUpload.document(result.get()) } }
        }
    }

    private func takePhoto() async {
        errorMessage = nil
        do {
            try await PhotoCamera.requestAccess()
            showingCamera = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func prepare(_ load: () async throws -> ChatUpload) async {
        loading = true
        errorMessage = nil
        defer { loading = false }
        do { pending = try await load() }
        catch { errorMessage = error.localizedDescription }
    }
}

struct ChatView: View {
    let match: MatchSummary
    @Binding var dockHidden: Bool
    var onChanged: () -> Void
    init(match: MatchSummary, dockHidden: Binding<Bool> = .constant(false), onChanged: @escaping () -> Void) {
        self.match = match
        _dockHidden = dockHidden
        self.onChanged = onChanged
    }
    @EnvironmentObject private var account: SessionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var messages: [ChatMessage] = []
    @State private var cursor: String?
    @State private var syncError: String?
    @State private var failedDraft: String?
    @State private var draft = ""
    @State private var errorMessage: String?
    @State private var sending = false
    @FocusState private var inputFocused: Bool
    @State private var previewURL: URL?
    @State private var openingID: String?
    @State private var pendingUpload: ChatUpload?
    @State private var pendingDelete: ChatMessage?

    private var hasContent: Bool {
        pendingUpload != nil ||
            !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(messages) { message in
                            HStack {
                                if message.fromMe { Spacer() }
                                messageContent(message)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .foregroundStyle(message.fromMe ? Color.white : Theme.ink)
                                    .background {
                                        if message.fromMe {
                                            JellyGel(shape: RoundedRectangle(cornerRadius: 18), rim: 2)
                                        } else {
                                            JellyGlassSurface(shape: RoundedRectangle(cornerRadius: 18), rim: 2)
                                        }
                                    }
                                    .contextMenu {
                                        Button {
                                            UIPasteboard.general.string =
                                                message.caption ?? message.body
                                        } label: {
                                            Label("复制 / Copy", systemImage: "doc.on.doc")
                                        }
                                        if message.fromMe {
                                            Button(role: .destructive) {
                                                pendingDelete = message
                                            } label: {
                                                Label("删除 / Delete", systemImage: "trash")
                                            }
                                        }
                                    }
                                if !message.fromMe { Spacer() }
                            }
                            .id(message.id)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .contentShape(Rectangle())
                .onTapGesture { inputFocused = false }
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            if let syncError {
                Text(syncError).foregroundStyle(.white).font(.footnote)
            }
            if let failedDraft {
                Button("恢复未发送的文字") {
                    draft = failedDraft + (draft.isEmpty ? "" : "\n" + draft)
                    self.failedDraft = nil
                }
                .font(.footnote.bold())
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.white).font(.footnote)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
            }
            if let pendingUpload {
                pendingBar(pendingUpload)
            }
            HStack(alignment: .bottom, spacing: 8) {
                AttachmentPicker(pending: $pendingUpload, errorMessage: $errorMessage)
                    .disabled(sending)
                TextField("Message", text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit { Task { await send() } }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .jellyGlass(cornerRadius: 19)
                    .foregroundStyle(Theme.ink)
                    .environment(\.colorScheme, .light)
                    .accessibilityIdentifier("chat.input")
                if hasContent {
                    Button {
                        Task { await send() }
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .jellyGel(in: Circle())
                            .contentShape(Circle())
                    }
                    .disabled(sending)
                    .opacity(sending ? 0.45 : 1)
                    .accessibilityLabel("Send")
                    .accessibilityIdentifier("chat.send")
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(Theme.glassBright.opacity(0.15))
            .animation(.easeInOut(duration: 0.18), value: hasContent)
        }
        .background(ScreenBackground(page: .matches))
        .gesture(DismissKeyboardOnBackgroundTap())
        .confirmationDialog("删除这条消息？对方也将看不到。/ Delete this message for both of you?",
                            isPresented: Binding(get: { pendingDelete != nil },
                                                 set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("删除 / Delete", role: .destructive) {
                if let message = pendingDelete {
                    pendingDelete = nil
                    Task { await delete(message) }
                }
            }
            Button("取消 / Cancel", role: .cancel) { pendingDelete = nil }
        }
        .quickLookPreview($previewURL)
        .onChange(of: previewURL) { oldURL, newURL in
            if let oldURL, oldURL != newURL {
                let folder = oldURL.deletingLastPathComponent()
                if UUID(uuidString: folder.lastPathComponent) != nil &&
                    folder.deletingLastPathComponent().standardizedFileURL == FileManager.default.temporaryDirectory.standardizedFileURL {
                    try? FileManager.default.removeItem(at: folder)
                }
            }
        }
        .navigationTitle(match.profile.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SafetyMenu(userId: match.profile.id, matchId: match.id) {
                    onChanged()
                    dismiss()
                }
            }
        }
        .onAppear {
            dockHidden = true
            if messages.isEmpty, let cached: (value: ChatResponse, savedAt: Date) =
                AppSnapshots.shared.read(.chat(match.id), for: account.me) {
                messages = cached.value.messages
            }
        }
        .onDisappear { dockHidden = false }
        .task(id: scenePhase == .active && previewURL == nil) {
            guard scenePhase == .active, previewURL == nil else { return }
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private func pendingBar(_ upload: ChatUpload) -> some View {
        HStack(spacing: 10) {
            if let image = UIImage(data: upload.data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                Image(systemName: attachmentIcon(upload.name))
                    .font(.title2)
                    .frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: upload.name).lineLimit(1).truncationMode(.middle)
                Text(verbatim: ByteCountFormatter.string(fromByteCount: Int64(upload.data.count), countStyle: .file))
                    .font(.caption)
            }
            Spacer()
            Button {
                pendingUpload = nil
            } label: {
                Image(systemName: "xmark.circle.fill").font(.title3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove attachment")
            .accessibilityIdentifier("chat.pending.remove")
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .jellyGlass(cornerRadius: 16)
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .accessibilityIdentifier("chat.pending")
    }

    @ViewBuilder
    private func messageContent(_ message: ChatMessage) -> some View {
        if let bytes = message.attachmentBytes {
            VStack(alignment: .leading, spacing: 6) {
            Button {
                Task { await openAttachment(message) }
            } label: {
                HStack(spacing: 8) {
                    if openingID == message.id {
                        ProgressView()
                    } else {
                        Image(systemName: attachmentIcon(message.body)).font(.title2)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: message.body).lineLimit(2).truncationMode(.middle)
                        Text(verbatim: ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))
                            .font(.caption)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(openingID != nil)
            if let caption = message.caption, !caption.isEmpty {
                Text(caption)
            }
            }
        } else {
            Text(message.body)
        }
    }

    private func attachmentIcon(_ name: String) -> String {
        let type = UTType(filenameExtension: (name as NSString).pathExtension)
        if type?.conforms(to: .image) == true { return "photo" }
        if type?.conforms(to: .movie) == true { return "film" }
        return "doc.fill"
    }

    private func openAttachment(_ message: ChatMessage) async {
        guard openingID == nil else { return }
        openingID = message.id
        errorMessage = nil
        defer { openingID = nil }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            let name = (message.body as NSString).lastPathComponent
            guard !name.isEmpty, name != ".", name != "..", name != "/" else {
                throw APIClientError.invalidResponse
            }
            let data = try await APIClient.shared.attachment(matchId: match.id, messageId: message.id)
            guard data.count == message.attachmentBytes else { throw APIClientError.invalidResponse }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            let file = folder.appendingPathComponent(name)
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            previewURL = file
        } catch {
            try? FileManager.default.removeItem(at: folder)
            errorMessage = error.localizedDescription
        }
    }

    // Only advance the cursor on a server read, never on a send response.
    // Otherwise a simultaneous incoming message could be skipped.
    @MainActor
    private func load() async {
        let cache = AppSnapshots.shared
        let generation = cache.generation
        let started = Date()
        let profile = account.me
        do {
            let chat = try await APIClient.shared.chat(matchId: match.id, after: cursor)
            guard !Task.isCancelled, scenePhase == .active, cache.generation == generation else { return }
            if let deleted = chat.deletedIds, !deleted.isEmpty {
                let gone = Set(deleted)
                messages.removeAll { gone.contains($0.id) }
            }
            if let through = chat.messages.last?.id {
                let ids = Set(chat.messages.map(\.id))
                // The response can contain messages already appended by send().
                // Keep any local sends newer than this server page at the end.
                let end = cursor.flatMap { id in messages.lastIndex { $0.id == id } }.map { $0 + 1 } ?? 0
                var merged = Array(messages.prefix(end))
                merged.append(contentsOf: chat.messages)
                merged.append(contentsOf: messages.dropFirst(end).filter { !ids.contains($0.id) })
                messages = merged
                if chat.messages.contains(where: { !$0.fromMe }) {
                    try await APIClient.shared.acknowledge(matchId: match.id, through: through)
                }
                guard !Task.isCancelled else { return }
                cursor = through
            }
            if let profile, cache.generation == generation {
                let recent = ChatResponse(matchId: chat.matchId, profile: chat.profile,
                                          messages: Array(messages.suffix(25)), deletedIds: nil)
                cache.save(recent, as: .chat(match.id), for: AppSnapshots.Scope(profile: profile), since: started)
            }
            syncError = nil
        } catch {
            guard !Task.isCancelled else { return }
            if let apiError = error as? APIClientError, case .message("Match not found") = apiError {
                messages = []
                cache.clear()
                dismiss()
                return
            }
            syncError = "消息同步失败，正在重试。"
        }
    }

    @MainActor
    private func delete(_ message: ChatMessage) async {
        do {
            try await APIClient.shared.deleteMessage(matchId: match.id, messageId: message.id)
            messages.removeAll { $0.id == message.id }
            onChanged()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func send() async {
        guard hasContent, !sending else { return }
        let original = draft
        let text = original.trimmingCharacters(in: .whitespacesAndNewlines)
        let upload = pendingUpload
        sending = true
        draft = ""
        pendingUpload = nil
        errorMessage = nil
        defer { sending = false }
        do {
            let message: ChatMessage
            if let upload {
                message = try await APIClient.shared.sendAttachment(
                    matchId: match.id, filename: upload.name, data: upload.data,
                    caption: text.isEmpty ? nil : text)
            } else {
                message = try await APIClient.shared.sendMessage(matchId: match.id, body: text)
            }
            if !messages.contains(where: { $0.id == message.id }) { messages.append(message) }
        } catch {
            if draft.isEmpty {
                draft = original
            } else if !original.isEmpty {
                failedDraft = [failedDraft, original].compactMap { $0 }.joined(separator: "\n")
            }
            pendingUpload = upload
            errorMessage = error.localizedDescription
        }
    }
}
