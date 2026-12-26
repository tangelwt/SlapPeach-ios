import CoreHaptics
import UIKit
import os

enum Haptics {
    private static let log = Logger(subsystem: "app.trustme.TrustMe", category: "haptics")
    private static var engine: CHHapticEngine?
    private static let selectionGenerator = UISelectionFeedbackGenerator()

    /// Apple system-style tick when a numeric slider crosses one step.
    static func sliderTick() {
        selectionGenerator.prepare()
        selectionGenerator.selectionChanged()
    }

    /// Short single tap when the user swipes or passes someone away.
    static func swipeAway() {
        log.info("haptic swipeAway")
        print("haptic swipeAway")
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.8)
    }

    /// Peach slap: a firm tap with a soft jelly bounce after it.
    static func peachSlap() {
        log.info("haptic peachSlap")
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred(intensity: 1.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            let bounce = UIImpactFeedbackGenerator(style: .soft)
            bounce.prepare()
            bounce.impactOccurred(intensity: 0.55)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            let settle = UIImpactFeedbackGenerator(style: .soft)
            settle.prepare()
            settle.impactOccurred(intensity: 0.3)
        }
    }

    /// Longer pulse when a match succeeds.
    static func matchSucceeded() {
        log.info("haptic matchSucceeded")
        print("haptic matchSucceeded")
        if playLongMatch() { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    private static func playLongMatch() -> Bool {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }
        do {
            if engine == nil {
                let created = try CHHapticEngine()
                created.stoppedHandler = { _ in engine = nil }
                created.resetHandler = { try? engine?.start() }
                engine = created
            }
            try engine?.start()
            let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.95)
            let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.28)
            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [intensity, sharpness],
                relativeTime: 0,
                duration: 0.48
            )
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine?.makePlayer(with: pattern)
            try player?.start(atTime: 0)
            return true
        } catch {
            log.error("match haptic fallback: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
