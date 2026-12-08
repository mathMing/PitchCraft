import Accelerate
import Foundation

/// Output of single-frame fundamental frequency estimation.
public struct PitchDetectionResult: Sendable, Equatable {
    public let frequencyHz: Double
    public let confidence: Double
    public let rmsAmplitude: Double
    public let isVoiced: Bool

    public init(
        frequencyHz: Double,
        confidence: Double,
        rmsAmplitude: Double,
        isVoiced: Bool
    ) {
        self.frequencyHz = frequencyHz
        self.confidence = confidence
        self.rmsAmplitude = rmsAmplitude
        self.isVoiced = isVoiced
    }

    public static let silence = PitchDetectionResult(
        frequencyHz: 0,
        confidence: 0,
        rmsAmplitude: 0,
        isVoiced: false
    )
}

/// Real-time YIN fundamental frequency estimator (de Cheveigné & Kawahara, 2002)
/// accelerated via `Accelerate` vDSP vector primitives with preallocated scratch buffers.
public struct YINPitchDetector: Sendable {
    public struct Configuration: Sendable, Equatable {
        public var sampleRate: Double
        public var frameSize: Int
        public var minFrequencyHz: Double
        public var maxFrequencyHz: Double
        public var threshold: Double
        public var fallbackThreshold: Double
        public var rmsGate: Double

        public init(
            sampleRate: Double = 44_100,
            frameSize: Int = 2048,
            minFrequencyHz: Double = 75,
            maxFrequencyHz: Double = 1050,
            threshold: Double = 0.15,
            fallbackThreshold: Double = 0.24,
            rmsGate: Double = 0.008
        ) {
            self.sampleRate = sampleRate
            self.frameSize = max(256, frameSize)
            self.minFrequencyHz = minFrequencyHz
            self.maxFrequencyHz = maxFrequencyHz
            self.threshold = threshold
            self.fallbackThreshold = fallbackThreshold
            self.rmsGate = rmsGate
        }
    }

    public var configuration: Configuration

    // Preallocated scratch buffers to avoid allocations on the audio processing path.
    private var differenceScratch: [Float]
    private var cmndScratch: [Float]
    private var diffVectorScratch: [Float]

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        let halfSize = max(128, configuration.frameSize / 2)
        self.differenceScratch = [Float](repeating: 0, count: halfSize)
        self.cmndScratch = [Float](repeating: 0, count: halfSize)
        self.diffVectorScratch = [Float](repeating: 0, count: halfSize)
    }

    /// Estimates fundamental frequency from an audio sample buffer.
    public mutating func detect(samples: [Float]) -> PitchDetectionResult {
        samples.withUnsafeBufferPointer { buffer in
            detect(samples: buffer)
        }
    }

    /// Zero-allocation YIN inference over an unsafe buffer pointer.
    public mutating func detect(samples: UnsafeBufferPointer<Float>) -> PitchDetectionResult {
        let count = samples.count
        guard count >= 256, let baseAddress = samples.baseAddress else {
            return .silence
        }

        // Compute RMS level for silence rejection.
        var rms: Float = 0
        vDSP_rmsqv(baseAddress, 1, &rms, vDSP_Length(count))
        let rmsDouble = Double(rms)
        guard rmsDouble.isFinite, rmsDouble >= configuration.rmsGate else {
            return PitchDetectionResult(
                frequencyHz: 0,
                confidence: 0,
                rmsAmplitude: rmsDouble.isFinite ? rmsDouble : 0,
                isVoiced: false
            )
        }

        let halfWindow = count / 2
        ensureScratchCapacity(halfWindow)

        let minLag = max(2, Int(floor(configuration.sampleRate / configuration.maxFrequencyHz)))
        let maxLag = min(halfWindow - 2, Int(ceil(configuration.sampleRate / configuration.minFrequencyHz)))
        guard maxLag > minLag + 2 else {
            return PitchDetectionResult(
                frequencyHz: 0,
                confidence: 0,
                rmsAmplitude: rmsDouble,
                isVoiced: false
            )
        }

        // Step 1 & 2: Difference function d(tau) = sum_{j=0}^{W-1} (x[j] - x[j + tau])^2
        let windowLen = vDSP_Length(halfWindow)
        differenceScratch[0] = 0
        cmndScratch[0] = 1.0

        var runningSum: Double = 0
        for tau in 1...maxLag {
            var sumSq: Float = 0
            diffVectorScratch.withUnsafeMutableBufferPointer { scratchPtr in
                guard let scratchBase = scratchPtr.baseAddress else { return }
                vDSP_vsub(baseAddress + tau, 1, baseAddress, 1, scratchBase, 1, windowLen)
                vDSP_svesq(scratchBase, 1, &sumSq, windowLen)
            }
            let diffVal = Double(sumSq)
            differenceScratch[tau] = sumSq
            runningSum += diffVal

            // Step 3: Cumulative mean normalized difference function (CMNDF)
            if runningSum > 1e-12 {
                cmndScratch[tau] = Float((diffVal * Double(tau)) / runningSum)
            } else {
                cmndScratch[tau] = 1.0
            }
        }

        // Step 4: Absolute threshold search for first local minimum within [minLag, maxLag]
        var chosenTau: Int?
        var tau = minLag
        let thresholdFloat = Float(configuration.threshold)
        while tau <= maxLag {
            if cmndScratch[tau] < thresholdFloat {
                while tau + 1 <= maxLag && cmndScratch[tau + 1] < cmndScratch[tau] {
                    tau += 1
                }
                chosenTau = tau
                break
            }
            tau += 1
        }

        // Fallback to global minimum inside valid vocal lag range if strong periodicity exists
        if chosenTau == nil {
            var bestTau = minLag
            var bestVal = cmndScratch[minLag]
            for candidate in (minLag + 1)...maxLag {
                if cmndScratch[candidate] < bestVal {
                    bestVal = cmndScratch[candidate]
                    bestTau = candidate
                }
            }
            if Double(bestVal) <= configuration.fallbackThreshold {
                chosenTau = bestTau
            }
        }

        guard let lag = chosenTau else {
            return PitchDetectionResult(
                frequencyHz: 0,
                confidence: 0,
                rmsAmplitude: rmsDouble,
                isVoiced: false
            )
        }

        // Step 5: Parabolic interpolation for sub-sample lag accuracy
        let refinedTau = parabolicInterpolation(lag: lag, upperBound: maxLag)
        guard refinedTau > 0 else {
            return PitchDetectionResult(
                frequencyHz: 0,
                confidence: 0,
                rmsAmplitude: rmsDouble,
                isVoiced: false
            )
        }

        let detectedHz = configuration.sampleRate / refinedTau
        guard detectedHz >= configuration.minFrequencyHz * 0.9,
              detectedHz <= configuration.maxFrequencyHz * 1.1 else {
            return PitchDetectionResult(
                frequencyHz: 0,
                confidence: 0,
                rmsAmplitude: rmsDouble,
                isVoiced: false
            )
        }

        let confidence = max(0.0, min(1.0, 1.0 - Double(cmndScratch[lag])))
        return PitchDetectionResult(
            frequencyHz: detectedHz,
            confidence: confidence,
            rmsAmplitude: rmsDouble,
            isVoiced: true
        )
    }

    private mutating func ensureScratchCapacity(_ halfWindow: Int) {
        if differenceScratch.count < halfWindow {
            differenceScratch = [Float](repeating: 0, count: halfWindow)
        }
        if cmndScratch.count < halfWindow {
            cmndScratch = [Float](repeating: 0, count: halfWindow)
        }
        if diffVectorScratch.count < halfWindow {
            diffVectorScratch = [Float](repeating: 0, count: halfWindow)
        }
    }

    private func parabolicInterpolation(lag: Int, upperBound: Int) -> Double {
        guard lag > 1, lag < upperBound else { return Double(lag) }
        let s0 = Double(cmndScratch[lag - 1])
        let s1 = Double(cmndScratch[lag])
        let s2 = Double(cmndScratch[lag + 1])
        let denominator = 2.0 * (s0 - 2.0 * s1 + s2)
        guard abs(denominator) > 1e-9 else { return Double(lag) }
        let shift = (s0 - s2) / denominator
        let clampedShift = max(-0.5, min(0.5, shift))
        return Double(lag) + clampedShift
    }
}
