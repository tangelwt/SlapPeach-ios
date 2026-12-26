import SwiftUI

struct ProfileHomeView: View {
    @EnvironmentObject private var session: SessionStore
    private enum Sheet: String, Identifiable {
        case preferences, editor
        var id: String { rawValue }
    }
    @State private var sheet: Sheet?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        SlapPeachWordmark(compact: true, style: .profile)
                        Spacer()
                        Button { sheet = .preferences } label: {
                            JellyOrb(icon: "slider.horizontal.3", fill: false, size: 40)
                                .frame(width: 48, height: 48)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Preferences")
                        .accessibilityIdentifier("profile.preferences")
                        Button { sheet = .editor } label: {
                            JellyOrb(icon: "pencil", fill: false, size: 40)
                                .frame(width: 48, height: 48)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Edit profile")
                        .accessibilityIdentifier("profile.edit")
                    }
                    .buttonStyle(.plain)
                    if let me = session.me {
                        if let photo = me.photos.first {
                            Color.clear.frame(height: 240)
                                .overlay { RemotePhoto(url: photo.url) }
                                .clipShape(RoundedRectangle(cornerRadius: 28))
                                .overlay { GlassRim(shape: RoundedRectangle(cornerRadius: 28), width: 2.5) }
                                .allowsHitTesting(false)
                        }
                        Text("\(me.displayName), \(me.age)")
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)
                        Text([me.job, me.city].filter { !$0.isEmpty }.joined(separator: " · "))
                            .foregroundStyle(.white.opacity(0.94))
                        NavigationLink {
                            PaidMatchView()
                                .toolbar(.hidden, for: .tabBar)
                        } label: {
                            HStack {
                                Text("\(me.diamonds ?? 0) diamonds")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("Paid matches")
                                    .foregroundStyle(Theme.accent)
                            }
                            .padding(16)
                            .foregroundStyle(Theme.ink)
                            .jellyGlass(cornerRadius: 20)
                        }
                        .buttonStyle(.plain)
                        if let appearance = me.appearanceSelf, !appearance.isEmpty {
                            Text(LocalizedStringKey(appearance.capitalized))
                                .foregroundStyle(.white.opacity(0.94))
                        }
                        if let interests = me.interests, !interests.isEmpty {
                            Text(interests.map { NSLocalizedString($0.capitalized, comment: "") }.joined(separator: " · "))
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.94))
                        }
                        if me.voiceUrl != nil {
                            VoiceIntroCard(profile: me, showsContinue: false, compact: true)
                        }
                        Text(me.bio).foregroundStyle(.white)
                        ForEach(me.prompts) { prompt in
                            PromptCard(prompt: prompt)
                        }
                    }
                    NavigationLink {
                        SafetyView()
                            .toolbar(.hidden, for: .tabBar)
                    } label: {
                        HStack {
                            Image(systemName: "checkmark.shield.fill")
                            Text("Safety center")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(16)
                        .jellyGlass(cornerRadius: 20)
                    }
                    .buttonStyle(.plain)
                    Button("Sign out") { Task { await session.signOut() } }
                        .buttonStyle(.jelly)
                        .padding(.top, 8)
                }
                .padding(18)
                .padding(.bottom, 16)
            }
            .background(ScreenBackground(page: .profile))
            .toolbar(.hidden, for: .navigationBar)
        }
        .fullScreenCover(item: $sheet) { destination in
            switch destination {
            case .preferences:
                PreferencesView()
            case .editor:
                if let profile = session.me { ProfileEditor(profile: profile) }
            }
        }
    }
}

struct ProfileHeader: View {
    var title: LocalizedStringKey
    var completed: Int? = nil
    var onboarding = false
    var close: () -> Void

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                SlapPeachWordmark(style: .editor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
                    .padding(.horizontal, 51)
                HStack {
                    Button(action: close) {
                        Image(systemName: onboarding ? "rectangle.portrait.and.arrow.right" : "xmark")
                            .font(.headline.bold())
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .jellyPill()
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(GelPressStyle())
                    .accessibilityLabel(onboarding ? "Sign out" : "Close")
                    .accessibilityIdentifier("profile.close")
                    Spacer()
                    if let completed {
                        Text("\(completed) / 4")
                            .font(.caption.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .jellyPill()
                            .accessibilityLabel("\(completed) of 4 profile sections complete")
                    }
                }
            }
            if let completed {
                GeometryReader { frame in
                    Capsule().fill(.white.opacity(0.22))
                        .overlay { Capsule().strokeBorder(.white.opacity(0.36), lineWidth: 1) }
                    if completed > 0 {
                        JellyGel(shape: Capsule(), rim: 1)
                            .frame(width: frame.size.width * CGFloat(completed) / 4)
                    }
                }
                .frame(height: 7)
                .accessibilityHidden(true)
            }
            HStack(spacing: 7) {
                Text(title)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                PeachMark(size: 22)
            }
            .shadow(color: Theme.tealDeep.opacity(0.30), radius: 2, y: 1)
            if completed != nil {
                Text("Add a few fun details so people can get to know the real you.")
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(.white)
    }
}

struct EditorHeading: View {
    let title: LocalizedStringKey
    let icon: String

    init(_ title: LocalizedStringKey, icon: String) {
        self.title = title
        self.icon = icon
    }

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 35, height: 21)
                .jellyGel(in: Capsule(), rim: 1.8)
            Text(title)
                .font(.headline.bold())
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

extension View {
    func editorCard() -> some View {
        foregroundStyle(Theme.ink)
            .padding(.horizontal, 15)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .jellyGlass(cornerRadius: 25, rim: 3)
    }

    func editorTag() -> some View {
        font(.caption2.bold())
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(Theme.glass.opacity(0.76), in: Capsule())
            .overlay { Capsule().strokeBorder(.white.opacity(0.72), lineWidth: 1) }
    }
}

struct SelectionPill: View {
    let title: LocalizedStringKey
    let value: String
    @Binding var selection: Set<String>

    var body: some View {
        let selected = selection.contains(value)
        Button {
            if selected {
                selection.remove(value)
            } else {
                selection.insert(value)
            }
        } label: {
            HStack(spacing: 3) {
                if selected { Image(systemName: "checkmark").font(.caption2.bold()) }
                Text(title).lineLimit(1).minimumScaleFactor(0.75)
            }
            .font(.footnote.bold())
            .foregroundStyle(selected ? .white : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background {
                if selected {
                    JellyGel(shape: Capsule(), rim: 2.4)
                } else {
                    Capsule().fill(.white.opacity(0.54))
                    GlassRim(shape: Capsule(), width: 2)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(GelPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct PreferencesView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var minAge = 21.0
    @State private var maxAge = 40.0
    @State private var distance = 25.0
    @State private var interestedIn: Set<String> = []
    @State private var errorMessage: String?
    @State private var saving = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                ProfileHeader(title: "Preferences") { dismiss() }
                VStack(spacing: 8) {
                    HStack {
                        EditorHeading("Age range", icon: "birthday.cake.fill")
                        Spacer()
                        Text("\(Int(minAge)) – \(Int(maxAge))").editorTag()
                    }
                    PreferenceTrack(bounds: 18...70, lower: $minAge, upper: $maxAge)
                }
                .editorCard()
                VStack(spacing: 8) {
                    HStack {
                        EditorHeading("Distance", icon: "location.fill")
                        Spacer()
                        Text("\(Int(distance)) miles").editorTag()
                    }
                    PreferenceTrack(bounds: 1...100, upper: $distance)
                }
                .editorCard()
                VStack(alignment: .leading, spacing: 13) {
                    EditorHeading("Show me", icon: "heart.fill")
                    HStack(spacing: 7) {
                        ForEach(GenderOption.allCases) { option in
                            SelectionPill(title: LocalizedStringKey(option.label), value: option.rawValue, selection: $interestedIn)
                        }
                    }
                }
                .editorCard()
                if let errorMessage {
                    Text(errorMessage).font(.footnote.bold()).editorCard()
                }
                Button {
                    Task { await save() }
                } label: {
                    Text(saving ? "Saving…" : "Save preferences")
                        .frame(minWidth: 164)
                }
                .buttonStyle(.jellyPrimary)
            }
            .disabled(saving)
            .padding(.horizontal, 17)
            .padding(.vertical, 10)
        }
        .fontDesign(.rounded)
        .background(ScreenBackground(page: .editor))
        .environment(\.colorScheme, .light)
        .onAppear {
            if let prefs = session.me?.preferences {
                minAge = Double(min(prefs.minAge, prefs.maxAge))
                maxAge = Double(max(prefs.minAge, prefs.maxAge))
                distance = Double(prefs.maxDistanceMiles)
                interestedIn = Set(prefs.interestedIn)
            } else {
                interestedIn = Set(session.me?.interestedIn ?? [])
            }
        }
    }

    private func save() async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        let preferences = Preferences(
            minAge: Int(minAge),
            maxAge: Int(maxAge),
            maxDistanceMiles: Int(distance),
            interestedIn: interestedIn.sorted()
        )
        do {
            session.me = try await APIClient.shared.updatePreferences(preferences)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct PreferenceTrack: View {
    let bounds: ClosedRange<Double>
    var lower: Binding<Double>? = nil
    @Binding var upper: Double
    @GestureState private var movingLower: Bool? = nil

    private func fraction(_ value: Double) -> CGFloat {
        CGFloat(max(0, min(1, (value - bounds.lowerBound) / (bounds.upperBound - bounds.lowerBound))))
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { frame in
                let length = max(1, frame.size.width - 30)
                let start = length * fraction(lower?.wrappedValue ?? bounds.lowerBound)
                let end = length * fraction(upper)
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.teal.opacity(0.14))
                        .frame(width: length, height: 9)
                        .offset(x: 15)
                    JellyGel(shape: Capsule(), rim: 1.4)
                        .frame(width: max(1, end - start), height: 9)
                        .offset(x: 15 + start)
                    if let lower {
                        thumb("Minimum age", value: lower, isLower: true)
                            .offset(x: start)
                    }
                    thumb(lower == nil ? "Distance" : "Maximum age", value: $upper, isLower: false)
                        .offset(x: end)
                }
                .frame(width: frame.size.width, height: 44, alignment: .leading)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($movingLower) { drag, active, _ in
                            if active == nil, start != end || drag.translation.width != 0 {
                                active = lower != nil && (start == end
                                    ? drag.translation.width < 0
                                    : drag.startLocation.x < 15 + (start + end) / 2)
                            }
                        }
                        .onChanged { drag in
                            let x = (drag.location.x - 15) / length
                            let value = bounds.lowerBound + Double(x) * (bounds.upperBound - bounds.lowerBound)
                            if let movingLower {
                                update(value.rounded(), isLower: movingLower)
                            } else if lower == nil {
                                update(value.rounded(), isLower: false)
                            }
                        }
                )
            }
            .frame(height: 44)
            HStack {
                Text(verbatim: String(Int(bounds.lowerBound)))
                Spacer()
                Text(verbatim: String(Int(bounds.upperBound)))
            }
            .font(.caption.weight(.medium))
        }
    }

    private func thumb(_ title: LocalizedStringKey, value: Binding<Double>, isLower: Bool) -> some View {
        Circle()
            .fill(Theme.glassBright)
            .overlay { Circle().strokeBorder(Theme.peachGradient, lineWidth: 3) }
            .overlay { GlassRim(shape: Circle(), width: 2) }
            .frame(width: 30, height: 30)
            .shadow(color: Theme.tealDeep.opacity(0.24), radius: 3, y: 2)
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityValue(Text(verbatim: String(Int(value.wrappedValue))))
            .accessibilityAdjustableAction { direction in
                update(value.wrappedValue + (direction == .increment ? 1 : -1), isLower: isLower)
            }
    }

    private func update(_ value: Double, isLower: Bool) {
        let clamped = min(bounds.upperBound, max(bounds.lowerBound, value))
        if isLower, let lower {
            lower.wrappedValue = min(clamped, upper)
        } else {
            upper = max(clamped, lower?.wrappedValue ?? bounds.lowerBound)
        }
    }
}

/// Safety center: verification, reporting and women-first protection,
/// stated plainly instead of buried in settings.
struct SafetyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                safetyCard(
                    icon: "checkmark.shield.fill",
                    title: "Adults only, verified",
                    detail: "Slap Peach is 18+ only. Birthdate is checked at signup, and profiles that look underage are hidden and reviewed."
                )
                safetyCard(
                    icon: "person.badge.shield.checkmark.fill",
                    title: "Real people first",
                    detail: "Every profile starts with a voice intro. Hearing a real voice before photos makes fake profiles much harder to hide behind."
                )
                safetyCard(
                    icon: "flag.fill",
                    title: "Report and block, fast",
                    detail: "Tap the menu on any profile to block or report. Reports are reviewed, and blocked people can never see you again."
                )
                safetyCard(
                    icon: "heart.fill",
                    title: "Women set the pace",
                    detail: "Photos unlock only after your voice is heard, matches need both sides to slap, and you can pause or hide your profile any time."
                )
                safetyCard(
                    icon: "lock.fill",
                    title: "Your data stays yours",
                    detail: "Paid matching only uses fields you filled in yourself. We never infer body type, marital status, or other sensitive traits from photos."
                )
            }
            .padding(18)
            .padding(.bottom, 110)
        }
        .background(ScreenBackground(page: .profile))
        .navigationTitle("Safety")
    }

    private func safetyCard(icon: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Theme.peachGradient))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 22)
    }
}
