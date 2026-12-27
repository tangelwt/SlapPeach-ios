import SwiftUI

/// Muse-to-Muse dating page, layout skeleton with sample data.
/// Your Muse chats with their Muse first, reports back, you decide.
/// No real Muse API or backend yet: candidates below are placeholders
/// so the layout and interaction can be reviewed on device.
struct MuseDatesView: View {
    @State private var index = 0
    @State private var decided: String?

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
            ownerName: "Alex", age: 24, miles: 2, museName: "Lumi",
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
            ownerName: "Maya", age: 26, miles: 3, museName: "Pico",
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
            ownerName: "Leo", age: 28, miles: 5, museName: "Juni",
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
        let colors: [Color]
    }

    private let pastChats: [PastChat] = [
        PastChat(museName: "Milo", summary: "Loved tacos, dogs & slow mornings",
                 when: "2h", score: 87, colors: [Color(hex: 0xC77DFF), Color(hex: 0xFF8FA3)]),
        PastChat(museName: "Juni", summary: "Into hiking, playlists & bad puns",
                 when: "Yesterday", score: 72, colors: [Color(hex: 0x7BE495), Theme.tealMid]),
        PastChat(museName: "Kai", summary: "Bookshops, matcha, astronomy nerd",
                 when: "Mon", score: 64, colors: [Color(hex: 0x6EC6FF), Color(hex: 0x9D7BFF)]),
    ]

    private var candidate: Candidate { candidates[index % candidates.count] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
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
                        .jellyPill(tone: .sunset)
                }
                pastChatsSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 110)
        }
        .scrollIndicators(.hidden)
        .background(ScreenBackground(page: .discover))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text("Muse Dates")
                    .font(.largeTitle.weight(.heavy))
                    .foregroundStyle(.white)
                PeachMark(size: 30)
                Spacer()
                Image(systemName: "bell.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .jellyGlass(cornerRadius: 22)
                MuseOrb(colors: [Theme.tealLight, Theme.teal], diameter: 44)
            }
            Text("Let our Muses slap first")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.glassBright.opacity(0.9))
        }
    }

    private var chattingCard: some View {
        VStack(spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(Color.green).frame(width: 8, height: 8)
                    Text("chatting now").font(.caption.bold())
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .jellyPill(tone: .frosted)
                Spacer()
                Text("2 min ago · Muse-to-Muse")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.glassBright.opacity(0.85))
            }
            HStack(alignment: .top, spacing: 10) {
                VStack(spacing: 6) {
                    MuseOrb(colors: [Theme.tealLight, Theme.teal], diameter: 76)
                    Text("Your Muse").font(.subheadline.bold()).foregroundStyle(.white)
                    Text(verbatim: "Nova").font(.caption).foregroundStyle(Theme.glassBright.opacity(0.85))
                }
                VStack(spacing: 8) {
                    ForEach(Array(candidate.bubbles.enumerated()), id: \.offset) { pair in
                        Text(LocalizedStringKey(pair.element))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(pair.offset == 1 ? Theme.ink : .white)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(
                                pair.offset == 1 ? Theme.glassMilk.opacity(0.92) : Theme.teal.opacity(0.55),
                                in: RoundedRectangle(cornerRadius: 16)
                            )
                            .frame(maxWidth: .infinity,
                                   alignment: pair.offset == 1 ? .trailing : .leading)
                    }
                }
                VStack(spacing: 6) {
                    MuseOrb(colors: [Theme.peachSoft, Theme.cherry], diameter: 76)
                    Text("Their Muse").font(.subheadline.bold()).foregroundStyle(.white)
                    Text(verbatim: candidate.museName).font(.caption)
                        .foregroundStyle(Theme.glassBright.opacity(0.85))
                }
            }
            Divider().overlay(.white.opacity(0.35))
            HStack {
                Image(systemName: "sparkles").foregroundStyle(Theme.peachSoft)
                Text("Nova is chatting with \(candidate.museName) for you")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.8))
            }
        }
        .padding(16)
        .jellyGlass(cornerRadius: 28)
    }

    private var reportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                MuseOrb(colors: [Theme.tealLight, Theme.teal], diameter: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Report from your Muse Nova")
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
                                .background(Theme.peach, in: Circle())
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
                        Circle().stroke(Theme.peachSoft.opacity(0.5), lineWidth: 9)
                        Circle()
                            .trim(from: 0, to: CGFloat(candidate.compatibility) / 100)
                            .stroke(Theme.peach, style: StrokeStyle(lineWidth: 9, lineCap: .round))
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
                decided = "You said yes. Nova will set it up."
                withAnimation { index += 1 }
            } label: {
                HStack(spacing: 10) {
                    PeachMark(size: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Meet them").font(.headline.weight(.heavy))
                        Text("Nova says it's a yes").font(.caption.weight(.semibold)).opacity(0.9)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 14)
                .background(
                    LinearGradient(colors: [Theme.cherry, Theme.peach, Theme.apricot],
                                   startPoint: .leading, endPoint: .trailing),
                    in: RoundedRectangle(cornerRadius: 24)
                )
            }
            .buttonStyle(.plain)
            Button {
                decided = "Passed. Nova keeps slapping."
                withAnimation { index += 1 }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.heavy)).foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.25), in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Pass").font(.headline.weight(.heavy))
                        Text("Keep slapping").font(.caption.weight(.semibold)).opacity(0.9)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16).padding(.vertical, 14)
                .jellyGlass(cornerRadius: 24)
            }
            .buttonStyle(.plain)
        }
    }

    private var pastChatsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Past Muse Chats").font(.title3.weight(.heavy)).foregroundStyle(.white)
                Spacer()
                Text("See all").font(.subheadline.bold()).foregroundStyle(Theme.peachSoft)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Theme.peachSoft)
            }
            ForEach(pastChats) { chat in
                HStack(spacing: 12) {
                    MuseOrb(colors: chat.colors, diameter: 48)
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
                        .foregroundStyle(Theme.peachSoft)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .jellyPill(tone: .clear)
                    }
                }
                .padding(12)
                .jellyGlass(cornerRadius: 22)
            }
        }
    }
}

/// Cute jelly orb standing in for a Muse: glossy gradient ball with a
/// simple smiling face, drawn in code so no image assets are needed.
private struct MuseOrb: View {
    let colors: [Color]
    let diameter: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: colors + [colors.last ?? Theme.teal],
                                     center: UnitPoint(x: 0.35, y: 0.3),
                                     startRadius: 2, endRadius: diameter * 0.75))
            Circle()
                .fill(.white.opacity(0.45))
                .frame(width: diameter * 0.34, height: diameter * 0.2)
                .offset(x: -diameter * 0.18, y: -diameter * 0.26)
                .blur(radius: 3)
            HStack(spacing: diameter * 0.2) {
                Capsule().fill(Theme.ink)
                    .frame(width: diameter * 0.07, height: diameter * 0.12)
                Capsule().fill(Theme.ink)
                    .frame(width: diameter * 0.07, height: diameter * 0.12)
            }
            .offset(y: -diameter * 0.05)
            Capsule()
                .fill(Theme.ink.opacity(0.85))
                .frame(width: diameter * 0.2, height: diameter * 0.07)
                .offset(y: diameter * 0.14)
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: (colors.last ?? Theme.teal).opacity(0.45), radius: 8, y: 4)
        .accessibilityHidden(true)
    }
}
