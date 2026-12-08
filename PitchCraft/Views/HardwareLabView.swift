import PitchCraftCore
import SwiftUI

public struct HardwareLabView: View {
    @Bindable public var viewModel: PuzzleViewModel

    @State private var hole0Covered = true
    @State private var hole1Covered = true
    @State private var hole2Covered = true
    @State private var hole3Covered = true
    @State private var breathPressure: Double = 88
    @State private var pitchBend: Double = 0

    public init(viewModel: PuzzleViewModel) {
        self.viewModel = viewModel
    }

    private var currentKeysMask: UInt8 {
        var mask: UInt8 = 0
        if hole0Covered { mask |= 0b0001 }
        if hole1Covered { mask |= 0b0010 }
        if hole2Covered { mask |= 0b0100 }
        if hole3Covered { mask |= 0b1000 }
        return mask
    }

    private var predictedNoteName: String {
        let midi = BLEPacketCodec.midiNote(forKeysMask: currentKeysMask)
        return MusicalPitch(midiNote: midi).noteName
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PitchCraftTheme.space24) {
                VStack(alignment: .leading, spacing: PitchCraftTheme.space8) {
                    Text("ESP32 Ocarina BLE Lab")
                        .font(PitchCraftTheme.displaySerif(28))
                        .foregroundStyle(PitchCraftTheme.inkPrimary)
                    Text("Connect an ESP32-S3 breath-and-fingering controller over BLE MIDI or test the 8-byte telemetry protocol live with the Virtual Ocarina.")
                        .font(.body)
                        .foregroundStyle(PitchCraftTheme.inkSecondary)
                }

                // CoreBluetooth Scanner Card
                VStack(alignment: .leading, spacing: PitchCraftTheme.space12) {
                    HStack {
                        Label("BLUETOOTH TELEMETRY", systemImage: "antenna.radiowaves.left.and.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PitchCraftTheme.aegeanTeal)
                        Spacer()
                        Text("\(viewModel.hardwareInput.packetsDecodedCount) pkts")
                            .font(PitchCraftTheme.telemetryDigits(12, weight: .semibold))
                            .foregroundStyle(PitchCraftTheme.inkMuted)
                    }

                    Text(viewModel.hardwareInput.bluetoothStateText)
                        .font(.subheadline)
                        .foregroundStyle(PitchCraftTheme.inkPrimary)

                    Button {
                        if viewModel.hardwareInput.isScanning {
                            viewModel.hardwareInput.stopScan()
                        } else {
                            viewModel.hardwareInput.beginBluetoothScan()
                        }
                    } label: {
                        Label(
                            viewModel.hardwareInput.isScanning ? "Stop BLE Scan" : "Scan for ESP32-S3 Ocarina",
                            systemImage: "wave.3.right"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(MonumentSecondaryButtonStyle())

                    if !viewModel.hardwareInput.discoveredDevices.isEmpty {
                        ForEach(viewModel.hardwareInput.discoveredDevices) { device in
                            Button {
                                viewModel.hardwareInput.connect(to: device)
                            } label: {
                                HStack {
                                    Text(device.name)
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text("\(device.rssi) dBm")
                                        .font(PitchCraftTheme.telemetryDigits(12))
                                        .foregroundStyle(PitchCraftTheme.inkMuted)
                                }
                                .padding(PitchCraftTheme.space12)
                                .background(
                                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall)
                                        .fill(PitchCraftTheme.sunkenSurface)
                                )
                            }
                            .buttonStyle(.plain)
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

                // Interactive Virtual 4-Hole Ocarina
                VStack(alignment: .leading, spacing: PitchCraftTheme.space16) {
                    HStack {
                        Text("VIRTUAL 4-HOLE OCARINA")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PitchCraftTheme.inkMuted)
                            .tracking(0.8)
                        Spacer()
                        Text("Fingering: \(predictedNoteName)")
                            .font(PitchCraftTheme.telemetryDigits(16, weight: .bold))
                            .foregroundStyle(PitchCraftTheme.terracotta)
                    }

                    HStack(spacing: PitchCraftTheme.space12) {
                        holeToggleButton(title: "H1", isCovered: $hole0Covered)
                        holeToggleButton(title: "H2", isCovered: $hole1Covered)
                        holeToggleButton(title: "H3", isCovered: $hole2Covered)
                        holeToggleButton(title: "H4", isCovered: $hole3Covered)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Breath Pressure")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Text("\(Int(breathPressure))/127")
                                .font(PitchCraftTheme.telemetryDigits(12, weight: .semibold))
                        }
                        Slider(value: $breathPressure, in: 0...127, step: 1)
                            .tint(PitchCraftTheme.terracotta)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Lip Pitch Bend")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Text(String(format: "%+.2f st", pitchBend / 4096.0))
                                .font(PitchCraftTheme.telemetryDigits(12, weight: .semibold))
                        }
                        Slider(value: $pitchBend, in: -4096...4096, step: 64)
                            .tint(PitchCraftTheme.aegeanTeal)
                    }

                    HStack(spacing: PitchCraftTheme.space12) {
                        Button {
                            emitCurrentVirtualPacket()
                            let midi = Double(BLEPacketCodec.midiNote(forKeysMask: currentKeysMask)) + pitchBend / 4096.0
                            viewModel.synth.playReferenceBell(midiNote: Int(midi.rounded()), duration: 0.75)
                        } label: {
                            Label("Send Packet", systemImage: "paperplane.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(MonumentPrimaryButtonStyle())

                        Button {
                            viewModel.hardwareInput.runVirtualMelodyDemo()
                        } label: {
                            Label("Play C–G–C", systemImage: "music.note")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(MonumentSecondaryButtonStyle())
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

                // 8-Byte Packet Frame Inspector
                VStack(alignment: .leading, spacing: PitchCraftTheme.space8) {
                    Text("8-BYTE BLE PACKET FRAME (XOR VERIFIED)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PitchCraftTheme.inkMuted)
                        .tracking(0.8)

                    Text(viewModel.hardwareInput.lastPacketHex)
                        .font(.system(.callout, design: .monospaced).weight(.semibold))
                        .foregroundStyle(PitchCraftTheme.aegeanTeal)
                        .padding(PitchCraftTheme.space12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall)
                                .fill(PitchCraftTheme.sunkenSurface)
                        )

                    Text("Layout: [0xA5, Ver, Breath(0-127), Keys(4-bit), BendLo, BendHi, Battery%, XOR]")
                        .font(.caption)
                        .foregroundStyle(PitchCraftTheme.inkSecondary)
                }
                .padding(PitchCraftTheme.space16)
                .background(
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                        .fill(PitchCraftTheme.cardSurface)
                )
            }
            .padding(PitchCraftTheme.space16)
        }
        .background(PitchCraftTheme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Hardware Lab")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            syncVirtualControlsFromHardware()
        }
        .onChange(of: viewModel.hardwareInput.packetsDecodedCount) { _, _ in
            syncVirtualControlsFromHardware()
        }
    }

    private func syncVirtualControlsFromHardware() {
        guard viewModel.hardwareInput.packetsDecodedCount > 0 else { return }
        let mask = viewModel.hardwareInput.virtualKeysMask
        hole0Covered = (mask & 0b0001) != 0
        hole1Covered = (mask & 0b0010) != 0
        hole2Covered = (mask & 0b0100) != 0
        hole3Covered = (mask & 0b1000) != 0
        breathPressure = Double(viewModel.hardwareInput.virtualBreathPressure)
        pitchBend = Double(viewModel.hardwareInput.virtualPitchBendRaw)
    }

    private func holeToggleButton(title: String, isCovered: Binding<Bool>) -> some View {
        Button {
            isCovered.wrappedValue.toggle()
            emitCurrentVirtualPacket()
        } label: {
            VStack(spacing: 6) {
                Circle()
                    .fill(isCovered.wrappedValue ? PitchCraftTheme.terracotta : PitchCraftTheme.sunkenSurface)
                    .overlay(
                        Circle().strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1.5)
                    )
                    .frame(width: 34, height: 34)
                Text(title)
                    .font(PitchCraftTheme.telemetryDigits(12, weight: .semibold))
                    .foregroundStyle(PitchCraftTheme.inkPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(
                RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                    .fill(PitchCraftTheme.cardSurface)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ocarina hole \(title)")
        .accessibilityValue(isCovered.wrappedValue ? "Covered" : "Open")
    }

    private func emitCurrentVirtualPacket() {
        viewModel.hardwareInput.emitVirtualPacket(
            breath: UInt8(max(0, min(127, Int(breathPressure.rounded())))),
            keysMask: currentKeysMask,
            pitchBendRaw: Int16(pitchBend.rounded())
        )
    }
}
