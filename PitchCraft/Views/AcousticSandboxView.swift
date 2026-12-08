import PitchCraftCore
import SwiftUI

public struct AcousticSandboxView: View {
    @Bindable public var viewModel: PuzzleViewModel

    @State private var style: HarmonicStyle = .warmLydian
    @State private var scale: MusicalScale = .lydian
    @State private var rootPitchClass: PitchClass = .c
    @State private var harmonicAI = HarmonicAIEngine(rootPitchClass: .c, scale: .lydian, style: .warmLydian)
    @State private var activeMIDI: Double?
    @State private var voicing: HarmonicVoicing?

    public init(viewModel: PuzzleViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PitchCraftTheme.space24) {
                VStack(alignment: .leading, spacing: PitchCraftTheme.space8) {
                    Text("AI Harmonic Studio")
                        .font(PitchCraftTheme.displaySerif(28))
                        .foregroundStyle(PitchCraftTheme.inkPrimary)
                    Text("Real-time counterpoint engine analyzes your live melody and synthesizes voice-led chords with zero parallel fifths.")
                        .font(.body)
                        .foregroundStyle(PitchCraftTheme.inkSecondary)
                }

                // Style & Scale Pickers
                VStack(alignment: .leading, spacing: PitchCraftTheme.space12) {
                    Text("HARMONIC IDIOM")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PitchCraftTheme.inkMuted)
                        .tracking(0.8)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PitchCraftTheme.space8) {
                            ForEach(HarmonicStyle.allCases, id: \.self) { candidate in
                                let selected = style == candidate
                                Button {
                                    style = candidate
                                    scale = candidate.defaultScale
                                    reconfigureAI()
                                } label: {
                                    Text(candidate.displayName)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, PitchCraftTheme.space12)
                                        .frame(minHeight: 40)
                                        .foregroundStyle(selected ? Color(hex: 0xFAF7F0) : PitchCraftTheme.inkPrimary)
                                        .background(
                                            Capsule().fill(selected ? PitchCraftTheme.aegeanTeal : PitchCraftTheme.cardSurface)
                                        )
                                        .overlay(
                                            Capsule().strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: selected ? 0 : 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(spacing: PitchCraftTheme.space8) {
                        ForEach([PitchClass.c, .d, .f, .g, .a], id: \.self) { pc in
                            let selected = rootPitchClass == pc
                            Button {
                                rootPitchClass = pc
                                reconfigureAI()
                            } label: {
                                Text("Key \(pc.name)")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .foregroundStyle(selected ? Color(hex: 0xFAF7F0) : PitchCraftTheme.inkPrimary)
                                    .background(
                                        RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                                            .fill(selected ? PitchCraftTheme.terracotta : PitchCraftTheme.cardSurface)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Live Harmonic Readout Card
                VStack(alignment: .leading, spacing: PitchCraftTheme.space16) {
                    let displayVoicing = voicing ?? initialSampleVoicing
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("CHORD VOICING")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(PitchCraftTheme.inkMuted)
                            Text(displayVoicing.chordSymbol)
                                .font(PitchCraftTheme.displaySerif(32))
                                .foregroundStyle(PitchCraftTheme.inkPrimary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("FUNCTION")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(PitchCraftTheme.inkMuted)
                            Text(displayVoicing.romanNumeral)
                                .font(PitchCraftTheme.telemetryDigits(22, weight: .bold))
                                .foregroundStyle(PitchCraftTheme.aegeanTeal)
                        }
                    }

                    StandingWaveVisualizer(
                        frequencyHz: activeMIDI.map { MusicalPitch.frequency(forMIDINote: $0) } ?? 293.66,
                        amplitude: activeMIDI != nil ? 0.72 : 0.25,
                        centsOffset: 0,
                        isLocked: true,
                        harmonicCount: 4
                    )
                    .frame(height: 68)

                    HStack(spacing: PitchCraftTheme.space12) {
                        let notesString = displayVoicing.accompanimentMIDIs
                            .map { MusicalPitch(midiNote: $0).noteName }
                            .joined(separator: " · ")
                        Label("Voices: \(notesString)", systemImage: "music.note.list")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PitchCraftTheme.inkPrimary)
                        Spacer()
                        Text(String(format: "Motion: %.1f st", displayVoicing.voiceLeadingMotion))
                            .font(PitchCraftTheme.telemetryDigits(12, weight: .semibold))
                            .foregroundStyle(PitchCraftTheme.brassGold)
                    }

                    Text(displayVoicing.rationale)
                        .font(.subheadline)
                        .foregroundStyle(PitchCraftTheme.inkSecondary)
                }
                .padding(PitchCraftTheme.space16)
                .background(
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusLarge, style: .continuous)
                        .fill(PitchCraftTheme.elevatedSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusLarge, style: .continuous)
                        .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
                )

                // Expressive Touch Ribbon driving AI Synthesis
                PitchTargetRibbon(
                    minMIDI: 60 + rootPitchClass.rawValue,
                    maxMIDI: 74 + rootPitchClass.rawValue,
                    scale: scale,
                    rootPitchClass: rootPitchClass,
                    targetMIDIs: Set(scale.midiNotes(rootPitchClass: rootPitchClass, range: (60 + rootPitchClass.rawValue)...(72 + rootPitchClass.rawValue))),
                    activeTargetMIDI: nil,
                    currentMIDI: activeMIDI,
                    onPitchChanged: { midi in
                        activeMIDI = midi
                        let quantized = Int(midi.rounded())
                        let newVoicing = harmonicAI.harmonize(melodyMIDI: quantized)
                        voicing = newVoicing
                        viewModel.synth.updateLeadTone(midiNote: midi, amplitude: 0.68, active: true)
                        viewModel.synth.updateHarmonyBed(voicing: newVoicing, active: true)
                    },
                    onPitchEnded: {
                        activeMIDI = nil
                        viewModel.synth.updateLeadTone(midiNote: 60, amplitude: 0, active: false)
                        viewModel.synth.updateHarmonyBed(voicing: nil, active: false)
                    }
                )
            }
            .padding(PitchCraftTheme.space16)
        }
        .background(PitchCraftTheme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Harmonic Studio")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            viewModel.synth.stopAll()
        }
    }

    private var initialSampleVoicing: HarmonicVoicing {
        var preview = HarmonicAIEngine(rootPitchClass: rootPitchClass, scale: scale, style: style)
        return preview.harmonize(melodyMIDI: 64 + rootPitchClass.rawValue)
    }

    private func reconfigureAI() {
        harmonicAI = HarmonicAIEngine(rootPitchClass: rootPitchClass, scale: scale, style: style)
        voicing = harmonicAI.harmonize(melodyMIDI: Int((activeMIDI ?? Double(64 + rootPitchClass.rawValue)).rounded()))
    }
}
