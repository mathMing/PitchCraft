import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Structured coaching synthesis displayed at the end of a chapter or on demand in Practice.
public struct AcousticCoachReport: Sendable, Codable, Equatable {
    public let headline: String
    public let techniqueTip: String
    public let harmonicObservation: String
    public let nextFocus: String
    public let poweredByAppleIntelligence: Bool

    public init(
        headline: String,
        techniqueTip: String,
        harmonicObservation: String,
        nextFocus: String,
        poweredByAppleIntelligence: Bool
    ) {
        self.headline = headline
        self.techniqueTip = techniqueTip
        self.harmonicObservation = harmonicObservation
        self.nextFocus = nextFocus
        self.poweredByAppleIntelligence = poweredByAppleIntelligence
    }
}

/// Generates grounded, acoustic-telemetry-backed coaching notes.
/// Automatically uses iOS 26+ Apple Intelligence `FoundationModels` when available on device,
/// and seamlessly falls back to the deterministic On-Device Acoustic Insight Synthesizer on iOS 18.
public struct AcousticCoachAI: Sendable {
    public init() {}

    /// Evaluates whether the current OS & Apple Silicon hardware supports on-device FoundationModels.
    public static var isAppleIntelligenceSupported: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {
                return true
            }
        }
        #endif
        return false
    }

    public func generateReport(
        for chapter: ChapterDefinition,
        metrics: JourneyMetrics,
        profile: VocalProfile
    ) async -> AcousticCoachReport {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {
                if let llmReport = await generateWithFoundationModels(
                    chapter: chapter,
                    metrics: metrics,
                    profile: profile
                ) {
                    return llmReport
                }
            }
        }
        #endif

        return synthesizeDeterministicReport(
            for: chapter,
            metrics: metrics,
            profile: profile
        )
    }

    public func synthesizeDeterministicReport(
        for chapter: ChapterDefinition,
        metrics: JourneyMetrics,
        profile: VocalProfile
    ) -> AcousticCoachReport {
        let absCents = metrics.meanAbsCentsError
        let holdSec = metrics.longestSteadyHoldSeconds
        let starLabel = metrics.starRating == 3 ? "Crystalline Lock" : (metrics.starRating == 2 ? "Resonant Passage" : "Awakened Tone")

        let headline = "\(starLabel) — \(chapter.title)"

        let techniqueTip: String
        if absCents <= 12 {
            techniqueTip = String(
                format: "Your pitch centered within %.1f cents across %.1f s. Keep breath steady on note release to preserve standing-wave symmetry.",
                absCents,
                holdSec
            )
        } else if absCents <= 24 {
            techniqueTip = String(
                format: "Mean deviation settled at %.1f cents. Audition the reference bell briefly before locking your tone to tighten intonation by ~10 cents.",
                absCents
            )
        } else {
            techniqueTip = String(
                format: "Average drift measured %.1f cents. Hum gently or glide on the Touch Ribbon first to feel the interval spacing before locking.",
                absCents
            )
        }

        let harmonicObservation: String
        switch chapter.physicsLaw {
        case .standingWaves:
            harmonicObservation = "Pure fifth locking stabilizes node ratios at 3:2, aligning fundamentals without beating."
        case .intervalMass:
            harmonicObservation = "Rising interval weight shifts acoustic energy linearly across the stone counterweight beam."
        case .overtonePrism:
            harmonicObservation = "\(chapter.harmonicStyle.displayName) counterpoint added tertiary resonance around your \(profile.lowestPitch.noteName)–\(profile.highestPitch.noteName) range."
        case .echoMemory:
            harmonicObservation = "Call-and-response phrasing builds pitch memory before external reference tones fade."
        case .polyphonicSpire:
            harmonicObservation = "Combining continuous pitch glides with locked intervals activated every harmonic tier of the spire."
        }

        let nextFocus: String
        if metrics.sourceUsed == .touchRibbon {
            nextFocus = "Try humming Chapter \(min(5, chapter.index + 1)) with live Microphone input or connect an ESP32 Ocarina for breath dynamics."
        } else if absCents > 16 {
            nextFocus = "Aim for under 15 cents deviation in the next chapter to earn a 3-star Crystalline Resonance Seal."
        } else {
            nextFocus = "Experiment in AI Harmonic Studio with \(HarmonicStyle.aegeanQuartal.displayName) voicings to hear quartal voice leading."
        }

        return AcousticCoachReport(
            headline: headline,
            techniqueTip: techniqueTip,
            harmonicObservation: harmonicObservation,
            nextFocus: nextFocus,
            poweredByAppleIntelligence: false
        )
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, macOS 26.0, *)
    private func generateWithFoundationModels(
        chapter: ChapterDefinition,
        metrics: JourneyMetrics,
        profile: VocalProfile
    ) async -> AcousticCoachReport? {
        @Generable
        struct GeneratedCoachOutput {
            @Guide(description: "Concise 3 to 5 word acoustic achievement headline")
            var headline: String
            @Guide(description: "Specific breath, vocal, or touch pitch control tip grounded in the player's cents error")
            var techniqueTip: String
            @Guide(description: "One-sentence music physics or harmony observation related to the chapter's scale")
            var harmonicObservation: String
            @Guide(description: "Actionable suggestion for the next chapter or AI Harmonic Studio")
            var nextFocus: String
        }

        let instructions = """
        You are PitchCraft's warm, concise acoustics mentor. Write clear, grounded music-physics coaching based strictly on telemetry. Avoid generic praise.
        """
        let prompt = """
        Chapter: \(chapter.title) (\(chapter.physicsLaw.title))
        Scale: \(chapter.scale.displayName), Style: \(chapter.harmonicStyle.displayName)
        Source: \(metrics.sourceUsed.displayName)
        Mean absolute cents error: \(String(format: "%.1f", metrics.meanAbsCentsError)) cents
        Longest steady hold: \(String(format: "%.1f", metrics.longestSteadyHoldSeconds)) s
        Accuracy score: \(Int((metrics.accuracyScore * 100).rounded()))%
        User range: \(profile.lowestPitch.noteName) to \(profile.highestPitch.noteName)
        """

        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(to: prompt, generating: GeneratedCoachOutput.self)
            return AcousticCoachReport(
                headline: response.content.headline,
                techniqueTip: response.content.techniqueTip,
                harmonicObservation: response.content.harmonicObservation,
                nextFocus: response.content.nextFocus,
                poweredByAppleIntelligence: true
            )
        } catch {
            return nil
        }
    }
    #endif
}
