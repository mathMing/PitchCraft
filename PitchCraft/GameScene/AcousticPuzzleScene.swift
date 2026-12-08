import PitchCraftCore
import SpriteKit
import SwiftUI
import UIKit

/// Architectural Monument-inspired SpriteKit canvas rendering acoustic pillars,
/// elevating bridge spans, refracting prism rays, and the player's pitch resonance orb.
@MainActor
public final class AcousticPuzzleScene: SKScene {
    private struct NodeVisual {
        let target: ChapterTarget
        let root: SKNode
        let plinth: SKShapeNode
        let halo: SKShapeNode
        let progressRing: SKShapeNode
        let pitchBadge: SKLabelNode
        let roleBadge: SKLabelNode
        let basePosition: CGPoint
        let glyphRadius: CGFloat
    }

    private var currentChapter: ChapterDefinition = ChapterDefinition.allChapters[0]
    private var currentTonicMIDI: Int = 60
    private var isDarkAppearance: Bool = false

    private var horizonArchOuter: SKShapeNode?
    private var horizonArchInner: SKShapeNode?
    private var chasmFloor: SKShapeNode?
    private var bridgeDeckNode: SKShapeNode?
    private var waveRibbonNode: SKShapeNode?
    private var connectionBeamNode: SKShapeNode?
    private var playerOrbNode: SKShapeNode?
    private var playerAuraNode: SKShapeNode?
    private var nodeVisuals: [NodeVisual] = []

    private var latestState: [TargetNodeState] = []
    private var activeIndex: Int = 0
    private var latestBridgeElevation: Double = 0
    private var orbTargetYRatio: CGFloat = 0.5
    private var orbActive: Bool = false
    private var orbAmplitude: Double = 0.2
    private var lastSceneSize: CGSize = .zero

    public override init(size: CGSize) {
        super.init(size: size)
        self.scaleMode = .resizeFill
        self.anchorPoint = .zero
        self.isPaused = false
        self.backgroundColor = UIColor(Color(hex: 0xF3ECE0))
    }

    public required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        self.scaleMode = .resizeFill
        self.anchorPoint = .zero
        self.isPaused = false
        self.backgroundColor = UIColor(Color(hex: 0xF3ECE0))
    }

    public override func didMove(to view: SKView) {
        scaleMode = .resizeFill
        anchorPoint = .zero
        isPaused = false
        view.ignoresSiblingOrder = true
        rebuildSceneGeometry()
    }

    public override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if size != lastSceneSize && size.width > 10 && size.height > 10 {
            rebuildSceneGeometry()
        }
    }

    public func configure(chapter: ChapterDefinition, tonicMIDI: Int, isDark: Bool) {
        self.currentChapter = chapter
        self.currentTonicMIDI = tonicMIDI
        self.isDarkAppearance = isDark
        self.latestState = Array(repeating: .locked, count: chapter.targets.count)
        self.activeIndex = 0
        self.latestBridgeElevation = 0
        if size.width > 10 && size.height > 10 {
            rebuildSceneGeometry()
        }
    }

    public func updateAppearance(isDark: Bool) {
        guard isDarkAppearance != isDark else { return }
        isDarkAppearance = isDark
        if size.width > 10 && size.height > 10 {
            rebuildSceneGeometry()
        }
    }

    public func syncSimulation(
        simulation: PuzzleSimulation,
        frame: PitchFrame
    ) {
        self.latestState = simulation.nodeStates
        self.activeIndex = simulation.activeTargetIndex
        self.latestBridgeElevation = simulation.bridgeElevation
        self.orbActive = frame.isVoiced && frame.frequencyHz > 0
        self.orbAmplitude = frame.amplitude

        if orbActive {
            let lowRef = Double(simulation.tonicMIDI - 2)
            let highRef = Double(simulation.tonicMIDI + 14)
            let normalized = max(0.08, min(0.92, (frame.midiNote - lowRef) / max(1.0, highRef - lowRef)))
            orbTargetYRatio = CGFloat(normalized)
        }

        if nodeVisuals.isEmpty && size.width > 10 && size.height > 10 {
            rebuildSceneGeometry()
        }

        updateVisualStates(bridgeElevation: simulation.bridgeElevation)
        positionOrbAndWaveImmediate(phaseTime: frame.timestamp)
    }

    // MARK: - Scene Construction
    private func rebuildSceneGeometry() {
        removeAllChildren()
        nodeVisuals.removeAll()

        let w = max(320, size.width)
        let h = max(240, size.height)
        lastSceneSize = CGSize(width: w, height: h)

        let bgColor = isDarkAppearance ? UIColor(Color(hex: 0x1D1B17)) : UIColor(Color(hex: 0xF3ECE0))
        let archStroke = isDarkAppearance ? UIColor(Color(hex: 0x3D372E)) : UIColor(Color(hex: 0xDDD1BE))
        let archInnerStroke = isDarkAppearance ? UIColor(Color(hex: 0x2F2A23)) : UIColor(Color(hex: 0xE7DEC9))
        let stoneFill = isDarkAppearance ? UIColor(Color(hex: 0x2B2721)) : UIColor(Color(hex: 0xE7DEC9))
        let terraceTopFill = isDarkAppearance ? UIColor(Color(hex: 0x332E27)) : UIColor(Color(hex: 0xEFE6D5))
        let plinthStroke = isDarkAppearance ? UIColor(Color(hex: 0x524A3E)) : UIColor(Color(hex: 0xC8BAA2))

        self.backgroundColor = bgColor

        // Monumental concentric sky arches
        let outerArchPath = CGMutablePath()
        let outerRadius = min(w, h) * 0.48
        outerArchPath.addArc(
            center: CGPoint(x: w * 0.5, y: h * 0.18),
            radius: outerRadius,
            startAngle: 0,
            endAngle: .pi,
            clockwise: false
        )
        let outerArch = SKShapeNode(path: outerArchPath)
        outerArch.strokeColor = archStroke
        outerArch.lineWidth = 1.6
        outerArch.zPosition = -6
        addChild(outerArch)
        horizonArchOuter = outerArch

        let innerArchPath = CGMutablePath()
        innerArchPath.addArc(
            center: CGPoint(x: w * 0.5, y: h * 0.18),
            radius: outerRadius * 0.72,
            startAngle: 0,
            endAngle: .pi,
            clockwise: false
        )
        let innerArch = SKShapeNode(path: innerArchPath)
        innerArch.strokeColor = archInnerStroke
        innerArch.lineWidth = 1.2
        innerArch.zPosition = -6
        addChild(innerArch)
        horizonArchInner = innerArch

        // Stepped warm stone horizon plinth
        let floorHeight = h * 0.16
        let floor = SKShapeNode(rectOf: CGSize(width: w, height: floorHeight))
        floor.position = CGPoint(x: w * 0.5, y: floorHeight * 0.5)
        floor.fillColor = stoneFill
        floor.strokeColor = plinthStroke
        floor.lineWidth = 1.0
        floor.zPosition = -4
        addChild(floor)
        chasmFloor = floor

        let terraceCap = SKShapeNode(rectOf: CGSize(width: w * 0.92, height: 6), cornerRadius: 3)
        terraceCap.position = CGPoint(x: w * 0.5, y: floorHeight)
        terraceCap.fillColor = terraceTopFill
        terraceCap.strokeColor = plinthStroke
        terraceCap.lineWidth = 1.0
        terraceCap.zPosition = -3
        addChild(terraceCap)

        // Elevating counterweight bridge deck
        let bridgeWidth = w * 0.68
        let deck = SKShapeNode(rectOf: CGSize(width: bridgeWidth, height: 10), cornerRadius: 5)
        deck.position = CGPoint(x: w * 0.5, y: floorHeight + 12)
        deck.fillColor = UIColor(Color(hex: 0x2A6F77)).withAlphaComponent(0.32)
        deck.strokeColor = UIColor(Color(hex: 0x2A6F77)).withAlphaComponent(0.70)
        deck.lineWidth = 1.4
        deck.zPosition = -2
        addChild(deck)
        bridgeDeckNode = deck

        // Acoustic beam linking unlocked architectural nodes
        let beam = SKShapeNode()
        beam.strokeColor = UIColor(Color(lightHex: 0xB07A1C, darkHex: 0xE3B454))
        beam.lineWidth = 2.6
        beam.zPosition = 2
        addChild(beam)
        connectionBeamNode = beam

        // Live standing-wave shimmer path
        let wave = SKShapeNode()
        wave.strokeColor = UIColor(Color(lightHex: 0xC85A32, darkHex: 0xE67B52)).withAlphaComponent(0.85)
        wave.lineWidth = 2.4
        wave.zPosition = 4
        addChild(wave)
        waveRibbonNode = wave

        // Build Chapter Target Nodes
        let stageTop = h * 0.84
        let stageBottom = h * 0.28
        for (idx, target) in currentChapter.targets.enumerated() {
            let x = CGFloat(target.normalizedPosition.x) * w
            let y = stageBottom + CGFloat(target.normalizedPosition.y) * (stageTop - stageBottom)
            let pos = CGPoint(x: x, y: y)

            let container = SKNode()
            container.position = pos
            container.zPosition = 5
            addChild(container)

            // Fluted stone pedestal column descending to horizon floor
            let columnHeight = max(24, pos.y - floorHeight)
            let column = SKShapeNode(rectOf: CGSize(width: 24, height: columnHeight), cornerRadius: 6)
            column.position = CGPoint(x: 0, y: -columnHeight * 0.5)
            column.fillColor = stoneFill.withAlphaComponent(0.92)
            column.strokeColor = plinthStroke
            column.lineWidth = 1.0
            column.zPosition = -1
            container.addChild(column)

            // Monumental architectural node glyph
            let glyphRadius: CGFloat = 22
            let plinth: SKShapeNode
            switch target.kind {
            case .prismBeacon:
                let tri = CGMutablePath()
                tri.move(to: CGPoint(x: 0, y: glyphRadius + 2))
                tri.addLine(to: CGPoint(x: glyphRadius * 0.94, y: -glyphRadius * 0.72))
                tri.addLine(to: CGPoint(x: -glyphRadius * 0.94, y: -glyphRadius * 0.72))
                tri.closeSubpath()
                plinth = SKShapeNode(path: tri)
            case .bridgePlate:
                plinth = SKShapeNode(rectOf: CGSize(width: 50, height: 24), cornerRadius: 8)
            case .echoGlyph:
                plinth = SKShapeNode(rectOf: CGSize(width: 36, height: 36), cornerRadius: 10)
                plinth.zRotation = .pi / 4
            case .tuningPillar, .glissandoLift:
                plinth = SKShapeNode(circleOfRadius: glyphRadius)
            }
            plinth.fillColor = stoneFill
            plinth.strokeColor = plinthStroke
            plinth.lineWidth = 2.0
            container.addChild(plinth)

            let halo = SKShapeNode(circleOfRadius: glyphRadius + 10)
            halo.strokeColor = .clear
            halo.fillColor = .clear
            halo.lineWidth = 1.6
            container.addChild(halo)

            let progressRing = SKShapeNode()
            progressRing.strokeColor = UIColor(Color(lightHex: 0xC85A32, darkHex: 0xE67B52))
            progressRing.fillColor = .clear
            progressRing.lineWidth = 3.2
            progressRing.lineCap = .round
            container.addChild(progressRing)

            let midi = target.targetMIDI(tonicMIDI: currentTonicMIDI)
            let noteText = MusicalPitch(midiNote: midi).noteName
            let label = SKLabelNode(text: noteText)
            label.fontName = "HelveticaNeue-Bold"
            label.fontSize = 12.5
            label.fontColor = isDarkAppearance ? UIColor(Color(hex: 0xF3EFE6)) : UIColor(Color(hex: 0x1F1D1A))
            label.verticalAlignmentMode = .center
            label.horizontalAlignmentMode = .center
            container.addChild(label)

            let role = SKLabelNode(text: "\(idx + 1). \(target.label)")
            role.fontName = "HelveticaNeue-Medium"
            role.fontSize = 10.5
            role.fontColor = isDarkAppearance ? UIColor(Color(hex: 0xB8B0A2)) : UIColor(Color(hex: 0x5C574E))
            role.position = CGPoint(x: 0, y: -glyphRadius - 17)
            container.addChild(role)

            nodeVisuals.append(
                NodeVisual(
                    target: target,
                    root: container,
                    plinth: plinth,
                    halo: halo,
                    progressRing: progressRing,
                    pitchBadge: label,
                    roleBadge: role,
                    basePosition: pos,
                    glyphRadius: glyphRadius
                )
            )
        }

        // Player live acoustic orb
        let aura = SKShapeNode(circleOfRadius: 22)
        aura.fillColor = UIColor(Color(lightHex: 0xC85A32, darkHex: 0xE67B52)).withAlphaComponent(0.20)
        aura.strokeColor = .clear
        aura.position = CGPoint(x: w * 0.11, y: h * 0.5)
        aura.zPosition = 7
        addChild(aura)
        playerAuraNode = aura

        let orb = SKShapeNode(circleOfRadius: 10.5)
        orb.fillColor = UIColor(Color(lightHex: 0xC85A32, darkHex: 0xE67B52))
        orb.strokeColor = UIColor(Color(hex: 0xFAF7F0))
        orb.lineWidth = 2.0
        orb.position = CGPoint(x: w * 0.11, y: h * 0.5)
        orb.zPosition = 8
        addChild(orb)
        playerOrbNode = orb

        updateVisualStates(bridgeElevation: latestBridgeElevation)
        positionOrbAndWaveImmediate(phaseTime: 0)
    }

    private func updateVisualStates(bridgeElevation: Double) {
        let terracotta = UIColor(Color(lightHex: 0xC85A32, darkHex: 0xE67B52))
        let sage = UIColor(Color(lightHex: 0x3A7754, darkHex: 0x64AD82))
        let gold = UIColor(Color(lightHex: 0xB07A1C, darkHex: 0xE3B454))
        let neutralStroke = isDarkAppearance ? UIColor(Color(hex: 0x524A3E)) : UIColor(Color(hex: 0xC8BAA2))
        let neutralFill = isDarkAppearance ? UIColor(Color(hex: 0x2B2721)) : UIColor(Color(hex: 0xE7DEC9))

        var unlockedPoints: [CGPoint] = []
        for (idx, visual) in nodeVisuals.enumerated() {
            let state: TargetNodeState = idx < latestState.count ? latestState[idx] : .locked
            let isActive = (idx == activeIndex)
            let ringRadius = visual.glyphRadius + 5.5

            switch state {
            case .activated:
                visual.plinth.fillColor = sage.withAlphaComponent(0.26)
                visual.plinth.strokeColor = sage
                visual.halo.strokeColor = gold.withAlphaComponent(0.55)
                visual.progressRing.path = arcPath(radius: ringRadius, progress: 1.0)
                visual.progressRing.strokeColor = sage
                unlockedPoints.append(visual.root.position)
            case .resonating(let progress):
                visual.plinth.fillColor = terracotta.withAlphaComponent(0.18 + CGFloat(progress) * 0.25)
                visual.plinth.strokeColor = terracotta
                visual.halo.strokeColor = terracotta.withAlphaComponent(0.42)
                visual.progressRing.path = arcPath(radius: ringRadius, progress: progress)
                visual.progressRing.strokeColor = terracotta
            case .locked:
                visual.plinth.fillColor = neutralFill
                visual.plinth.strokeColor = isActive ? terracotta : neutralStroke
                visual.halo.strokeColor = isActive ? terracotta.withAlphaComponent(0.32) : .clear
                visual.progressRing.path = nil
            }
        }

        // Connect awakened nodes with golden acoustic beam
        if unlockedPoints.count >= 2 {
            let path = CGMutablePath()
            path.move(to: unlockedPoints[0])
            for pt in unlockedPoints.dropFirst() {
                path.addLine(to: pt)
            }
            connectionBeamNode?.path = path
        } else {
            connectionBeamNode?.path = nil
        }

        // Bridge elevation visual feedback
        if let deck = bridgeDeckNode, size.height > 10 {
            let floorTop = size.height * 0.16 + 12
            let targetY = floorTop + CGFloat(bridgeElevation) * (size.height * 0.15)
            deck.position.y = targetY
            deck.fillColor = (bridgeElevation >= 0.99 ? sage : UIColor(Color(lightHex: 0x2A6F77, darkHex: 0x52A7B0))).withAlphaComponent(0.38)
        }
    }

    private func arcPath(radius: CGFloat, progress: Double) -> CGPath? {
        let clamped = max(0.02, min(1.0, progress))
        let startAngle = CGFloat.pi * 0.5
        let endAngle = startAngle - CGFloat(clamped * 2.0 * .pi)
        let path = CGMutablePath()
        path.addArc(center: .zero, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
        return path
    }

    private func positionOrbAndWaveImmediate(phaseTime: TimeInterval) {
        let w = max(320, size.width)
        let h = max(240, size.height)
        let stageTop = h * 0.84
        let stageBottom = h * 0.28

        if let orb = playerOrbNode, let aura = playerAuraNode {
            let targetX: CGFloat = activeIndex < nodeVisuals.count
                ? max(w * 0.10, nodeVisuals[activeIndex].basePosition.x - 56)
                : w * 0.5
            let targetY = stageBottom + orbTargetYRatio * (stageTop - stageBottom)
            orb.position = CGPoint(x: targetX, y: targetY)
            aura.position = orb.position
            aura.setScale(orbActive ? CGFloat(1.0 + orbAmplitude * 0.55) : 0.72)
            orb.alpha = orbActive ? 1.0 : 0.5
        }

        drawStandingWave(phaseTime: phaseTime)
    }

    private func drawStandingWave(phaseTime: TimeInterval) {
        guard let wave = waveRibbonNode else { return }
        if orbActive, activeIndex < nodeVisuals.count, let orb = playerOrbNode {
            let dest = nodeVisuals[activeIndex].root.position
            let path = CGMutablePath()
            let segments = 26
            for i in 0...segments {
                let u = CGFloat(i) / CGFloat(segments)
                let x = orb.position.x + (dest.x - orb.position.x) * u
                let yBase = orb.position.y + (dest.y - orb.position.y) * u
                let envelope = sin(.pi * u)
                let amp = CGFloat(6.0 + orbAmplitude * 15.0) * envelope
                let y = yBase + sin(u * .pi * 4.0 + CGFloat(phaseTime) * 12.0) * amp
                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
            wave.path = path
        } else {
            wave.path = nil
        }
    }

    public override func update(_ currentTime: TimeInterval) {
        let w = max(320, size.width)
        let h = max(240, size.height)
        let stageTop = h * 0.84
        let stageBottom = h * 0.28

        if let orb = playerOrbNode, let aura = playerAuraNode {
            let targetX: CGFloat = activeIndex < nodeVisuals.count
                ? max(w * 0.10, nodeVisuals[activeIndex].basePosition.x - 56)
                : w * 0.5
            let targetY = stageBottom + orbTargetYRatio * (stageTop - stageBottom)
            orb.position.x += (targetX - orb.position.x) * 0.16
            orb.position.y += (targetY - orb.position.y) * 0.22
            aura.position = orb.position

            let pulse = orbActive ? (1.0 + CGFloat(orbAmplitude) * 0.55 + 0.08 * sin(CGFloat(currentTime) * 7.0)) : 0.72
            aura.setScale(pulse)
            orb.alpha = orbActive ? 1.0 : 0.5
        }

        drawStandingWave(phaseTime: currentTime)
    }
}
