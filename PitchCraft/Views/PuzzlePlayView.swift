import PitchCraftCore
import SpriteKit
import SwiftUI

public struct PuzzlePlayView: View {
    @Bindable public var viewModel: PuzzleViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    public init(viewModel: PuzzleViewModel) {
        self.viewModel = viewModel
    }

    private var chapter: ChapterDefinition { viewModel.currentChapter }

    private var targetMIDIsSet: Set<Int> {
        Set(chapter.targets.map { $0.targetMIDI(tonicMIDI: viewModel.simulation.tonicMIDI) })
    }

    private var minRibbonMIDI: Int {
        viewModel.simulation.tonicMIDI - 2
    }

    private var maxRibbonMIDI: Int {
        let highestOffset = chapter.targets.map(\.semitoneOffset).max() ?? 12
        return viewModel.simulation.tonicMIDI + max(12, highestOffset + 2)
    }

    private var tonicPitchClass: PitchClass {
        PitchClass(rawValue: ((viewModel.simulation.tonicMIDI % 12) + 12) % 12) ?? .c
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PitchCraftTheme.space16) {
                chapterHeaderCard
                spriteKitViewport
                StandingWaveVisualizer(
                    frequencyHz: viewModel.latestFrame.isVoiced ? viewModel.latestFrame.frequencyHz : 220,
                    amplitude: viewModel.latestFrame.isVoiced ? max(0.2, viewModel.latestFrame.amplitude) : 0.10,
                    centsOffset: viewModel.simulation.currentCentsOffset,
                    isLocked: viewModel.simulation.isCompleted,
                    harmonicCount: viewModel.isHarmonyEnabled ? 3 : 1
                )
                .frame(height: 52)
                .padding(.horizontal, PitchCraftTheme.space8)
                .background(
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                        .fill(PitchCraftTheme.elevatedSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                        .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
                )

                AcousticTunerPill(
                    frame: viewModel.latestFrame,
                    targetMIDI: viewModel.simulation.activeTargetMIDI,
                    centsOffset: viewModel.simulation.currentCentsOffset
                )

                if let banner = viewModel.inputStatusBanner {
                    HStack(spacing: PitchCraftTheme.space8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(PitchCraftTheme.brassGold)
                        Text(banner)
                            .font(.caption)
                            .foregroundStyle(PitchCraftTheme.inkSecondary)
                    }
                    .padding(PitchCraftTheme.space12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                            .fill(PitchCraftTheme.cardSurface)
                    )
                }

                inputControlDeck
            }
            .padding(.horizontal, PitchCraftTheme.space16)
            .padding(.vertical, PitchCraftTheme.space12)
        }
        .background(PitchCraftTheme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Chapter \(chapter.index)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    viewModel.isHarmonyEnabled.toggle()
                } label: {
                    Label(
                        viewModel.isHarmonyEnabled ? "AI Harmony On" : "AI Harmony Off",
                        systemImage: viewModel.isHarmonyEnabled ? "sparkles" : "speaker.wave.1"
                    )
                }
                .accessibilityLabel(viewModel.isHarmonyEnabled ? "Disable AI harmonic accompaniment" : "Enable AI harmonic accompaniment")
            }
        }
        .onChange(of: colorScheme) { _, newScheme in
            viewModel.updateSceneAppearance(isDark: newScheme == .dark)
        }
        .onAppear {
            viewModel.updateSceneAppearance(isDark: colorScheme == .dark)
            viewModel.scene.syncSimulation(simulation: viewModel.simulation, frame: viewModel.latestFrame)
        }
        .onDisappear {
            viewModel.stopActiveInput()
        }
        .sheet(item: Binding(
            get: {
                viewModel.completionMetrics.map { CompletedChapterPayload(id: $0.chapterID, metrics: $0) }
            },
            set: { newValue in
                if newValue == nil {
                    viewModel.completionMetrics = nil
                }
            }
        )) { payload in
            ChapterCompleteSheet(
                chapter: chapter,
                metrics: payload.metrics,
                report: viewModel.coachReport,
                isGeneratingReport: viewModel.isGeneratingCoachReport,
                onReplay: {
                    viewModel.rebuildSimulation(for: chapter)
                },
                onNextChapter: {
                    viewModel.advanceToNextChapter(isDark: colorScheme == .dark)
                },
                onBackToCitadel: {
                    viewModel.completionMetrics = nil
                    dismiss()
                }
            )
        }
    }

    // MARK: - Header Card
    private var chapterHeaderCard: some View {
        VStack(alignment: .leading, spacing: PitchCraftTheme.space8) {
            HStack {
                Text(chapter.title)
                    .font(PitchCraftTheme.titleSerif(24))
                    .foregroundStyle(PitchCraftTheme.inkPrimary)
                Spacer()
                Text("\(viewModel.simulation.nodeStates.filter(\.isActivated).count)/\(chapter.targets.count) Seals")
                    .font(PitchCraftTheme.telemetryDigits(13, weight: .bold))
                    .foregroundStyle(PitchCraftTheme.aegeanTeal)
            }

            Text(chapter.guidancePrompt)
                .font(.subheadline)
                .foregroundStyle(PitchCraftTheme.inkSecondary)

            if let voicing = viewModel.latestVoicing, viewModel.isHarmonyEnabled, viewModel.latestFrame.isVoiced {
                HStack(spacing: PitchCraftTheme.space8) {
                    Image(systemName: "sparkles")
                        .font(.caption)
                        .foregroundStyle(PitchCraftTheme.aegeanTeal)
                    Text("AI Counterpoint: \(voicing.chordSymbol) (\(voicing.romanNumeral))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PitchCraftTheme.aegeanTeal)
                }
                .padding(.top, 2)
            }
        }
    }

    // MARK: - SpriteKit World Viewport
    private var spriteKitViewport: some View {
        SpriteView(scene: viewModel.scene)
            .frame(height: 268)
            .clipShape(RoundedRectangle(cornerRadius: PitchCraftTheme.radiusLarge, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PitchCraftTheme.radiusLarge, style: .continuous)
                    .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
            )
            .accessibilityLabel("Acoustic puzzle architectural stage. \(viewModel.simulation.nodeStates.filter(\.isActivated).count) of \(chapter.targets.count) resonance nodes activated.")
    }

    // MARK: - Input Modes & Ribbon
    private var inputControlDeck: some View {
        VStack(alignment: .leading, spacing: PitchCraftTheme.space12) {
            // Source Selector Chips
            HStack(spacing: PitchCraftTheme.space8) {
                ForEach([InputSourceKind.touchRibbon, .microphone, .demoReplay, .bleOcarina], id: \.self) { kind in
                    let isSelected = viewModel.selectedSourceKind == kind && viewModel.isSourceActive
                    Button {
                        Task { await viewModel.activateSource(kind) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: kind.symbolName)
                                .font(.caption.weight(.semibold))
                            Text(shortLabel(for: kind))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.horizontal, 6)
                        .foregroundStyle(isSelected ? Color(hex: 0xFAF7F0) : PitchCraftTheme.inkPrimary)
                        .background(
                            RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                                .fill(isSelected ? PitchCraftTheme.terracotta : PitchCraftTheme.cardSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                                .strokeBorder(isSelected ? PitchCraftTheme.terracotta : PitchCraftTheme.hairlineBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Tactile Ribbon (always accessible for single-hand or silent play)
            PitchTargetRibbon(
                minMIDI: minRibbonMIDI,
                maxMIDI: maxRibbonMIDI,
                scale: chapter.scale,
                rootPitchClass: tonicPitchClass,
                targetMIDIs: targetMIDIsSet,
                activeTargetMIDI: viewModel.simulation.activeTargetMIDI,
                currentMIDI: viewModel.latestFrame.isVoiced ? viewModel.latestFrame.midiNote : nil,
                onPitchChanged: { midi in
                    viewModel.touchRibbonChanged(midi: midi)
                },
                onPitchEnded: {
                    viewModel.touchRibbonEnded()
                }
            )

            HStack(spacing: PitchCraftTheme.space12) {
                Button {
                    viewModel.auditionActiveTarget()
                } label: {
                    Label("Hear Target Bell", systemImage: "bell.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(MonumentSecondaryButtonStyle())

                Button {
                    if chapter.physicsLaw == .echoMemory {
                        viewModel.auditionEchoSequence()
                    } else {
                        Task { await viewModel.activateSource(.demoReplay) }
                    }
                } label: {
                    Label(
                        chapter.physicsLaw == .echoMemory ? "Hear Echo Call" : "Auto-Play Demo",
                        systemImage: chapter.physicsLaw == .echoMemory ? "ear.and.waveform" : "play.fill"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(MonumentPrimaryButtonStyle(tint: PitchCraftTheme.aegeanTeal))
            }
        }
    }

    private func shortLabel(for kind: InputSourceKind) -> String {
        switch kind {
        case .touchRibbon: return "Ribbon"
        case .microphone: return "Mic"
        case .demoReplay: return "Demo"
        case .bleOcarina: return "Ocarina"
        }
    }
}

private struct CompletedChapterPayload: Identifiable {
    let id: String
    let metrics: JourneyMetrics
}
