import Foundation

/// Accumulates voiced pitch samples during guided warm-up and derives a clean `VocalProfile`.
public struct VocalRangeCalibrator: Sendable {
    public enum Phase: String, Sendable, CaseIterable {
        case lowAnchor
        case highAnchor
        case comfortableCenter
        case complete
    }

    private var collectedMIDIs: [Double] = []
    public private(set) var currentPhase: Phase = .lowAnchor

    public init() {}

    public var sampleCount: Int {
        collectedMIDIs.count
    }

    public mutating func reset() {
        collectedMIDIs.removeAll(keepingCapacity: true)
        currentPhase = .lowAnchor
    }

    public mutating func advancePhase() {
        switch currentPhase {
        case .lowAnchor: currentPhase = .highAnchor
        case .highAnchor: currentPhase = .comfortableCenter
        case .comfortableCenter: currentPhase = .complete
        case .complete: break
        }
    }

    public mutating func ingest(_ frame: PitchFrame) {
        guard frame.isVoiced,
              frame.confidence >= 0.62,
              frame.midiNote >= 36,
              frame.midiNote <= 96 else {
            return
        }
        collectedMIDIs.append(frame.midiNote)
    }

    /// Synthesizes a calibrated profile using 10th/90th percentile outlier rejection.
    public func buildProfile(now: Date = Date()) -> VocalProfile {
        guard collectedMIDIs.count >= 3 else {
            var fallback = VocalProfile.defaultProfile
            fallback.calibratedAt = now
            return fallback
        }

        let sorted = collectedMIDIs.sorted()
        let lowIndex = max(0, Int(Double(sorted.count - 1) * 0.10))
        let highIndex = min(sorted.count - 1, Int(Double(sorted.count - 1) * 0.90))
        let midIndex = sorted.count / 2

        let lowMIDI = Int(sorted[lowIndex].rounded())
        var highMIDI = Int(sorted[highIndex].rounded())
        if highMIDI - lowMIDI < 12 {
            highMIDI = min(96, lowMIDI + 12)
        }
        let centerMIDI = Int(sorted[midIndex].rounded())

        return VocalProfile(
            lowestMIDI: lowMIDI,
            highestMIDI: highMIDI,
            comfortableCenterMIDI: centerMIDI,
            calibratedAt: now
        )
    }
}
