import SwiftUI

/// Me tab: opens the profile editor page directly (the page behind the
/// pencil button), with paid matches, preferences, prompts and the safety
/// center integrated into it instead of a separate Me page.
struct ProfileHomeView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        NavigationStack {
            if let me = session.me {
                ProfileEditor(profile: me, embedded: true)
                    .toolbar(.hidden, for: .navigationBar)
            } else {
                VStack(spacing: 16) {
                    ProgressView()
                    Button("Sign out") { Task { await session.signOut() } }
                        .buttonStyle(.jelly)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ScreenBackground(page: .profile))
            }
        }
    }
}

struct ProfileHeader: View {
    var title: LocalizedStringKey
    /// Profile completion percentage, 0-100.
    var progressPercent: Double? = nil
    var onboarding = false
    var showsClose = true
    /// Me tab: preferences entry back in the top-right corner, with the
    /// original slider icon button from the old Me page.
    var showsPreferences = false
    var close: () -> Void

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                SlapPeachWordmark(style: .editor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
                    .padding(.horizontal, 51)
                HStack {
                    if showsPreferences, let progressPercent {
                        percentPill(progressPercent)
                    }
                    if showsClose {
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
                    }
                    Spacer()
                    if showsPreferences {
                        NavigationLink {
                            PreferencesView()
                                .toolbar(.hidden, for: .tabBar)
                        } label: {
                            JellyOrb(icon: "slider.horizontal.3", fill: false, size: 40)
                                .frame(width: 48, height: 48)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Preferences")
                        .accessibilityIdentifier("profile.preferences")
                    } else if let progressPercent {
                        percentPill(progressPercent)
                    }
                }
            }
            .frame(height: Theme.pageHeaderHeight)
            if let progressPercent {
                GeometryReader { frame in
                    Capsule().fill(.white.opacity(0.22))
                        .overlay { Capsule().strokeBorder(.white.opacity(0.36), lineWidth: 1) }
                    if progressPercent > 0 {
                        JellyGel(shape: Capsule(), rim: 1)
                            .frame(width: frame.size.width * CGFloat(min(max(progressPercent, 0), 100)) / 100)
                    }
                }
                .frame(height: 7)
                .accessibilityHidden(true)
            }
            HStack(spacing: 7) {
                Text(title)
                    .font(.system(size: Theme.pageTitleSize, weight: .heavy, design: .rounded))
                    .frame(height: Theme.pageTitleHeight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                PeachMark(size: 22)
            }
            .shadow(color: Theme.tealDeep.opacity(0.30), radius: 2, y: 1)
            if progressPercent != nil {
                Text("Add a few fun details so people can get to know the real you.")
                    .font(.subheadline.weight(.medium))
                    .frame(height: Theme.pageSubtitleHeight)
                    .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(.white)
    }
    private func percentPill(_ percent: Double) -> some View {
        let value = Int(min(max(percent, 0), 100).rounded())
        return Text(verbatim: "\(value)%")
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .jellyPill()
            .accessibilityLabel("\(value) percent profile complete")
    }

}

/// Opaque, softly lit mint foam. The wallpaper shouldn't supply the color
/// inside the editor: the printed colors should stay constant while scrolling.
struct ProfileCloud: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 25, style: .continuous)
        ZStack {
            shape.fill(LinearGradient(
                colors: [Color(hex: 0xE6EEEB), Color(hex: 0xD3E9E5), Color(hex: 0xB9E5DF)],
                startPoint: .top, endPoint: .bottom))
            shape.fill(EllipticalGradient(
                colors: [Color(hex: 0xB6E2DB).opacity(0.68), .clear],
                center: UnitPoint(x: 0.78, y: 0.48), endRadiusFraction: 0.66))
            shape.strokeBorder(.white.opacity(0.68), lineWidth: 6)
                .blur(radius: 3.4)
                .clipShape(shape)
            shape.strokeBorder(LinearGradient(
                colors: [.white, .white.opacity(0.50), .white.opacity(0.84)],
                startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.55)
            shape.inset(by: 2).strokeBorder(LinearGradient(
                stops: [.init(color: .white, location: 0), .init(color: .clear, location: 0.17),
                        .init(color: .clear, location: 0.87), .init(color: .white.opacity(0.7), location: 1)],
                startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2.2)
        }
        .shadow(color: Theme.tealDeep.opacity(0.11), radius: 4, y: 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct EditorIcon: View {
    let icon: String

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
            .shadow(color: Theme.peachDeep.opacity(0.32), radius: 1, y: 1)
            .frame(width: 35, height: 20)
            .background {
                Capsule().fill(LinearGradient(
                    colors: [Color(hex: 0xF483A4), Color(hex: 0xFF9B81), Color(hex: 0xFFCA87)],
                    startPoint: .leading, endPoint: .trailing))
                Capsule().fill(LinearGradient(colors: [.white.opacity(0.55), .clear, .clear],
                                              startPoint: .top, endPoint: .bottom))
                Capsule().strokeBorder(.white.opacity(0.7), lineWidth: 0.8)
            }
            .shadow(color: Theme.peachDeep.opacity(0.15), radius: 2, y: 1)
            .accessibilityHidden(true)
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
            EditorIcon(icon: icon)
            Text(title)
                .font(.headline.bold())
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

extension View {
    func profileCard() -> some View {
        foregroundStyle(Theme.ink)
            .padding(.horizontal, 15)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { ProfileCloud() }
    }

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
            .foregroundStyle(Theme.tealDeep)
            .background(Color(hex: 0xD1F3EC), in: Capsule())
            .overlay { Capsule().strokeBorder(.white.opacity(0.72), lineWidth: 0.8) }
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
                    JellyGel(shape: Capsule(), rim: 1.45)
                } else {
                    Capsule().fill(Color(hex: 0xF1FAF7))
                    Capsule().strokeBorder(.white, lineWidth: 1)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(GelPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct PreferencesView: View {
    /// Only modal presentations (full-screen cover, no system back
    /// button) show a close button; pushed pages use system back.
    var showsCloseButton = false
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
                VStack(spacing: 8) {
                    HStack {
                        EditorHeading("Age range", icon: "birthday.cake.fill")
                        Spacer()
                        Text("\(Int(minAge)) – \(Int(maxAge))").editorTag()
                    }
                    PreferenceTrack(bounds: 18...70, lower: $minAge, upper: $maxAge)
                }
                .profileCard()
                VStack(spacing: 8) {
                    HStack {
                        EditorHeading("Distance", icon: "location.fill")
                        Spacer()
                        Text("\(Int(distance)) miles").editorTag()
                    }
                    PreferenceTrack(bounds: 1...100, upper: $distance)
                }
                .profileCard()
                VStack(alignment: .leading, spacing: 13) {
                    EditorHeading("Show me", icon: "heart.fill")
                    HStack(spacing: 7) {
                        ForEach(GenderOption.allCases) { option in
                            SelectionPill(title: LocalizedStringKey(option.label), value: option.rawValue, selection: $interestedIn)
                        }
                    }
                }
                .profileCard()
                if let errorMessage {
                    Text(errorMessage).font(.footnote.bold()).profileCard()
                }
                Button {
                    Task { await save() }
                } label: {
                    Text(saving ? "Saving…" : "Save preferences")
                        .frame(minWidth: 164)
                }
                .buttonStyle(.jellyPrimary)
                // Safety center expanded inline below preferences,
                // no second-level menu to tap through.
                VStack(alignment: .leading, spacing: 12) {
                    EditorHeading("Safety center", icon: "checkmark.shield.fill")
                    SafetyCards()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 8) {
                    Button {
                        Task { await session.signOut() }
                    } label: {
                        HStack(spacing: 10) {
                            EditorIcon(icon: "rectangle.portrait.and.arrow.right")
                            Text("Sign out").font(.headline.bold()).foregroundStyle(Theme.ink)
                            Spacer()
                        }
                        .padding(.vertical, 7)
                        .contentShape(Rectangle())
                    }
                }
                .buttonStyle(.plain)
                .profileCard()
            }
            .disabled(saving)
            .padding(.horizontal, 17)
            .padding(.top, 6)
            // Clear the floating dock so Save preferences / safety /
            // sign out can be scrolled fully above it and tapped.
            .padding(.bottom, 110)
        }
        .fontDesign(.rounded)
        .navigationTitle("Preferences")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsCloseButton {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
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
                    Capsule().fill(Color(hex: 0xABD7D3))
                        .overlay { Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 0.8) }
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
            .fill(Color(hex: 0xFFF5EA))
            .overlay { Circle().strokeBorder(Theme.peachGradient, lineWidth: 2) }
            .overlay { Circle().strokeBorder(.white, lineWidth: 0.9) }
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
            let next = min(clamped, upper)
            if Int(next) != Int(lower.wrappedValue) { Haptics.sliderTick() }
            lower.wrappedValue = next
        } else {
            let next = max(clamped, lower?.wrappedValue ?? bounds.lowerBound)
            if Int(next) != Int(upper) { Haptics.sliderTick() }
            upper = next
        }
    }
}

/// Safety center: verification, reporting and women-first protection,
/// stated plainly instead of buried in settings.
struct SafetyView: View {
    var body: some View {
        ScrollView {
            SafetyCards()
            .padding(18)
            .padding(.bottom, 110)
        }
        .background(ScreenBackground(page: .profile))
        .navigationTitle("Safety")
    }
}

/// Safety center cards, shown expanded inline in Preferences.
struct SafetyCards: View {
    var body: some View {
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
    }

    private func safetyCard(icon: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .jellyGel(in: Circle(), rim: 2.2)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(Theme.ink.opacity(0.78))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Theme.ink)
        .background { ProfileCloud() }
    }
}
