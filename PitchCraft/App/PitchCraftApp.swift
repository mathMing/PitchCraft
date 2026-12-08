import PitchCraftCore
import SwiftData
import SwiftUI
import UIKit

public enum PitchCraftRoute: Hashable {
    case playChapter(String)
    case calibration
    case sandbox
    case hardwareLab
}

@main
public struct PitchCraftApp: App {
    private let modelContainer = PitchCraftPersistence.makeModelContainer()
    @State private var viewModel = PuzzleViewModel()
    @State private var navigationPath: [PitchCraftRoute]
    @State private var didApplyLaunchArgs = false

    public init() {
        let args = ProcessInfo.processInfo.arguments
        if let flagIdx = args.firstIndex(of: "-launchScreen"), flagIdx + 1 < args.count {
            let target = args[flagIdx + 1]
            switch target {
            case "chapter1", "complete":
                _navigationPath = State(initialValue: [.playChapter(ChapterDefinition.allChapters[0].id)])
            case "chapter2":
                _navigationPath = State(initialValue: [.playChapter(ChapterDefinition.allChapters[1].id)])
            case "calibration":
                _navigationPath = State(initialValue: [.calibration])
            case "sandbox":
                _navigationPath = State(initialValue: [.sandbox])
            case "hardware":
                _navigationPath = State(initialValue: [.hardwareLab])
            default:
                _navigationPath = State(initialValue: [])
            }
        } else {
            _navigationPath = State(initialValue: [])
        }
    }

    public var body: some Scene {
        WindowGroup {
            NavigationStack(path: $navigationPath) {
                CitadelHubView(
                    viewModel: viewModel,
                    onOpenChapter: { chapter in
                        navigationPath.append(.playChapter(chapter.id))
                    },
                    onOpenCalibration: {
                        navigationPath.append(.calibration)
                    },
                    onOpenSandbox: {
                        navigationPath.append(.sandbox)
                    },
                    onOpenHardware: {
                        navigationPath.append(.hardwareLab)
                    }
                )
                .navigationDestination(for: PitchCraftRoute.self) { route in
                    switch route {
                    case .playChapter:
                        PuzzlePlayView(viewModel: viewModel)
                    case .calibration:
                        CalibrationView(viewModel: viewModel)
                    case .sandbox:
                        AcousticSandboxView(viewModel: viewModel)
                    case .hardwareLab:
                        HardwareLabView(viewModel: viewModel)
                    }
                }
            }
            .tint(PitchCraftTheme.terracotta)
            .task {
                guard !didApplyLaunchArgs else { return }
                didApplyLaunchArgs = true
                viewModel.attachModelContext(modelContainer.mainContext)
                await applyAutomationLaunchArgumentsIfPresent()
            }
        }
        .modelContainer(modelContainer)
    }

    private func applyAutomationLaunchArgumentsIfPresent() async {
        let args = ProcessInfo.processInfo.arguments
        guard let flagIdx = args.firstIndex(of: "-launchScreen"),
              flagIdx + 1 < args.count else {
            return
        }
        let target = args[flagIdx + 1]
        let demoActive = args.contains("-demoActive")
        let isDark = UITraitCollection.current.userInterfaceStyle == .dark

        switch target {
        case "hub":
            break
        case "chapter1":
            let ch = ChapterDefinition.allChapters[0]
            viewModel.selectChapter(ch, isDark: isDark)
            if demoActive {
                viewModel.prepareVisualInspectionSnapshot(chapterIndex: 0, lockedCount: 1, demoMIDI: 67.04)
            }
        case "chapter2":
            let ch = ChapterDefinition.allChapters[1]
            viewModel.selectChapter(ch, isDark: isDark)
            if demoActive {
                viewModel.prepareVisualInspectionSnapshot(chapterIndex: 1, lockedCount: 1, demoMIDI: 64.02)
            }
        case "complete":
            let ch = ChapterDefinition.allChapters[0]
            viewModel.selectChapter(ch, isDark: isDark)
            viewModel.prepareVisualInspectionSnapshot(chapterIndex: 0, lockedCount: 2, demoMIDI: 67.0)
            try? await Task.sleep(for: .milliseconds(450))
            viewModel.prepareCompletionSnapshot()
        case "hardware":
            viewModel.hardwareInput.emitVirtualPacket(breath: 92, keysMask: 0b1000, pitchBendRaw: 120)
        default:
            break
        }
    }
}
