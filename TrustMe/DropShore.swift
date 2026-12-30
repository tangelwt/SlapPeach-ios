import SwiftUI

/// Only the illustration needs a display clock. Recording and playback stay in PeachDropView.
struct DropShore: View {
    let bottleID: String?
    let sentAt: Date?
    let sounding: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @State private var visible = true
    @State private var start = Date()
    @State private var tappedAt = Date.distantPast
    @State private var receivedAt = Date.distantPast
    @State private var returnUntil = Date.distantPast

    var body: some View {
        let paused = reduceMotion || !visible || phase != .active
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: paused)) { time in
            Canvas { context, size in
                context.scaleBy(x: size.width / 360, y: size.height / 210)
                let now = time.date
                ShoreFrame(
                    context: context,
                    t: reduceMotion ? 0 : now.timeIntervalSince(start),
                    tap: reduceMotion ? 2 : max(0, now.timeIntervalSince(tappedAt)),
                    arrival: reduceMotion ? 2 : max(0, now.timeIntervalSince(receivedAt)),
                    departure: sentAt.map { reduceMotion ? ShoreFrame.trip : max(0, now.timeIntervalSince($0)) },
                    returning: reduceMotion ? 0 : max(0, 2 * returnUntil.timeIntervalSince(now)),
                    sounding: sounding
                ).draw()
            }
        }
        .aspectRatio(360.0 / 210, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
            .strokeBorder(.white.opacity(0.72), lineWidth: 1.3))
        .contentShape(Rectangle())
        .onTapGesture {
            if !paused, Date().timeIntervalSince(tappedAt) > 0.85 { tappedAt = Date() }
        }
        .onChange(of: bottleID) { oldID, newID in
            if oldID != nil, newID != nil, !paused { receivedAt = Date() }
        }
        .onChange(of: sentAt) { previous, next in
            // Reverse from the current position, even if the user immediately resumes browsing.
            if let previous, next == nil, !paused {
                let elapsed = min(ShoreFrame.trip, Date().timeIntervalSince(previous))
                returnUntil = Date().addingTimeInterval(elapsed / 2)
            }
        }
        .onScrollVisibilityChange(threshold: 0.05) { visible = $0 }
        .accessibilityHidden(true)
    }
}

private struct ShoreFrame {
    static let trip = 2.4
    let context: GraphicsContext
    let t, tap, arrival: Double
    let departure: Double?
    let returning: Double
    let sounding: Bool

    // All artwork uses a 360 × 210 coordinate space. Angles are in degrees.
    private func sprite(_ name: String, _ x: Double, _ y: Double, _ width: Double, _ height: Double,
                        _ angle: Double = 0, _ opacity: Double = 1) {
        var layer = context
        layer.opacity = opacity
        layer.translateBy(x: x, y: y)
        layer.rotate(by: .degrees(angle))
        layer.draw(Image(name), in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
    }

    func draw() {
        sprite("DropCoast", 180, 105, 360, 210)
        sprite("DropPalm", 337, 60, 54, 44, 8 + 4 * sin(t * 1.5))
        sprite("DropPalm", 313, 46, 88, 72, 3 * sin(t * 1.5 + 0.6))
        gull(91 + 17 * sin(t * 0.6), 31 + 4 * cos(t), 1, t * 4)
        gull(73 + 17 * sin(t * 0.6), 24 + 3 * cos(t + 0.7), 0.64, t * 4 + 2)
        sprite("DropWave", 180 + 27 * sin(t), 131 + 3 * cos(1.8 * t), 420, 39, 0, 0.62)
        sparkle(63, 109, 11, 0)
        sparkle(43, 126, 8, 1.4)
        sparkle(268, 126, 15, 2)
        bottle()
        sprite("DropWave", 180 - 29 * sin(t * 1.4), 176 + 3 * sin(2.1 * t), 420, 47)
        peach()
        sparkle(113, 188, 13, 3)
        sparkle(291, 156, 21, 0.3)
        sparkle(248, 177, 9, 1.8)
    }

    private func bottle() {
        // A send settles offshore. A change of bottle rides over one swell and back.
        let away = min(1, (departure ?? returning) / Self.trip)
        let voyage = away * away * (3 - 2 * away)
        let exchange = departure == nil && returning == 0 ? min(1, arrival / 1.5) : 1
        let arriving = sin(.pi * exchange)
        let distance = voyage + 0.78 * arriving * arriving
        let scale = 1 - 0.56 * distance
        let surge = sin(away * .pi)
        let drift = 42 * sin(2 * .pi * exchange) * arriving
        let x = 190 + 12 * sin(0.86 * t) + 47 * voyage + drift + 16 * surge
        let y = 161 + 4 * sin(2.4 * t) - 49 * distance
        let rock = sin(tap * 12) * max(0, 1 - tap / 1.1)
        let tilt = 16 + 6 * sin(t * 2.4 + 1) + 12 * rock + 14 * surge - 18 * arriving
        let lift = 6 * surge + 7 * abs(rock)
        let cx = x + 35 * scale * sin(tilt * .pi / 180)
        let cy = y - (56 + lift) * scale
        let swell = 1 + 0.07 * sin(t * 2.4)
        sprite("DropRipple", x, y, 207 * scale * swell, 40 * scale)
        if sounding {
            for i in 0..<3 {
                let pulse = (t * 0.95 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                let radius = 141 + 113 * pulse
                ring(x, y, radius, radius * 0.19, sin(.pi * pulse) * 0.85)
            }
        }
        sprite("PeachDropBottle", cx, cy, 151 * scale, 151 * scale, tilt)
        sparkle(cx - 36 * scale, cy - 25 * scale, 25 * scale, 2.1)
        sprite("DropFoam", x + 4 * sin(t * 2), y + 4 * scale, 148 * scale, 24 * scale, 0, 0.87)
        if let departure { splash(190, 161, departure, 1.8) }
    }

    private func peach() {
        let x = 62 + 8 * sin(t * 1.3 + 0.7)
        let y = 167 + 3 * sin(t * 2.8)
        let jump = min(1, tap / 0.7)
        let height = 4 * jump * (1 - jump)
        let landing = max(0, 1 - abs(tap - 0.77) / 0.09)
        let angle = 6 * sin(t * 2.8 + 1) + 23 * sin(2 * .pi * jump)
        sprite("DropRipple", x, y + 6, 89, 21)
        sprite("DropBuoy", x, y + 3 * landing, 65, 24, 3 * sin(t * 2.8))
        sprite(height > 0.2 ? "DropCheer" : "DropPeach", x + 6 * height, y - 21 - 42 * height + 5 * landing,
               50 + 6 * landing, 50 - 6 * landing, angle)
        splash(x, y, tap - 0.66, 1)
    }

    private func splash(_ x: Double, _ y: Double, _ elapsed: Double, _ size: Double) {
        guard elapsed >= 0, elapsed < 0.62 else { return }
        let u = elapsed / 0.62
        let diameter = (56 + 74 * u) * size
        ring(x, y + 5, diameter, diameter * 0.18, 1 - u)
        for i in 0..<6 {
            let n = Double(i / 2)
            let side = i.isMultiple(of: 2) ? 1.0 : -1.0
            let dx = (17 + (21 + n * 8) * u) * size
            let dy = (24 + n * 10) * 4 * u * (1 - u)
            let r = (7 - n) * (1 - u)
            sprite("DropGlint", x + side * dx, y - dy, 2 * r, 3 * r, 26 * side)
        }
    }

    private func ring(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ opacity: Double) {
        let rect = CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height)
        context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)), lineWidth: 1.6)
    }

    private func sparkle(_ x: Double, _ y: Double, _ size: Double, _ phase: Double) {
        let pulse = 0.5 + 0.5 * sin(t * 3 + phase)
        let length = size * (0.35 + 0.65 * pulse)
        sprite("DropGlint", x, y, length, length, 12 * pulse, pulse)
    }

    private func gull(_ x: Double, _ y: Double, _ scale: Double, _ phase: Double) {
        let wing = 2 + 3 * sin(phase)
        var bird = Path()
        bird.move(to: CGPoint(x: x - 8 * scale, y: y - wing * scale))
        bird.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - 3 * scale, y: y - 4 * scale))
        bird.addQuadCurve(to: CGPoint(x: x + 8 * scale, y: y - wing * scale),
                          control: CGPoint(x: x + 3 * scale, y: y - 4 * scale))
        context.stroke(bird, with: .color(.white), style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round))
    }
}
