import Foundation

/// Aggregated acoustic performance record emitted when a Citadel chapter completes.
public struct JourneyMetrics: Sendable, Codable, Equatable {
    public let chapterID: String
    public let accuracyScore: Double
    public let meanAbsCentsError: Double
    public let longestSteadyHoldSeconds: TimeInterval
    public let completionSeconds: TimeInterval
    public let sourceUsed: InputSourceKind

    public init(
        chapterID: String,
        accuracyScore: Double,
        meanAbsCentsError: Double,
        longestSteadyHoldSeconds: TimeInterval,
        completionSeconds: TimeInterval,
        sourceUsed: InputSourceKind
    ) {
        self.chapterID = chapterID
        self.accuracyScore = max(0, min(1, accuracyScore))
        self.meanAbsCentsError = max(0, meanAbsCentsError)
        self.longestSteadyHoldSeconds = max(0, longestSteadyHoldSeconds)
        self.completionSeconds = max(0, completionSeconds)
        self.sourceUsed = sourceUsed
    }

    /// 1-3 star resonance rating derived from pitch accuracy.
    public var starRating: Int {
        if accuracyScore >= 0.82 && meanAbsCentsError <= 16.0 {
            return 3
        } else if accuracyScore >= 0.62 {
            return 2
        } else {
            return 1
        }
    }

    /// Deterministic seed used to paint the procedural Harmonic Seal on the Chapter Postcard.
    public var acousticSignatureSeed: Int {
        let centsBucket = Int((meanAbsCentsError * 10).rounded())
        let holdBucket = Int((longestSteadyHoldSeconds * 100).rounded())
        return abs(chapterID.hashValue ^ (centsBucket &* 31) ^ (holdBucket &* 131))
    }
}
