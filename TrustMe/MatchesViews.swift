import SwiftUI

struct MatchesListView: View {
    /// Set while a chat is pushed so MainTabView hides the dock and
    /// the chat input bar is not covered by it.
    @Binding var dockHidden: Bool
    init(dockHidden: Binding<Bool> = .constant(false)) {
        _dockHidden = dockHidden
    }

    @State private var matches: [MatchSummary] = []
    @State private var errorMessage: String?
    @State private var loading = true
    @State private var showLikes = false
    @State private var showBoost = false
    @State private var filter = "All"

    private var adultMatches: [MatchSummary] {
        matches.filter { $0.profile.age >= 18 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground(page: .matches)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        SlapPeachWordmark(style: .matches)
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Matches")
                                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .foregroundStyle(.white)
                                Text("\(adultMatches.count) new people slapped you back")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white.opacity(0.86))
                            }
                            Spacer()
                            Button {
                                showBoost = true
                            } label: {
                                HStack(spacing: 6) {
                                    Text("Slap Boost")
                                    Image(systemName: "bolt.fill")
                                }
                                .font(.subheadline.weight(.heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .jellyGel(in: Capsule(), rim: 2.5)
                            }
                            .buttonStyle(.plain)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("New Matches")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Button("See all") { showLikes = true }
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
                                    ForEach(adultMatches) { match in
                                        NavigationLink(value: match) {
                                            VStack(spacing: 6) {
                                                ZStack(alignment: .bottomTrailing) {
                                                    JellyGel(shape: Circle(), rim: 2.4)
                                                        .frame(width: 64, height: 64)
                                                    if let photo = match.profile.avatarUrl {
                                                        RemotePhoto(url: photo)
                                                            .frame(width: 57, height: 57)
                                                            .clipShape(Circle())
                                                            .padding(3.5)
                                                    } else {
                                                        Text(String(match.profile.displayName.prefix(1))).font(.title.bold()).foregroundStyle(.white).frame(width: 64, height: 64)
                                                    }
                                                    Circle()
                                                        .fill(Theme.tealLight)
                                                        .frame(width: 12, height: 12)
                                                        .overlay { Circle().stroke(.white, lineWidth: 1.5) }
                                                }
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
                            if loading {
                                ProgressView().tint(.white)
                            } else if adultMatches.isEmpty {
                                Text("No matches yet")
                                    .font(.subheadline)
                                    .foregroundStyle(.white)
                                    .padding(16)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .jellyGlass(cornerRadius: 16, tone: .clear, rim: 2)
                            } else {
                                ForEach(adultMatches) { match in
                                    NavigationLink(value: match) {
                                        HStack(spacing: 12) {
                                            ZStack(alignment: .bottomTrailing) {
                                                if let photo = match.profile.avatarUrl {
                                                    RemotePhoto(url: photo)
                                                        .frame(width: 46, height: 46)
                                                        .clipShape(Circle())
                                                }
                                                Circle()
                                                    .fill(Theme.tealLight)
                                                    .frame(width: 11, height: 11)
                                                    .overlay { Circle().stroke(.white, lineWidth: 1.4) }
                                            }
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
                                            Image(systemName: "heart.fill")
                                                .foregroundStyle(Theme.peachSoft)
                                        }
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
                    .padding(.top, 8)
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
            .navigationDestination(isPresented: $showBoost) {
                PaidMatchView()
            }
            .task { await load() }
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

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            matches = try await APIClient.shared.matches()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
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
    @Environment(\.dismiss) private var dismiss
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var errorMessage: String?
    @State private var sending = false
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(messages) { message in
                            HStack {
                                if message.fromMe { Spacer() }
                                Text(message.body)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background {
                                        if message.fromMe {
                                            Capsule().fill(Theme.peachGradient)
                                        } else {
                                            Capsule().fill(.ultraThinMaterial)
                                            Capsule().fill(Theme.jellyGlassFill)
                                        }
                                    }
                                    .foregroundStyle(.white)
                                if !message.fromMe { Spacer() }
                            }
                            .id(message.id)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            if let errorMessage {
                Text(errorMessage).foregroundStyle(.white).font(.footnote)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Message", text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit { Task { await send() } }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .jellyPill()
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("chat.input")
                Button {
                    Task { await send() }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Theme.peachGradient))
                }
                .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
                .accessibilityLabel("Send")
                .accessibilityIdentifier("chat.send")
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(.ultraThinMaterial)
        }
        .background(ScreenBackground(page: .matches))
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
        .onAppear { dockHidden = true }
        .onDisappear { dockHidden = false }
        .task { await load() }
    }

    private func load() async {
        do {
            let chat = try await APIClient.shared.chat(matchId: match.id)
            messages = chat.messages
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }
        sending = true
        defer { sending = false }
        do {
            let message = try await APIClient.shared.sendMessage(matchId: match.id, body: text)
            messages.append(message)
            draft = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
