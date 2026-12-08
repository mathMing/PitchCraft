import Foundation

/// Runtime progress state for an individual acoustic puzzle node.
public enum TargetNodeState: Sendable, Equatable {
    case locked
    case resonating(progress: Double)
    case activated

    public var progress: Double {
        switch self {
        case .locked: return 0
        case .resonating(let value): return value
        case .activated: return 1
        }
    }

    public var isActivated: Bool {
        if case .activated = self { return true }
        return false
    }
}

/// Discrete event emitted by `PuzzleSimulation` when a milestone occurs.
public enum PuzzleStepEvent: Sendable, Equatable {
    case none
    case tuningEngaged(targetIndex: Int)
    case nodeActivated(targetIndex: Int, targetID: String)
    case chapterCompleted(metrics: JourneyMetrics)
}

/// Pure, deterministic acoustic puzzle state machine decoupled from SpriteKit & UI.
public struct PuzzleSimulation: Sendable, Equatable {
    public let chapter: ChapterDefinition
    public let vocalProfile: VocalProfile
    public let tonicMIDI: Int
    public private(set) var nodeStates: [TargetNodeState]
    public private(set) var activeTargetIndex: Int
    public private(set) var currentCentsOffset: Double?
    public private(set) var elapsedTime: TimeInterval
    public private(set) var isCompleted: Bool
    public private(set) var bridgeElevation: Double
    public private(set) var currentSteadyHoldSeconds: TimeInterval
    public private(set) var longestSteadyHoldSeconds: TimeInterval
    public private(set) var lastSourceUsed: InputSourceKind

    private var lockedErrorSamples: [Double] = []
    private var totalVoicedSamples: Int = 0
    private var inTuneSamples: Int = 0

    public init(chapter: ChapterDefinition, vocalProfile: VocalProfile = .defaultProfile) {
        self.chapter = chapter
        self.vocalProfile = vocalProfile
        self.tonicMIDI = chapter.resolvedTonicMIDI(using: vocalProfile)
        self.nodeStates = Array(repeating: .locked, count: chapter.targets.count)
        self.activeTargetIndex = 0
        self.currentCentsOffset = nil
        self.elapsedTime = 0
        self.isCompleted = chapter.targets.isEmpty
        self.bridgeElevation = 0
        self.currentSteadyHoldSeconds = 0
        self.longestSteadyHoldSeconds = 0
        self.lastSourceUsed = .touchRibbon
    }

    public var activeTarget: ChapterTarget? {
        guard activeTargetIndex >= 0, activeTargetIndex < chapter.targets.count else {
            return nil
        }
        return chapter.targets[activeTargetIndex]
    }

    public var activeTargetMIDI: Int? {
        activeTarget?.targetMIDI(tonicMIDI: tonicMIDI)
    }

    public var overallProgress: Double {
        guard !nodeStates.isEmpty else { return 1.0 }
        let sum = nodeStates.reduce(0.0) { $0 + $1.progress }
        return sum / Double(nodeStates.count)
    }

    public mutating func reset() {
        nodeStates = Array(repeating: .locked, count: chapter.targets.count)
        activeTargetIndex = 0
        currentCentsOffset = nil
        elapsedTime = 0
        isCompleted = chapter.targets.isEmpty
        bridgeElevation = 0
        currentSteadyHoldSeconds = 0
        longestSteadyHoldSeconds = 0
        lockedErrorSamples.removeAll(keepingCapacity: true)
        totalVoicedSamples = 0
        inTuneSamples = 0
    }

    /// Advances the simulation by `dt` seconds using the latest incoming `PitchFrame`.
    @discardableResult
    public mutating func step(frame: PitchFrame, dt: TimeInterval) -> PuzzleStepEvent {
        guard !isCompleted, dt > 0 else { return .none }
        let clampedDT = min(0.1, dt)
        elapsedTime += clampedDT
        lastSourceUsed = frame.source

        guard let target = activeTarget else {
            isCompleted = true
            return .chapterCompleted(metrics: buildMetrics())
        }

        let targetMIDI = target.targetMIDI(tonicMIDI: tonicMIDI)
        var event: PuzzleStepEvent = .none

        if frame.isVoiced && frame.frequencyHz > 0 {
            totalVoicedSamples += 1
            let cents = MusicalPitch.centsDifference(from: frame.frequencyHz, to: targetMIDI)
            currentCentsOffset = cents
            let absCents = abs(cents)
            let withinPitch = absCents <= target.centsTolerance
            let withinAmplitude = frame.amplitude >= target.minimumAmplitude

            if withinPitch && withinAmplitude {
                inTuneSamples += 1
                lockedErrorSamples.append(absCents)
                currentSteadyHoldSeconds += clampedDT
                longestSteadyHoldSeconds = max(longestSteadyHoldSeconds, currentSteadyHoldSeconds)

                let prevProgress = nodeStates[activeTargetIndex].progress
                if prevProgress == 0 {
                    event = .tuningEngaged(targetIndex: activeTargetIndex)
                }

                let increment = clampedDT / max(0.25, target.holdDuration)
                let newProgress = min(1.0, prevProgress + increment)

                if newProgress >= 1.0 {
                    nodeStates[activeTargetIndex] = .activated
                    let completedIdx = activeTargetIndex
                    let completedID = target.id
                    activeTargetIndex += 1
                    currentSteadyHoldSeconds = 0

                    if activeTargetIndex >= chapter.targets.count {
                        isCompleted = true
                        bridgeElevation = 1.0
                        return .chapterCompleted(metrics: buildMetrics())
                    } else {
                        bridgeElevation = Double(activeTargetIndex) / Double(chapter.targets.count)
                        return .nodeActivated(targetIndex: completedIdx, targetID: completedID)
                    }
                } else {
                    nodeStates[activeTargetIndex] = .resonating(progress: newProgress)
                }
            } else {
                // Gentle decay when drifting slightly outside tolerance
                currentSteadyHoldSeconds = max(0, currentSteadyHoldSeconds - clampedDT * 0.5)
                let decayed = max(0, nodeStates[activeTargetIndex].progress - clampedDT * 0.35)
                nodeStates[activeTargetIndex] = decayed > 0 ? .resonating(progress: decayed) : .locked
            }
        } else {
            currentCentsOffset = nil
            currentSteadyHoldSeconds = 0
            let decayed = max(0, nodeStates[activeTargetIndex].progress - clampedDT * 0.28)
            nodeStates[activeTargetIndex] = decayed > 0 ? .resonating(progress: decayed) : .locked
        }

        bridgeElevation = overallProgress
        return event
    }

    public func buildMetrics() -> JourneyMetrics {
        let meanCents: Double
        if lockedErrorSamples.isEmpty {
            meanCents = 14.0
        } else {
            meanCents = lockedErrorSamples.reduce(0, +) / Double(lockedErrorSamples.count)
        }

        let inTuneRatio: Double
        if totalVoicedSamples == 0 {
            inTuneRatio = 1.0
        } else {
            inTuneRatio = Double(inTuneSamples) / Double(totalVoicedSamples)
        }

        let centsAccuracy = max(0.0, min(1.0, 1.0 - (meanCents / 45.0)))
        let combinedAccuracy = max(0.35, min(1.0, 0.65 * centsAccuracy + 0.35 * inTuneRatio))

        return JourneyMetrics(
            chapterID: chapter.id,
            accuracyScore: combinedAccuracy,
            meanAbsCentsError: meanCents,
            longestSteadyHoldSeconds: longestSteadyHoldSeconds,
            completionSeconds: elapsedTime,
            sourceUsed: lastSourceUsed
        )
    }
}
