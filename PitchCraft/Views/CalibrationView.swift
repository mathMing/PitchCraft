import PitchCraftCore
import SwiftUI

public struct CalibrationView: View {
    @Bindable public var viewModel: PuzzleViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var calibrator = VocalRangeCalibrator()
    @State private var isListening = false
    @State private var latestNoteName = "—"
    @State private var latestHz = 0.0
    @State private var statusMessage = "Hum your comfortable low and high anchor tones, or pick a vocal preset below."
    @State private var micTask: Task<Void, Never>?

    public init(viewModel: PuzzleViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PitchCraftTheme.space24) {
                VStack(alignment: .leading, spacing: PitchCraftTheme.space8) {
                    Text("Vocal & Instrument Calibration")
                        .font(PitchCraftTheme.displaySerif(28))
                        .foregroundStyle(PitchCraftTheme.inkPrimary)

                    Text("Every chapter transposes automatically around your natural comfort zone so puzzles never strain your voice.")
                        .font(.body)
                        .foregroundStyle(PitchCraftTheme.inkSecondary)
                }

                // Live Pitch Capture Card
                VStack(spacing: PitchCraftTheme.space16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("CURRENT REGISTER")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(PitchCraftTheme.inkMuted)
                            Text("\(viewModel.vocalProfile.lowestPitch.noteName) — \(viewModel.vocalProfile.highestPitch.noteName)")
                                .font(PitchCraftTheme.telemetryDigits(22, weight: .bold))
                                .foregroundStyle(PitchCraftTheme.inkPrimary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("SAMPLES")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(PitchCraftTheme.inkMuted)
                            Text("\(calibrator.sampleCount)")
                                .font(PitchCraftTheme.telemetryDigits(20, weight: .bold))
                                .foregroundStyle(PitchCraftTheme.aegeanTeal)
                        }
                    }

                    StandingWaveVisualizer(
                        frequencyHz: latestHz > 0 ? latestHz : 240,
                        amplitude: isListening ? 0.65 : 0.14,
                        centsOffset: 0,
                        isLocked: calibrator.sampleCount >= 12,
                        harmonicCount: 2
                    )
                    .frame(height: 64)

                    HStack {
                        Text("Detected: \(latestNoteName)")
                            .font(PitchCraftTheme.telemetryDigits(15, weight: .semibold))
                            .foregroundStyle(PitchCraftTheme.terracotta)
                        Spacer()
                        if latestHz > 0 {
                            Text(String(format: "%.1f Hz", latestHz))
                                .font(PitchCraftTheme.telemetryDigits(14))
                                .foregroundStyle(PitchCraftTheme.inkSecondary)
                        }
                    }

                    Text(statusMessage)
                        .font(.subheadline)
                        .foregroundStyle(PitchCraftTheme.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: PitchCraftTheme.space12) {
                        Button {
                            toggleCalibrationListening()
                        } label: {
                            Label(
                                isListening ? "Stop Listening" : "Measure Live Voice",
                                systemImage: isListening ? "stop.fill" : "mic.fill"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(MonumentPrimaryButtonStyle(tint: isListening ? PitchCraftTheme.crimsonDrift : PitchCraftTheme.terracotta))

                        if calibrator.sampleCount >= 3 {
                            Button {
                                finalizeCapturedCalibration()
                            } label: {
                                Label("Apply", systemImage: "checkmark")
                            }
                            .buttonStyle(MonumentPrimaryButtonStyle(tint: PitchCraftTheme.sageLock))
                        }
                    }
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

                // Quick Presets (Accessible for Simulator, Silent Environments, or Whistle/Ocarina)
                VStack(alignment: .leading, spacing: PitchCraftTheme.space12) {
                    Text("QUICK INSTRUMENT & VOCAL PRESETS")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PitchCraftTheme.inkMuted)
                        .tracking(0.9)

                    presetButton(
                        title: "Bass / Baritone Voice",
                        subtitle: "G2 – D4 (Tonic near C3)",
                        profile: VocalProfile(lowestMIDI: 43, highestMIDI: 62, comfortableCenterMIDI: 52, calibratedAt: Date())
                    )
                    presetButton(
                        title: "Tenor / Alto Voice",
                        subtitle: "A3 – C5 (Tonic near C4)",
                        profile: VocalProfile(lowestMIDI: 57, highestMIDI: 72, comfortableCenterMIDI: 64, calibratedAt: Date())
                    )
                    presetButton(
                        title: "Soprano / Whistle / C-Ocarina",
                        subtitle: "C4 – G5 (Tonic near F4)",
                        profile: VocalProfile(lowestMIDI: 60, highestMIDI: 79, comfortableCenterMIDI: 69, calibratedAt: Date())
                    )
                }
            }
            .padding(PitchCraftTheme.space16)
        }
        .background(PitchCraftTheme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Calibration")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            stopCalibrationListening()
        }
    }

    private func presetButton(title: String, subtitle: String, profile: VocalProfile) -> some View {
        Button {
            viewModel.applyCalibratedProfile(profile)
            statusMessage = "Applied \(title) tuning profile."
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PitchCraftTheme.inkPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(PitchCraftTheme.inkSecondary)
                }
                Spacer()
                Image(systemName: "checkmark.circle")
                    .font(.title3)
                    .foregroundStyle(PitchCraftTheme.aegeanTeal)
            }
            .padding(PitchCraftTheme.space12)
            .frame(minHeight: 54)
            .background(
                RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                    .fill(PitchCraftTheme.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                    .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func toggleCalibrationListening() {
        if isListening {
            stopCalibrationListening()
            return
        }
        calibrator.reset()
        micTask?.cancel()
        micTask = Task { @MainActor in
            do {
                try await viewModel.micInput.start()
                isListening = true
                statusMessage = "Listening... hum steadily from low to comfortable high."
                for await frame in viewModel.micInput.frames {
                    if Task.isCancelled || !isListening { break }
                    if frame.isVoiced {
                        calibrator.ingest(frame)
                        latestNoteName = frame.nearestPitch?.noteName ?? "—"
                        latestHz = frame.frequencyHz
                    }
                }
            } catch {
                isListening = false
                statusMessage = error.localizedDescription
            }
        }
    }

    private func stopCalibrationListening() {
        isListening = false
        micTask?.cancel()
        micTask = nil
        viewModel.micInput.stop()
    }

    private func finalizeCapturedCalibration() {
        stopCalibrationListening()
        let profile = calibrator.buildProfile()
        viewModel.applyCalibratedProfile(profile)
        statusMessage = "Saved calibrated range \(profile.lowestPitch.noteName)–\(profile.highestPitch.noteName)."
    }
}
