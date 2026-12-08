import Foundation
import PitchCraftCore

/// Tactile glissando pitch ribbon source enabling silent single-hand & VoiceOver play anywhere.
@MainActor
public final class TouchRibbonInput: PitchInputSource {
    public let sourceKind: InputSourceKind = .touchRibbon
    public private(set) var isRunning: Bool = false

    private let streamPair = AsyncStream<PitchFrame>.makeStream(bufferingPolicy: .bufferingNewest(8))
    public var frames: AsyncStream<PitchFrame> { streamPair.stream }

    private var activeMIDI: Double?
    private var activeAmplitude: Double = 0
    private var startDate = Date()
    private var tickerTask: Task<Void, Never>?

    public init() {}

    public func start() async throws {
        guard !isRunning else { return }
        isRunning = true
        startDate = Date()
        tickerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, self.isRunning else { break }
                let now = Date().timeIntervalSince(self.startDate)
                if let midi = self.activeMIDI {
                    self.streamPair.continuation.yield(
                        .fromContinuousMIDI(
                            midi,
                            amplitude: self.activeAmplitude,
                            confidence: 0.99,
                            timestamp: now,
                            source: .touchRibbon
                        )
                    )
                } else {
                    self.streamPair.continuation.yield(.unvoiced(timestamp: now, source: .touchRibbon))
                }
                try? await Task.sleep(for: .milliseconds(25))
            }
        }
    }

    public func updateTouch(continuousMIDI: Double, amplitude: Double = 0.78) {
        activeMIDI = max(36, min(96, continuousMIDI))
        activeAmplitude = max(0.15, min(1.0, amplitude))
        if isRunning {
            let now = Date().timeIntervalSince(startDate)
            streamPair.continuation.yield(
                .fromContinuousMIDI(
                    activeMIDI ?? 60,
                    amplitude: activeAmplitude,
                    confidence: 0.99,
                    timestamp: now,
                    source: .touchRibbon
                )
            )
        }
    }

    public func releaseTouch() {
        activeMIDI = nil
        activeAmplitude = 0
        if isRunning {
            streamPair.continuation.yield(.unvoiced(timestamp: Date().timeIntervalSince(startDate), source: .touchRibbon))
        }
    }

    public func stop() {
        isRunning = false
        activeMIDI = nil
        activeAmplitude = 0
        tickerTask?.cancel()
        tickerTask = nil
    }
}
