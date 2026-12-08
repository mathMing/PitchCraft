import Foundation
import PitchCraftCore
import SwiftData

/// SwiftData persistence entity tracking best completion score and resonance stars per Citadel chapter.
@Model
public final class ChapterProgressRecord {
    @Attribute(.unique) public var chapterID: String
    public var bestStars: Int
    public var bestAccuracyScore: Double
    public var bestMeanCentsError: Double
    public var completionsCount: Int
    public var lastPlayedAt: Date

    public init(
        chapterID: String,
        bestStars: Int,
        bestAccuracyScore: Double,
        bestMeanCentsError: Double,
        completionsCount: Int = 1,
        lastPlayedAt: Date = Date()
    ) {
        self.chapterID = chapterID
        self.bestStars = bestStars
        self.bestAccuracyScore = bestAccuracyScore
        self.bestMeanCentsError = bestMeanCentsError
        self.completionsCount = completionsCount
        self.lastPlayedAt = lastPlayedAt
    }
}

/// SwiftData entity persisting the calibrated vocal comfort range across app launches.
@Model
public final class UserVocalProfileRecord {
    @Attribute(.unique) public var profileKey: String
    public var lowestMIDI: Int
    public var highestMIDI: Int
    public var comfortableCenterMIDI: Int
    public var updatedAt: Date

    public init(
        profileKey: String = "primary",
        lowestMIDI: Int,
        highestMIDI: Int,
        comfortableCenterMIDI: Int,
        updatedAt: Date = Date()
    ) {
        self.profileKey = profileKey
        self.lowestMIDI = lowestMIDI
        self.highestMIDI = highestMIDI
        self.comfortableCenterMIDI = comfortableCenterMIDI
        self.updatedAt = updatedAt
    }

    public func toVocalProfile() -> VocalProfile {
        VocalProfile(
            lowestMIDI: lowestMIDI,
            highestMIDI: highestMIDI,
            comfortableCenterMIDI: comfortableCenterMIDI,
            calibratedAt: updatedAt
        )
    }
}

/// Coordinates local SwiftData storage with graceful in-memory fallback.
@MainActor
public enum PitchCraftPersistence {
    public static func makeModelContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema([
            ChapterProgressRecord.self,
            UserVocalProfileRecord.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            return try! ModelContainer(for: schema, configurations: [fallback])
        }
    }

    public static func recordCompletion(metrics: JourneyMetrics, in context: ModelContext) {
        let targetID = metrics.chapterID
        let descriptor = FetchDescriptor<ChapterProgressRecord>(
            predicate: #Predicate { $0.chapterID == targetID }
        )
        if let existing = try? context.fetch(descriptor).first {
            existing.bestStars = max(existing.bestStars, metrics.starRating)
            existing.bestAccuracyScore = max(existing.bestAccuracyScore, metrics.accuracyScore)
            existing.bestMeanCentsError = min(existing.bestMeanCentsError, metrics.meanAbsCentsError)
            existing.completionsCount += 1
            existing.lastPlayedAt = Date()
        } else {
            let record = ChapterProgressRecord(
                chapterID: metrics.chapterID,
                bestStars: metrics.starRating,
                bestAccuracyScore: metrics.accuracyScore,
                bestMeanCentsError: metrics.meanAbsCentsError
            )
            context.insert(record)
        }
        try? context.save()
    }

    public static func saveVocalProfile(_ profile: VocalProfile, in context: ModelContext) {
        let key = "primary"
        let descriptor = FetchDescriptor<UserVocalProfileRecord>(
            predicate: #Predicate { $0.profileKey == key }
        )
        if let existing = try? context.fetch(descriptor).first {
            existing.lowestMIDI = profile.lowestMIDI
            existing.highestMIDI = profile.highestMIDI
            existing.comfortableCenterMIDI = profile.comfortableCenterMIDI
            existing.updatedAt = Date()
        } else {
            let record = UserVocalProfileRecord(
                profileKey: key,
                lowestMIDI: profile.lowestMIDI,
                highestMIDI: profile.highestMIDI,
                comfortableCenterMIDI: profile.comfortableCenterMIDI
            )
            context.insert(record)
        }
        try? context.save()
    }

    public static func loadVocalProfile(from context: ModelContext) -> VocalProfile {
        let key = "primary"
        let descriptor = FetchDescriptor<UserVocalProfileRecord>(
            predicate: #Predicate { $0.profileKey == key }
        )
        if let record = try? context.fetch(descriptor).first {
            return record.toVocalProfile()
        }
        return .defaultProfile
    }
}
