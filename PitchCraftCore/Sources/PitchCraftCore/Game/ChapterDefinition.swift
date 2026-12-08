import Foundation

/// Acoustic law highlighted in a given Citadel chapter.
public enum AcousticPhysicsLaw: String, Sendable, Codable, CaseIterable {
    case standingWaves
    case intervalMass
    case overtonePrism
    case echoMemory
    case polyphonicSpire

    public var title: String {
        switch self {
        case .standingWaves: return "Standing Waves & Frequency Ratios"
        case .intervalMass: return "Interval Mass & Breath Energy"
        case .overtonePrism: return "Overtone Triads & AI Counterpoint"
        case .echoMemory: return "Acoustic Reflection & Pitch Memory"
        case .polyphonicSpire: return "Glissando & Harmonic Alignment"
        }
    }

    public var symbolName: String {
        switch self {
        case .standingWaves: return "waveform"
        case .intervalMass: return "scalemass.fill"
        case .overtonePrism: return "prism"
        case .echoMemory: return "bell.and.waves.left.and.right"
        case .polyphonicSpire: return "sparkles"
        }
    }
}

/// Visual/mechanical role of an acoustic puzzle node in SpriteKit space.
public enum PuzzleNodeKind: String, Sendable, Codable {
    case tuningPillar
    case bridgePlate
    case prismBeacon
    case echoGlyph
    case glissandoLift
}

/// Single acoustic target within a chapter, defined as a semitone offset from the player's tonic.
public struct ChapterTarget: Sendable, Codable, Identifiable, Equatable {
    public let id: String
    public let label: String
    public let semitoneOffset: Int
    public let centsTolerance: Double
    public let holdDuration: TimeInterval
    public let minimumAmplitude: Double
    public let kind: PuzzleNodeKind
    public let normalizedPosition: CGPointCodable

    public init(
        id: String,
        label: String,
        semitoneOffset: Int,
        centsTolerance: Double = 32.0,
        holdDuration: TimeInterval = 0.85,
        minimumAmplitude: Double = 0.08,
        kind: PuzzleNodeKind,
        normalizedPosition: CGPointCodable
    ) {
        self.id = id
        self.label = label
        self.semitoneOffset = semitoneOffset
        self.centsTolerance = centsTolerance
        self.holdDuration = holdDuration
        self.minimumAmplitude = minimumAmplitude
        self.kind = kind
        self.normalizedPosition = normalizedPosition
    }

    /// Concrete target MIDI note after applying the user's vocal transposition.
    public func targetMIDI(tonicMIDI: Int) -> Int {
        tonicMIDI + semitoneOffset
    }
}

/// Codable normalized 2D point inside the SpriteKit stage (`0.0...1.0`).
public struct CGPointCodable: Sendable, Codable, Equatable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// Full authored definition of one Citadel chapter.
public struct ChapterDefinition: Sendable, Codable, Identifiable, Equatable {
    public let id: String
    public let index: Int
    public let title: String
    public let subtitle: String
    public let architecturalMetaphor: String
    public let guidancePrompt: String
    public let physicsLaw: AcousticPhysicsLaw
    public let scale: MusicalScale
    public let harmonicStyle: HarmonicStyle
    public let nominalTonicMIDI: Int
    public let targets: [ChapterTarget]

    public init(
        id: String,
        index: Int,
        title: String,
        subtitle: String,
        architecturalMetaphor: String,
        guidancePrompt: String,
        physicsLaw: AcousticPhysicsLaw,
        scale: MusicalScale,
        harmonicStyle: HarmonicStyle,
        nominalTonicMIDI: Int = 60,
        targets: [ChapterTarget]
    ) {
        self.id = id
        self.index = index
        self.title = title
        self.subtitle = subtitle
        self.architecturalMetaphor = architecturalMetaphor
        self.guidancePrompt = guidancePrompt
        self.physicsLaw = physicsLaw
        self.scale = scale
        self.harmonicStyle = harmonicStyle
        self.nominalTonicMIDI = nominalTonicMIDI
        self.targets = targets
    }

    /// Resolves the active tonic MIDI given the user's `VocalProfile`.
    public func resolvedTonicMIDI(using profile: VocalProfile) -> Int {
        profile.tonicMIDI(forNominalTonic: nominalTonicMIDI)
    }

    /// Playable 5-chapter Citadel curriculum from first sound to polyphonic mastery.
    public static let allChapters: [ChapterDefinition] = [
        ChapterDefinition(
            id: "ch1-resonance-gate",
            index: 1,
            title: "The Resonance Gate",
            subtitle: "Awaken the twin limestone tuning pillars",
            architecturalMetaphor: "Twin monoliths separated by an empty acoustic span — locking Root and Fifth forms a bright standing wave.",
            guidancePrompt: "Hold the glowing root pitch, then rise a Perfect 5th (+7 st) to unseal the arch.",
            physicsLaw: .standingWaves,
            scale: .majorPentatonic,
            harmonicStyle: .baroqueChorale,
            nominalTonicMIDI: 60,
            targets: [
                ChapterTarget(
                    id: "ch1-root",
                    label: "Root Pillar",
                    semitoneOffset: 0,
                    centsTolerance: 35,
                    holdDuration: 0.85,
                    minimumAmplitude: 0.08,
                    kind: .tuningPillar,
                    normalizedPosition: CGPointCodable(x: 0.28, y: 0.42)
                ),
                ChapterTarget(
                    id: "ch1-fifth",
                    label: "Fifth Pillar",
                    semitoneOffset: 7,
                    centsTolerance: 35,
                    holdDuration: 0.90,
                    minimumAmplitude: 0.08,
                    kind: .tuningPillar,
                    normalizedPosition: CGPointCodable(x: 0.72, y: 0.56)
                )
            ]
        ),
        ChapterDefinition(
            id: "ch2-counterweight-bridge",
            index: 2,
            title: "Counterweight Bridge",
            subtitle: "Lift stone drawplates with sustained intervals",
            architecturalMetaphor: "Three suspended stone slabs rest below chasm level; steady acoustic pressure elevates each plate into bridge alignment.",
            guidancePrompt: "Trace an ascending triad (Root, Major 3rd, Perfect 5th) with steady tone to lock the span.",
            physicsLaw: .intervalMass,
            scale: .major,
            harmonicStyle: .warmLydian,
            nominalTonicMIDI: 60,
            targets: [
                ChapterTarget(
                    id: "ch2-plate1",
                    label: "West Span",
                    semitoneOffset: 0,
                    centsTolerance: 32,
                    holdDuration: 0.80,
                    minimumAmplitude: 0.14,
                    kind: .bridgePlate,
                    normalizedPosition: CGPointCodable(x: 0.22, y: 0.36)
                ),
                ChapterTarget(
                    id: "ch2-plate2",
                    label: "Center Keystone",
                    semitoneOffset: 4,
                    centsTolerance: 32,
                    holdDuration: 0.85,
                    minimumAmplitude: 0.16,
                    kind: .bridgePlate,
                    normalizedPosition: CGPointCodable(x: 0.50, y: 0.50)
                ),
                ChapterTarget(
                    id: "ch2-plate3",
                    label: "East Span",
                    semitoneOffset: 7,
                    centsTolerance: 32,
                    holdDuration: 0.90,
                    minimumAmplitude: 0.16,
                    kind: .bridgePlate,
                    normalizedPosition: CGPointCodable(x: 0.78, y: 0.62)
                )
            ]
        ),
        ChapterDefinition(
            id: "ch3-harmonic-prism",
            index: 3,
            title: "The Harmonic Prism",
            subtitle: "Refract AI counterpoint through quartz chambers",
            architecturalMetaphor: "A sunlit triangular prism splits a single vocal tone into three sympathetically voiced light rays.",
            guidancePrompt: "Activate the Lydian prism nodes (Root, 3rd, #4th, 5th) while AI counterpoint weaves beneath you.",
            physicsLaw: .overtonePrism,
            scale: .lydian,
            harmonicStyle: .warmLydian,
            nominalTonicMIDI: 60,
            targets: [
                ChapterTarget(
                    id: "ch3-root",
                    label: "Amber Aperture",
                    semitoneOffset: 0,
                    centsTolerance: 30,
                    holdDuration: 0.80,
                    minimumAmplitude: 0.10,
                    kind: .prismBeacon,
                    normalizedPosition: CGPointCodable(x: 0.22, y: 0.38)
                ),
                ChapterTarget(
                    id: "ch3-third",
                    label: "Terracotta Facet",
                    semitoneOffset: 4,
                    centsTolerance: 30,
                    holdDuration: 0.80,
                    minimumAmplitude: 0.10,
                    kind: .prismBeacon,
                    normalizedPosition: CGPointCodable(x: 0.42, y: 0.64)
                ),
                ChapterTarget(
                    id: "ch3-sharp4",
                    label: "Lydian Prism",
                    semitoneOffset: 6,
                    centsTolerance: 30,
                    holdDuration: 0.85,
                    minimumAmplitude: 0.10,
                    kind: .prismBeacon,
                    normalizedPosition: CGPointCodable(x: 0.62, y: 0.44)
                ),
                ChapterTarget(
                    id: "ch3-fifth",
                    label: "Aegean Receiver",
                    semitoneOffset: 7,
                    centsTolerance: 30,
                    holdDuration: 0.85,
                    minimumAmplitude: 0.10,
                    kind: .prismBeacon,
                    normalizedPosition: CGPointCodable(x: 0.82, y: 0.66)
                )
            ]
        ),
        ChapterDefinition(
            id: "ch4-echo-labyrinth",
            index: 4,
            title: "The Echo Labyrinth",
            subtitle: "Answer the bell spire across angled stone reflectors",
            architecturalMetaphor: "Ancient bronze bells project a pentatonic motif; matching each step turns hidden courtyard reflectors.",
            guidancePrompt: "Listen to the bell call, then answer the 4-note pentatonic phrase in sequence.",
            physicsLaw: .echoMemory,
            scale: .majorPentatonic,
            harmonicStyle: .pentatonicSilk,
            nominalTonicMIDI: 60,
            targets: [
                ChapterTarget(
                    id: "ch4-echo1",
                    label: "First Chime",
                    semitoneOffset: 0,
                    centsTolerance: 30,
                    holdDuration: 0.70,
                    minimumAmplitude: 0.08,
                    kind: .echoGlyph,
                    normalizedPosition: CGPointCodable(x: 0.20, y: 0.46)
                ),
                ChapterTarget(
                    id: "ch4-echo2",
                    label: "Second Chime",
                    semitoneOffset: 2,
                    centsTolerance: 30,
                    holdDuration: 0.70,
                    minimumAmplitude: 0.08,
                    kind: .echoGlyph,
                    normalizedPosition: CGPointCodable(x: 0.40, y: 0.34)
                ),
                ChapterTarget(
                    id: "ch4-echo3",
                    label: "Third Chime",
                    semitoneOffset: 7,
                    centsTolerance: 30,
                    holdDuration: 0.75,
                    minimumAmplitude: 0.08,
                    kind: .echoGlyph,
                    normalizedPosition: CGPointCodable(x: 0.62, y: 0.60)
                ),
                ChapterTarget(
                    id: "ch4-echo4",
                    label: "Crown Chime",
                    semitoneOffset: 9,
                    centsTolerance: 30,
                    holdDuration: 0.80,
                    minimumAmplitude: 0.08,
                    kind: .echoGlyph,
                    normalizedPosition: CGPointCodable(x: 0.82, y: 0.48)
                )
            ]
        ),
        ChapterDefinition(
            id: "ch5-harmonic-spire",
            index: 5,
            title: "The Harmonic Spire",
            subtitle: "Unite glide lifts and quartal seals atop the citadel",
            architecturalMetaphor: "The central sky spire combines a pitch-steered stone lift with four harmonic locks spanning a full octave.",
            guidancePrompt: "Glide smoothly from Root through Fifth and Minor Seventh to crown the Citadel.",
            physicsLaw: .polyphonicSpire,
            scale: .dorian,
            harmonicStyle: .aegeanQuartal,
            nominalTonicMIDI: 59,
            targets: [
                ChapterTarget(
                    id: "ch5-base",
                    label: "Base Anchor",
                    semitoneOffset: 0,
                    centsTolerance: 28,
                    holdDuration: 0.75,
                    minimumAmplitude: 0.10,
                    kind: .glissandoLift,
                    normalizedPosition: CGPointCodable(x: 0.20, y: 0.28)
                ),
                ChapterTarget(
                    id: "ch5-fourth",
                    label: "Quartal Tier",
                    semitoneOffset: 5,
                    centsTolerance: 28,
                    holdDuration: 0.80,
                    minimumAmplitude: 0.10,
                    kind: .glissandoLift,
                    normalizedPosition: CGPointCodable(x: 0.40, y: 0.44)
                ),
                ChapterTarget(
                    id: "ch5-fifth",
                    label: "Spire Gallery",
                    semitoneOffset: 7,
                    centsTolerance: 28,
                    holdDuration: 0.80,
                    minimumAmplitude: 0.10,
                    kind: .tuningPillar,
                    normalizedPosition: CGPointCodable(x: 0.60, y: 0.58)
                ),
                ChapterTarget(
                    id: "ch5-seventh",
                    label: "Celestial Arch",
                    semitoneOffset: 10,
                    centsTolerance: 28,
                    holdDuration: 0.85,
                    minimumAmplitude: 0.10,
                    kind: .prismBeacon,
                    normalizedPosition: CGPointCodable(x: 0.78, y: 0.70)
                ),
                ChapterTarget(
                    id: "ch5-octave",
                    label: "Citadel Crown",
                    semitoneOffset: 12,
                    centsTolerance: 30,
                    holdDuration: 0.95,
                    minimumAmplitude: 0.10,
                    kind: .echoGlyph,
                    normalizedPosition: CGPointCodable(x: 0.50, y: 0.82)
                )
            ]
        )
    ]
}
