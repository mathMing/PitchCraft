import CoreHaptics
import Foundation
import UIKit

/// Tactile feedback engine pairing CoreHaptics resonance pulses with pitch alignment.
@MainActor
public final class HapticResonanceEngine {
    private var engine: CHHapticEngine?
    private let supportsHaptics: Bool
    private var lastTickDate = Date.distantPast

    public init() {
        self.supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        if supportsHaptics {
            prepareEngine()
        }
    }

    private func prepareEngine() {
        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = true
            try engine.start()
            self.engine = engine
        } catch {
            self.engine = nil
        }
    }

    public func playResonanceTick(progress: Double) {
        let now = Date()
        guard now.timeIntervalSince(lastTickDate) >= 0.14 else { return }
        lastTickDate = now

        guard supportsHaptics, let engine else { return }
        let intensity = Float(max(0.25, min(0.85, 0.25 + progress * 0.6)))
        let sharpness = Float(max(0.2, min(0.75, 0.2 + progress * 0.55)))
        playSinglePulse(engine: engine, intensity: intensity, sharpness: sharpness, duration: 0.04)
    }

    public func playNodeLockPulse() {
        guard supportsHaptics, let engine else {
            let gen = UIImpactFeedbackGenerator(style: .medium)
            gen.impactOccurred()
            return
        }
        playSinglePulse(engine: engine, intensity: 0.92, sharpness: 0.65, duration: 0.09)
    }

    public func playChapterCompletePulse() {
        guard supportsHaptics else {
            let gen = UINotificationFeedbackGenerator()
            gen.notificationOccurred(.success)
            return
        }
        guard let engine else { return }
        playSinglePulse(engine: engine, intensity: 1.0, sharpness: 0.85, duration: 0.16)
    }

    private func playSinglePulse(engine: CHHapticEngine, intensity: Float, sharpness: Float, duration: TimeInterval) {
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: 0,
            duration: duration
        )
        do {
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try engine.start()
            try player.start(atTime: 0)
        } catch {
            // Silently ignore if app is backgrounded or haptics engine reset
        }
    }
}
