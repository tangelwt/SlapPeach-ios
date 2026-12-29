import AVFoundation
import SwiftUI

private func words(_ en: String, _ zh: String) -> String {
    Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true ? zh : en
}

extension PeachQuota {
    var passLabel: String? {
        guard let end = Self.date(passUntil), end > Date() else { return nil }
        return words("Unlimited until ", "畅拍至 ") + end.formatted(date: .abbreviated, time: .shortened)
    }
}

/// The server can only grant a sandbox entitlement to an allowlisted account.
/// No StoreKit operation, wallet spend, subscription or automatic renewal.
struct PeachPassButton: View {
    var applied: (PeachQuota) -> Void
    @State private var offer: PeachQuota?
    @State private var busy = false
    @State private var failure: String?

    var body: some View {
        Button {
            request("offer")
        } label: {
            Label(words("24-hour pass · $1.99 test", "24 小时畅拍 · $1.99 内测"), systemImage: "ticket.fill")
                .font(.subheadline.bold())
        }
        .buttonStyle(.jellyPrimary)
        .disabled(busy)
        .alert(words("Try 24 hours · $1.99", "体验 24 小时畅拍 · $1.99"),
               isPresented: Binding(get: { offer != nil }, set: { if !$0 { offer = nil } }),
               presenting: offer) { quote in
            Button(words("Simulate · No charge", "模拟开通 · 不扣款")) {
                if let id = quote.offerId { request("simulate", id: id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { quote in
            Text(words("Test price only. No charge or renewal. Unlimited reveals for 24 hours in your daily deck of up to 30. Listen for 3 seconds first. Bonuses do not stack or extend the pass. No extra profiles or guaranteed matches.",
                       "仅为内测价，不扣款、不续费。从确认起连续 24 小时，名单内不限揭纱次数。每天最多 30 人，仍须先听 3 秒。奖励不叠加、不延期，不增加人选，不保证匹配。"))
        }
        .alert("Slap Peach", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }

    private func request(_ action: String, id: String? = nil) {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let result = try await APIClient.shared.peachPass(action, id: id)
                if action == "offer", result.offerId != nil, result.passAvailable == true {
                    offer = result
                } else {
                    applied(result)
                }
            } catch { failure = error.localizedDescription }
        }
    }
}

struct DropState: Decodable {
    struct Bottle: Decodable, Identifiable {
        let id: String
        let seconds: Int
    }
    struct Mine: Decodable, Identifiable {
        let id, status: String
        let expiresAt: String?
    }
    struct Interest: Decodable, Identifiable {
        let id, name: String
    }
    let joined, paused, canPost: Bool
    let bottle: Bottle?
    let lastReportable: String?
    let mine: [Mine]
    let requests: [Interest]
    var audio: String?
    let matched: Bool?
}

struct PeachDropEntry: View {
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 13) {
                Image(systemName: "water.waves")
                    .font(.title2.bold()).foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Theme.peachGradient, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("Peach Drop").font(.headline.bold())
                    Text(words("Today in 15 seconds · Free pilot", "用 15 秒分享今天 · 免费内测"))
                        .font(.subheadline)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.headline)
            }
            .profileCard()
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $open) { PeachDropView() }
    }
}

private struct PeachDropView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @StateObject private var recorder = VoiceRecorder()
    @State private var state: DropState?
    @State private var playing: AVAudioPlayer?
    @State private var playbackTask: Task<Void, Never>?
    @State private var heardID: String?
    @State private var reviewed = false
    @State private var requestID = UUID().uuidString
    @State private var busy = false
    @State private var shown = false
    @State private var recordingTicket: UUID?
    @State private var error: String?
    @State private var reportID: String?
    @State private var confirmLeave = false
    @State private var matched = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(words("A little piece of your day", "给今天留一句话"))
                        .font(.title.bold()).foregroundStyle(.white)
                    if let error {
                        VStack(alignment: .leading) {
                            Text(error)
                            Button(words("Refresh", "刷新")) { run("state") }
                        }.profileCard()
                    }
                    if let s = state {
                        if s.paused {
                            Text(words("Sharing is paused. You can still withdraw or report.", "分发已暂停，仍可撤回或举报。")).profileCard()
                        }
                        if s.joined { contents(s) } else { consent(s) }
                    } else if busy { ProgressView().tint(.white) }
                }
                .padding(18)
                .disabled(busy)
                .overlay(alignment: .topTrailing) { if busy { ProgressView().tint(.white) } }
            }
            .background(ScreenBackground(page: .tonight))
            .navigationTitle("Peach Drop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { run("state") } label: { Image(systemName: "arrow.clockwise") }
                        .disabled(busy || recorder.isRecording)
                }
            }
        }
        .onAppear { shown = true; run("state") }
        .onDisappear { shown = false; clearDraft() }
        .onChange(of: phase) { _, next in
            if next == .background { clearDraft() }
            if next == .active, shown, !busy, recorder.fileURL == nil { run("state") }
        }
        .confirmationDialog(words("Report and block", "举报并拉黑"), isPresented: Binding(
            get: { reportID != nil }, set: { if !$0 { reportID = nil } }), presenting: reportID
        ) { id in
            Button(words("Harassment", "骚扰")) { run("report", id: id, reason: "harassment") }
            Button(words("Possible minor", "疑似未成年人")) { run("report", id: id, reason: "minor") }
            Button(words("Private information", "泄露隐私")) { run("report", id: id, reason: "privacy") }
            Button(words("Spam", "垃圾信息")) { run("report", id: id, reason: "spam") }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(words("We’ll block contact, stop sharing this clip and send the report for review.", "将停止分发、隔离双方，并提交举报给人工复核。"))
        }
        .alert(words("Leave Peach Drop?", "退出漂流瓶？"), isPresented: $confirmLeave) {
            Button(words("Withdraw and leave", "撤回并退出"), role: .destructive) { run("leave") }
            Button("Cancel", role: .cancel) {}
        }
        .alert(words("You matched! Open Match to chat.", "配对成功！去「匹配」聊天吧。"), isPresented: $matched) {
            Button("OK") { dismiss() }
        }
    }

    private func consent(_ s: DropState) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(words("One free bottle a day", "每天一瓶，免费"), systemImage: "water.waves").font(.headline)
            Text(words("Only adults who opt in and match each other’s preferences can listen. Your clip must pass automated or human review before anyone can listen. It floats for 24 hours after approval. Reported audio can be held privately for review for up to 7 days.",
                       "仅双方自愿加入且偏好相符的成年人能收听。语音须通过机器或人工审核才会分发。通过后漂流 24 小时。被举报的录音可在审核区保留最多 7 天。"))
            Text(words("Your voice can be recognized or recorded. Don’t share a name, contact details or precise location. Leave at any time to withdraw your drops.", "声音可能被认出或录屏。请勿说出姓名、联系方式或具体位置。随时退出可撤回瓶子。"))
            Button(words("Join Peach Drop", "同意并加入漂流瓶")) { run("join") }
                .buttonStyle(.jellyPrimary).disabled(s.paused)
        }.profileCard()
    }

    @ViewBuilder private func contents(_ s: DropState) -> some View {
        if !s.paused {
            if let b = s.bottle { listenCard(b) }
            else {
                Text(words("No new bottles nearby. Check back later.", "暂时没有新瓶子，晚点再来吧。")).profileCard()
            }
        }
        if let last = s.lastReportable, last != s.bottle?.id {
            Button(words("Report last bottle", "举报刚才的瓶子")) { stopAudio(); reportID = last }.buttonStyle(.jelly)
        }
        ForEach(s.mine) { mine in
            VStack(alignment: .leading, spacing: 9) {
                Label(words("My bottle", "我的瓶子"), systemImage: "water.waves").font(.headline)
                if mine.status == "live", let end = PeachQuota.date(mine.expiresAt) {
                    Text(words("Afloat until ", "漂流至 ") + end.formatted(date: .abbreviated, time: .shortened))
                } else {
                    Text(mine.status == "pending" ? words("Awaiting review. Not shared yet.", "等待审核，尚未分发。") :
                         words("Not distributed", "已停止分发"))
                }
                if mine.status == "live" || mine.status == "pending" {
                    Button(words("Withdraw", "撤回漂流瓶")) { run("withdraw", id: mine.id) }.buttonStyle(.jelly)
                }
            }.profileCard()
        }
        if !s.paused {
            ForEach(s.requests) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    Text(entry.name + words(" would like to meet you", " 想认识你")).font(.headline)
                    Text(words("Accept to match and share profiles.", "同意后将互相展示资料并建立聊天。")).font(.footnote)
                    HStack {
                        Button(words("Accept", "同意")) { run("accept", id: entry.id) }.buttonStyle(.jellyPrimary)
                        Button(words("Pass", "略过")) { run("decline", id: entry.id) }.buttonStyle(.jelly)
                    }
                }.profileCard()
            }
            if s.canPost { recordCard }
            else { Text(words("You used today’s bottle. Come back tomorrow.", "今天已投过一瓶，明天再来。")).profileCard() }
        }
        Button(words("Leave Peach Drop", "退出漂流瓶")) { confirmLeave = true }.buttonStyle(.jelly)
    }

    private func listenCard(_ b: DropState.Bottle) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(words("A voice nearby", "捞到一段声音")).font(.headline.bold())
                Spacer()
                Button(words("Report & block", "举报并拉黑")) {
                    stopAudio()
                    reportID = b.id
                }.font(.footnote.bold())
            }
            Button { run("listen", id: b.id) } label: {
                Label(words("Listen · ", "听一听 · ") + "\(b.seconds)s", systemImage: "waveform.circle.fill")
            }.buttonStyle(.jellyPrimary)
            Text(words("After 3 seconds you can share your display name. Both must agree to chat.", "听满 3 秒可回应。点想认识会分享昵称，双方同意后才能聊天。")).font(.footnote)
            HStack {
                Button(words("Next", "换一瓶")) { run("next", id: b.id) }.buttonStyle(.jelly)
                Button(words("Say hi", "想认识")) { run("respond", id: b.id) }
                    .buttonStyle(.jellyPrimary).disabled(heardID != b.id)
            }
        }.profileCard().disabled(recorder.isRecording)
    }

    private var recordCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(words("What made you smile today?", "今天有什么让你笑了一下？")).font(.headline)
            Text(words("3–15 seconds. No names, contact details or addresses. Review before sending.", "录 3–15 秒，不留姓名、联系方式或地址。听完自己的录音再投出。")).font(.footnote)
            if recorder.isRecording {
                Button(words("Stop · ", "停止 · ") + "\(Int(recorder.seconds))s") { recorder.stop() }.buttonStyle(.jelly)
            } else if let url = recorder.fileURL {
                HStack {
                    Button(words("Listen back", "试听")) {
                        do { try play(Data(contentsOf: url), id: nil) } catch { self.error = error.localizedDescription }
                    }.buttonStyle(.jelly)
                    Button(words("Discard", "丢弃")) { clearDraft() }.buttonStyle(.jelly)
                }
                Button(words("Send for review", "投出并送审")) { run("submit") }.buttonStyle(.jellyPrimary).disabled(!reviewed)
            } else {
                Button { record() } label: {
                    Label(words("Record a bottle", "录一瓶"), systemImage: "mic.fill")
                }.buttonStyle(.jellyPrimary)
            }
        }.profileCard()
    }

    private func stopAudio() {
        playbackTask?.cancel()
        playbackTask = nil
        playing?.stop()
        playing = nil
    }

    private func clearDraft() {
        recordingTicket = nil
        stopAudio()
        recorder.discard()
        reviewed = false
        requestID = UUID().uuidString
    }

    private func record() {
        clearDraft()
        let ticket = UUID()
        recordingTicket = ticket
        Task {
            let allowed = await AVAudioApplication.requestRecordPermission()
            guard shown, recordingTicket == ticket, !busy else { return }
            guard allowed else {
                error = words("Allow microphone access in Settings.", "请在设置里允许使用麦克风。")
                return
            }
            do { try recorder.start() } catch { self.error = error.localizedDescription }
        }
    }

    private func play(_ data: Data, id: String?) throws {
        stopAudio()
        let audio = try AVAudioPlayer(data: data)
        guard audio.duration >= 3 else {
            error = words("Record at least 3 seconds.", "请至少录满 3 秒。")
            return
        }
        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try AVAudioSession.sharedInstance().setActive(true)
        guard audio.play() else { throw APIClientError.invalidResponse }
        playing = audio
        playbackTask = Task { @MainActor in
            var heard = 0.0
            while !Task.isCancelled, audio.isPlaying {
                heard = max(heard, audio.currentTime)
                if let id, heard >= 3 { heardID = id }
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard !Task.isCancelled, heard >= audio.duration - 0.15 else { return }
            if let id { heardID = id } else { reviewed = true }
        }
    }

    private func run(_ action: String, id: String? = nil, reason: String? = nil) {
        guard !busy else { return }
        stopAudio()
        recordingTicket = nil
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                var input = ["action": action]
                input["id"] = id
                input["reason"] = reason
                if action == "submit" {
                    guard reviewed, let url = recorder.fileURL else { return }
                    input["audio"] = try Data(contentsOf: url).base64EncodedString()
                    input["requestId"] = requestID
                }
                var result = try await APIClient.shared.peachDrop(input)
                guard shown else { return }
                let clip = result.audio
                result.audio = nil
                if result.bottle?.id != state?.bottle?.id { heardID = nil }
                state = result
                if action == "submit" || !result.joined || result.paused { clearDraft() }
                if result.matched == true { matched = true }
                if action == "listen", phase == .active, id == result.bottle?.id,
                   let clip, let data = Data(base64Encoded: clip) {
                    try play(data, id: id)
                }
            } catch { self.error = error.localizedDescription }
        }
    }
}
