import SwiftUI

struct MatchesListView: View {
    @State private var matches: [MatchSummary] = []
    @State private var errorMessage: String?
    @State private var loading = true
    @State private var showLikes = false
    @State private var showBoost = false

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            SlapPeachWordmark(compact: true)
                            Spacer()
                            Button("Likes") { showLikes = true }
                                .buttonStyle(.jelly)
                        }

                        slapBoostCard

                        VStack(alignment: .leading, spacing: 10) {
                            Text("New matches")
                                .font(.headline)
                                .foregroundStyle(.white)
                            if matches.isEmpty {
                                Text("When you both like each other, you can chat here.")
                                    .font(.footnote)
                                    .foregroundStyle(.white.opacity(0.85))
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 14) {
                                        ForEach(matches.filter { $0.profile.age >= 18 }) { match in
                                            NavigationLink(value: match) {
                                                VStack(spacing: 6) {
                                                    ZStack {
                                                        Circle()
                                                            .stroke(Theme.peachGradient, lineWidth: 3)
                                                            .frame(width: 72, height: 72)
                                                        if let photo = match.profile.photos.first {
                                                            RemotePhoto(url: photo.url)
                                                                .frame(width: 64, height: 64)
                                                                .clipShape(Circle())
                                                        }
                                                    }
                                                    Text(match.profile.displayName.split(separator: " ").first.map(String.init) ?? match.profile.displayName)
                                                        .font(.caption.weight(.semibold))
                                                        .foregroundStyle(.white)
                                                        .lineLimit(1)
                                                }
                                                .frame(width: 78)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Messages")
                                .font(.headline)
                                .foregroundStyle(.white)
                            if loading {
                                ProgressView().tint(.white)
                            } else if matches.isEmpty {
                                Text("No matches yet")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.ink)
                                    .padding(16)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .jellyGlass(cornerRadius: 22)
                            } else {
                                ForEach(matches.filter { $0.profile.age >= 18 }) { match in
                                    NavigationLink(value: match) {
                                        HStack(spacing: 12) {
                                            if let photo = match.profile.photos.first {
                                                RemotePhoto(url: photo.url)
                                                    .frame(width: 58, height: 58)
                                                    .clipShape(Circle())
                                                    .overlay { Circle().stroke(Color.white.opacity(0.8), lineWidth: 2) }
                                            }
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(match.profile.displayName)
                                                    .font(.headline)
                                                    .foregroundStyle(Theme.ink)
                                                Text(match.lastMessage?.body ?? "Say hello")
                                                    .font(.subheadline)
                                                    .foregroundStyle(Theme.ink.opacity(0.7))
                                                    .lineLimit(1)
                                            }
                                            Spacer()
                                        }
                                        .padding(14)
                                        .jellyGlass(cornerRadius: 22)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 120)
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

    private var slapBoostCard: some View {
        Button {
            showBoost = true
        } label: {
            HStack(spacing: 14) {
                PeachMark(size: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Slap Boost")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Get seen by more nearby adults during tonight's hour.")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "bolt.fill")
                    .foregroundStyle(.white)
            }
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.peachGradient)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .top, endPoint: .center))
                    .padding(2)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.7), lineWidth: 1.6)
            }
            .shadow(color: Theme.accent.opacity(0.4), radius: 12, y: 6)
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
                                    .foregroundStyle(message.fromMe ? .white : Theme.ink)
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
