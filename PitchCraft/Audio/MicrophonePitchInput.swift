@preconcurrency import AVFoundation
import Foundation
import PitchCraftCore

private final class MicAudioProcessor: @unchecked Sendable {
    private let frameSize = 2048
    private let hopSize = 1024
    private var ringBuffer: [Float] = []
    private var detector: YINPitchDetector
    private var smoother = PitchSmoother()
    private let continuation: AsyncStream<PitchFrame>.Continuation
    private let processingQueue = DispatchQueue(label: "com.pitchcraft.mic-yin", qos: .userInteractive)

    init(sampleRate: Double, continuation: AsyncStream<PitchFrame>.Continuation) {
        self.detector = YINPitchDetector(configuration: .init(sampleRate: sampleRate, frameSize: 2048))
        self.continuation = continuation
        self.ringBuffer.reserveCapacity(4096)
    }

    func enqueue(samples: [Float], timestamp: TimeInterval) {
        processingQueue.async { [weak self] in
            guard let self else { return }
            self.ringBuffer.append(contentsOf: samples)
            while self.ringBuffer.count >= self.frameSize {
                let window = Array(self.ringBuffer.prefix(self.frameSize))
                let raw = self.detector.detect(samples: window)
                let frame = self.smoother.process(raw, timestamp: timestamp, source: .microphone)
                self.continuation.yield(frame)
                self.ringBuffer.removeFirst(self.hopSize)
            }
        }
    }

    func finish() {
        processingQueue.async { [weak self] in
            self?.ringBuffer.removeAll(keepingCapacity: false)
            self?.smoother.reset()
        }
    }
}

/// Live iPhone Microphone pitch input powered by `AVAudioEngine` + YIN fundamental estimator.
@MainActor
public final class MicrophonePitchInput: PitchInputSource {
    public let sourceKind: InputSourceKind = .microphone
    public private(set) var isRunning: Bool = false

    private let streamPair = AsyncStream<PitchFrame>.makeStream(bufferingPolicy: .bufferingNewest(8))
    public var frames: AsyncStream<PitchFrame> { streamPair.stream }

    private var engine: AVAudioEngine?
    private var processor: MicAudioProcessor?
    private var startDate: Date = Date()

    public init() {}

    public func start() async throws {
        guard !isRunning else { return }

        let granted = await AVAudioApplication.requestRecordPermission()
        guard granted else {
            throw PitchInputError.microphonePermissionDenied
        }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .measurement,
                options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers]
            )
            try session.setPreferredIOBufferDuration(0.02)
            try session.setActive(true)
        } catch {
            throw PitchInputError.audioHardwareUnavailable
        }

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw PitchInputError.audioHardwareUnavailable
        }

        let processor = MicAudioProcessor(sampleRate: format.sampleRate, continuation: streamPair.continuation)
        self.processor = processor
        self.startDate = Date()
        let startRef = self.startDate

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            guard let channelData = buffer.floatChannelData?[0] else { return }
            let count = Int(buffer.frameLength)
            guard count > 0 else { return }
            let copy = Array(UnsafeBufferPointer(start: channelData, count: count))
            let elapsed = Date().timeIntervalSince(startRef)
            processor.enqueue(samples: copy, timestamp: elapsed)
        }

        do {
            try engine.start()
            self.engine = engine
            self.isRunning = true
        } catch {
            inputNode.removeTap(onBus: 0)
            throw PitchInputError.audioHardwareUnavailable
        }
    }

    public func stop() {
        guard isRunning else { return }
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        processor?.finish()
        processor = nil
        isRunning = false
        streamPair.continuation.yield(.unvoiced(source: .microphone))
    }
}
