import PitchCraftCore
import SwiftUI

public struct ChapterCompleteSheet: View {
    public let chapter: ChapterDefinition
    public let metrics: JourneyMetrics
    public let report: AcousticCoachReport?
    public let isGeneratingReport: Bool
    public let onReplay: () -> Void
    public let onNextChapter: () -> Void
    public let onBackToCitadel: () -> Void

    public init(
        chapter: ChapterDefinition,
        metrics: JourneyMetrics,
        report: AcousticCoachReport?,
        isGeneratingReport: Bool,
        onReplay: @escaping () -> Void,
        onNextChapter: @escaping () -> Void,
        onBackToCitadel: @escaping () -> Void
    ) {
        self.chapter = chapter
        self.metrics = metrics
        self.report = report
        self.isGeneratingReport = isGeneratingReport
        self.onReplay = onReplay
        self.onNextChapter = onNextChapter
        self.onBackToCitadel = onBackToCitadel
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: PitchCraftTheme.space16) {
                    // Harmonic Signature Postcard
                    VStack(spacing: PitchCraftTheme.space12) {
                        HarmonicSealView(seed: metrics.acousticSignatureSeed, starRating: metrics.starRating)
                            .frame(width: 112, height: 112)

                        HStack(spacing: PitchCraftTheme.space8) {
                            ForEach(1...3, id: \.self) { star in
                                Image(systemName: star <= metrics.starRating ? "star.fill" : "star")
                                    .font(.title3)
                                    .foregroundStyle(star <= metrics.starRating ? PitchCraftTheme.brassGold : PitchCraftTheme.inkMuted)
                            }
                        }

                        Text(report?.headline ?? "Resonance Achieved — \(chapter.title)")
                            .font(PitchCraftTheme.titleSerif(24))
                            .foregroundStyle(PitchCraftTheme.inkPrimary)
                            .multilineTextAlignment(.center)

                        HStack(spacing: PitchCraftTheme.space16) {
                            statColumn(label: "ACCURACY", value: "\(Int((metrics.accuracyScore * 100).rounded()))%")
                            Divider().frame(height: 32)
                            statColumn(label: "MEAN DRIFT", value: String(format: "%.1f ct", metrics.meanAbsCentsError))
                            Divider().frame(height: 32)
                            statColumn(label: "STEADY HOLD", value: String(format: "%.1f s", metrics.longestSteadyHoldSeconds))
                        }
                        .padding(.vertical, PitchCraftTheme.space12)
                        .padding(.horizontal, PitchCraftTheme.space16)
                        .background(
                            RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                                .fill(PitchCraftTheme.sunkenSurface)
                        )
                    }
                    .padding(PitchCraftTheme.space16)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: PitchCraftTheme.radiusLarge, style: .continuous)
                            .fill(PitchCraftTheme.elevatedSurface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PitchCraftTheme.radiusLarge, style: .continuous)
                            .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
                    )

                    // Grounded Acoustic Coach Feedback
                    VStack(alignment: .leading, spacing: PitchCraftTheme.space12) {
                        HStack {
                            Label(
                                report?.poweredByAppleIntelligence == true ? "Apple Intelligence Acoustic Coach" : "On-Device Acoustic Coach",
                                systemImage: "sparkles"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PitchCraftTheme.aegeanTeal)
                            Spacer()
                            if isGeneratingReport {
                                ProgressView()
                            }
                        }

                        if let report {
                            coachRow(title: "Intonation & Breath", text: report.techniqueTip)
                            coachRow(title: "Music Physics", text: report.harmonicObservation)
                            coachRow(title: "Next Exploration", text: report.nextFocus)
                        } else {
                            Text("Synthesizing acoustic performance analysis...")
                                .font(.subheadline)
                                .foregroundStyle(PitchCraftTheme.inkSecondary)
                        }
                    }
                    .padding(PitchCraftTheme.space16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                            .fill(PitchCraftTheme.cardSurface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                            .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
                    )

                    // Navigation Actions
                    VStack(spacing: PitchCraftTheme.space12) {
                        Button(action: onNextChapter) {
                            Label(
                                chapter.index < ChapterDefinition.allChapters.count ? "Advance to Chapter \(chapter.index + 1)" : "Return to Chapter 1",
                                systemImage: "arrow.right"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(MonumentPrimaryButtonStyle())

                        HStack(spacing: PitchCraftTheme.space12) {
                            Button(action: onReplay) {
                                Label("Replay", systemImage: "arrow.counterclockwise")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(MonumentSecondaryButtonStyle())

                            Button(action: onBackToCitadel) {
                                Label("Citadel Map", systemImage: "map")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(MonumentSecondaryButtonStyle())
                        }
                    }
                }
                .padding(PitchCraftTheme.space16)
            }
            .background(PitchCraftTheme.canvasBackground.ignoresSafeArea())
            .navigationTitle("Resonance Seal")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func statColumn(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(PitchCraftTheme.inkMuted)
                .tracking(0.6)
            Text(value)
                .font(PitchCraftTheme.telemetryDigits(17, weight: .bold))
                .foregroundStyle(PitchCraftTheme.inkPrimary)
        }
    }

    private func coachRow(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(PitchCraftTheme.terracotta)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(PitchCraftTheme.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
