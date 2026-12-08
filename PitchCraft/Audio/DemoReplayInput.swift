import Foundation
import PitchCraftCore

/// Deterministic acoustic demonstration source that plays a musical chapter performance
/// with gentle natural vibrato—useful for stage demos, Accessibility verification, and silent testing.
@MainActor
public final class DemoReplayInput: PitchInputSource {
    public let sourceKind: InputSourceKind = .demoReplay
    public private(set) var isRunning: Bool = false

    private let streamPair = AsyncStream<PitchFrame>.makeStream(bufferingPolicy: .bufferingNewest(8))
    public var frames: AsyncStream<PitchFrame> { streamPair.stream }

    private var scriptMIDIs: [Int] = [60, 67]
    private var stepHoldSeconds: TimeInterval = 1.25
    private var loopPlayback: Bool = false
    private var replayTask: Task<Void, Never>?

    public init() {}

    public func configure(chapter: ChapterDefinition, tonicMIDI: Int, loop: Bool = false) {
        self.scriptMIDIs = chapter.targets.map { $0.targetMIDI(tonicMIDI: tonicMIDI) }
        let maxHold = chapter.targets.map(\.holdDuration).max() ?? 0.9
        self.stepHoldSeconds = maxHold + 0.35
        self.loopPlayback = loop
    }

    public func start() async throws {
        stop()
        isRunning = true
        let notes = scriptMIDIs
        let hold = stepHoldSeconds
        let shouldLoop = loopPlayback

        replayTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let startDate = Date()
            repeat {
                for note in notes {
                    if Task.isCancelled || !self.isRunning { return }
                    let stepStart = Date()
                    while Date().timeIntervalSince(stepStart) < hold {
                        if Task.isCancelled || !self.isRunning { return }
                        let t = Date().timeIntervalSince(startDate)
                        // Natural 5 Hz subtle vocal vibrato (±4 cents)
                        let vibratoSemitones = 0.04 * sin(2.0 * .pi * 5.0 * t)
                        self.streamPair.continuation.yield(
                            .fromContinuousMIDI(
                                Double(note) + vibratoSemitones,
                                amplitude: 0.78,
                                confidence: 0.97,
                                timestamp: t,
                                source: .demoReplay
                            )
                        )
                        try? await Task.sleep(for: .milliseconds(30))
                    }
                    // Brief breath separation between target notes
                    self.streamPair.continuation.yield(.unvoiced(timestamp: Date().timeIntervalSince(startDate), source: .demoReplay))
                    try? await Task.sleep(for: .milliseconds(160))
                }
            } while shouldLoop && !Task.isCancelled && self.isRunning

            self.isRunning = false
        }
    }

    public func stop() {
        isRunning = false
        replayTask?.cancel()
        replayTask = nil
    }
}
