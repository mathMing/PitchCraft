import Foundation

/// Twelve-tone equal temperament pitch class.
public enum PitchClass: Int, Sendable, Codable, CaseIterable, Hashable {
    case c = 0
    case cSharp = 1
    case d = 2
    case dSharp = 3
    case e = 4
    case f = 5
    case fSharp = 6
    case g = 7
    case gSharp = 8
    case a = 9
    case aSharp = 10
    case b = 11

    /// Standard Anglo-Saxon note spelling using sharps.
    public var name: String {
        switch self {
        case .c: return "C"
        case .cSharp: return "C#"
        case .d: return "D"
        case .dSharp: return "D#"
        case .e: return "E"
        case .f: return "F"
        case .fSharp: return "F#"
        case .g: return "G"
        case .gSharp: return "G#"
        case .a: return "A"
        case .aSharp: return "A#"
        case .b: return "B"
        }
    }

    /// Moveable/fixed solfege label helpful for ear training and vocal feedback.
    public var solfege: String {
        switch self {
        case .c: return "Do"
        case .cSharp: return "Di"
        case .d: return "Re"
        case .dSharp: return "Ri"
        case .e: return "Mi"
        case .f: return "Fa"
        case .fSharp: return "Fi"
        case .g: return "Sol"
        case .gSharp: return "Si"
        case .a: return "La"
        case .aSharp: return "Li"
        case .b: return "Ti"
        }
    }
}

/// Curated scales used across acoustic chapters and sandbox harmonization.
public enum MusicalScale: String, Sendable, Codable, CaseIterable {
    case majorPentatonic
    case minorPentatonic
    case lydian
    case dorian
    case major

    public var displayName: String {
        switch self {
        case .majorPentatonic: return "Major Pentatonic"
        case .minorPentatonic: return "Minor Pentatonic"
        case .lydian: return "Lydian"
        case .dorian: return "Dorian"
        case .major: return "Ionian Major"
        }
    }

    public var semitoneOffsets: [Int] {
        switch self {
        case .majorPentatonic: return [0, 2, 4, 7, 9]
        case .minorPentatonic: return [0, 3, 5, 7, 10]
        case .lydian: return [0, 2, 4, 6, 7, 9, 11]
        case .dorian: return [0, 2, 3, 5, 7, 9, 10]
        case .major: return [0, 2, 4, 5, 7, 9, 11]
        }
    }

    /// Generates quantized MIDI note values inside the inclusive range.
    public func midiNotes(rootPitchClass: PitchClass, range: ClosedRange<Int>) -> [Int] {
        let offsets = Set(semitoneOffsets)
        return range.filter { midi in
            let normalized = ((midi - rootPitchClass.rawValue) % 12 + 12) % 12
            return offsets.contains(normalized)
        }
    }
}

/// Represents a quantized musical pitch with its exact measured frequency and cents offset.
public struct MusicalPitch: Sendable, Codable, Hashable, Comparable {
    public let midiNote: Int
    public let frequencyHz: Double
    public let centsDeviation: Double

    public init(midiNote: Int, frequencyHz: Double? = nil, centsDeviation: Double = 0) {
        self.midiNote = midiNote
        self.frequencyHz = frequencyHz ?? Self.frequency(forMIDINote: Double(midiNote))
        self.centsDeviation = centsDeviation
    }

    public var pitchClass: PitchClass {
        let normalized = ((midiNote % 12) + 12) % 12
        return PitchClass(rawValue: normalized) ?? .c
    }

    public var octave: Int {
        // Scientific pitch notation: MIDI 60 is C4 -> (60 / 12) - 1 = 4
        Int(floor(Double(midiNote) / 12.0)) - 1
    }

    public var noteName: String {
        "\(pitchClass.name)\(octave)"
    }

    /// Exact equal-temperament frequency of the quantized MIDI note (A4 = 440 Hz).
    public var quantizedFrequencyHz: Double {
        Self.frequency(forMIDINote: Double(midiNote))
    }

    public static func < (lhs: MusicalPitch, rhs: MusicalPitch) -> Bool {
        if lhs.midiNote != rhs.midiNote {
            return lhs.midiNote < rhs.midiNote
        }
        return lhs.centsDeviation < rhs.centsDeviation
    }

    /// Converts continuous MIDI note number (69 = A4) to Hz.
    public static func frequency(forMIDINote midi: Double, referenceA4: Double = 440.0) -> Double {
        referenceA4 * pow(2.0, (midi - 69.0) / 12.0)
    }

    /// Converts a positive frequency in Hz to continuous MIDI note number.
    public static func midiNote(forFrequency hz: Double, referenceA4: Double = 440.0) -> Double {
        guard hz > 0 else { return 0 }
        return 69.0 + 12.0 * log2(hz / referenceA4)
    }

    /// Quantizes a measured frequency in Hz to the nearest 12-TET pitch.
    public static func from(frequencyHz hz: Double, referenceA4: Double = 440.0) -> MusicalPitch? {
        guard hz.isFinite, hz >= 20.0, hz <= 20_000.0 else { return nil }
        let continuousMIDI = midiNote(forFrequency: hz, referenceA4: referenceA4)
        let nearestMIDI = Int(continuousMIDI.rounded())
        let cents = (continuousMIDI - Double(nearestMIDI)) * 100.0
        return MusicalPitch(midiNote: nearestMIDI, frequencyHz: hz, centsDeviation: cents)
    }

    /// Signed distance in cents from a measured frequency to a target integer MIDI note.
    public static func centsDifference(
        from measuredHz: Double,
        to targetMIDINote: Int,
        referenceA4: Double = 440.0
    ) -> Double {
        guard measuredHz > 0 else { return 0 }
        let continuous = midiNote(forFrequency: measuredHz, referenceA4: referenceA4)
        return (continuous - Double(targetMIDINote)) * 100.0
    }

    /// Human-readable interval name for harmony hints and UI telemetry.
    public static func intervalName(semitones: Int) -> String {
        let absSemi = abs(semitones) % 12
        switch absSemi {
        case 0: return semitones == 0 ? "Unison" : "Octave"
        case 1: return "Minor 2nd"
        case 2: return "Major 2nd"
        case 3: return "Minor 3rd"
        case 4: return "Major 3rd"
        case 5: return "Perfect 4th"
        case 6: return "Tritone"
        case 7: return "Perfect 5th"
        case 8: return "Minor 6th"
        case 9: return "Major 6th"
        case 10: return "Minor 7th"
        case 11: return "Major 7th"
        default: return "Interval"
        }
    }
}
