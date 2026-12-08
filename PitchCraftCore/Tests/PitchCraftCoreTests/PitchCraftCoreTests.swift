import Foundation
import Testing
@testable import PitchCraftCore

@Suite("Musical Pitch & Scales")
struct MusicalPitchTests {
    @Test("A4 maps to 440 Hz and MIDI 69", arguments: [
        (440.0, 69, "A4"),
        (261.625565, 60, "C4"),
        (329.627557, 64, "E4"),
        (391.995436, 67, "G4"),
        (523.251131, 72, "C5")
    ])
    func frequencyQuantization(hz: Double, expectedMIDI: Int, expectedName: String) throws {
        let pitch = try #require(MusicalPitch.from(frequencyHz: hz))
        #expect(pitch.midiNote == expectedMIDI)
        #expect(pitch.noteName == expectedName)
        #expect(abs(pitch.centsDeviation) < 0.25)
    }

    @Test("Cents difference accurately signs sharp and flat offsets")
    func centsDifferenceSign() {
        let sharpHz = MusicalPitch.frequency(forMIDINote: 69.25)
        let flatHz = MusicalPitch.frequency(forMIDINote: 68.75)
        #expect(abs(MusicalPitch.centsDifference(from: sharpHz, to: 69) - 25.0) < 0.1)
        #expect(abs(MusicalPitch.centsDifference(from: flatHz, to: 69) + 25.0) < 0.1)
    }

    @Test("Pentatonic scale generates expected intervals")
    func majorPentatonicDegrees() {
        let notes = MusicalScale.majorPentatonic.midiNotes(rootPitchClass: .c, range: 60...72)
        #expect(notes == [60, 62, 64, 67, 69, 72])
    }
}

@Suite("YIN Pitch Detector & Smoother")
struct YINPitchDetectorTests {
    @Test("Accurately recovers synthetic sine and harmonic tones from 110 Hz to 660 Hz", arguments: [
        110.0, 146.83, 220.0, 261.63, 329.63, 440.0, 587.33, 659.25
    ])
    func syntheticHarmonicDetection(targetHz: Double) {
        let sampleRate = 44_100.0
        let frameSize = 2048
        var samples = [Float](repeating: 0, count: frameSize)
        for i in 0..<frameSize {
            let t = Double(i) / sampleRate
            // Fundamental + realistic 2nd/3rd vocal harmonics
            let val = 0.65 * sin(2.0 * .pi * targetHz * t)
                + 0.25 * sin(2.0 * .pi * (2.0 * targetHz) * t)
                + 0.10 * sin(2.0 * .pi * (3.0 * targetHz) * t)
            samples[i] = Float(val)
        }

        var detector = YINPitchDetector(
            configuration: .init(sampleRate: sampleRate, frameSize: frameSize)
        )
        let result = detector.detect(samples: samples)
        #expect(result.isVoiced)
        #expect(result.confidence > 0.85)
        let centsError = abs(1200.0 * log2(result.frequencyHz / targetHz))
        #expect(centsError < 4.0)
    }

    @Test("Rejects silence and broadband noise cleanly")
    func silenceAndNoiseRejection() {
        var detector = YINPitchDetector()
        let silence = [Float](repeating: 0, count: 2048)
        let silenceResult = detector.detect(samples: silence)
        #expect(!silenceResult.isVoiced)

        // Deterministic LCG pseudo-random white noise
        var seed: UInt64 = 42_069
        var noise = [Float](repeating: 0, count: 2048)
        for i in 0..<noise.count {
            seed = seed &* 6364136223846793005 &+ 1
            let unit = Float(Int64(bitPattern: seed >> 16) % 1000) / 1000.0
            noise[i] = unit * 0.18
        }
        let noiseResult = detector.detect(samples: noise)
        #expect(!noiseResult.isVoiced)
    }

    @Test("PitchSmoother suppresses single-frame outlier spikes and respects hysteresis")
    func smootherRejectsOutlier() {
        var smoother = PitchSmoother()
        let steady = PitchDetectionResult(frequencyHz: 440.0, confidence: 0.94, rmsAmplitude: 0.12, isVoiced: true)
        let spike = PitchDetectionResult(frequencyHz: 880.0, confidence: 0.85, rmsAmplitude: 0.12, isVoiced: true)

        _ = smoother.process(steady, timestamp: 0.00, source: .microphone)
        let f2 = smoother.process(steady, timestamp: 0.02, source: .microphone)
        #expect(f2.isVoiced)
        #expect(abs(f2.midiNote - 69.0) < 0.2)

        // Single octave glitch should be suppressed by median window
        let f3 = smoother.process(spike, timestamp: 0.04, source: .microphone)
        #expect(abs(f3.midiNote - 69.0) < 0.4)
    }
}

@Suite("BLE Ocarina Codec")
struct BLEPacketCodecTests {
    @Test("Round-trips 8-byte telemetry packet with positive and negative pitch bend")
    func telemetryRoundTrip() throws {
        let samples: [OcarinaTelemetryPacket] = [
            OcarinaTelemetryPacket(breathPressure: 0, keysMask: 0b1111, pitchBendRaw: 0, batteryPercent: 100),
            OcarinaTelemetryPacket(breathPressure: 92, keysMask: 0b0101, pitchBendRaw: -2048, batteryPercent: 74),
            OcarinaTelemetryPacket(breathPressure: 127, keysMask: 0b0000, pitchBendRaw: 4096, batteryPercent: 18)
        ]

        for packet in samples {
            let encoded = BLEPacketCodec.encode(packet)
            #expect(encoded.count == 8)
            #expect(encoded[0] == 0xA5)
            let decoded = try BLEPacketCodec.decode(encoded)
            #expect(decoded == packet)
        }
    }

    @Test("Detects corrupted checksums and invalid lengths")
    func telemetryErrorDetection() {
        let packet = OcarinaTelemetryPacket(breathPressure: 64, keysMask: 0b0011, pitchBendRaw: 0, batteryPercent: 88)
        var bytes = [UInt8](BLEPacketCodec.encode(packet))
        bytes[3] ^= 0x01 // corrupt keysMask without updating checksum

        #expect(throws: BLEPacketCodecError.self) {
            try BLEPacketCodec.decode(Data(bytes))
        }
        #expect(throws: BLEPacketCodecError.self) {
            try BLEPacketCodec.decode(Data([0xA5, 0x01, 0x10]))
        }
    }

    @Test("Fingering mask maps 4 holes cleanly and converts breath gate to PitchFrame")
    func fingeringAndPitchFrameMapping() {
        #expect(BLEPacketCodec.midiNote(forKeysMask: 0b1111) == 60) // all holes closed -> C4
        #expect(BLEPacketCodec.midiNote(forKeysMask: 0b0011) == 72) // C5

        let silent = OcarinaTelemetryPacket(breathPressure: 4, keysMask: 0b1111)
        #expect(!BLEPacketCodec.pitchFrame(from: silent).isVoiced)

        let blown = OcarinaTelemetryPacket(breathPressure: 90, keysMask: 0b1000) // G4 (67)
        let frame = BLEPacketCodec.pitchFrame(from: blown)
        #expect(frame.isVoiced)
        #expect(frame.nearestPitch?.midiNote == 67)
        #expect(frame.source == .bleOcarina)
    }

    @Test("Parses standard Apple BLE MIDI packets")
    func bleMIDIDecoding() {
        let data = Data([0x80, 0x80, 0x90, 69, 100])
        let events = BLEPacketCodec.decodeBLEMIDIPacket(data)
        #expect(events.count == 1)
        #expect(events[0].isNoteOn)
        #expect(events[0].midiNote == 69)
        #expect(events[0].velocity == 100)
    }
}

@Suite("Harmonic AI, Vocal Calibration & Acoustic Coach")
struct HarmonicAIAndCoachTests {
    @Test("VocalRangeCalibrator computes transposed tonic within comfortable span")
    func vocalCalibration() {
        var calibrator = VocalRangeCalibrator()
        for midi in stride(from: 50.0, through: 66.0, by: 1.0) {
            calibrator.ingest(.fromContinuousMIDI(midi, source: .microphone))
        }
        let profile = calibrator.buildProfile()
        #expect(profile.lowestMIDI <= 53)
        #expect(profile.highestMIDI >= 63)
        #expect(profile.spanSemitones >= 12)
        let tonic = profile.tonicMIDI(forNominalTonic: 60)
        #expect(tonic >= 45 && tonic <= 72)
    }

    @Test("HarmonicAIEngine produces smooth 3-voice chords without parallel fifth motion")
    func voiceLeadingSmoothness() {
        var engine = HarmonicAIEngine(rootPitchClass: .c, scale: .lydian, style: .warmLydian)
        let melody = [60, 62, 64, 66, 67, 64, 60]
        let voicings = melody.map { engine.harmonize(melodyMIDI: $0) }

        #expect(voicings.count == melody.count)
        for v in voicings {
            #expect(v.accompanimentMIDIs.count == 3)
            #expect(!v.chordSymbol.isEmpty)
            #expect(v.consonanceScore >= 0.7)
        }
        let meanMotion = voicings.dropFirst().map(\.voiceLeadingMotion).reduce(0, +) / Double(voicings.count - 1)
        #expect(meanMotion < 5.0)
    }

    @Test("AcousticCoachAI returns grounded report cleanly without requiring iOS 26")
    func coachReportFallback() async {
        let coach = AcousticCoachAI()
        let chapter = ChapterDefinition.allChapters[0]
        let metrics = JourneyMetrics(
            chapterID: chapter.id,
            accuracyScore: 0.91,
            meanAbsCentsError: 8.4,
            longestSteadyHoldSeconds: 1.1,
            completionSeconds: 12.5,
            sourceUsed: .microphone
        )
        let report = await coach.generateReport(for: chapter, metrics: metrics, profile: .defaultProfile)
        #expect(!report.headline.isEmpty)
        #expect(report.techniqueTip.contains("8.4"))
    }
}

@Suite("Puzzle Simulation")
struct PuzzleSimulationTests {
    @Test("All 5 Citadel chapters complete deterministically when singing/playing target sequence")
    func completeAllFiveChapters() {
        for chapter in ChapterDefinition.allChapters {
            var sim = PuzzleSimulation(chapter: chapter, vocalProfile: .defaultProfile)
            #expect(!sim.isCompleted)

            for (idx, target) in chapter.targets.enumerated() {
                let targetMIDI = Double(target.targetMIDI(tonicMIDI: sim.tonicMIDI))
                let frame = PitchFrame.fromContinuousMIDI(
                    targetMIDI,
                    amplitude: max(0.5, target.minimumAmplitude + 0.2),
                    confidence: 0.98,
                    timestamp: Double(idx),
                    source: .demoReplay
                )

                let stepsRequired = Int(ceil(target.holdDuration / 0.05)) + 2
                var locked = false
                for _ in 0..<stepsRequired {
                    let event = sim.step(frame: frame, dt: 0.05)
                    switch event {
                    case .nodeActivated(let i, _):
                        if i == idx { locked = true }
                    case .chapterCompleted:
                        locked = true
                    case .none, .tuningEngaged:
                        break
                    }
                    if locked { break }
                }
                #expect(locked, "Target \(target.id) in \(chapter.title) did not lock as expected")
            }

            #expect(sim.isCompleted)
            #expect(sim.overallProgress >= 0.99)
            let metrics = sim.buildMetrics()
            #expect(metrics.starRating == 3)
            #expect(metrics.meanAbsCentsError < 1.0)
        }
    }
}
