import SwiftUI

struct MatchesListView: View {
    @State private var matches: [MatchSummary] = []
    @State private var errorMessage: String?
    @State private var loading = true

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground()
                if loading {
                    ProgressView()
                } else if matches.isEmpty {
                    ContentUnavailableView(
                        "No matches yet",
                        systemImage: "bubble.left.and.bubble.right",
                        description: Text("When you both like each other, you can chat here.")
                    )
                } else {
                    List(matches) { match in
                        NavigationLink(value: match) {
                            HStack(spacing: 12) {
                                if let photo = match.profile.photos.first {
                                    RemotePhoto(url: photo.url)
                                        .frame(width: 58, height: 58)
                                        .clipShape(Circle())
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(match.profile.displayName).font(.headline)
                                    Text(match.lastMessage?.body ?? "Say hello")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 6)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Matches")
            .navigationDestination(for: MatchSummary.self) { match in
                ChatView(match: match) {
                    Task { await load() }
                }
                .toolbar(.hidden, for: .tabBar)
            }
            .task { await load() }
            .refreshable { await load() }
            .safeAreaInset(edge: .bottom) {
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).padding(.bottom, 8)
                }
            }
        }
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
                                    .background(message.fromMe ? Theme.accent.opacity(0.92) : Color(.secondarySystemGroupedBackground))
                                    .foregroundStyle(message.fromMe ? .white : Theme.ink)
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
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
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.jellyPrimary)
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
                Text(errorMessage).foregroundStyle(.red).font(.footnote)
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
