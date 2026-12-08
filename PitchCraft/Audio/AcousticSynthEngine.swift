import AVFoundation
import Foundation
import os
import PitchCraftCore

private struct SendableAudioBuffer: @unchecked Sendable {
    let data: UnsafeMutablePointer<Float>
    let count: Int
}

private struct SynthVoiceState: Sendable {
    var phase1: Double = 0
    var phase2: Double = 0
    var frequencyHz: Double = 440
    var currentGain: Double = 0
    var targetGain: Double = 0
}

private struct SynthRenderState: Sendable {
    var sampleRate: Double = 44_100
    var leadVoice = SynthVoiceState()
    var bellVoice = SynthVoiceState()
    var bellRemainingSamples: Int = 0
    var harmonyVoices: [SynthVoiceState] = [SynthVoiceState(), SynthVoiceState(), SynthVoiceState()]
    var isMuted: Bool = false
}

/// Low-latency, zero-allocation real-time polyphonic audio synthesizer built on `AVAudioSourceNode`.
/// Renders warm harmonic reference bells, Touch Ribbon lead tones, and 3-voice AI counterpoint beds.
@MainActor
public final class AcousticSynthEngine {
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private let renderLock = OSAllocatedUnfairLock(initialState: SynthRenderState())
    private var isStarted = false
    private var bellTask: Task<Void, Never>?

    public var isMuted: Bool = false {
        didSet {
            let muted = isMuted
            renderLock.withLock { state in
                state.isMuted = muted
            }
        }
    }

    public init() {}

    public func ensureStarted() {
        guard !isStarted else { return }
        // Avoid crashing on headless tests or restricted audio environments
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP, .mixWithOthers])
        try? session.setActive(true)

        let engine = AVAudioEngine()
        let outputFormat = engine.outputNode.outputFormat(forBus: 0)
        guard outputFormat.sampleRate > 0, outputFormat.channelCount > 0 else {
            return
        }

        let sampleRate = outputFormat.sampleRate
        renderLock.withLock { state in
            state.sampleRate = sampleRate
        }

        let lock = self.renderLock
        let renderFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let node = AVAudioSourceNode(format: renderFormat) { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let buffer = ablPointer.first,
                  let data = buffer.mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }

            let count = Int(frameCount)
            let outBuffer = SendableAudioBuffer(data: data, count: count)
            lock.withLock { state in
                let sr = max(8000.0, state.sampleRate)
                let twoPi = 2.0 * Double.pi
                let smoothing = 0.0025

                for i in 0..<outBuffer.count {
                    if state.isMuted {
                        outBuffer.data[i] = 0
                        continue
                    }

                    // 1. Lead Touch / Demo Voice (warm triangle-sine hybrid)
                    state.leadVoice.currentGain += smoothing * (state.leadVoice.targetGain - state.leadVoice.currentGain)
                    var sample = 0.0
                    if state.leadVoice.currentGain > 0.0001 {
                        let inc1 = twoPi * state.leadVoice.frequencyHz / sr
                        state.leadVoice.phase1 = (state.leadVoice.phase1 + inc1).truncatingRemainder(dividingBy: twoPi)
                        state.leadVoice.phase2 = (state.leadVoice.phase2 + inc1 * 2.0).truncatingRemainder(dividingBy: twoPi)
                        let fund = sin(state.leadVoice.phase1)
                        let harm2 = 0.22 * sin(state.leadVoice.phase2)
                        sample += (fund + harm2) * state.leadVoice.currentGain * 0.24
                    }

                    // 2. Reference Acoustic Bell
                    if state.bellRemainingSamples > 0 {
                        state.bellRemainingSamples -= 1
                        state.bellVoice.currentGain *= 0.99982
                        let inc1 = twoPi * state.bellVoice.frequencyHz / sr
                        state.bellVoice.phase1 = (state.bellVoice.phase1 + inc1).truncatingRemainder(dividingBy: twoPi)
                        state.bellVoice.phase2 = (state.bellVoice.phase2 + inc1 * 2.0).truncatingRemainder(dividingBy: twoPi)
                        let bellSample = sin(state.bellVoice.phase1) + 0.30 * sin(state.bellVoice.phase2)
                        sample += bellSample * state.bellVoice.currentGain * 0.26
                    } else {
                        state.bellVoice.currentGain *= 0.995
                    }

                    // 3. 3-Voice AI Harmonic Bed (soft warm pad)
                    for v in 0..<state.harmonyVoices.count {
                        state.harmonyVoices[v].currentGain += (smoothing * 0.45) * (state.harmonyVoices[v].targetGain - state.harmonyVoices[v].currentGain)
                        if state.harmonyVoices[v].currentGain > 0.0001 {
                            let inc = twoPi * state.harmonyVoices[v].frequencyHz / sr
                            state.harmonyVoices[v].phase1 = (state.harmonyVoices[v].phase1 + inc).truncatingRemainder(dividingBy: twoPi)
                            sample += sin(state.harmonyVoices[v].phase1) * state.harmonyVoices[v].currentGain * 0.11
                        }
                    }

                    // Soft saturation clipper
                    outBuffer.data[i] = Float(tanh(sample))
                }
            }
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: renderFormat)
        do {
            try engine.start()
            self.engine = engine
            self.sourceNode = node
            self.isStarted = true
        } catch {
            // Silently ignore if simulator audio device is temporarily busy
        }
    }

    public func updateLeadTone(midiNote: Double, amplitude: Double, active: Bool) {
        ensureStarted()
        let hz = MusicalPitch.frequency(forMIDINote: midiNote)
        let clampedAmp = max(0.0, min(1.0, amplitude))
        renderLock.withLock { state in
            state.leadVoice.frequencyHz = hz
            state.leadVoice.targetGain = active ? clampedAmp : 0
        }
    }

    public func updateHarmonyBed(voicing: HarmonicVoicing?, active: Bool) {
        ensureStarted()
        renderLock.withLock { state in
            guard active, let voicing else {
                for i in 0..<state.harmonyVoices.count {
                    state.harmonyVoices[i].targetGain = 0
                }
                return
            }
            for i in 0..<state.harmonyVoices.count {
                if i < voicing.accompanimentMIDIs.count {
                    state.harmonyVoices[i].frequencyHz = MusicalPitch.frequency(forMIDINote: Double(voicing.accompanimentMIDIs[i]))
                    state.harmonyVoices[i].targetGain = i == 0 ? 0.85 : 0.65
                } else {
                    state.harmonyVoices[i].targetGain = 0
                }
            }
        }
    }

    public func playReferenceBell(midiNote: Int, duration: TimeInterval = 1.1) {
        ensureStarted()
        let hz = MusicalPitch.frequency(forMIDINote: Double(midiNote))
        renderLock.withLock { state in
            state.bellVoice.frequencyHz = hz
            state.bellVoice.currentGain = 0.95
            state.bellRemainingSamples = Int(duration * state.sampleRate)
        }
    }

    public func playSequence(midiNotes: [Int], stepDuration: TimeInterval = 0.42) {
        bellTask?.cancel()
        bellTask = Task { @MainActor [weak self] in
            for note in midiNotes {
                if Task.isCancelled { break }
                self?.playReferenceBell(midiNote: note, duration: stepDuration * 1.4)
                try? await Task.sleep(for: .milliseconds(Int(stepDuration * 1000)))
            }
        }
    }

    public func playUnlockChime(tonicMIDI: Int) {
        playSequence(midiNotes: [tonicMIDI, tonicMIDI + 4, tonicMIDI + 7, tonicMIDI + 12], stepDuration: 0.14)
    }

    public func stopAll() {
        bellTask?.cancel()
        renderLock.withLock { state in
            state.leadVoice.targetGain = 0
            state.bellRemainingSamples = 0
            for i in 0..<state.harmonyVoices.count {
                state.harmonyVoices[i].targetGain = 0
            }
        }
    }
}
