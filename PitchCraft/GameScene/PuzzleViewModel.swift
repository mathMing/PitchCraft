import Foundation
import Observation
import PitchCraftCore
import SwiftData
import SwiftUI

/// Central `@MainActor @Observable` coordinator connecting live pitch input sources,
/// `PuzzleSimulation`, `AcousticSynthEngine`, `HarmonicAIEngine`, `AcousticCoachAI`, and SpriteKit.
@Observable
@MainActor
public final class PuzzleViewModel {
    // MARK: - Persistent & Profile State
    public var vocalProfile: VocalProfile = .defaultProfile
    public var selectedChapterIndex: Int = 0
    public var selectedSourceKind: InputSourceKind = .touchRibbon
    public var isHarmonyEnabled: Bool = true
    public var selectedHarmonicStyle: HarmonicStyle = .warmLydian

    // MARK: - Active Gameplay State
    public var simulation: PuzzleSimulation
    public var latestFrame: PitchFrame = .unvoiced(source: .touchRibbon)
    public var latestVoicing: HarmonicVoicing?
    public var completionMetrics: JourneyMetrics?
    public var coachReport: AcousticCoachReport?
    public var isGeneratingCoachReport: Bool = false
    public var inputStatusBanner: String?
    public var isSourceActive: Bool = false

    // MARK: - Sub-engines
    public let synth = AcousticSynthEngine()
    public let haptics = HapticResonanceEngine()
    public let touchInput = TouchRibbonInput()
    public let demoInput = DemoReplayInput()
    public let hardwareInput = HardwarePitchInput()
    public let micInput = MicrophonePitchInput()
    public let scene = AcousticPuzzleScene(size: CGSize(width: 370, height: 268))

    private var harmonicAI = HarmonicAIEngine(rootPitchClass: .c, scale: .majorPentatonic, style: .warmLydian)
    private let coachAI = AcousticCoachAI()
    private var frameConsumerTask: Task<Void, Never>?
    private var stepLoopTask: Task<Void, Never>?
    private var activeSource: (any PitchInputSource)?
    private weak var modelContext: ModelContext?
    private var lastHarmonizedMIDI: Int?
    private var lastSceneDarkMode: Bool = false

    public init() {
        let initialChapter = ChapterDefinition.allChapters[0]
        self.simulation = PuzzleSimulation(chapter: initialChapter, vocalProfile: .defaultProfile)
        self.scene.configure(
            chapter: initialChapter,
            tonicMIDI: simulation.tonicMIDI,
            isDark: false
        )
    }

    public func attachModelContext(_ context: ModelContext) {
        self.modelContext = context
        let saved = PitchCraftPersistence.loadVocalProfile(from: context)
        self.vocalProfile = saved
        rebuildSimulation(for: ChapterDefinition.allChapters[selectedChapterIndex])
    }

    public var currentChapter: ChapterDefinition {
        ChapterDefinition.allChapters[max(0, min(ChapterDefinition.allChapters.count - 1, selectedChapterIndex))]
    }

    public func selectChapter(_ chapter: ChapterDefinition, isDark: Bool) {
        if let idx = ChapterDefinition.allChapters.firstIndex(where: { $0.id == chapter.id }) {
            selectedChapterIndex = idx
        }
        lastSceneDarkMode = isDark
        rebuildSimulation(for: chapter)
    }

    public func advanceToNextChapter(isDark: Bool) {
        let nextIndex = (selectedChapterIndex + 1) % ChapterDefinition.allChapters.count
        selectChapter(ChapterDefinition.allChapters[nextIndex], isDark: isDark)
    }

    public func updateSceneAppearance(isDark: Bool) {
        lastSceneDarkMode = isDark
        scene.updateAppearance(isDark: isDark)
    }

    public func rebuildSimulation(for chapter: ChapterDefinition) {
        stopActiveInput()
        completionMetrics = nil
        coachReport = nil
        latestVoicing = nil
        lastHarmonizedMIDI = nil
        inputStatusBanner = nil

        simulation = PuzzleSimulation(chapter: chapter, vocalProfile: vocalProfile)
        let tonicPC = PitchClass(rawValue: ((simulation.tonicMIDI % 12) + 12) % 12) ?? .c
        harmonicAI = HarmonicAIEngine(
            rootPitchClass: tonicPC,
            scale: chapter.scale,
            style: chapter.harmonicStyle
        )
        selectedHarmonicStyle = chapter.harmonicStyle
        scene.configure(
            chapter: chapter,
            tonicMIDI: simulation.tonicMIDI,
            isDark: lastSceneDarkMode
        )
        scene.syncSimulation(simulation: simulation, frame: latestFrame)
    }

    // MARK: - Input Management
    public func activateSource(_ kind: InputSourceKind) async {
        stopActiveInput()
        selectedSourceKind = kind
        inputStatusBanner = nil

        let chosen: any PitchInputSource
        switch kind {
        case .microphone:
            chosen = micInput
        case .touchRibbon:
            chosen = touchInput
        case .demoReplay:
            demoInput.configure(chapter: currentChapter, tonicMIDI: simulation.tonicMIDI, loop: false)
            chosen = demoInput
        case .bleOcarina:
            chosen = hardwareInput
        }

        do {
            try await chosen.start()
            activeSource = chosen
            isSourceActive = true
            startConsuming(chosen)
            startSimulationTicker()
        } catch {
            // Graceful fallback to Touch Ribbon if mic permission denied or Simulator audio unavailable
            inputStatusBanner = error.localizedDescription
            selectedSourceKind = .touchRibbon
            try? await touchInput.start()
            activeSource = touchInput
            isSourceActive = true
            startConsuming(touchInput)
            startSimulationTicker()
        }
    }

    public func stopActiveInput() {
        frameConsumerTask?.cancel()
        frameConsumerTask = nil
        stepLoopTask?.cancel()
        stepLoopTask = nil
        activeSource?.stop()
        activeSource = nil
        isSourceActive = false
        synth.stopAll()
        latestFrame = .unvoiced(source: selectedSourceKind)
    }

    public func touchRibbonChanged(midi: Double) {
        if selectedSourceKind != .touchRibbon || !isSourceActive {
            Task { await activateSource(.touchRibbon) }
        }
        touchInput.updateTouch(continuousMIDI: midi, amplitude: 0.80)
        synth.updateLeadTone(midiNote: midi, amplitude: 0.72, active: true)
    }

    public func touchRibbonEnded() {
        touchInput.releaseTouch()
        synth.updateLeadTone(midiNote: 60, amplitude: 0, active: false)
    }

    public func auditionActiveTarget() {
        if let targetMIDI = simulation.activeTargetMIDI {
            synth.playReferenceBell(midiNote: targetMIDI, duration: 1.15)
        } else {
            let notes = currentChapter.targets.map { $0.targetMIDI(tonicMIDI: simulation.tonicMIDI) }
            synth.playSequence(midiNotes: notes, stepDuration: 0.42)
        }
    }

    public func auditionEchoSequence() {
        let notes = currentChapter.targets.map { $0.targetMIDI(tonicMIDI: simulation.tonicMIDI) }
        synth.playSequence(midiNotes: notes, stepDuration: 0.44)
    }

    public func applyCalibratedProfile(_ profile: VocalProfile) {
        vocalProfile = profile
        if let modelContext {
            PitchCraftPersistence.saveVocalProfile(profile, in: modelContext)
        }
        rebuildSimulation(for: currentChapter)
    }

    /// Configures deterministic mid-puzzle state for automated visual inspection screenshots.
    public func prepareVisualInspectionSnapshot(chapterIndex: Int, lockedCount: Int, demoMIDI: Double) {
        let chapter = ChapterDefinition.allChapters[max(0, min(ChapterDefinition.allChapters.count - 1, chapterIndex))]
        selectedChapterIndex = chapter.index - 1
        rebuildSimulation(for: chapter)

        for idx in 0..<min(lockedCount, chapter.targets.count) {
            let target = chapter.targets[idx]
            let targetMIDI = Double(target.targetMIDI(tonicMIDI: simulation.tonicMIDI))
            let frame = PitchFrame.fromContinuousMIDI(targetMIDI, amplitude: 0.82, source: .demoReplay)
            let steps = Int(ceil(target.holdDuration / 0.05)) + 2
            for _ in 0..<steps {
                _ = simulation.step(frame: frame, dt: 0.05)
                if simulation.nodeStates[idx].isActivated {
                    break
                }
            }
        }
        let activeFrame = PitchFrame.fromContinuousMIDI(demoMIDI, amplitude: 0.82, timestamp: 1.4, source: .demoReplay)
        for _ in 0..<8 {
            _ = simulation.step(frame: activeFrame, dt: 0.05)
        }
        latestFrame = activeFrame
        if let nearest = activeFrame.nearestPitch {
            latestVoicing = harmonicAI.harmonize(melodyMIDI: nearest.midiNote)
        }
        scene.syncSimulation(simulation: simulation, frame: activeFrame)
    }

    public func prepareCompletionSnapshot() {
        let chapter = ChapterDefinition.allChapters[0]
        let metrics = JourneyMetrics(
            chapterID: chapter.id,
            accuracyScore: 0.92,
            meanAbsCentsError: 8.6,
            longestSteadyHoldSeconds: 1.1,
            completionSeconds: 14.2,
            sourceUsed: .microphone
        )
        completionMetrics = metrics
        coachReport = coachAI.synthesizeDeterministicReport(
            for: chapter,
            metrics: metrics,
            profile: vocalProfile
        )
    }

    // MARK: - Frame Consumption & Step Loop
    private func startConsuming(_ source: any PitchInputSource) {
        frameConsumerTask?.cancel()
        let stream = source.frames
        frameConsumerTask = Task { @MainActor [weak self] in
            for await frame in stream {
                if Task.isCancelled { break }
                self?.handleIncomingFrame(frame)
            }
        }
    }

    private func startSimulationTicker() {
        stepLoopTask?.cancel()
        stepLoopTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, !self.simulation.isCompleted else { break }
                let event = self.simulation.step(frame: self.latestFrame, dt: 0.03)
                self.handleStepEvent(event)
                self.scene.syncSimulation(simulation: self.simulation, frame: self.latestFrame)
                try? await Task.sleep(for: .milliseconds(30))
            }
        }
    }

    private func handleIncomingFrame(_ frame: PitchFrame) {
        latestFrame = frame

        if frame.isVoiced, let nearest = frame.nearestPitch {
            if frame.source == .demoReplay || frame.source == .bleOcarina {
                synth.updateLeadTone(midiNote: frame.midiNote, amplitude: frame.amplitude * 0.65, active: true)
            }
            if isHarmonyEnabled && lastHarmonizedMIDI != nearest.midiNote {
                lastHarmonizedMIDI = nearest.midiNote
                let voicing = harmonicAI.harmonize(melodyMIDI: nearest.midiNote)
                latestVoicing = voicing
                synth.updateHarmonyBed(voicing: voicing, active: true)
            } else if !isHarmonyEnabled {
                synth.updateHarmonyBed(voicing: nil, active: false)
            }
        } else {
            if frame.source == .demoReplay || frame.source == .bleOcarina {
                synth.updateLeadTone(midiNote: 60, amplitude: 0, active: false)
            }
            synth.updateHarmonyBed(voicing: nil, active: false)
        }
    }

    private func handleStepEvent(_ event: PuzzleStepEvent) {
        switch event {
        case .none:
            if let activeIdx = simulation.nodeStates.indices.first(where: { $0 == simulation.activeTargetIndex }),
               case .resonating(let progress) = simulation.nodeStates[activeIdx] {
                haptics.playResonanceTick(progress: progress)
            }
        case .tuningEngaged:
            haptics.playResonanceTick(progress: 0.25)
        case .nodeActivated(let idx, _):
            haptics.playNodeLockPulse()
            if idx < currentChapter.targets.count {
                let midi = currentChapter.targets[idx].targetMIDI(tonicMIDI: simulation.tonicMIDI)
                synth.playReferenceBell(midiNote: midi + 12, duration: 0.65)
            }
        case .chapterCompleted(let metrics):
            stopActiveInput()
            haptics.playChapterCompletePulse()
            synth.playUnlockChime(tonicMIDI: simulation.tonicMIDI)
            completionMetrics = metrics
            if let modelContext {
                PitchCraftPersistence.recordCompletion(metrics: metrics, in: modelContext)
            }
            isGeneratingCoachReport = true
            let chapterSnapshot = currentChapter
            let profileSnapshot = vocalProfile
            Task { @MainActor [weak self] in
                guard let self else { return }
                let report = await self.coachAI.generateReport(
                    for: chapterSnapshot,
                    metrics: metrics,
                    profile: profileSnapshot
                )
                self.coachReport = report
                self.isGeneratingCoachReport = false
            }
        }
    }
}
