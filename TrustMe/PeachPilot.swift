import AVFoundation
import SwiftUI

private func words(_ en: String, _ zh: String) -> String {
    Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true ? zh : en
}

// Common glass surface for the pass and the voice bottle.
private struct PeachSurface: View {
    let ticket: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let focus = min(proxy.size.height * 0.4, 270)
            ZStack {
                LinearGradient(colors: ticket
                    ? [Color(hex: 0x6BC6EC), Color(hex: 0x7DE5EB), Color(hex: 0xAFF7EF)]
                    : [Color(hex: 0x37C3C6), Color(hex: 0x2BDED1), Color(hex: 0xC7FFDE)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Color(hex: 0xF5FFDD), Color(hex: 0x9BFFF6), .clear],
                               center: UnitPoint(x: 0.60, y: focus / max(proxy.size.height, 1)),
                               startRadius: 0, endRadius: width * 0.83)
                bubble(width * 0.56).position(x: width * 0.95, y: 24)
                bubble(width * 0.50).position(x: 0, y: proxy.size.height * 0.63)
                bubble(18).position(x: width * 0.14, y: focus * 0.64)
                bubble(25).position(x: width * 0.83, y: focus * 1.17)
            }
        }
        .allowsHitTesting(false)
    }

    private func bubble(_ size: CGFloat) -> some View {
        Circle()
            .fill(.white.opacity(0.14))
            .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1.5))
            .overlay(Circle().strokeBorder(.white.opacity(0.55), lineWidth: size * 0.07).blur(radius: size * 0.045))
            .frame(width: size, height: size)
            .shadow(color: Theme.lagoon.opacity(0.12), radius: 6, y: 4)
    }
}

private struct PeachPill: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .foregroundStyle(primary ? .white : Theme.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background {
                if primary {
                    LinearGradient(colors: [Color(hex: 0xFFAD72), Color(hex: 0xFF715F), Color(hex: 0xED4666)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                } else {
                    Color.white.opacity(0.83)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous)
                .strokeBorder(primary ? .white.opacity(0.8) : Color(hex: 0x9CCCCA)))
            .shadow(color: primary ? Theme.peachDeep.opacity(0.22) : .clear, radius: 5, y: 4)
            .opacity(enabled ? 1 : 0.52)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

private extension View {
    func peachIcePanel() -> some View {
        padding(17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [.white.opacity(0.95), Color(hex: 0xFAFFFF).opacity(0.84)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white, lineWidth: 1.5))
            .shadow(color: Theme.lagoon.opacity(0.09), radius: 8, y: 5)
    }

    func peachSurface(ticket: Bool = false) -> some View {
        background(PeachSurface(ticket: ticket))
            .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 36, style: .continuous).strokeBorder(.white.opacity(0.75), lineWidth: 1.5))
            .shadow(color: Theme.lagoon.opacity(0.13), radius: 12, y: 8)
            .foregroundStyle(Color(hex: 0x043F4B))
    }
}

struct PeachPassCard: View {
    let quota: PeachQuota?
    let applied: (PeachQuota) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(words("PEACH PASS", "揭纱通行证")).font(.caption.bold()).tracking(1)
                    Text(words("24h Pass", "24 小时畅拍")).font(.system(.title2, design: .rounded, weight: .heavy))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 2)
                Image("PeachPassTicket").resizable().scaledToFit().frame(maxWidth: 108)
                    .shadow(color: Theme.lagoon.opacity(0.22), radius: 6, y: 4).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 10) {
                if let label = quota?.passLabel {
                    Label(label, systemImage: "checkmark.seal.fill").font(.headline)
                } else if let quota, quota.remaining == 0, quota.passAvailable == true {
                    Text(words("Unlimited reveals in your daily deck. Listen for 3 seconds first.",
                               "当天名单内不限揭纱次数，仍需先听 3 秒。"))
                    PeachPassButton(applied: applied)
                } else if let quota, quota.remaining > 0 {
                    Text(words("You have \(quota.remaining) free Slaps left. Use those first.",
                               "今天还有 \(quota.remaining) 次免费 Slap，先用完再来。"))
                } else {
                    Text(words("No new voices to reveal right now.", "暂时没有可以揭纱的新朋友。"))
                }
            }
            .font(.subheadline.weight(.medium))
            .peachIcePanel()
        }
        .padding(16)
        .peachSurface(ticket: true)
    }
}


private struct DropWaveform: View {
    let progress: Double
    private let heights: [CGFloat] = [2, 5, 8, 13, 8, 16, 20, 28, 18, 30, 19, 24, 11, 17, 26, 18, 15, 8, 14, 7, 10, 5, 2]

    var body: some View {
        GeometryReader { bounds in
            let step = bounds.size.width / CGFloat(heights.count)
            HStack(alignment: .center, spacing: step * 0.36) {
                ForEach(heights.indices, id: \.self) { index in
                    let tint = index < 13 ? Theme.tealDeep : Theme.peachDeep
                    Capsule()
                        .fill(LinearGradient(colors: [index < 13 ? Theme.tealLight : Theme.cherry, tint],
                                             startPoint: .top, endPoint: .bottom))
                        .frame(width: step * 0.64, height: heights[index])
                        .opacity(progress > 0 && Double(index) / Double(heights.count) > progress ? 0.32 : 1)
                }
            }
            .frame(height: 32)
        }
        .frame(height: 32)
        .accessibilityHidden(true)
    }
}

extension PeachQuota {
    var passLabel: String? {
        guard let end = Self.date(passUntil), end > Date() else { return nil }
        return words("Unlimited until ", "畅拍至 ") + end.formatted(date: .abbreviated, time: .shortened)
    }
}

/// The server can only grant a sandbox entitlement to an allowlisted account.
/// No StoreKit operation, wallet spend, subscription or automatic renewal.
private struct PeachPassButton: View {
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
        .buttonStyle(PeachPill(primary: true))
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

struct DropState: Codable {
    struct Bottle: Codable, Identifiable {
        let id: String
        let seconds: Int
    }
    struct Mine: Codable, Identifiable {
        let id, status: String
        let expiresAt: String?
    }
    struct Interest: Codable, Identifiable {
        let id, name: String
    }
    let joined, paused, canPost: Bool
    let profileRequired: Bool?
    let nextPostAt: String?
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
                    Text(words("Send a voice bottle · Free", "投一瓶 15 秒的声音 · 免费"))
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
    @EnvironmentObject private var account: SessionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @StateObject private var recorder = VoiceRecorder()
    @State private var state: DropState?
    @State private var playing: AVAudioPlayer?
    @State private var playbackTask: Task<Void, Never>?
    @State private var heardID: String?
    @State private var requestID = UUID().uuidString
    @State private var busy = false
    @State private var shown = false
    @State private var recordingTicket: UUID?
    @State private var error: String?
    @State private var reportID: String?
    @State private var confirmLeave = false
    @State private var matched = false

    private enum Panel { case browse, record, mine }
    @State private var panel: Panel = .browse
    @State private var progress = 0.0
    @State private var playingID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sentAt: Date?
    @State private var scroll = ScrollPosition(edge: .top)

    private var artwork: some View {
        VStack(spacing: 5) {
            Text(words("•  VOICE BOTTLE  •", "•  语音漂流瓶  •"))
                .font(.caption.bold()).tracking(0.8)
            Text("Peach Drop").font(.system(size: 32, weight: .heavy, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            Text(words("A little piece of someone’s day.", "捞起一段声音，听见别人的今天。"))
                .font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
            DropShore(bottleID: panel == .browse ? state?.bottle?.id : nil,
                      sentAt: sentAt, sounding: recorder.isRecording || playing != nil)
                .padding(.top, 7)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 14) {
                        artwork
                        if let error {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(error).font(.footnote)
                                Button(words("Retry", "重新加载")) { run("state") }.buttonStyle(PeachPill())
                            }.peachIcePanel()
                        }
                        if let s = state {
                            if s.profileRequired == true {
                                Text(words("Complete your profile in Me, including a photo and voice intro, to send and listen.",
                                           "请先到「我的」补齐资料、照片和语音介绍，再来发布和收听。")).font(.subheadline).peachIcePanel()
                            } else if s.paused {
                                Text(words("Sharing is paused. You can still withdraw or report.",
                                           "分发已暂停，仍可撤回或举报。")).font(.subheadline).peachIcePanel()
                            }
                            if s.joined { contents(s) } else if !s.paused { consent }
                        } else if busy {
                            ProgressView().padding(42)
                        }
                    }
                    .padding(16)
                    .peachSurface()
                    if let s = state, s.joined, let last = s.lastReportable, last != s.bottle?.id {
                        Button(words("Report last bottle", "举报刚才的瓶子")) {
                            stopAudio()
                            reportID = last
                        }
                    }
                }
                .font(.system(.body, design: .rounded))
                .frame(maxWidth: 430)
                .padding(.horizontal, 14).padding(.bottom, 24)
                .disabled(busy)
                .overlay(alignment: .topTrailing) {
                    if busy, state != nil { ProgressView().tint(Theme.lagoon).padding(28) }
                }
            }
            .scrollPosition($scroll)
            .onChange(of: panel) { _, next in
                if next != .mine { sentAt = nil }
            }
            .background(LinearGradient(colors: [Color(hex: 0xC2FFF2), Color(hex: 0xF3FFF8), Color(hex: 0xB9F3EF)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea())
            .environment(\.colorScheme, .light)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(words("Back", "返回")) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { run("state") } label: { Image(systemName: "arrow.clockwise") }
                        .accessibilityLabel(words("Refresh", "刷新"))
                        .disabled(busy || recorder.isRecording)
                }
                if state?.joined == true {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button(words("Revoke Peach Drop consent", "撤销漂流瓶授权"), role: .destructive) {
                                stopAudio()
                                confirmLeave = true
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel(words("Peach Drop settings", "漂流瓶设置"))
                        .disabled(busy || recorder.isRecording)
                    }
                }
            }
        }

        .onAppear {
            shown = true
            if state == nil, let cached: (value: DropState, savedAt: Date) =
                AppSnapshots.shared.read(.drop, for: account.me) {
                state = cached.value
            }
            run("state")
        }
        .onDisappear { shown = false; clearDraft() }
        .onChange(of: phase) { _, next in
            if next == .background { clearDraft(); panel = .browse }
            if next == .active, shown, !busy, recordingTicket == nil, recorder.fileURL == nil { run("state") }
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
        .alert(words("Revoke Peach Drop consent?", "撤销漂流瓶授权？"), isPresented: $confirmLeave) {
            Button(words("Revoke consent", "确认撤销授权"), role: .destructive) { run("leave") }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(words("This withdraws all active bottles and cancels pending introductions. You’ll need to opt in again. To just close this page, tap Back.",
                       "所有漂流中的瓶子都会撤回，待处理的认识请求会取消。下次使用需重新同意。只想关闭页面请点「返回」。"))
        }
        .alert(words("You matched! Open Match to chat.", "配对成功！去「匹配」聊天吧。"), isPresented: $matched) {
            Button("OK") { dismiss() }
        }
    }

    private var consent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(words("One free bottle a day", "每天一瓶，撤回后可重发"), systemImage: "water.waves").font(.headline)
            Text(words("Only adults who opt in and match each other’s preferences can listen. Your bottle starts floating as soon as you send it and expires after 24 hours. Reported audio can be held privately for review for up to 7 days.",
                       "仅双方自愿加入且偏好相符的成年人能收听。投出后立即漂流，24 小时后自动消失。被举报的录音可私下保留最多 7 天供复核。"))
            Text(words("Your voice may be recognized or recorded. Keep names, contact details and precise locations private.",
                       "声音可能被认出或录屏。请勿说出姓名、联系方式或具体位置。"))
            Text(words("We’ll remember your choice on this account. You can revoke consent in the ••• menu.",
                       "同意一次即可。返回时保留授权和已发布的瓶子，随时可在右上角「更多」撤销授权。"))
                .font(.footnote)
            Button(words("Agree and continue", "同意并继续")) { run("join") }
                .buttonStyle(PeachPill(primary: true))
        }.peachIcePanel()
    }

    private var recordButton: some View {
        Button {
            panel = .record
            record()
        } label: {
            Label(words("Record a bottle · 3–15s", "录一瓶 · 3–15 秒"), systemImage: "mic.fill")
        }
        .buttonStyle(PeachPill(primary: true))
    }

    private func postStatus(_ s: DropState) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if let next = PeachQuota.date(s.nextPostAt) {
                Text(words("Next bottle at ", "下次可发布 ") + next.formatted(date: .abbreviated, time: .shortened))
            } else {
                Text(words("You’ve sent today’s bottle.", "今天已发布过一瓶。"))
            }
            if s.nextPostAt != nil, let latest = s.mine.first, latest.status == "live" || latest.status == "pending" {
                Text(words("Withdraw today’s bottle to record a new one now.", "撤回今天的瓶子后，可立即重新录制并发布。"))
            }
        }.font(.footnote)
    }

    @ViewBuilder private func contents(_ s: DropState) -> some View {
        if panel == .record, !s.paused, s.canPost {
            recordCard
        } else if (panel == .mine || s.paused), !s.mine.isEmpty {
            ForEach(s.mine) { mine in
                VStack(alignment: .leading, spacing: 12) {
                    Label(words("My bottle", "我的瓶子"), systemImage: "water.waves").font(.headline)
                    if mine.status == "live", let end = PeachQuota.date(mine.expiresAt) {
                        Text(words("Published · Afloat until ", "已发布 · 漂流至 ") + end.formatted(date: .abbreviated, time: .shortened))
                    } else {
                        Text(mine.status == "pending" ? words("Not shared yet.", "尚未分发。") :
                             words("Sharing stopped.", "已停止分发。"))
                    }
                    if mine.status == "live" || mine.status == "pending" {
                        Button(words("Withdraw bottle", "撤回漂流瓶")) { run("withdraw", id: mine.id) }
                            .buttonStyle(PeachPill())
                    }
                }.peachIcePanel()
            }
            if !s.paused {
                if s.canPost { recordButton } else { postStatus(s) }
                Button(words("Keep listening", "继续捞瓶子")) { panel = .browse }.buttonStyle(PeachPill(primary: !s.canPost))
            }
        } else if !s.paused {
            VStack(alignment: .leading, spacing: 12) {
                if s.canPost { recordButton }
                if let b = s.bottle {
                    listenCard(b)
                } else {
                    Text(words("No new bottles nearby", "暂时没有新瓶子")).font(.headline)
                    if s.canPost {
                        Text(words("Send a little moment from your day or check back later.",
                                   "先投一瓶自己的声音，或者晚点再来听听。")).font(.subheadline)
                    }
                }
                if !s.canPost { postStatus(s) }
                if !s.mine.isEmpty {
                    Button(words("My bottle", "查看我的瓶子")) { stopAudio(); panel = .mine }
                        .buttonStyle(PeachPill(primary: !s.canPost))
                }
            }.peachIcePanel()
        }
        if !s.paused, panel != .record {
            ForEach(s.requests) { entry in
                VStack(alignment: .leading, spacing: 10) {
                    Text(entry.name + words(" would like to meet you", " 想认识你")).font(.headline)
                    Text(words("Accept to match and share profiles.", "同意后将互相展示资料并建立聊天。")).font(.footnote)
                    HStack {
                        Button(words("Pass", "略过")) { run("decline", id: entry.id) }.buttonStyle(PeachPill())
                        Button(words("Accept", "同意")) { run("accept", id: entry.id) }.buttonStyle(PeachPill(primary: true))
                    }
                }.peachIcePanel()
            }
        }
    }

    @ViewBuilder private func listenCard(_ bottle: DropState.Bottle) -> some View {
        let active = playingID == bottle.id
        HStack {
            Text(words("Nearby voice", "附近的声音")).font(.caption.bold())
                .foregroundStyle(Theme.tealDeep).padding(.horizontal, 10).padding(.vertical, 6)
                .background(Color(hex: 0xD7F7F2), in: Capsule())
            Spacer()
            Button(words("Report & block", "举报并拉黑")) {
                stopAudio()
                reportID = bottle.id
            }.font(.caption.bold()).buttonStyle(.plain)
        }
        Text(words("Listen to a moment from today", "听听对方今天的故事")).font(.headline.bold())
        Button {
            if active { stopAudio() } else { run("listen", id: bottle.id) }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: active ? "stop.fill" : "play.fill")
                    .font(.subheadline.bold()).foregroundStyle(.white).frame(width: 40, height: 40)
                    .background(Theme.peachGradient, in: Circle())
                    .shadow(color: Theme.peachDeep.opacity(0.22), radius: 4, y: 3)
                DropWaveform(progress: active ? progress : 0)
                Text(String(format: "0:%02d", bottle.seconds)).font(.caption.monospacedDigit().bold())
            }
            .padding(8).background(.white, in: RoundedRectangle(cornerRadius: 21))
            .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(Color(hex: 0xB3E3DD)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(active ? words("Stop", "停止") : words("Listen", "听一听"))
        Text(words("Listen for 3 seconds. Saying hi shares your display name.",
                   "听满 3 秒可回应。点想认识会分享昵称。")).font(.caption)
        HStack {
            Button(words("Next", "换一瓶")) { run("next", id: bottle.id) }.buttonStyle(PeachPill())
            Button(words("Say hi", "想认识")) { run("respond", id: bottle.id) }
                .buttonStyle(PeachPill()).disabled(heardID != bottle.id)
        }
    }


    private var recordCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(words("Back to bottles", "返回捞瓶子")) {
                clearDraft()
                panel = .browse
            }.font(.footnote.bold()).foregroundStyle(Theme.tealDeep)
            Text(words("What made you smile today?", "今天有什么让你笑了一下？")).font(.headline)
            Text(words("3–15 seconds. No names, contact details or addresses. Once sent, your bottle floats for 24 hours.", "录 3–15 秒，不留姓名、联系方式或地址。投出后立即漂流 24 小时。")).font(.footnote)
            if recorder.isRecording {
                Button(words("Stop · ", "停止 · ") + "\(Int(recorder.seconds))s") { recorder.stop() }.buttonStyle(PeachPill())
            } else if let url = recorder.fileURL {
                HStack {
                    Button(words("Listen back", "试听")) {
                        do { try play(Data(contentsOf: url), id: nil) } catch { self.error = error.localizedDescription }
                    }.buttonStyle(PeachPill())
                    Button(words("Discard", "丢弃")) { clearDraft() }.buttonStyle(PeachPill())
                }
                if recorder.seconds < 3 {
                    Text(words("Too short. Record at least 3 seconds.", "这段太短，请重新录满 3 秒。")).font(.footnote)
                }
                Button(words("Publish bottle", "发布漂流瓶")) { run("submit") }
                    .buttonStyle(PeachPill(primary: true)).disabled(recorder.seconds < 3)
            } else {
                Button { record() } label: {
                    Label(words("Record a bottle", "录一瓶"), systemImage: "mic.fill")
                }.buttonStyle(PeachPill(primary: true))
            }
        }.peachIcePanel()
    }

    private func stopAudio() {
        playbackTask?.cancel()
        playbackTask = nil
        playing?.stop()
        playing = nil
        progress = 0
        playingID = nil
    }

    private func clearDraft() {
        recordingTicket = nil
        stopAudio()
        recorder.discard()
        requestID = UUID().uuidString
    }

    private func record() {
        guard recordingTicket == nil, !busy else { return }
        error = nil
        clearDraft()
        let ticket = UUID()
        recordingTicket = ticket
        Task {
            let allowed = await AVAudioApplication.requestRecordPermission()
            guard shown, recordingTicket == ticket, !busy else { return }
            recordingTicket = nil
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
        playingID = id
        playbackTask = Task { @MainActor in
            var heard = 0.0
            while !Task.isCancelled, audio.isPlaying {
                if let id {
                    heard = max(heard, audio.currentTime)
                    progress = min(1, heard / audio.duration)
                    if heard >= 3 { heardID = id }
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard !Task.isCancelled else { return }
            if let id, heard >= audio.duration - 0.15 { heardID = id }
            playingID = nil
            progress = 0
            playing = nil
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
                    guard !recorder.isRecording, recorder.seconds >= 3, let url = recorder.fileURL else { return }
                    input["audio"] = try Data(contentsOf: url).base64EncodedString()
                    input["requestId"] = requestID
                }
                let profile = account.me
                let login = account.token
                let started = Date()
                var result = try await APIClient.shared.peachDrop(input)
                guard login == account.token else { return }
                if action == "leave" || action == "report" {
                    AppSnapshots.shared.clear()
                } else if let profile {
                    var snapshot = result
                    snapshot.audio = nil
                    AppSnapshots.shared.save(snapshot, as: .drop, for: AppSnapshots.Scope(profile: profile), since: started)
                }
                guard shown else { return }
                let clip = result.audio
                result.audio = nil
                if action == "leave" {
                    clearDraft()
                    dismiss()
                    return
                }
                if result.bottle?.id != state?.bottle?.id { heardID = nil }
                state = result
                if action == "submit" || !result.joined || result.paused || !result.canPost { clearDraft() }
                if action == "submit" && !result.mine.isEmpty {
                    panel = .mine
                    if result.mine.first?.status == "live" {
                        sentAt = Date()
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.28)) {
                            scroll.scrollTo(edge: .top)
                        }
                    }
                } else if action == "withdraw" || !result.joined || result.paused ||
                            (panel == .mine && result.mine.isEmpty) || (panel == .record && !result.canPost) {
                    panel = .browse
                }
                if result.matched == true { matched = true }
                if action == "listen", phase == .active, id == result.bottle?.id,
                   let clip, let data = Data(base64Encoded: clip) {
                    try play(data, id: id)
                }
            } catch { self.error = error.localizedDescription }
        }
    }
}
