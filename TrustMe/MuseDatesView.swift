import SwiftUI
import UIKit

/// M ass dating page, layout skeleton with sample data.
/// Your AI chats with their AI first, reports back, you decide.
/// No real AI API or backend yet: candidates below are placeholders
/// so the layout and interaction can be reviewed on device.
struct MuseDatesView: View {
    @State private var index = 0
    @State private var decided: String?
    @State private var showingAll = false
    @State private var showingConnectAI = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Candidate: Identifiable {
        let id = UUID()
        let ownerName: String
        let age: Int
        let miles: Int
        let museName: String
        let compatibility: Int
        let bubbles: [String]
        let points: [(title: String, detail: String)]
    }

    private let candidates: [Candidate] = [
        Candidate(
            ownerName: "阿历克斯", age: 24, miles: 2, museName: "露米",
            compatibility: 87,
            bubbles: [
                "he loves late-night vinyl & city walks :)",
                "she'd be into that! he talks about it all the time",
                "okay, saving the good stuff for my report...",
            ],
            points: [
                ("Kind & curious", "Loves deep chats, not small talk"),
                ("Creative at heart", "Illustrator, film nerd, weekend photo walks"),
                ("Good energy match", "Seems gentle, funny, and easygoing"),
            ]
        ),
        Candidate(
            ownerName: "玛雅", age: 26, miles: 3, museName: "皮科",
            compatibility: 79,
            bubbles: [
                "she runs a tiny book club on Sundays",
                "he just finished the same novel, twice",
                "noted. this one has legs...",
            ],
            points: [
                ("Warm & witty", "Quick jokes, quicker comebacks"),
                ("Slow weekends", "Markets, coffee, long walks by the water"),
                ("Same wavelength", "Both want something real, no games"),
            ]
        ),
        Candidate(
            ownerName: "利奥", age: 28, miles: 5, museName: "朱妮",
            compatibility: 72,
            bubbles: [
                "he cooks. like, actually cooks",
                "she mentioned dumplings three times already",
                "saving the menu talk for the report...",
            ],
            points: [
                ("Food first", "Home chef, farmers-market regular"),
                ("Easygoing", "No drama, plans actually happen"),
                ("Good energy match", "Calm, funny, and kind to waiters"),
            ]
        ),
    ]

    private struct PastChat: Identifiable {
        let id = UUID()
        let museName: String
        let summary: String
        let when: LocalizedStringKey
        let score: Int
        let mint: Bool
    }

    private let pastChats: [PastChat] = [
        PastChat(museName: "米洛", summary: "Loved tacos, dogs & slow mornings",
                 when: "2h", score: 87, mint: false),
        PastChat(museName: "朱妮", summary: "Into hiking, playlists & bad puns",
                 when: "Yesterday", score: 72, mint: true),
        PastChat(museName: "小凯", summary: "Bookshops, matcha, astronomy nerd",
                 when: "Mon", score: 64, mint: false),
    ]

    private var candidate: Candidate { candidates[index % candidates.count] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.pageSectionSpacing) {
                header
                chattingCard
                reportCard
                decisionButtons
                if let decided {
                    Text(LocalizedStringKey(decided))
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .jellyPill()
                }
                pastChatsSection
            }
            .padding(.horizontal, 18)
            .padding(.top, Theme.pageTopPadding)
            .padding(.bottom, 24)
        }
        .fontDesign(.rounded)
        .scrollIndicators(.hidden)
        .background(ScreenBackground(page: .muse))
        .sheet(isPresented: $showingConnectAI) {
            ConnectAIView()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            PeachMark(size: 41)
                .rotationEffect(.degrees(-14))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "sparkles").font(.caption.bold()).offset(x: 7)
                }
            VStack(alignment: .leading, spacing: 1) {
                Text("M ass Dates")
                    .font(.system(size: Theme.pageTitleSize, weight: .heavy, design: .rounded))
                    .frame(height: Theme.pageTitleHeight)
                    .lineLimit(1).minimumScaleFactor(0.75)
                Text("Sample preview · AI chat coming soon")
                    .font(.subheadline.weight(.semibold))
                    .frame(height: Theme.pageSubtitleHeight)
            }
            Spacer(minLength: 0)
            Button { showingConnectAI = true } label: {
                JellyOrb(icon: "slider.horizontal.3", fill: false, size: 40)
            }
            .buttonStyle(GelPressStyle())
            .accessibilityLabel("AI link assistant")
        }
        .foregroundStyle(.white)
        .shadow(color: Theme.lagoon.opacity(0.25), radius: 2, y: 1)
        .frame(minHeight: Theme.pageHeaderHeight)
    }

    private var chattingCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 5) {
                participant("Their AI", name: candidate.museName, mine: true)
                ZStack {
                    Capsule().stroke(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [2, 4]))
                        .frame(height: 1)
                    JellyOrb(icon: "heart.fill", fill: true, size: 34)
                }
                .frame(maxWidth: 86)
                .padding(.bottom, 25)
                .accessibilityHidden(true)
                participant("My AI", name: "诺娃", mine: false)
            }
            VStack(spacing: 7) {
                ForEach(Array(candidate.bubbles.enumerated()), id: \.offset) { pair in
                    let mine = pair.offset.isMultiple(of: 2)
                    Text(LocalizedStringKey(pair.element))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 13).padding(.vertical, 8)
                        .background(mine ? Theme.glassBright.opacity(0.90) : Theme.glassMilk, in: RoundedRectangle(cornerRadius: 16))
                        .overlay { GlassRim(shape: RoundedRectangle(cornerRadius: 16), width: 1.5) }
                        .padding(mine ? .trailing : .leading, 22)
                        .frame(maxWidth: .infinity, alignment: mine ? .leading : .trailing)
                }
            }
            .id(candidate.id)
            HStack(spacing: 6) {
                Image(systemName: "sparkles").foregroundStyle(Theme.peachHighlight)
                Text("Sample conversation · not live yet")
                Spacer(minLength: 0)
                Text("Preview only").font(.caption2)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .shadow(color: Theme.lagoon.opacity(0.45), radius: 1, y: 1)
        }
        .padding(16)
        .jellyGlass(cornerRadius: 30, tone: .clear, rim: 3)
    }

    private func participant(_ role: LocalizedStringKey, name: String, mine: Bool) -> some View {
        VStack(spacing: 2) {
            MusePortrait(mine: mine, diameter: 82)
                .phaseAnimator(reduceMotion ? [false] : [false, true]) { portrait, up in
                    portrait.offset(y: up == mine ? -2 : 1)
                        .rotationEffect(.degrees(up == mine ? -3 : 3))
                } animation: { _ in .easeInOut(duration: 1.8) }
            Text(verbatim: name).font(.headline.bold())
            Text(role).font(.caption.weight(.medium))
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
        .shadow(color: Theme.lagoon.opacity(0.32), radius: 2, y: 1)
    }

    private var reportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                MusePortrait(mine: false, diameter: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Sample report from my AI Nova")
                        .font(.headline.weight(.heavy)).foregroundStyle(Theme.ink)
                    Text("on \(candidate.ownerName) · \(candidate.age) · \(candidate.miles) mi away")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.tealDeep)
                }
                Spacer()
                Image(systemName: "sparkles").foregroundStyle(Theme.peachDeep)
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(candidate.points.enumerated()), id: \.offset) { pair in
                        HStack(alignment: .top, spacing: 9) {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.heavy)).foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .jellyGel(in: Circle(), rim: 1.4)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(LocalizedStringKey(pair.element.title))
                                    .font(.subheadline.bold()).foregroundStyle(Theme.ink)
                                Text(LocalizedStringKey(pair.element.detail))
                                    .font(.caption).foregroundStyle(Theme.ink.opacity(0.75))
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
                VStack(spacing: 6) {
                    ZStack {
                        Circle().fill(Theme.glassBright.opacity(0.58))
                        Circle().stroke(Theme.teal.opacity(0.11), lineWidth: 9)
                        Circle()
                            .trim(from: 0, to: CGFloat(candidate.compatibility) / 100)
                            .stroke(AngularGradient(colors: [Theme.apricot, Theme.peach, Theme.cherry], center: .center), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 0) {
                            PeachMark(size: 26)
                            Text(verbatim: "\(candidate.compatibility)%")
                                .font(.headline.weight(.heavy)).foregroundStyle(Theme.ink)
                        }
                    }
                    .frame(width: 92, height: 92)
                    Text("Compatibility").font(.caption.bold()).foregroundStyle(Theme.ink)
                    Text("Peach Meter").font(.caption2.weight(.semibold)).foregroundStyle(Theme.peachDeep)
                }
            }
        }
        .padding(16)
        .jellyGlass(cornerRadius: 28)
    }

    private var decisionButtons: some View {
        HStack(spacing: 12) {
            Button {
                decided = "Sample choice saved. AI chat is coming soon."
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) { index += 1 }
            } label: {
                HStack(spacing: 10) {
                    PeachMark(size: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Meet them").font(.headline.weight(.heavy))
                        Text("Sample report says yes").font(.caption.weight(.semibold)).opacity(0.9)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 14)
                .jellyGel(in: RoundedRectangle(cornerRadius: 23))
                .contentShape(Rectangle())
            }
            .buttonStyle(GelPressStyle())
            Button {
                decided = "Sample pass saved. AI chat is coming soon."
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) { index += 1 }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.heavy)).foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.25), in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Slap away").font(.headline.weight(.heavy))
                        Text("Keep slapping").font(.caption.weight(.semibold)).opacity(0.9)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 14)
                .jellyGlass(cornerRadius: 24, tone: .clear)
                .contentShape(Rectangle())
            }
            .buttonStyle(GelPressStyle())
        }
    }

    private var pastChatsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Sample M ass Chats").font(.title3.weight(.heavy)).foregroundStyle(.white)
                Spacer()
                Button(LocalizedStringKey(showingAll ? "Show less" : "See all")) { showingAll.toggle() }
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .jellyPill()
            }
            ForEach(pastChats.prefix(showingAll ? pastChats.count : 2)) { chat in
                HStack(spacing: 12) {
                    MusePortrait(mine: chat.mint, diameter: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: chat.museName).font(.headline).foregroundStyle(.white)
                        Text(LocalizedStringKey(chat.summary))
                            .font(.subheadline).foregroundStyle(Theme.glassBright.opacity(0.85))
                            .lineLimit(1)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(chat.when).font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.glassBright.opacity(0.8))
                        HStack(spacing: 3) {
                            Text(verbatim: "\(chat.score)%").font(.caption.bold())
                            Image(systemName: "heart.fill").font(.caption2)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .jellyPill(tone: .frosted)
                    }
                }
                .padding(12)
                .jellyGlass(cornerRadius: 20, tone: .clear)
            }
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


/// AI link assistant: guided setup for connecting the user's own AI.
/// Front-end skeleton only; address/token are placeholders and the
/// verify button does not talk to a backend yet.
private struct ConnectAIView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var provider = "Muse"
    @State private var copied: String?
    @State private var verified = false
    @State private var shareInterests = true
    @State private var shareJob = true
    @State private var shareCity = true
    @State private var shareAddress = false
    @State private var shareIncome = false
    @State private var shareSchedule = false

    private struct AIProvider: Identifiable {
        let name: String
        let company: String
        let symbol: String
        let colors: [Color]
        var id: String { name }
    }

    private let providers = [
        AIProvider(name: "Muse", company: "Meta", symbol: "sparkles",
                   colors: [Theme.tealMid, Theme.lagoon]),
        AIProvider(name: "Dot", company: "OpenAI", symbol: "circle.circle.fill",
                   colors: [Theme.tealDeep, Theme.ink]),
        AIProvider(name: "Duet", company: "Anthropic", symbol: "person.2.fill",
                   colors: [Theme.peach, Theme.peachDeep]),
        AIProvider(name: "Gemini", company: "Google", symbol: "sparkle",
                   colors: [Theme.apricot, Theme.cherry]),
        AIProvider(name: "Bot", company: "Grok", symbol: "cpu.fill",
                   colors: [Theme.ink, Theme.peachDeep]),
    ]

    private var selectedProvider: AIProvider {
        providers.first { $0.name == provider } ?? providers[0]
    }
    private let connectAddress = "https://trustme.dyxyz.top/mass/connect"
    private let connectToken = "mass_••••••••••••demo"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.pageSectionSpacing) {
                    Text("Connect your AI")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Coming soon: your AI will chat first, report back, and you decide. This setup is a preview and is not live yet.")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.92))

                    stepCard(number: 1, title: "Pick your AI") {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                            ForEach(providers) { item in
                                Button { provider = item.name } label: {
                                    VStack(spacing: 5) {
                                        providerBadge(item)
                                        Text(verbatim: item.name)
                                            .font(.subheadline.bold())
                                        Text(verbatim: item.company)
                                            .font(.caption2.weight(.semibold))
                                            .opacity(0.75)
                                    }
                                    .foregroundStyle(provider == item.name ? .white : Theme.ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(provider == item.name ? Theme.peachDeep : Theme.glassBright.opacity(0.85),
                                                in: RoundedRectangle(cornerRadius: 16))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(provider == item.name ? Color.white.opacity(0.65) : Color.clear,
                                                    lineWidth: 1.4)
                                    )
                                }
                                .buttonStyle(GelPressStyle())
                                .accessibilityLabel(Text(verbatim: "\(item.company) \(item.name)"))
                            }
                        }
                    }

                    stepCard(number: 2, title: "Copy your link") {
                        copyRow(label: "Connect address", value: connectAddress)
                        copyRow(label: "Your token", value: connectToken)
                        Text("Treat the token like a key. Anyone holding it can act as your AI.")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.peachDeep)
                    }

                    stepCard(number: 3, title: "Paste it into your AI") {
                        Text(String(format: NSLocalizedString("Open %@ by %@, add a connector or MCP server, then paste the address and token above. Your AI only gets three moves: read what you allow, chat with their AI, report back to you.", comment: ""),
                                    selectedProvider.name, selectedProvider.company))
                            .font(.subheadline)
                            .foregroundStyle(Theme.ink)
                    }

                    stepCard(number: 4, title: "Verify the link") {
                        Button {
                            verified = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: verified ? "checkmark.circle.fill" : "link")
                                Text(LocalizedStringKey(verified ? "Connected" : "Verify connection"))
                                    .font(.headline.weight(.heavy))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .jellyGel(in: RoundedRectangle(cornerRadius: 20))
                        }
                        .buttonStyle(GelPressStyle())
                        if verified {
                            Text("Demo check only. Real verification arrives with the backend.")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.tealDeep)
                        }
                    }

                    stepCard(number: 5, title: "What your AI may say") {
                        privacyToggle("Interests & hobbies", isOn: $shareInterests)
                        privacyToggle("Job & lifestyle", isOn: $shareJob)
                        privacyToggle("City & neighborhood", isOn: $shareCity)
                        Divider()
                        Text("Never say")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(Theme.peachDeep)
                        privacyToggle("Home address", isOn: $shareAddress)
                        privacyToggle("Income", isOn: $shareIncome)
                        privacyToggle("Schedule & trips", isOn: $shareSchedule)
                        Text("Off means your AI must refuse, even if their AI asks.")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.ink.opacity(0.7))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, Theme.pageTopPadding)
                .padding(.bottom, 24)
            }
            .fontDesign(.rounded)
            .scrollIndicators(.hidden)
            .background(ScreenBackground(page: .muse))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                }
            }
        }
    }

    /// Code-drawn jelly badge per provider; no brand logo artwork.
    private func providerBadge(_ item: AIProvider) -> some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: item.colors,
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            Ellipse()
                .fill(Color.white.opacity(0.35))
                .frame(width: 20, height: 10)
                .offset(x: -6, y: -11)
                .blur(radius: 2)
            if item.name == "Bot" {
                VStack(spacing: 1) {
                    Circle().fill(Color.white).frame(width: 4, height: 4)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white)
                        .frame(width: 22, height: 16)
                        .overlay(
                            HStack(spacing: 5) {
                                Circle().fill(Theme.ink).frame(width: 4, height: 4)
                                Circle().fill(Theme.ink).frame(width: 4, height: 4)
                            }
                        )
                }
            } else {
                Image(systemName: item.symbol)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: 40, height: 40)
        .overlay(Circle().stroke(Color.white.opacity(0.7), lineWidth: 1.2))
        .shadow(color: Theme.lagoon.opacity(0.18), radius: 3, y: 2)
        .accessibilityHidden(true)
    }

    private func stepCard<Content: View>(number: Int, title: LocalizedStringKey,
                                          @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Text(verbatim: "\(number)")
                    .font(.caption.weight(.heavy)).foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .jellyGel(in: Circle(), rim: 1.4)
                Text(title).font(.headline.weight(.heavy)).foregroundStyle(Theme.ink)
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 26)
    }

    private func copyRow(label: LocalizedStringKey, value: String) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.caption.weight(.heavy)).foregroundStyle(Theme.tealDeep)
                Text(verbatim: value)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            Button {
                UIPasteboard.general.string = value
                copied = value
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: copied == value ? "checkmark" : "doc.on.doc")
                    Text(LocalizedStringKey(copied == value ? "Copied" : "Copy"))
                }
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 11).padding(.vertical, 7)
                .jellyGel(in: Capsule(), rim: 1.4)
            }
            .buttonStyle(GelPressStyle())
        }
        .padding(12)
        .background(Theme.glassBright.opacity(0.75), in: RoundedRectangle(cornerRadius: 16))
    }

    private func privacyToggle(_ label: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
        }
        .tint(Theme.peachDeep)
    }
}
