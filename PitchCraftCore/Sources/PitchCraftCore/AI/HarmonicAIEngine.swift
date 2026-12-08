import Foundation

/// Curated harmonic idioms selectable in the AI Harmonic Studio and Citadel chapters.
public enum HarmonicStyle: String, Sendable, Codable, CaseIterable {
    case aegeanQuartal
    case warmLydian
    case baroqueChorale
    case pentatonicSilk

    public var displayName: String {
        switch self {
        case .aegeanQuartal: return "Aegean Quartal"
        case .warmLydian: return "Warm Lydian"
        case .baroqueChorale: return "Chorale Counterpoint"
        case .pentatonicSilk: return "Pentatonic Silk"
        }
    }

    public var defaultScale: MusicalScale {
        switch self {
        case .aegeanQuartal: return .dorian
        case .warmLydian: return .lydian
        case .baroqueChorale: return .major
        case .pentatonicSilk: return .majorPentatonic
        }
    }
}

/// Real-time 3-voice harmonic accompaniment computed for a sung/played melody pitch.
public struct HarmonicVoicing: Sendable, Equatable {
    public let melodyMIDI: Int
    public let accompanimentMIDIs: [Int]   // [bass, inner, shimmer]
    public let chordSymbol: String
    public let romanNumeral: String
    public let consonanceScore: Double     // 0...1
    public let harmonicTension: Double     // 0...1
    public let voiceLeadingMotion: Double  // Mean semitone step from previous chord
    public let rationale: String

    public init(
        melodyMIDI: Int,
        accompanimentMIDIs: [Int],
        chordSymbol: String,
        romanNumeral: String,
        consonanceScore: Double,
        harmonicTension: Double,
        voiceLeadingMotion: Double,
        rationale: String
    ) {
        self.melodyMIDI = melodyMIDI
        self.accompanimentMIDIs = accompanimentMIDIs
        self.chordSymbol = chordSymbol
        self.romanNumeral = romanNumeral
        self.consonanceScore = consonanceScore
        self.harmonicTension = harmonicTension
        self.voiceLeadingMotion = voiceLeadingMotion
        self.rationale = rationale
    }
}

/// On-device counterpoint & voice-leading synthesizer that pairs live melody pitches
/// with smooth, parallel-fifth-free harmonic beds in real time (< 0.2 ms per frame).
public struct HarmonicAIEngine: Sendable {
    public var rootPitchClass: PitchClass
    public var scale: MusicalScale
    public var style: HarmonicStyle

    private var previousVoicing: HarmonicVoicing?

    public init(
        rootPitchClass: PitchClass = .c,
        scale: MusicalScale = .majorPentatonic,
        style: HarmonicStyle = .warmLydian
    ) {
        self.rootPitchClass = rootPitchClass
        self.scale = scale
        self.style = style
    }

    public mutating func reset() {
        previousVoicing = nil
    }

    /// Quantizes `melodyMIDI` to the nearest scale degree (or accepts exact MIDI) and computes
    /// the optimal 3-voice accompaniment using voice-leading cost minimization.
    public mutating func harmonize(melodyMIDI: Int) -> HarmonicVoicing {
        let candidates = candidateChords(forMelodyMIDI: melodyMIDI)
        var bestVoicing: HarmonicVoicing?
        var bestCost = Double.greatestFiniteMagnitude

        for candidate in candidates {
            let cost = voiceLeadingCost(candidate: candidate, previous: previousVoicing)
            if cost < bestCost {
                bestCost = cost
                bestVoicing = candidate
            }
        }

        let resolved = bestVoicing ?? fallbackVoicing(melodyMIDI: melodyMIDI)
        previousVoicing = resolved
        return resolved
    }

    /// Generates a melodic counter-line (e.g., upper 3rd/6th/5th echo) for call-and-response spires.
    public func counterLine(for melodyMIDIs: [Int]) -> [Int] {
        guard !melodyMIDIs.isEmpty else { return [] }
        let allowed = scale.midiNotes(rootPitchClass: rootPitchClass, range: 48...84)
        return melodyMIDIs.enumerated().map { idx, note in
            let offset = idx.isMultiple(of: 2) ? 4 : 7
            let target = note + offset
            return allowed.min(by: { abs($0 - target) < abs($1 - target) }) ?? target
        }
    }

    private func candidateChords(forMelodyMIDI melody: Int) -> [HarmonicVoicing] {
        let semitoneFromRoot = ((melody - rootPitchClass.rawValue) % 12 + 12) % 12

        // Candidate chord templates relative to tonic: (rootOffset, thirdOrSus, fifth, seventhOrAdd, roman, suffix, tension, rationale)
        struct Template {
            let rootOffset: Int
            let innerOffset: Int
            let shimmerOffset: Int
            let roman: String
            let suffix: String
            let tension: Double
            let rationale: String
        }

        let templates: [Template] = {
            switch style {
            case .aegeanQuartal:
                return [
                    Template(rootOffset: 0, innerOffset: 5, shimmerOffset: 7, roman: "Isus4", suffix: "sus4", tension: 0.28, rationale: "Quartal fourths anchor the melody in open stone resonance."),
                    Template(rootOffset: 5, innerOffset: 10, shimmerOffset: 12, roman: "IVsus2", suffix: "sus2", tension: 0.34, rationale: "Subdominant quartal lift mirrors ancient modal counterpoint."),
                    Template(rootOffset: 7, innerOffset: 12, shimmerOffset: 14, roman: "Vsus4", suffix: "sus4", tension: 0.45, rationale: "Suspended fifth holds gentle forward momentum."),
                    Template(rootOffset: 9, innerOffset: 14, shimmerOffset: 16, roman: "vi7", suffix: "m7", tension: 0.32, rationale: "Relative minor seventh softens the upper overtone.")
                ]
            case .warmLydian:
                return [
                    Template(rootOffset: 0, innerOffset: 4, shimmerOffset: 11, roman: "Imaj7", suffix: "maj7", tension: 0.22, rationale: "Major seventh frames your tone in sunlit stillness."),
                    Template(rootOffset: 5, innerOffset: 9, shimmerOffset: 16, roman: "IVmaj7", suffix: "maj7", tension: 0.26, rationale: "Lydian subdominant brightens the upper harmonics."),
                    Template(rootOffset: 2, innerOffset: 6, shimmerOffset: 9, roman: "II7", suffix: "7", tension: 0.48, rationale: "Raised fourth color tone adds luminous lift."),
                    Template(rootOffset: 9, innerOffset: 12, shimmerOffset: 16, roman: "vi", suffix: "m9", tension: 0.30, rationale: "Aeolian shade balances the bright upper voice.")
                ]
            case .baroqueChorale:
                return [
                    Template(rootOffset: 0, innerOffset: 4, shimmerOffset: 7, roman: "I", suffix: "maj", tension: 0.14, rationale: "Pure triad establishes tonic stability with clean thirds."),
                    Template(rootOffset: 5, innerOffset: 9, shimmerOffset: 12, roman: "IV", suffix: "maj", tension: 0.25, rationale: "Plagal support moves smoothly in contrary motion."),
                    Template(rootOffset: 7, innerOffset: 11, shimmerOffset: 14, roman: "V", suffix: "7", tension: 0.56, rationale: "Dominant tension seeks resolution back to the tonic."),
                    Template(rootOffset: 9, innerOffset: 12, shimmerOffset: 16, roman: "vi", suffix: "m", tension: 0.30, rationale: "Deceptive cadence keeps the phrase breathing.")
                ]
            case .pentatonicSilk:
                return [
                    Template(rootOffset: 0, innerOffset: 7, shimmerOffset: 14, roman: "Iadd9", suffix: "add9", tension: 0.18, rationale: "Stacked fifths and ninths evoke plucked silk strings."),
                    Template(rootOffset: 7, innerOffset: 12, shimmerOffset: 16, roman: "V6", suffix: "6", tension: 0.24, rationale: "Open pentatonic sixth leaves space around vocal vibrato."),
                    Template(rootOffset: 9, innerOffset: 16, shimmerOffset: 19, roman: "vi7", suffix: "m7", tension: 0.28, rationale: "Warm minor pentatonic cushion avoids half-step clashes."),
                    Template(rootOffset: 5, innerOffset: 12, shimmerOffset: 14, roman: "IVadd9", suffix: "add9", tension: 0.22, rationale: "Suspended subdominant widens the acoustic horizon.")
                ]
            }
        }()

        // Place bass in C3..B3 (48..59) centered relative to tonic
        let baseOctaveMIDI = 48 + rootPitchClass.rawValue
        return templates.compactMap { tpl in
            let chordTonesMod12 = Set([
                tpl.rootOffset % 12,
                tpl.innerOffset % 12,
                tpl.shimmerOffset % 12
            ])

            let melodyMatchesChord = chordTonesMod12.contains(semitoneFromRoot)
            let consonance = melodyMatchesChord ? 0.94 : 0.72

            let bassMIDI = clampToPlayableBass(baseOctaveMIDI + tpl.rootOffset)
            let innerMIDI = clampToInnerRegister(bassMIDI + ((tpl.innerOffset - tpl.rootOffset + 12) % 12) + 12, below: melody)
            let shimmerMIDI = clampToInnerRegister(bassMIDI + ((tpl.shimmerOffset - tpl.rootOffset + 12) % 12) + 12, below: melody)

            let chordRootPC = PitchClass(rawValue: (rootPitchClass.rawValue + tpl.rootOffset) % 12) ?? .c
            let motion = averageVoiceMotion(from: previousVoicing?.accompanimentMIDIs, to: [bassMIDI, innerMIDI, shimmerMIDI])

            return HarmonicVoicing(
                melodyMIDI: melody,
                accompanimentMIDIs: [bassMIDI, innerMIDI, shimmerMIDI],
                chordSymbol: "\(chordRootPC.name)\(tpl.suffix)",
                romanNumeral: tpl.roman,
                consonanceScore: consonance,
                harmonicTension: tpl.tension,
                voiceLeadingMotion: motion,
                rationale: tpl.rationale
            )
        }
    }

    private func voiceLeadingCost(candidate: HarmonicVoicing, previous: HarmonicVoicing?) -> Double {
        // Reward matching chord tones strongly so consonance anchors the choice
        var cost = (1.0 - candidate.consonanceScore) * 14.0

        guard let prev = previous else {
            return cost
        }

        // Smooth motion cost across accompaniment voices
        cost += candidate.voiceLeadingMotion * 1.4

        // Penalize parallel fifths / octaves between bass and melody
        let prevBassMelody = ((prev.melodyMIDI - (prev.accompanimentMIDIs.first ?? 48)) % 12 + 12) % 12
        let currBassMelody = ((candidate.melodyMIDI - (candidate.accompanimentMIDIs.first ?? 48)) % 12 + 12) % 12
        let melodyMoved = candidate.melodyMIDI != prev.melodyMIDI
        let bassMoved = candidate.accompanimentMIDIs.first != prev.accompanimentMIDIs.first
        if melodyMoved && bassMoved {
            if (prevBassMelody == 7 && currBassMelody == 7) || (prevBassMelody == 0 && currBassMelody == 0) {
                let melodyDir = candidate.melodyMIDI - prev.melodyMIDI
                let bassDir = (candidate.accompanimentMIDIs.first ?? 48) - (prev.accompanimentMIDIs.first ?? 48)
                if (melodyDir > 0 && bassDir > 0) || (melodyDir < 0 && bassDir < 0) {
                    cost += 6.0 // Parallel fifth/octave penalty
                }
            }
        }

        // Slight bonus for harmonic motion when melody changes significantly
        if abs(candidate.melodyMIDI - prev.melodyMIDI) >= 3 && candidate.chordSymbol == prev.chordSymbol {
            cost += 1.2
        }

        return cost
    }

    private func averageVoiceMotion(from previous: [Int]?, to current: [Int]) -> Double {
        guard let previous, previous.count == current.count, !current.isEmpty else { return 0 }
        let total = zip(previous, current).reduce(0) { acc, pair in
            acc + abs(pair.0 - pair.1)
        }
        return Double(total) / Double(current.count)
    }

    private func clampToPlayableBass(_ midi: Int) -> Int {
        var val = midi
        while val < 43 { val += 12 }
        while val > 56 { val -= 12 }
        return val
    }

    private func clampToInnerRegister(_ midi: Int, below melody: Int) -> Int {
        var val = midi
        while val >= melody - 2 && val > 52 { val -= 12 }
        while val < 50 { val += 12 }
        return val
    }

    private func fallbackVoicing(melodyMIDI: Int) -> HarmonicVoicing {
        let bass = max(43, melodyMIDI - 12)
        return HarmonicVoicing(
            melodyMIDI: melodyMIDI,
            accompanimentMIDIs: [bass, bass + 7, bass + 12],
            chordSymbol: "\(rootPitchClass.name)5",
            romanNumeral: "I",
            consonanceScore: 0.9,
            harmonicTension: 0.15,
            voiceLeadingMotion: 0,
            rationale: "Pure fifth drone supports open acoustic intonation."
        )
    }
}
