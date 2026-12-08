import Foundation

/// Stores the player's calibrated comfortable pitch range so every chapter
/// transposes effortlessly to any voice (bass, baritone, alto, soprano) or instrument.
public struct VocalProfile: Sendable, Codable, Equatable {
    public var lowestMIDI: Int
    public var highestMIDI: Int
    public var comfortableCenterMIDI: Int
    public var calibratedAt: Date?

    public static let defaultProfile = VocalProfile(
        lowestMIDI: 57, // A3
        highestMIDI: 72, // C5
        comfortableCenterMIDI: 64, // E4
        calibratedAt: nil
    )

    public init(
        lowestMIDI: Int,
        highestMIDI: Int,
        comfortableCenterMIDI: Int,
        calibratedAt: Date? = nil
    ) {
        let clampedLow = max(36, min(84, lowestMIDI))
        let clampedHigh = max(clampedLow + 12, min(96, highestMIDI))
        self.lowestMIDI = clampedLow
        self.highestMIDI = clampedHigh
        self.comfortableCenterMIDI = max(clampedLow, min(clampedHigh, comfortableCenterMIDI))
        self.calibratedAt = calibratedAt
    }

    public var spanSemitones: Int {
        highestMIDI - lowestMIDI
    }

    public var lowestPitch: MusicalPitch {
        MusicalPitch(midiNote: lowestMIDI)
    }

    public var highestPitch: MusicalPitch {
        MusicalPitch(midiNote: highestMIDI)
    }

    /// Computes an integer semitone transposition so a chapter's nominal tonic (e.g. C4 = 60)
    /// aligns comfortably with the lower-middle third of the player's vocal range.
    public func tonicMIDI(forNominalTonic nominalMIDI: Int = 60) -> Int {
        guard calibratedAt != nil else { return nominalMIDI }
        // Place chapter tonic ~3 semitones above the calibrated floor so ascending 7-9 semitones fits easily.
        let idealTonic = min(comfortableCenterMIDI - 2, lowestMIDI + 3)
        let clamped = max(45, min(72, idealTonic))
        return clamped
    }
}
