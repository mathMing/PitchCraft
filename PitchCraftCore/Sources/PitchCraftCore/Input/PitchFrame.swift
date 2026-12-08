import Foundation

/// Identifies which physical or simulated instrument drives the current puzzle input.
public enum InputSourceKind: String, Sendable, Codable, CaseIterable {
    case microphone
    case touchRibbon
    case bleOcarina
    case demoReplay

    public var displayName: String {
        switch self {
        case .microphone: return "Voice / Whistle"
        case .touchRibbon: return "Touch Ribbon"
        case .bleOcarina: return "ESP32 Ocarina"
        case .demoReplay: return "Acoustic Demo"
        }
    }

    public var symbolName: String {
        switch self {
        case .microphone: return "mic.fill"
        case .touchRibbon: return "pianokeys"
        case .bleOcarina: return "wave.3.right.circle.fill"
        case .demoReplay: return "waveform.path.ecg"
        }
    }
}

/// Real-time normalized pitch telemetry emitted at ~40–60 Hz by every input source.
public struct PitchFrame: Sendable, Equatable {
    public let timestamp: TimeInterval
    public let frequencyHz: Double
    public let midiNote: Double
    public let nearestPitch: MusicalPitch?
    public let centsDeviation: Double
    public let confidence: Double
    public let amplitude: Double
    public let isVoiced: Bool
    public let source: InputSourceKind

    public init(
        timestamp: TimeInterval,
        frequencyHz: Double,
        midiNote: Double,
        nearestPitch: MusicalPitch?,
        centsDeviation: Double,
        confidence: Double,
        amplitude: Double,
        isVoiced: Bool,
        source: InputSourceKind
    ) {
        self.timestamp = timestamp
        self.frequencyHz = frequencyHz
        self.midiNote = midiNote
        self.nearestPitch = nearestPitch
        self.centsDeviation = centsDeviation
        self.confidence = confidence
        self.amplitude = amplitude
        self.isVoiced = isVoiced
        self.source = source
    }

    /// Creates a voiced `PitchFrame` directly from a target continuous MIDI note.
    public static func fromContinuousMIDI(
        _ midi: Double,
        amplitude: Double = 0.72,
        confidence: Double = 0.96,
        timestamp: TimeInterval = 0,
        source: InputSourceKind
    ) -> PitchFrame {
        let hz = MusicalPitch.frequency(forMIDINote: midi)
        let nearest = MusicalPitch.from(frequencyHz: hz)
        return PitchFrame(
            timestamp: timestamp,
            frequencyHz: hz,
            midiNote: midi,
            nearestPitch: nearest,
            centsDeviation: nearest?.centsDeviation ?? 0,
            confidence: confidence,
            amplitude: max(0, min(1, amplitude)),
            isVoiced: true,
            source: source
        )
    }

    public static func unvoiced(
        timestamp: TimeInterval = 0,
        amplitude: Double = 0,
        source: InputSourceKind
    ) -> PitchFrame {
        PitchFrame(
            timestamp: timestamp,
            frequencyHz: 0,
            midiNote: 0,
            nearestPitch: nil,
            centsDeviation: 0,
            confidence: 0,
            amplitude: amplitude,
            isVoiced: false,
            source: source
        )
    }
}
