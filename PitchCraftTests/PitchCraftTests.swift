import Foundation
import PitchCraftCore
import SwiftData
import Testing
@testable import PitchCraft

@Suite("PitchCraft App Integration")
@MainActor
struct PitchCraftAppIntegrationTests {
    @Test("PuzzleViewModel saves vocal calibration and chapter completion into SwiftData")
    func persistenceAndViewModelIntegration() {
        let container = PitchCraftPersistence.makeModelContainer(inMemory: true)
        let context = container.mainContext

        let vm = PuzzleViewModel()
        vm.attachModelContext(context)

        let customProfile = VocalProfile(
            lowestMIDI: 48,
            highestMIDI: 67,
            comfortableCenterMIDI: 57,
            calibratedAt: Date()
        )
        vm.applyCalibratedProfile(customProfile)

        let reloaded = PitchCraftPersistence.loadVocalProfile(from: context)
        #expect(reloaded.lowestMIDI == 48)
        #expect(reloaded.highestMIDI == 67)

        let chapter = ChapterDefinition.allChapters[0]
        let metrics = JourneyMetrics(
            chapterID: chapter.id,
            accuracyScore: 0.89,
            meanAbsCentsError: 10.2,
            longestSteadyHoldSeconds: 0.95,
            completionSeconds: 11.4,
            sourceUsed: .touchRibbon
        )
        PitchCraftPersistence.recordCompletion(metrics: metrics, in: context)

        let fetched = (try? context.fetch(FetchDescriptor<ChapterProgressRecord>())) ?? []
        #expect(fetched.count == 1)
        #expect(fetched.first?.bestStars == 3)
    }

    @Test("Virtual ESP32 Ocarina drives live PitchFrame through BLEPacketCodec")
    func hardwareVirtualOcarinaPipeline() async throws {
        let hardware = HardwarePitchInput()
        try await hardware.start()

        hardware.emitVirtualPacket(breath: 96, keysMask: 0b1000, pitchBendRaw: 0)
        #expect(hardware.packetsDecodedCount == 1)
        #expect(hardware.lastDecodeError == nil)
        #expect(hardware.latestPacket?.keysMask == 0b1000)

        let resolvedMIDI = BLEPacketCodec.midiNote(forKeysMask: 0b1000)
        #expect(resolvedMIDI == 67) // G4
        hardware.stop()
    }

    @Test("PuzzleViewModel visual snapshot prepares deterministic chapter lock state")
    func visualSnapshotState() {
        let vm = PuzzleViewModel()
        vm.prepareVisualInspectionSnapshot(chapterIndex: 1, lockedCount: 1, demoMIDI: 64.0)
        #expect(vm.currentChapter.index == 2)
        #expect(vm.simulation.nodeStates.first?.isActivated == true)
        #expect(vm.latestFrame.isVoiced == true)
        #expect(vm.latestVoicing != nil)
    }
}
