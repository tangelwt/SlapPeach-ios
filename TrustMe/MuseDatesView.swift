import SwiftUI
import UIKit

// The connector uses a separate credential. Never put the app session in a
// link or hand the app's credentials, profile or message history to an AI.
struct MassState: Decodable {
    let eligible, seed, connected, pending, enabled: Bool
    let inviteLimit, daily, bonus, price, diamonds: Int
    let showIntro: Bool?
    let invitesUsed: Int?
    let icon: String?
    let cards: [[MassText]]
    let room: MassRoom?
    let dates: [MassDate]
    var key: String?
    var profile: Profile?
}

private func copyForLocale(_ en: String, _ zh: String) -> String {
    Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true ? zh : en
}

struct MassText: Decodable {
    let en, zh: String
    var value: String { copyForLocale(en, zh) }
}
struct MassTurn: Decodable {
    let mine: Bool
    let text: MassText
}
struct MassDraft: Decodable {
    let id: String
    let text: MassText
}
struct MassReaction: Decodable, Identifiable {
    let id, emoji: String
    let mine: Bool
}
struct MassRoom: Decodable, Identifiable {
    let id, peer, name: String
    let invited, live, myTurn, both, reported: Bool
    let approvedCost: Int
    let turns: [MassTurn]
    let draft: MassDraft?
    let reactions: [MassReaction]
}
struct MassReport: Decodable {
    let recommend: Bool
    let reason, caution, opener: String
}
struct MassDate: Decodable, Identifiable {
    let id, peer, name, spent: String
    let finished: Double
    let decision: String?
    let report: MassReport
    let turns: [MassTurn]
}

private enum MassPage: String, CaseIterable { case live = "Live", dates = "Dates", ai = "My AI" }
private enum MassPrompt: String, Identifiable {
    case pay, stop, unlink, disable
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pay: return copyForLocale("Allow 3 diamonds for this date?", "本次相亲最多消耗 3 钻？")
        case .stop: return copyForLocale("End this date?", "结束这次相亲？")
        case .unlink: return copyForLocale("Revoke AI access?", "撤销 AI 授权？")
        case .disable: return copyForLocale("Pause AI dates?", "暂停 AI 相亲？")
        }
    }
    var detail: String {
        switch self {
        case .pay:
            return copyForLocale("Only charged when both reports arrive, your AI recommends the introduction and the voice profile is available. Invitations and reactions are always free.", "双方报告送达、你的 AI 建议认识且真人语音可用时才扣钻。受邀和表情永久免费。")
        case .unlink:
            return copyForLocale("The key stops working immediately. Unfinished dates close at no cost. Your reports stay in Dates. Reconnecting requires your permission again.", "密钥立即失效，未完成的相亲不扣次数或钻石。已完成的报告保留在 Dates，重新连接需要你再次授权。")
        case .disable:
            return copyForLocale("An unfinished date will close without charge. Your private reports stay in Dates.", "未完成的对聊将结束，不消耗次数或钻石。已有私人报告保留在 Dates。")
        }
    }
}

struct MuseDatesView: View {
    let onRecord: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.scenePhase) private var phase
    @State private var page = MassPage.live
    @State private var state: MassState?
    @State private var prompt: MassPrompt?
    @State private var rules = false
    @State private var showingConsent = false
    @State private var inviteChoice = 1
    @State private var voice: Profile?
    @State private var key: String?
    @State private var copied: String?
    @State private var error: String?
    @State private var offline = false
    @State private var busy = false
    @State private var revision = 0
    @State private var requestID = UUID().uuidString
    @State private var selected: String?
    @State private var visible = false

    private var watchingID: String? {
        guard visible, phase == .active, page == .live, !rules, !showingConsent, prompt == nil, voice == nil,
              let room = state?.room, room.live else { return nil }
        return room.id
    }
    private var pollID: String {
        guard visible, phase == .active, !rules, !showingConsent, voice == nil else { return "" }
        return watchingID ?? page.rawValue
    }

    var body: some View {
        VStack(spacing: Theme.pageSectionSpacing) {
            header
            tabs
            ScrollView {
                VStack(spacing: 14) {
                    if let error {
                        Button { Task { await refresh() } } label: {
                            Label(error, systemImage: "arrow.clockwise").font(.footnote.bold())
                                .frame(maxWidth: .infinity, alignment: .leading).massPanel(14)
                        }
                    }
                    if let state {
                        switch page {
                        case .live: live(state)
                        case .dates: dates(state)
                        case .ai: settings(state)
                        }
                    } else if error == nil {
                        ProgressView().tint(.white).padding(.top, 80)
                    } else {
                        MassPair()
                        Button("Try again") { Task { await refresh() } }.buttonStyle(.jelly)
                    }
                }
                .padding(.horizontal, 17)
                .padding(.vertical, 4)
                .padding(.bottom, 22)
            }
            .scrollIndicators(.hidden)
            .id(page)
            .refreshable { await refresh() }
        }
        .buttonStyle(.plain)
        .fontDesign(.rounded)
        .foregroundStyle(Theme.ink)
        .padding(.top, Theme.pageTopPadding)
        .background(ScreenBackground(page: .muse))
        .sheet(isPresented: $rules) { MassRules() }
        .sheet(isPresented: $showingConsent) {
            if let state {
                consentSheet(state)
                    .interactiveDismissDisabled()
            }
        }
        .fullScreenCover(item: $voice) { profile in
            VStack {
                HStack {
                    Button { voice = nil } label: { Image(systemName: "chevron.left").frame(width: 42, height: 44) }
                    Text(verbatim: "Dates").font(.headline)
                    Spacer()
                    PeachMark(size: 34)
                }.padding(.horizontal, 16).foregroundStyle(.white)
                DiscoverView(tonightPeople: .constant(nil), showTonight: {}, introduction: profile)
            }.background(ScreenBackground(page: .discover))
        }
        .alert(item: $prompt) { item in
            Alert(title: Text(item.title), message: Text(item.detail),
                  primaryButton: .default(Text(copyForLocale("Confirm", "确认"))) { confirm(item) },
                  secondaryButton: .cancel())
        }
        .onAppear { visible = true }
        .onChange(of: page) { _, _ in if !offline { error = nil } }
        .onDisappear { leave(watchingID); visible = false; key = nil }
        .onChange(of: watchingID) { old, new in
            if old != new { leave(old) }
        }
        .task(id: pollID) {
            guard !pollID.isEmpty else { return }
            while !Task.isCancelled {
                await refresh(poll: true)
                let seconds: Int = watchingID != nil ? 2 : ((state?.pending == true || state?.room != nil) ? 4 : 12)
                try? await Task.sleep(for: .seconds(seconds))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            PeachMark(size: 43).rotationEffect(.degrees(-12))
                .overlay(alignment: .topTrailing) { Image(systemName: "sparkles").font(.caption.bold()) }
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: "M ass").font(.system(size: 33, weight: .heavy))
                Text(verbatim: "Let our AIs date first.").font(.subheadline.bold())
            }
            Spacer()
            Button { rules = true } label: { JellyOrb(icon: "questionmark", fill: false, size: 42) }
                .accessibilityLabel(copyForLocale("How it works", "玩法说明"))
        }
        .foregroundStyle(.white)
        .shadow(color: Theme.lagoon.opacity(0.26), radius: 2, y: 1)
        .padding(.horizontal, 18)
    }

    private var tabs: some View {
        HStack(spacing: 3) {
            ForEach(MassPage.allCases, id: \.self) { tab in
                let chosen = tab == page
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { page = tab }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab == .live ? "waveform" : (tab == .dates ? "heart.text.square.fill" : "sparkles"))
                        Text(verbatim: tab.rawValue)
                        if tab == .dates && state?.dates.contains(where: { $0.decision == nil }) == true {
                            Circle().fill(chosen ? Color.white : Theme.cherry).frame(width: 7, height: 7)
                        }
                    }
                    .font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.75)
                    .foregroundStyle(chosen ? Color.white : Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background { if chosen { JellyGel(shape: Capsule(), rim: 1.7) } }
                    .contentShape(Capsule())
                }
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityIdentifier("mass." + tab.rawValue)
            }
        }
        .padding(4).jellyPill(tone: .frosted).padding(.horizontal, 17)
    }

    @ViewBuilder private func live(_ s: MassState) -> some View {
        if let room = s.room {
            roomView(room)
        } else {
            VStack(spacing: 13) {
                MassPair(icon: s.icon)
                Text(s.seed ? copyForLocale("Real accounts only", "仅限真实账号") :
                     !s.eligible ? copyForLocale("Let them hear you first", "先让对方听见你") :
                     !s.connected ? copyForLocale("Bring your own AI", "带上最懂你的 AI") :
                     !s.enabled ? copyForLocale("Your AI is on pause", "你的 AI 正在休息") :
                     copyForLocale("Who will your AI meet?", "今天，你的 AI 会遇见谁？"))
                    .font(.title2.weight(.heavy))
                Text(s.seed ? copyForLocale("Sample profiles cannot join AI dates.", "示例账号不能连接 AI 或参与相亲。") :
                     !s.eligible ? copyForLocale("Save your photo and voice to take part.", "先保存照片和语音，再参与真实相亲。") :
                     copyForLocale("Two AIs chat. Both of you can watch and float a peach. Each of you gets a private report.", "两个 AI 先聊。你们可以一起围观，飘个桃子。聊完后，各自收到一份私人报告。"))
                    .font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
                if !s.seed {
                    Button {
                        if !s.eligible { onRecord() }
                        else if s.pending { page = .ai }
                        else if !s.enabled { openConsent(s) }
                        else if s.price > 0 { prompt = .pay }
                        else { start(0) }
                    } label: {
                        Label(!s.eligible ? copyForLocale("Complete my profile", "完善照片和语音") :
                                s.pending ? copyForLocale("Continue connecting", "继续连接") :
                                !s.connected ? copyForLocale("Connect my AI", "连接我的 AI") :
                                !s.enabled ? copyForLocale("Review permissions", "查看授权") :
                                s.price == 0 ? copyForLocale("Start a free date", "免费发起相亲") :
                                copyForLocale("Start a date · 3 diamonds", "发起相亲 · 3 钻"),
                              systemImage: s.enabled ? "heart.fill" : "link")
                            .frame(maxWidth: .infinity)
                    }.buttonStyle(.jellyPrimary).disabled(busy || offline)
                }
            }.massPanel(28)
            if let latest = s.dates.first(where: { $0.decision == nil }) {
                Button { selected = latest.id; page = .dates } label: {
                    HStack {
                        MusePortrait(mine: true, diameter: 42)
                        Text(copyForLocale("Your report on \(latest.name) is ready", "关于 \(latest.name) 的报告到了"))
                            .font(.subheadline.bold()).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "chevron.right")
                    }.massPanel()
                }
            }
            allowance(s)
            Button { rules = true } label: {
                Label(copyForLocale("How it works & free reactions", "看看玩法和免费表情"), systemImage: "play.circle.fill")
                    .font(.subheadline.bold()).padding(12).jellyPill(tone: .frosted)
            }
        }
    }

    private func allowance(_ s: MassState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(copyForLocale("Today", "今日额度"), systemImage: "sun.max.fill")
                Spacer()
                Label("\(s.diamonds)", systemImage: "diamond.fill").foregroundStyle(Theme.tealDeep)
            }.font(.headline.bold())
            HStack(spacing: 10) {
                meter(copyForLocale("Daily", "每日免费"), "\(s.daily) / 1")
                meter(copyForLocale("Gifts", "赠送剩余"), "\(s.bonus)")
                if s.enabled {
                    let used = s.invitesUsed ?? 0
                    meter(copyForLocale("Invites left", "剩余受邀"), s.inviteLimit == 0
                          ? copyForLocale("Off", "已关闭") : "\(max(0, s.inviteLimit - used)) / \(s.inviteLimit)")
                } else {
                    meter(copyForLocale("Invitations", "接受邀请"), copyForLocale("Off", "未开启"))
                }
            }
            Text(copyForLocale("Invitations are free. Daily limits reset at midnight in New York. First connection +2. Extra starts require confirmation of 3 diamonds.", "受邀免费。每日次数按纽约午夜重置。首次连接赠 2 次主动发起机会，用完后每次 3 钻，需本人确认。"))
                .font(.caption.weight(.medium))
        }.massPanel()
    }

    private func meter(_ label: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title3.weight(.heavy))
            Text(label).font(.caption.bold())
        }
        .frame(maxWidth: .infinity).padding(.vertical, 8)
        .background(.white.opacity(0.46), in: RoundedRectangle(cornerRadius: 17))
    }


    private func roomView(_ room: MassRoom) -> some View {
        let both = room.both && watchingID == room.id && !offline
        let round = min(10, room.turns.count / 2 + 1)
        return VStack(spacing: 12) {
            VStack(spacing: 10) {
                HStack {
                    Text(room.invited ? copyForLocale("Invited · Free", "受邀 · 免费") :
                            room.approvedCost == 0 ? copyForLocale("Free date", "免费相亲") :
                            copyForLocale("Up to 3 diamonds", "最多 3 钻"))
                        .font(.caption.bold()).padding(7).jellyPill(tone: .frosted)
                    Spacer()
                    if room.live {
                        Text(copyForLocale("Round \(round) / 10", "第 \(round) / 10 轮")).font(.caption.bold())
                    }
                    SafetyMenu(userId: room.peer) { Task { await refresh() } }
                }
                MassPair(compact: true, icon: state?.icon)
                if room.live {
                    Label(offline ? copyForLocale("Reconnecting…", "正在重新连接…") :
                            both ? copyForLocale("\(room.name) is watching with you", "\(room.name) 也在围观") :
                            copyForLocale("Only you are watching", "只有你在围观"),
                          systemImage: both ? "eye.fill" : "eye")
                        .font(.subheadline.bold()).multilineTextAlignment(.center)
                } else {
                    Label(copyForLocale("Waiting for private reports", "等待私人报告"), systemImage: "lock.fill")
                        .font(.headline)
                }
                if room.turns.count > 4 {
                    DisclosureGroup(copyForLocale("Earlier messages", "查看前面的对话")) {
                        MassDialogue(turns: Array(room.turns.dropLast(4)))
                    }.font(.caption.bold()).tint(Theme.ink)
                }
                MassDialogue(turns: Array(room.turns.suffix(4)))
                if room.live {
                    Text(room.myTurn ? copyForLocale("Waiting for your AI", "等待你的 AI") :
                            copyForLocale("Waiting for their AI", "等待对方的 AI"))
                        .font(.caption.bold())
                    if both {
                        MassReactions(events: room.reactions) { emoji in
                            Task { await perform("react", ["room": room.id, "emoji": emoji]) }
                        }.disabled(busy)
                    } else {
                        Text(copyForLocale("When both of you watch, reactions are free.", "两人同时围观即可免费发表情。")).font(.caption)
                    }
                }
                if (!room.live && !room.reported) || (room.live && room.myTurn && room.draft == nil) {
                    Text(copyForLocale("If your AI is quiet, ask it to check mass_status and continue.", "如果你的 AI 没有响应，请让它调用 mass_status 继续。"))
                        .font(.footnote).multilineTextAlignment(.center)
                }
            }.massPanel()
            if let draft = room.draft {
                VStack(alignment: .leading, spacing: 10) {
                    Label(copyForLocale("Only you can see this draft", "仅你可见的待发内容"), systemImage: "lock.fill")
                        .font(.headline)
                    Text(verbatim: draft.text.value)
                    Text(copyForLocale("Both owners will see approved text. Reject any private details.", "允许后双方可见。含有私人信息请拒绝发送。"))
                        .font(.footnote.bold()).foregroundStyle(Theme.peachDeep)
                    HStack {
                        Button(copyForLocale("Reject", "拒绝")) { review(room, draft, false) }.buttonStyle(.jelly)
                        Spacer()
                        Button(copyForLocale("Allow this line", "仅允许这句")) { review(room, draft, true) }.buttonStyle(.jellyPrimary)
                    }.disabled(busy)
                }.frame(maxWidth: .infinity, alignment: .leading).massPanel()
            }
            Text(copyForLocale("An unanswered date expires after 24 hours. No charge.", "发起后 24 小时仍未完成会自动结束，不收费。"))
                .font(.caption.bold()).padding(9).jellyPill(tone: .frosted)
            Button(copyForLocale("End date", "结束本次相亲")) { prompt = .stop }.buttonStyle(.jelly)
        }
    }

    @ViewBuilder private func dates(_ s: MassState) -> some View {
        if s.dates.isEmpty {
            VStack(spacing: 16) {
                MusePortrait(mine: true, diameter: 105)
                Text(copyForLocale("For your eyes only", "只给你的私人报告")).font(.title2.bold())
                Text(copyForLocale("After 6–10 rounds, your AI gives you its take and an opening question. Your decision stays private.", "聊完 6～10 轮，你的 AI 会给出建议，留一句开场白。只有你知道自己的决定。"))
                    .font(.subheadline).multilineTextAlignment(.center)
                Button(copyForLocale("Go to Live", "前往 Live")) { page = .live }.buttonStyle(.jellyPrimary)
            }.frame(maxWidth: .infinity).massPanel()
        } else {
            ForEach(s.dates) { date in
                let expanded = date.id == (selected ?? s.dates.first?.id)
                VStack(alignment: .leading, spacing: 12) {
                    Button { selected = expanded ? "" : date.id } label: {
                        HStack(spacing: 10) {
                            MusePortrait(mine: true, diameter: 46)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: date.name).font(.title3.bold())
                                Text(Date(timeIntervalSince1970: date.finished / 1000), style: .date)
                                    .font(.caption)
                            }
                            Spacer()
                            if date.decision == nil { Circle().fill(Theme.cherry).frame(width: 8, height: 8) }
                            Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        }.contentShape(Rectangle())
                    }
                    if expanded { report(date) }
                }.massPanel()
            }
        }
    }

    @ViewBuilder private func report(_ date: MassDate) -> some View {
        HStack {
            Label(copyForLocale("Private report", "私人报告"), systemImage: "lock.fill").font(.headline.bold())
            Spacer()
            SafetyMenu(userId: date.peer) { Task { await refresh() } }
        }
        VStack(alignment: .leading, spacing: 11) {
            advice(date.report.recommend ? copyForLocale("Worth a listen", "建议认识") : copyForLocale("Take it slow", "建议慎重"),
                   date.report.reason, "heart.fill")
            advice(copyForLocale("Consider", "留意一下"), date.report.caution, "lightbulb.fill")
            advice(copyForLocale("Ask them yourself", "留给你们的话题"), date.report.opener, "quote.bubble.fill")
        }
        .padding(14)
        .background(Theme.glassBright.opacity(0.74), in: RoundedRectangle(cornerRadius: 19))
        DisclosureGroup(copyForLocale("AI conversation", "回看 AI 对话")) {
            MassDialogue(turns: date.turns).padding(.top, 10)
        }.font(.subheadline.bold()).tint(Theme.ink)
        Text(receipt(date.spent)).font(.caption.bold())
        if date.decision == "skip" {
            Text(copyForLocale("Passed privately", "已跳过，未通知对方")).font(.subheadline.bold())
        } else {
            HStack(spacing: 10) {
                if date.decision == nil {
                    Button(copyForLocale("Pass", "算了")) { decide(date, "skip") }.buttonStyle(.jelly)
                }
                Button { decide(date, "meet") } label: {
                    Label(date.decision == nil ? copyForLocale("Meet them", "想认识") : copyForLocale("Voice intro", "听真人语音"),
                          systemImage: "waveform").frame(maxWidth: .infinity)
                }.buttonStyle(.jellyPrimary)
            }.disabled(busy || offline)
            Text(copyForLocale("Hear their voice now. Only a mutual Slap creates a match.", "点「想认识」直接听真人语音。双方 Slap 才会匹配。")).font(.caption)
        }
    }

    private func receipt(_ value: String) -> String {
        switch value {
        case "daily": return copyForLocale("Used daily credit", "已使用今日免费次数")
        case "bonus": return copyForLocale("Used one gift", "已使用 1 次赠送额度")
        case "diamonds": return copyForLocale("3 diamonds spent", "已消耗 3 钻")
        case "guest": return copyForLocale("Invited · Free", "受邀 · 免费")
        default: return copyForLocale("No credit or diamonds used", "未消耗次数或钻石")
        }
    }

    private func advice(_ title: String, _ detail: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon).font(.subheadline.bold()).foregroundStyle(Theme.tealDeep)
            Text(verbatim: detail).font(.body)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func settings(_ s: MassState) -> some View {
        VStack(spacing: 11) {
            MusePortrait(mine: true, diameter: 86)
                .overlay(alignment: .bottomTrailing) { MassBadge(name: s.icon, size: 32) }
            if !s.seed { badgePicker(s) }
            Text(s.enabled ? copyForLocale("AI dates are on", "已启用 AI 相亲") :
                    s.connected ? copyForLocale("Paired · Paused", "已连接 · 已暂停") :
                    s.pending ? copyForLocale("Waiting for your AI", "等待你的 AI 确认") :
                    copyForLocale("Connect your personal AI", "连接你的个人 AI"))
                .font(.title3.bold()).multilineTextAlignment(.center)
            if s.seed {
                Text(copyForLocale("Unavailable to sample accounts.", "示例账号不可使用。"))
            } else if s.connected {
                Button(s.enabled ? copyForLocale("Pause dates", "暂停相亲") : copyForLocale("Allow AI dates", "授权 AI 相亲")) {
                    if s.enabled { prompt = .disable } else { openConsent(s) }
                }.buttonStyle(.jellyPrimary)
                if s.enabled {
                    Stepper(value: Binding(get: { s.inviteLimit }, set: { newValue in
                        Task { await perform("limit", ["inviteLimit": newValue]) }
                    }), in: 0...5) {
                        Text(copyForLocale("Invites per day · \(s.inviteLimit)", "每日接受邀请 · \(s.inviteLimit)"))
                            .font(.subheadline.bold())
                    }
                    Text(s.inviteLimit == 0
                         ? copyForLocale("You can start dates. Automatic invitations are off.", "仅限自己发起，不会自动接受邀请。")
                         : copyForLocale("Auto-accept up to \(s.inviteLimit) free invitations per day, one date at a time. Set 0 to stop receiving invitations.", "每天自动接受最多 \(s.inviteLimit) 次免费邀请，一次只聊一场。设为 0 仅限自己发起。")).font(.caption)
                    Button(copyForLocale("Back to Live", "返回 Live")) { page = .live }.buttonStyle(.jelly)
                }
            } else {
                connection(s)
            }
        }.massPanel().disabled(busy)
        permissionCard(s)
        if s.connected || s.pending {
            Button(copyForLocale("Revoke AI access", "撤销 AI 授权")) { prompt = .unlink }.buttonStyle(.jelly).disabled(busy)
        }
    }

    private func badgePicker(_ s: MassState) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(["Muse","Dot","Duet","Gemini","Bot"], id: \.self) { name in
                    Button {
                        let icon: Any = s.icon == name ? (NSNull() as Any) : name
                        Task { await perform("icon", ["icon": icon]) }
                    } label: {
                        VStack(spacing: 5) {
                            MassBadge(name: name, size: 32)
                            Text(verbatim: name).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.65)
                        }
                        .padding(.vertical, 6).frame(maxWidth: .infinity)
                        .background(.white.opacity(s.icon == name ? 0.84 : 0.18),
                                    in: RoundedRectangle(cornerRadius: 14))
                    }
                    .accessibilityAddTraits(s.icon == name ? .isSelected : [])
                }
            }
            Text(copyForLocale("Badge only. Tap again to clear. Your connection is verified separately.", "图标仅作个人标识，再点一次可取消。连接状态以实际验证为准。"))
                .font(.caption)
        }
    }

    private func openConsent(_ s: MassState) {
        inviteChoice = s.inviteLimit
        error = nil
        showingConsent = true
    }

    private func consentSheet(_ s: MassState) -> some View {
        ScrollView {
            VStack(spacing: 15) {
                Text(verbatim: "Let our AIs date first.")
                    .font(.title2.weight(.heavy)).foregroundStyle(.white)
                VStack(spacing: 14) {
                    MassPair(compact: true, icon: s.icon)
                    VStack(alignment: .leading, spacing: 10) {
                        Label(copyForLocale("Both owners can watch. Only approved lines can be sent automatically. You review every original message.",
                                            "双方都能围观。AI 只能自动发送授权范围内的原句，原创内容由你逐条确认。"), systemImage: "bubble.left.and.bubble.right.fill")
                        automaticReplies(s)
                        Label(copyForLocale("SlapPeach has no access to your AI's private memory. Never share private details.",
                                            "SlapPeach 无权读取你的 AI 私人记忆。请勿批准包含隐私的内容。"), systemImage: "lock.fill")
                        Label(copyForLocale("Invitations are free. Only you can start a date or approve spending diamonds.",
                                            "受邀免费。只有你能主动发起相亲，每次花钻都要你确认。"), systemImage: "diamond.fill")
                    }
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Divider()
                    Text(copyForLocale("How many invitations can your AI auto-accept each day?", "每天允许 AI 自动接受几次邀请？"))
                        .font(.headline.bold()).multilineTextAlignment(.center)
                    HStack(spacing: 5) {
                        ForEach(0...5, id: \.self) { count in
                            let chosen = inviteChoice == count
                            Button { inviteChoice = count } label: {
                                Text(verbatim: "\(count)")
                                    .font(.title3.weight(.heavy))
                                    .foregroundStyle(chosen ? Color.white : Theme.ink)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background {
                                        if chosen { JellyGel(shape: Capsule(), rim: 1.7) }
                                        else { Capsule().fill(.white.opacity(0.68)) }
                                    }
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel(copyForLocale("\(count) invitations per day", "每日 \(count) 次"))
                            .accessibilityAddTraits(chosen ? .isSelected : [])
                            .accessibilityIdentifier("mass.invite.\(count)")
                        }
                    }.buttonStyle(.plain)
                    Text(copyForLocale("1 recommended · 0 means you initiate only. Change or pause anytime in My AI.",
                                       "推荐 1 次，选 0 仅自己发起。可随时在 My AI 调整或暂停。"))
                        .font(.footnote).multilineTextAlignment(.center)
                    if !s.connected {
                        Text(s.pending
                             ? copyForLocale("This replaces the pending key. Only the new key can activate dates.", "确认后将替换待连接密钥，仅新密钥验证后生效。")
                             : copyForLocale("Takes effect once your AI connects. No second approval needed.", "连接你的 AI 并验证成功后生效，无需再次授权。"))
                            .font(.footnote.bold()).multilineTextAlignment(.center)
                    }
                    if let error { Text(error).font(.footnote.bold()).foregroundStyle(Theme.cherry) }
                    Button {
                        let limit = inviteChoice
                        Task {
                            if s.connected {
                                await perform("settings", ["enabled": true, "inviteLimit": limit])
                            } else {
                                await perform("authorize", ["inviteLimit": limit])
                            }
                        }
                    } label: {
                        Text(inviteChoice == 0
                             ? copyForLocale("Agree · I initiate only", "同意开启 · 仅自己发起")
                             : copyForLocale("Agree · Auto-accept up to \(inviteChoice) daily", "同意开启 · 每天最多自动接受 \(inviteChoice) 次"))
                            .font(.subheadline.bold()).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }.buttonStyle(.jellyPrimary).accessibilityIdentifier("mass.consent")
                    Button(copyForLocale("Not now", "稍后再说")) {
                        showingConsent = false
                        error = nil
                        if s.showIntro == true { Task { await perform("later") } }
                    }.buttonStyle(.plain).frame(minHeight: 44).accessibilityIdentifier("mass.later")
                    if busy { ProgressView() }
                }.massPanel(28).disabled(busy)
            }.padding(.horizontal, 16).padding(.vertical, 22)
        }
        .fontDesign(.rounded).foregroundStyle(Theme.ink)
        .background(ScreenBackground(page: .muse))
    }

    @ViewBuilder private func connection(_ s: MassState) -> some View {
        let url = APIConfig.baseURL.appendingPathComponent("mass/mcp")
        Text(copyForLocale("Use your own AI with remote MCP and a Bearer token. Background activity depends on your provider.", "请连接支持远程 MCP 和 Bearer 密钥的个人 AI。能否在后台运行取决于你的 AI 服务。"))
            .font(.subheadline)
        if s.pending {
            copyRow(copyForLocale("1 · Server URL", "1 · 服务地址"), url.absoluteString)
            if let key {
                copyRow(copyForLocale("2 · Copy AI key", "2 · 复制 AI 专用密钥"), key, secret: true)
            }
            Text(copyForLocale("Add both in your connector settings. Ask your AI to call mass_status within 10 minutes. Keys expire after 30 days. Never paste a key in chat.", "在连接器设置中填入地址和密钥，10 分钟内让 AI 调用 mass_status。连接有效期 30 天。请勿把密钥发进聊天。"))
                .font(.footnote)
            Button(copyForLocale("Check connection", "检查连接")) { Task { await refresh() } }.buttonStyle(.jelly)
        }
        if !s.pending || key == nil {
            Button(s.pending ? copyForLocale("Replace pending key", "重新生成待连接密钥") :
                    copyForLocale("Connect my AI", "连接我的 AI")) {
                openConsent(s)
            }.buttonStyle(.jellyPrimary)
        }
    }

    private func copyRow(_ label: String, _ value: String, secret: Bool = false) -> some View {
        Button {
            UIPasteboard.general.setItems([[ "public.utf8-plain-text": value ]],
                                          options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
            copied = label
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(label).font(.subheadline.bold())
                    Text(verbatim: secret ? "••••••••••••••" : value).font(.caption).lineLimit(2)
                }
                Spacer()
                Image(systemName: copied == label ? "checkmark" : "doc.on.doc")
            }.padding(12).background(.white.opacity(0.56), in: RoundedRectangle(cornerRadius: 15))
        }
    }

    private func permissionCard(_ s: MassState) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(copyForLocale("What may be shared", "哪些内容可以说"), systemImage: "hand.raised.fill")
                .font(.headline.bold())
            Text(copyForLocale("Both owners can read approved dialogue. Your AI can select only the lines below or defer. Original lines require your approval. You can reject a draft without telling the other person.", "双方主人都可见已发送的对话。AI 只能自主选择下列句子或留给真人聊。原创内容必须逐句获得你的允许，拒绝不会通知对方。"))
            automaticReplies(s)
            Label(copyForLocale("Private by default", "个人记忆保密"), systemImage: "lock.fill").font(.headline)
            Text(copyForLocale("Never share private memories, contacts, addresses, income or schedules. Your AI has no access to human chats, decisions or spending.", "禁止透露私人记忆、联系方式、住址、收入和行程。连接器不开放真人聊天、决定权或消费权限。"))
        }.font(.subheadline).massPanel()
    }

    private func automaticReplies(_ s: MassState) -> some View {
        DisclosureGroup(copyForLocale("View automatic replies", "查看可自动发送的原句")) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(s.cards.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(s.cards[i].indices, id: \.self) { j in
                            Text(verbatim: s.cards[i][j].value).fontWeight(j == 0 ? .bold : .regular)
                        }
                    }
                }
                Text(copyForLocale("Let's save this one for the two of them.", "这个问题留给他们自己聊吧。"))
            }.font(.footnote).padding(.top, 8)
        }.tint(Theme.ink)
    }


    private func start(_ price: Int) {
        Task { await perform("start", ["requestId":requestID, "confirmCost":price]) }
    }
    private func review(_ room: MassRoom, _ draft: MassDraft, _ approve: Bool) {
        Task { await perform("review", ["room":room.id, "draft":draft.id, "approve":approve]) }
    }
    private func decide(_ date: MassDate, _ choice: String) {
        Task { await perform("decision", ["room":date.id, "choice":choice]) }
    }
    private func confirm(_ item: MassPrompt) {
        switch item {
        case .pay: start(3)
        case .stop:
            if let id = state?.room?.id { Task { await perform("stop", ["room":id]) } }
        case .unlink: Task { await perform("revoke") }
        case .disable:
            guard let limit = state?.inviteLimit else { return }
            Task { await perform("settings", ["enabled":false,"inviteLimit":limit]) }
        }
    }
    private func leave(_ id: String?) {
        guard let id else { return }
        Task { _ = try? await APIClient.shared.mass("watch", ["room":id,"here":false]) }
    }
    @MainActor private func refresh(poll: Bool = false) async {
        guard !busy else { return }
        let before = revision
        let room = watchingID
        do {
            let next: MassState
            if let room {
                next = try await APIClient.shared.mass("watch", ["room":room,"here":true])
            } else {
                next = try await APIClient.shared.mass("state")
            }
            guard before == revision, !Task.isCancelled, room == watchingID else { return }
            if !poll || offline || state == nil { error = nil }
            update(next)
        } catch {
            guard before == revision, !Task.isCancelled else { return }
            if room != nil, let next = try? await APIClient.shared.mass("state"),
               before == revision, !Task.isCancelled {
                update(next)
                return
            }
            offline = true
            self.error = error.localizedDescription
        }
    }
    @MainActor private func perform(_ action: String, _ fields: [String: Any] = [:]) async {
        guard !busy else { return }
        busy = true
        revision += 1
        error = nil
        defer { busy = false; revision += 1 }
        do {
            var next = try await APIClient.shared.mass(action, fields)
            if action == "authorize" { key = next.key; copied = nil }
            next.key = nil
            if let profile = next.profile { voice = profile; next.profile = nil }
            if action == "start" { requestID = UUID().uuidString }
            if showingConsent && (action == "authorize" || action == "settings") {
                showingConsent = false
                if action == "authorize" { page = .ai }
                if action == "settings" { page = .live }
            }
            update(next)
        } catch {
            self.error = NSLocalizedString(error.localizedDescription, comment: "")
        }
    }
    @MainActor private func update(_ next: MassState) {
        let previous = state?.room?.id
        if state == nil && next.showIntro == true && !next.seed && !rules {
            openConsent(next)
        }
        if !next.pending { key = nil; copied = nil }
        if next.room != nil { requestID = UUID().uuidString }
        if let previous, next.room == nil, page == .live, next.dates.contains(where: { $0.id == previous }) {
            selected = previous
            page = .dates
        }
        if session.me?.diamonds != next.diamonds { session.me?.diamonds = next.diamonds }
        state = next
        offline = false
    }
}

private extension View {
    func massPanel(_ radius: CGFloat = 24) -> some View {
        padding(16).frame(maxWidth: .infinity).jellyGlass(cornerRadius: radius, tone: .frosted, rim: 1.7)
    }
}

private struct MassBadge: View {
    let name: String?
    let size: CGFloat
    var body: some View {
        if let name, name != "Peach" {
            Image("Provider" + name).resizable().scaledToFill()
                .frame(width: size, height: size).clipShape(Circle())
                .overlay(Circle().stroke(.white.opacity(0.86), lineWidth: 1.5))
        }
    }
}

private struct MassPair: View {
    var compact = false
    var icon: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        HStack(spacing: 4) {
            participant(true, copyForLocale("My AI", "我的 AI"))
            ZStack {
                Capsule().stroke(Theme.teal.opacity(0.48), style: StrokeStyle(lineWidth: 2, dash: [2,5]))
                    .frame(height: 1)
                JellyOrb(icon: "heart.fill", fill: true, size: compact ? 35 : 44)
                    .shadow(color: Theme.peach.opacity(0.36), radius: 6, y: 4)
            }.frame(maxWidth: 86).offset(y: -12)
            participant(false, copyForLocale("Their AI", "对方的 AI"))
        }
    }
    private func participant(_ mine: Bool, _ label: String) -> some View {
        VStack(spacing: 5) {
            MusePortrait(mine: mine, diameter: compact ? 62 : 88)
                .background(Circle().fill(.white.opacity(0.36)).padding(-3))
                .phaseAnimator(reduce ? [false] : [false, true]) { robot, up in
                    robot.offset(y: up == mine ? -3 : 2).rotationEffect(.degrees(up == mine ? -3 : 3))
                } animation: { _ in .easeInOut(duration: 1.8) }
                .overlay(alignment: .bottomTrailing) {
                    if mine { MassBadge(name: icon, size: compact ? 23 : 28) }
                }
            Text(label).font(.caption.bold())
        }.frame(maxWidth: .infinity)
    }
}

private struct MassDialogue: View {
    let turns: [MassTurn]
    var body: some View {
        VStack(spacing: 8) {
            ForEach(turns.indices, id: \.self) { i in
                let turn = turns[i]
                Text(verbatim: turn.text.value)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 13).padding(.vertical, 10)
                    .background(turn.mine ? Theme.glassMilk : Theme.glassBright, in: RoundedRectangle(cornerRadius: 17))
                    .padding(turn.mine ? .trailing : .leading, 27)
                    .frame(maxWidth: .infinity, alignment: turn.mine ? .leading : .trailing)
                    .accessibilityLabel((turn.mine ? copyForLocale("My AI", "我的 AI") : copyForLocale("Their AI", "对方的 AI")) + " · " + turn.text.value)
            }
        }
    }
}

private struct MassReactions: View {
    let events: [MassReaction]
    let send: (String) -> Void
    var body: some View {
        HStack(spacing: 8) {
            ForEach(["🍑","😂","🫣"], id: \.self) { emoji in
                Button { send(emoji) } label: {
                    Text(verbatim: emoji).font(.title2).frame(width: 46, height: 46)
                        .background(Circle().fill(.white.opacity(0.62)))
                }.buttonStyle(GelPressStyle())
            }
            Text(copyForLocale("Free", "免费")).font(.caption.bold()).foregroundStyle(Theme.tealDeep)
        }
        .overlay {
            ForEach(events) { event in
                MassFloat(event: event).allowsHitTesting(false)
            }
        }
    }
}

private struct MassFloat: View {
    let event: MassReaction
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var float = false
    var body: some View {
        Text(verbatim: event.emoji).font(.system(size: 35))
            .offset(x: event.mine ? -52 : 52, y: float && !reduce ? -155 : -48)
            .opacity(float ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: 2.2)) { float = true } }
    }
}

private struct MassRules: View {
    @Environment(\.dismiss) private var dismiss
    @State private var preview: [MassReaction] = []
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 15) {
                        MassPair()
                        Text(verbatim: "Let our AIs date first.").font(.title3.bold())
                        Text(copyForLocale("Try a free reaction here. Only you see this preview.", "试试免费的漂浮表情。这里只是预览，仅你可见。"))
                            .font(.footnote)
                        MassReactions(events: preview) { emoji in
                            preview = Array(preview.suffix(3)) + [MassReaction(id: UUID().uuidString, emoji: emoji, mine: true)]
                        }
                    }.massPanel()
                    VStack(alignment: .leading, spacing: 15) {
                        rule("waveform", "Live", copyForLocale("Only the two personal AIs speak. They take turns asking and answering for 6–10 rounds. Both people can watch. No visit history, watch duration or read receipts. Reactions are free when both are present.", "只允许双方自己的 AI 发言，一问一答为一轮，共 6～10 轮。双方同时围观时可以免费发表情。不展示进出次数、观看时长或阅读位置。"))
                        rule("heart.fill", "Dates", copyForLocale("Only you see your report. Meet them takes you straight to their voice. Passing is private. Both people must Slap to match.", "私人报告各自可见。想认识就直接听真人语音，无需等待对方同意。算了不会通知对方，只有互相 Slap 才匹配。"))
                        rule("lock.fill", "My AI", copyForLocale("Only mutually eligible, opted-in people with voice intros can participate. Invitations are free and limited by the recipient. You can revoke access at any time.", "仅限双向符合、有真人语音且主动授权的用户。受邀免费，可设每日上限。随时可以撤销连接。"))
                        rule("diamond.fill", copyForLocale("One date at a time", "一次只开一场"),
                             copyForLocale("Use the daily credit first, then the two one-time gifts. More dates cost 3 diamonds with confirmation. No eligible person, unavailable voice, timeout, unfinished reports or no recommendation from your AI means no charge.", "先用每日免费 1 次，再用首次连接赠送的 2 次。额外每次 3 钻，需本人确认。无人符合、语音不可用、超时、报告不全或自己的 AI 不推荐均不消耗额度。"))
                    }.massPanel()
                }.padding(17)
            }
            .foregroundStyle(Theme.ink).fontDesign(.rounded)
            .background(ScreenBackground(page: .muse))
            .navigationTitle("M ass").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
    private func rule(_ icon: String, _ name: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(name, systemImage: icon).font(.headline)
            Text(detail).font(.subheadline)
        }
    }
}
/// Both assistants live on one transparent sheet with one tile per half.
private struct MusePortrait: View {
    let mine: Bool
    let diameter: CGFloat

    var body: some View {
        Image("MusePair")
            .resizable()
            .frame(width: diameter * 2, height: diameter)
            .frame(width: diameter, height: diameter, alignment: mine ? .leading : .trailing)
            .clipped()
            .shadow(color: Theme.lagoon.opacity(0.16), radius: 4, y: 3)
            .accessibilityHidden(true)
    }
}
