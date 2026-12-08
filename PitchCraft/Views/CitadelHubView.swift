import PitchCraftCore
import SwiftData
import SwiftUI

public struct CitadelHubView: View {
    @Bindable public var viewModel: PuzzleViewModel
    @Query private var progressRecords: [ChapterProgressRecord]
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public let onOpenChapter: (ChapterDefinition) -> Void
    public let onOpenCalibration: () -> Void
    public let onOpenSandbox: () -> Void
    public let onOpenHardware: () -> Void

    public init(
        viewModel: PuzzleViewModel,
        onOpenChapter: @escaping (ChapterDefinition) -> Void,
        onOpenCalibration: @escaping () -> Void,
        onOpenSandbox: @escaping () -> Void,
        onOpenHardware: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.onOpenChapter = onOpenChapter
        self.onOpenCalibration = onOpenCalibration
        self.onOpenSandbox = onOpenSandbox
        self.onOpenHardware = onOpenHardware
    }

    private func record(for chapterID: String) -> ChapterProgressRecord? {
        progressRecords.first { $0.chapterID == chapterID }
    }

    private var totalStarsEarned: Int {
        progressRecords.reduce(0) { $0 + $1.bestStars }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PitchCraftTheme.space24) {
                heroHeader
                studioUtilitiesStrip
                chaptersSection
            }
            .padding(.horizontal, PitchCraftTheme.space16)
            .padding(.top, PitchCraftTheme.space16)
            .padding(.bottom, PitchCraftTheme.space32)
        }
        .background(PitchCraftTheme.canvasBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Editorial Header
    private var heroHeader: some View {
        VStack(alignment: .leading, spacing: PitchCraftTheme.space12) {
            HStack(alignment: .center) {
                Label("ACOUSTIC CITADEL", systemImage: "waveform.path")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PitchCraftTheme.terracotta)
                    .tracking(1.1)

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(PitchCraftTheme.brassGold)
                    Text("\(totalStarsEarned)/\(ChapterDefinition.allChapters.count * 3)")
                        .font(PitchCraftTheme.telemetryDigits(13, weight: .semibold))
                        .foregroundStyle(PitchCraftTheme.inkPrimary)
                }
                .padding(.horizontal, PitchCraftTheme.space12)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(PitchCraftTheme.cardSurface)
                )
                .overlay(
                    Capsule().strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
                )
                .accessibilityLabel("Total resonance stars: \(totalStarsEarned) out of \(ChapterDefinition.allChapters.count * 3)")
            }

            Text("PitchCraft")
                .font(PitchCraftTheme.displaySerif(34))
                .foregroundStyle(PitchCraftTheme.inkPrimary)

            Text("Shape architecture with living pitch. Sing, whistle, glide by touch, or connect an ESP32 breath instrument.")
                .font(.body)
                .foregroundStyle(PitchCraftTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Quick Studio & Instrument Pills
    private var studioUtilitiesStrip: some View {
        VStack(spacing: PitchCraftTheme.space12) {
            Button(action: onOpenCalibration) {
                HStack(spacing: PitchCraftTheme.space12) {
                    Image(systemName: "tuningfork")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(PitchCraftTheme.terracotta)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(PitchCraftTheme.terracotta.opacity(0.14)))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Vocal & Instrument Range")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(PitchCraftTheme.inkPrimary)
                        Text("Tuned to \(viewModel.vocalProfile.lowestPitch.noteName)–\(viewModel.vocalProfile.highestPitch.noteName) • Transposes every puzzle")
                            .font(.caption)
                            .foregroundStyle(PitchCraftTheme.inkSecondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PitchCraftTheme.inkMuted)
                }
                .padding(PitchCraftTheme.space12)
                .frame(minHeight: 56)
                .background(
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                        .fill(PitchCraftTheme.elevatedSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                        .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            let studioButtonsLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: PitchCraftTheme.space12))
                : AnyLayout(HStackLayout(spacing: PitchCraftTheme.space12))

            studioButtonsLayout {
                Button(action: onOpenSandbox) {
                    HStack(spacing: PitchCraftTheme.space8) {
                        Image(systemName: "pianokeys.inverse")
                            .foregroundStyle(PitchCraftTheme.aegeanTeal)
                        Text("AI Harmony Studio")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(PitchCraftTheme.inkPrimary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .padding(.horizontal, PitchCraftTheme.space12)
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

                Button(action: onOpenHardware) {
                    HStack(spacing: PitchCraftTheme.space8) {
                        Image(systemName: "wave.3.right.circle.fill")
                            .foregroundStyle(PitchCraftTheme.brassGold)
                        Text("Ocarina BLE Lab")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(PitchCraftTheme.inkPrimary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .padding(.horizontal, PitchCraftTheme.space12)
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
        }
    }

    // MARK: - 5 Citadel Chapters
    private var chaptersSection: some View {
        VStack(alignment: .leading, spacing: PitchCraftTheme.space12) {
            Text("CITADEL CHAPTERS")
                .font(.caption.weight(.semibold))
                .foregroundStyle(PitchCraftTheme.inkMuted)
                .tracking(1.0)

            ForEach(ChapterDefinition.allChapters) { chapter in
                let saved = record(for: chapter.id)
                let stars = saved?.bestStars ?? 0
                let tonic = chapter.resolvedTonicMIDI(using: viewModel.vocalProfile)
                let tonicName = MusicalPitch(midiNote: tonic).noteName

                Button {
                    viewModel.selectChapter(chapter, isDark: colorScheme == .dark)
                    onOpenChapter(chapter)
                } label: {
                    VStack(alignment: .leading, spacing: PitchCraftTheme.space12) {
                        HStack(alignment: .top) {
                            Text(String(format: "%02d", chapter.index))
                                .font(PitchCraftTheme.telemetryDigits(15, weight: .bold))
                                .foregroundStyle(PitchCraftTheme.terracotta)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(PitchCraftTheme.terracotta.opacity(0.13))
                                )

                            Spacer()

                            HStack(spacing: 3) {
                                ForEach(1...3, id: \.self) { starIndex in
                                    Image(systemName: starIndex <= stars ? "star.fill" : "star")
                                        .font(.caption)
                                        .foregroundStyle(starIndex <= stars ? PitchCraftTheme.brassGold : PitchCraftTheme.inkMuted.opacity(0.45))
                                }
                            }
                            .accessibilityLabel("\(stars) of 3 stars")
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(chapter.title)
                                .font(PitchCraftTheme.titleSerif(21))
                                .foregroundStyle(PitchCraftTheme.inkPrimary)

                            Text(chapter.subtitle)
                                .font(.subheadline)
                                .foregroundStyle(PitchCraftTheme.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        HStack(spacing: PitchCraftTheme.space12) {
                            Label(chapter.physicsLaw.title, systemImage: chapter.physicsLaw.symbolName)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(PitchCraftTheme.aegeanTeal)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            Spacer()

                            Text("Tonic \(tonicName)")
                                .font(PitchCraftTheme.telemetryDigits(12, weight: .semibold))
                                .foregroundStyle(PitchCraftTheme.inkMuted)

                            Image(systemName: "arrow.right.circle.fill")
                                .font(.title3)
                                .foregroundStyle(PitchCraftTheme.terracotta)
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
                }
                .buttonStyle(.plain)
            }
        }
    }
}
