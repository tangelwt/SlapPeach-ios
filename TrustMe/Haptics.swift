import CoreHaptics
import UIKit
import os

enum Haptics {
    private static let log = Logger(subsystem: "app.trustme.TrustMe", category: "haptics")
    private static var engine: CHHapticEngine?

    /// Short single tap when the user swipes or passes someone away.
    static func swipeAway() {
        log.info("haptic swipeAway")
        print("haptic swipeAway")
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.8)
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
