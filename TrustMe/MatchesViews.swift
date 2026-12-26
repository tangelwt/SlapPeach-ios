import SwiftUI

struct MatchesListView: View {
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
                ScreenBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                SlapPeachWordmark(compact: true, tagline: "tonight • nearby • real")
                                Text("Matches")
                                    .font(.system(size: 36, weight: .heavy, design: .rounded))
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
                                .background(Capsule().fill(Theme.peachGradient))
                                .overlay {
                                    Capsule()
                                        .fill(LinearGradient(colors: [Theme.peachHighlight.opacity(0.7), .clear], startPoint: .top, endPoint: .center))
                                        .padding(2)
                                }
                                .overlay { Capsule().stroke(Color.white.opacity(0.55), lineWidth: 1.2) }
                                .shadow(color: Theme.peachDeep.opacity(0.4), radius: 8, y: 4)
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
                                                Circle()
                                                    .fill(Theme.jellyGlassFill)
                                                    .frame(width: 68, height: 68)
                                                Image(systemName: "plus")
                                                    .font(.title2.weight(.bold))
                                                    .foregroundStyle(.white)
                                            }
                                            .overlay { Circle().stroke(Color.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [5])) }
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
                                                    Circle()
                                                        .stroke(Theme.peachGradient, lineWidth: 3)
                                                        .frame(width: 70, height: 70)
                                                    if let photo = match.profile.photos.first {
                                                        RemotePhoto(url: photo.url)
                                                            .frame(width: 60, height: 60)
                                                            .clipShape(Circle())
                                                    } else {
                                                        Circle().fill(Theme.peachGradient).frame(width: 60, height: 60)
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
                                    .jellyGlass(cornerRadius: 22)
                            } else {
                                ForEach(adultMatches) { match in
                                    NavigationLink(value: match) {
                                        HStack(spacing: 12) {
                                            ZStack(alignment: .bottomTrailing) {
                                                if let photo = match.profile.photos.first {
                                                    RemotePhoto(url: photo.url)
                                                        .frame(width: 54, height: 54)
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
                                                Text(match.lastMessage?.body ?? "Say hello")
                                                    .font(.subheadline)
                                                    .foregroundStyle(.white.opacity(0.82))
                                                    .lineLimit(1)
                                            }
                                            Spacer()
                                            Image(systemName: "heart.fill")
                                                .foregroundStyle(Theme.peachSoft)
                                        }
                                        .padding(12)
                                        .jellyGlass(cornerRadius: 22)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 150)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MatchSummary.self) { match in
                ChatView(match: match) {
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
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background {
                    if filter == title {
                        Capsule().fill(Theme.peachGradient)
                    } else {
                        Capsule().fill(Theme.jellyGlassFill)
                    }
                }
                .overlay { Capsule().stroke(Color.white.opacity(0.45), lineWidth: 1) }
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
    var onChanged: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var errorMessage: String?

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
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Message", text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .jellyPill()
                    .foregroundStyle(.white)
                Button {
                    Task { await send() }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Theme.peachGradient))
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(12)
        }
        .background(ScreenBackground())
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
        .task { await load() }
        .safeAreaInset(edge: .bottom) {
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.white).font(.footnote)
            }
        }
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
        guard !text.isEmpty else { return }
        do {
            let message = try await APIClient.shared.sendMessage(matchId: match.id, body: text)
            messages.append(message)
            draft = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
