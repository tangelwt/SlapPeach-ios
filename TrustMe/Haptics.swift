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

    /// Match success uses the peach jelly pattern: a firm slap, then
    /// two softer bounces, then a lighter settle. Pass stays a short tap.
    static func matchSucceeded() {
        log.info("haptic matchSucceeded")
        print("haptic matchSucceeded")
        if playPeachJellyMatch() { return }
        peachSlap()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
            let settle = UIImpactFeedbackGenerator(style: .soft)
            settle.prepare()
            settle.impactOccurred(intensity: 0.45)
        }
    }

    private static func playPeachJellyMatch() -> Bool {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }
        do {
            if engine == nil {
                let created = try CHHapticEngine()
                created.stoppedHandler = { _ in engine = nil }
                created.resetHandler = { try? engine?.start() }
                engine = created
            }
            try engine?.start()
            let slap = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.72),
                ],
                relativeTime: 0
            )
            let bounce = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.55),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.28),
                ],
                relativeTime: 0.09
            )
            let settle = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.32),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.18),
                ],
                relativeTime: 0.20
            )
            let jelly = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.42),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.16),
                ],
                relativeTime: 0.22,
                duration: 0.18
            )
            let pattern = try CHHapticPattern(events: [slap, bounce, settle, jelly], parameters: [])
            let player = try engine?.makePlayer(with: pattern)
            try player?.start(atTime: 0)
            return true
        } catch {
            log.error("match haptic fallback: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
