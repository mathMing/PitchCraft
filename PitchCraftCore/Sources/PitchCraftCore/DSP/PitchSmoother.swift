import Foundation

/// Stabilizes raw pitch frames via median outlier rejection, logarithmic EMA,
/// and voicing hysteresis so vocal vibrato stays organic while transient cracks disappear.
public struct PitchSmoother: Sendable {
    public struct Configuration: Sendable, Equatable {
        public var medianWindowSize: Int
        public var emaAlpha: Double
        public var minConfidence: Double
        public var onsetFramesRequired: Int
        public var hangoverFramesAllowed: Int

        public init(
            medianWindowSize: Int = 5,
            emaAlpha: Double = 0.35,
            minConfidence: Double = 0.55,
            onsetFramesRequired: Int = 2,
            hangoverFramesAllowed: Int = 2
        ) {
            self.medianWindowSize = max(1, medianWindowSize)
            self.emaAlpha = max(0.05, min(1.0, emaAlpha))
            self.minConfidence = minConfidence
            self.onsetFramesRequired = max(1, onsetFramesRequired)
            self.hangoverFramesAllowed = max(0, hangoverFramesAllowed)
        }
    }

    public let configuration: Configuration
    private var midiWindow: [Double] = []
    private var smoothedMIDI: Double?
    private var lastGoodPitch: PitchDetectionResult?
    private var consecutiveVoicedCount: Int = 0
    private var hangoverRemaining: Int = 0

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
    }

    public mutating func reset() {
        midiWindow.removeAll(keepingCapacity: true)
        smoothedMIDI = nil
        lastGoodPitch = nil
        consecutiveVoicedCount = 0
        hangoverRemaining = 0
    }

    /// Processes a new detection frame and returns a stabilized `PitchFrame`.
    public mutating func process(
        _ detection: PitchDetectionResult,
        timestamp: TimeInterval,
        source: InputSourceKind
    ) -> PitchFrame {
        let validInput = detection.isVoiced
            && detection.confidence >= configuration.minConfidence
            && detection.frequencyHz > 0

        if validInput {
            consecutiveVoicedCount += 1
            hangoverRemaining = configuration.hangoverFramesAllowed

            let rawMIDI = MusicalPitch.midiNote(forFrequency: detection.frequencyHz)
            midiWindow.append(rawMIDI)
            if midiWindow.count > configuration.medianWindowSize {
                midiWindow.removeFirst(midiWindow.count - configuration.medianWindowSize)
            }

            let medianMIDI = Self.median(of: midiWindow)

            // Reset EMA when jumping cleanly more than 2.5 semitones intentionally
            if let current = smoothedMIDI, abs(medianMIDI - current) <= 2.5 {
                smoothedMIDI = current + configuration.emaAlpha * (medianMIDI - current)
            } else {
                smoothedMIDI = medianMIDI
            }

            lastGoodPitch = detection

            guard consecutiveVoicedCount >= configuration.onsetFramesRequired,
                  let activeMIDI = smoothedMIDI else {
                return PitchFrame.unvoiced(
                    timestamp: timestamp,
                    amplitude: normalizedAmplitude(detection.rmsAmplitude),
                    source: source
                )
            }

            let smoothedHz = MusicalPitch.frequency(forMIDINote: activeMIDI)
            let nearest = MusicalPitch.from(frequencyHz: smoothedHz)
            return PitchFrame(
                timestamp: timestamp,
                frequencyHz: smoothedHz,
                midiNote: activeMIDI,
                nearestPitch: nearest,
                centsDeviation: nearest?.centsDeviation ?? 0,
                confidence: detection.confidence,
                amplitude: normalizedAmplitude(detection.rmsAmplitude),
                isVoiced: true,
                source: source
            )
        } else {
            consecutiveVoicedCount = 0
            if hangoverRemaining > 0, let activeMIDI = smoothedMIDI, let last = lastGoodPitch {
                hangoverRemaining -= 1
                let smoothedHz = MusicalPitch.frequency(forMIDINote: activeMIDI)
                let nearest = MusicalPitch.from(frequencyHz: smoothedHz)
                return PitchFrame(
                    timestamp: timestamp,
                    frequencyHz: smoothedHz,
                    midiNote: activeMIDI,
                    nearestPitch: nearest,
                    centsDeviation: nearest?.centsDeviation ?? 0,
                    confidence: last.confidence * 0.75,
                    amplitude: normalizedAmplitude(detection.rmsAmplitude),
                    isVoiced: true,
                    source: source
                )
            }

            smoothedMIDI = nil
            lastGoodPitch = nil
            midiWindow.removeAll(keepingCapacity: true)
            return PitchFrame.unvoiced(
                timestamp: timestamp,
                amplitude: normalizedAmplitude(detection.rmsAmplitude),
                source: source
            )
        }
    }

    private func normalizedAmplitude(_ rms: Double) -> Double {
        // Maps typical vocal mic RMS (0.008 ... 0.25) onto 0 ... 1 perceptually
        guard rms > 0 else { return 0 }
        let db = 20.0 * log10(max(rms, 1e-5))
        return max(0.0, min(1.0, (db + 45.0) / 38.0))
    }

    private static func median(of values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        if sorted.count.isMultiple(of: 2) {
            return 0.5 * (sorted[mid - 1] + sorted[mid])
        }
        return sorted[mid]
    }
}
