import PitchCraftCore
import SwiftUI

/// Live standing-wave & Chladni harmonic curve rendered in SwiftUI `Canvas`.
public struct StandingWaveVisualizer: View {
    public let frequencyHz: Double
    public let amplitude: Double
    public let centsOffset: Double?
    public let isLocked: Bool
    public let harmonicCount: Int

    public init(
        frequencyHz: Double,
        amplitude: Double,
        centsOffset: Double?,
        isLocked: Bool,
        harmonicCount: Int = 3
    ) {
        self.frequencyHz = frequencyHz
        self.amplitude = amplitude
        self.centsOffset = centsOffset
        self.isLocked = isLocked
        self.harmonicCount = harmonicCount
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let midY = size.height * 0.5
                let baselineAmp = max(0.08, min(1.0, amplitude)) * (size.height * 0.34)
                let waveCycles = max(2.0, min(6.0, frequencyHz / 130.0))

                // Subtle reference axis
                var axis = Path()
                axis.move(to: CGPoint(x: 0, y: midY))
                axis.addLine(to: CGPoint(x: size.width, y: midY))
                context.stroke(axis, with: .color(PitchCraftTheme.hairlineBorder.opacity(0.6)), lineWidth: 1)

                // Standing wave + subtle harmonics
                for order in (1...max(1, harmonicCount)).reversed() {
                    var path = Path()
                    let steps = 72
                    let harmonicAmp = baselineAmp / Double(order * order)
                    let phaseSpeed = time * (isLocked ? 2.4 : 4.2) * Double(order)
                    let waveColor: Color = {
                        if order > 1 {
                            return PitchCraftTheme.aegeanTeal.opacity(0.32)
                        }
                        if isLocked {
                            return PitchCraftTheme.sageLock
                        }
                        if let cents = centsOffset, abs(cents) < 35 {
                            return PitchCraftTheme.terracotta
                        }
                        return PitchCraftTheme.aegeanTeal
                    }()

                    for step in 0...steps {
                        let u = Double(step) / Double(steps)
                        let x = u * size.width
                        // Envelope tapers cleanly at wall boundaries (standing wave nodes!)
                        let envelope = sin(.pi * u)
                        let standing = sin(.pi * Double(order) * waveCycles * u) * cos(phaseSpeed)
                        let y = midY + standing * envelope * harmonicAmp
                        if step == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }

                    context.stroke(
                        path,
                        with: .color(waveColor),
                        style: StrokeStyle(lineWidth: order == 1 ? 2.5 : 1.3, lineCap: .round, lineJoin: .round)
                    )
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Compact architectural tuner pill displaying active pitch, frequency, cents bar, and source badge.
public struct AcousticTunerPill: View {
    public let frame: PitchFrame
    public let targetMIDI: Int?
    public let centsOffset: Double?

    public init(frame: PitchFrame, targetMIDI: Int?, centsOffset: Double?) {
        self.frame = frame
        self.targetMIDI = targetMIDI
        self.centsOffset = centsOffset
    }

    private var activeNoteLabel: String {
        frame.isVoiced ? (frame.nearestPitch?.noteName ?? "—") : "Listening"
    }

    private var targetNoteLabel: String {
        guard let targetMIDI else { return "Free" }
        return MusicalPitch(midiNote: targetMIDI).noteName
    }

    private var tuningBadgeColor: Color {
        guard let centsOffset, frame.isVoiced else { return PitchCraftTheme.inkMuted }
        if abs(centsOffset) <= 15 { return PitchCraftTheme.sageLock }
        if abs(centsOffset) <= 35 { return PitchCraftTheme.brassGold }
        return PitchCraftTheme.terracotta
    }

    public var body: some View {
        HStack(spacing: PitchCraftTheme.space12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("DETECTED")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(PitchCraftTheme.inkMuted)
                    .tracking(0.8)
                HStack(alignment: .firstTextBaseline, spacing: PitchCraftTheme.space8) {
                    Text(activeNoteLabel)
                        .font(PitchCraftTheme.telemetryDigits(20, weight: .bold))
                        .foregroundStyle(PitchCraftTheme.inkPrimary)
                    if frame.isVoiced {
                        Text(String(format: "%.0f Hz", frame.frequencyHz))
                            .font(PitchCraftTheme.telemetryDigits(13, weight: .medium))
                            .foregroundStyle(PitchCraftTheme.inkSecondary)
                    }
                }
            }

            Spacer(minLength: PitchCraftTheme.space8)

            // Precision cent needle meter
            VStack(spacing: 4) {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    let clampedCents = max(-50.0, min(50.0, centsOffset ?? 0))
                    let x = width * (0.5 + clampedCents / 100.0)
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(PitchCraftTheme.sunkenSurface)
                            .frame(height: 6)
                        Rectangle()
                            .fill(PitchCraftTheme.inkMuted.opacity(0.45))
                            .frame(width: 2, height: 10)
                            .position(x: width * 0.5, y: 5)
                        if frame.isVoiced {
                            Circle()
                                .fill(tuningBadgeColor)
                                .frame(width: 11, height: 11)
                                .position(x: x, y: 5)
                                .animation(.easeOut(duration: 0.08), value: x)
                        }
                    }
                }
                .frame(width: 108, height: 11)

                HStack(spacing: 4) {
                    if let cents = centsOffset, frame.isVoiced {
                        Text(String(format: "%+.0f ct", cents))
                            .font(PitchCraftTheme.telemetryDigits(11, weight: .semibold))
                            .foregroundStyle(tuningBadgeColor)
                    } else {
                        Text("Target: \(targetNoteLabel)")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(PitchCraftTheme.inkSecondary)
                    }
                }
            }

            Spacer(minLength: PitchCraftTheme.space8)

            Label(frame.source.displayName, systemImage: frame.source.symbolName)
                .labelStyle(.iconOnly)
                .font(.body.weight(.semibold))
                .foregroundStyle(PitchCraftTheme.aegeanTeal)
                .frame(width: 36, height: 36)
                .background(
                    Circle().fill(PitchCraftTheme.aegeanTeal.opacity(0.12))
                )
                .accessibilityLabel("Input source: \(frame.source.displayName)")
        }
        .padding(.horizontal, PitchCraftTheme.space16)
        .padding(.vertical, PitchCraftTheme.space12)
        .background(
            RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                .fill(PitchCraftTheme.elevatedSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
        )
    }
}

/// Interactive tactile acoustic ribbon spanning an octave+ so players can glide smoothly or tap scale notes.
public struct PitchTargetRibbon: View {
    public let minMIDI: Int
    public let maxMIDI: Int
    public let scale: MusicalScale
    public let rootPitchClass: PitchClass
    public let targetMIDIs: Set<Int>
    public let activeTargetMIDI: Int?
    public let currentMIDI: Double?
    public let onPitchChanged: (Double) -> Void
    public let onPitchEnded: () -> Void

    @State private var isDragging = false

    public init(
        minMIDI: Int,
        maxMIDI: Int,
        scale: MusicalScale,
        rootPitchClass: PitchClass,
        targetMIDIs: Set<Int>,
        activeTargetMIDI: Int?,
        currentMIDI: Double?,
        onPitchChanged: @escaping (Double) -> Void,
        onPitchEnded: @escaping () -> Void
    ) {
        self.minMIDI = minMIDI
        self.maxMIDI = max(minMIDI + 12, maxMIDI)
        self.scale = scale
        self.rootPitchClass = rootPitchClass
        self.targetMIDIs = targetMIDIs
        self.activeTargetMIDI = activeTargetMIDI
        self.currentMIDI = currentMIDI
        self.onPitchChanged = onPitchChanged
        self.onPitchEnded = onPitchEnded
    }

    private var scaleMIDIs: [Int] {
        scale.midiNotes(rootPitchClass: rootPitchClass, range: minMIDI...maxMIDI)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: PitchCraftTheme.space8) {
            HStack {
                Text("TOUCH PITCH RIBBON")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(PitchCraftTheme.inkMuted)
                    .tracking(0.8)
                Spacer()
                if let activeTargetMIDI {
                    Text("Slide or tap \(MusicalPitch(midiNote: activeTargetMIDI).noteName)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(PitchCraftTheme.terracotta)
                }
            }

            GeometryReader { proxy in
                let width = max(1, proxy.size.width)
                let height = proxy.size.height
                let span = Double(maxMIDI - minMIDI)

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                        .fill(PitchCraftTheme.sunkenSurface)

                    // Fret markers for scale degrees
                    ForEach(scaleMIDIs, id: \.self) { midi in
                        let ratio = Double(midi - minMIDI) / span
                        let x = max(20, min(width - 20, ratio * (width - 40) + 20))
                        let isActiveTarget = (midi == activeTargetMIDI)
                        let isChapterTarget = targetMIDIs.contains(midi)
                        let noteName = MusicalPitch(midiNote: midi).noteName

                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(
                                    isActiveTarget
                                        ? PitchCraftTheme.terracotta
                                        : (isChapterTarget ? PitchCraftTheme.aegeanTeal : PitchCraftTheme.hairlineBorder)
                                )
                                .frame(width: isActiveTarget ? 4 : 2, height: height - 26)

                            Text(noteName)
                                .font(PitchCraftTheme.telemetryDigits(11, weight: isActiveTarget ? .bold : .medium))
                                .foregroundStyle(isActiveTarget ? PitchCraftTheme.terracotta : PitchCraftTheme.inkSecondary)
                        }
                        .position(x: x, y: height * 0.5)
                    }

                    // Active finger cursor
                    if let currentMIDI {
                        let clamped = max(Double(minMIDI), min(Double(maxMIDI), currentMIDI))
                        let ratio = (clamped - Double(minMIDI)) / span
                        let x = ratio * (width - 40) + 20
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(PitchCraftTheme.terracotta.opacity(0.22))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(PitchCraftTheme.terracotta, lineWidth: 2)
                            )
                            .frame(width: 28, height: height - 8)
                            .position(x: x, y: height * 0.5)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                        .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
                )
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            let usableWidth = max(1, width - 40)
                            let normalized = max(0, min(1, (value.location.x - 20) / usableWidth))
                            let rawMIDI = Double(minMIDI) + normalized * span
                            // Magnetic subtle attraction within ±0.22 semitones to scale degrees for tactile joy
                            let snapped = nearestScaleSnap(rawMIDI: rawMIDI)
                            onPitchChanged(snapped)
                        }
                        .onEnded { _ in
                            isDragging = false
                            onPitchEnded()
                        }
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Touch Pitch Ribbon")
                .accessibilityValue(currentMIDI.map { MusicalPitch(midiNote: Int($0.rounded())).noteName } ?? "Silent")
                .accessibilityHint("Drag horizontally across notes or use VoiceOver actions to sound the target pitch.")
            }
            .frame(height: 68)
        }
    }

    private func nearestScaleSnap(rawMIDI: Double) -> Double {
        guard let closest = scaleMIDIs.min(by: { abs(Double($0) - rawMIDI) < abs(Double($1) - rawMIDI) }) else {
            return rawMIDI
        }
        let dist = Double(closest) - rawMIDI
        if abs(dist) < 0.24 {
            // Soft pull toward exact intonation while preserving micro-vibrato expressiveness
            return rawMIDI + dist * 0.72
        }
        return rawMIDI
    }
}

/// Procedural Chladni-inspired geometric mandala rendered uniquely for each chapter completion postcard.
public struct HarmonicSealView: View {
    public let seed: Int
    public let starRating: Int

    public init(seed: Int, starRating: Int) {
        self.seed = seed
        self.starRating = starRating
    }

    public var body: some View {
        Canvas { context, size in
            let cx = Double(size.width) * 0.5
            let cy = Double(size.height) * 0.5
            let radius = min(Double(size.width), Double(size.height)) * 0.44
            let petals = 5 + (abs(seed) % 5)
            let rings = 2 + starRating

            // Outer stone compass ring
            let outerRect = CGRect(
                x: cx - radius,
                y: cy - radius,
                width: radius * 2.0,
                height: radius * 2.0
            )
            context.stroke(
                Path(ellipseIn: outerRect),
                with: .color(PitchCraftTheme.brassGold),
                lineWidth: 2
            )

            for ring in 1...rings {
                let rosette = buildRosettePath(cx: cx, cy: cy, radius: radius, ring: ring, totalRings: rings, petals: petals)
                let strokeColor = ring.isMultiple(of: 2) ? PitchCraftTheme.aegeanTeal : PitchCraftTheme.terracotta
                context.stroke(rosette, with: .color(strokeColor.opacity(0.85)), lineWidth: 1.8)
            }

            // Center star seal dot
            let dotRect = CGRect(x: cx - 5.0, y: cy - 5.0, width: 10.0, height: 10.0)
            context.fill(Path(ellipseIn: dotRect), with: .color(PitchCraftTheme.brassGold))
        }
        .accessibilityLabel("Acoustic Harmonic Seal with \(starRating) resonance stars")
    }

    private func buildRosettePath(
        cx: Double,
        cy: Double,
        radius: Double,
        ring: Int,
        totalRings: Int,
        petals: Int
    ) -> Path {
        let rScale = Double(ring) / Double(totalRings + 1)
        var rosette = Path()
        let samples = 140
        for step in 0...samples {
            let theta = (Double(step) / Double(samples)) * 2.0 * .pi
            let mod = 1.0 + 0.26 * cos(Double(petals) * theta + Double(ring) * 0.6)
            let r = radius * rScale * mod
            let pt = CGPoint(x: cx + r * cos(theta), y: cy + r * sin(theta))
            if step == 0 {
                rosette.move(to: pt)
            } else {
                rosette.addLine(to: pt)
            }
        }
        rosette.closeSubpath()
        return rosette
    }
}
