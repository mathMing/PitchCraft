import Foundation

/// Errors raised while activating an acoustic or hardware pitch input stream.
public enum PitchInputError: Error, LocalizedError, Sendable, Equatable {
    case microphonePermissionDenied
    case audioHardwareUnavailable
    case bluetoothUnavailable
    case deviceNotConnected
    case alreadyFailed(String)

    public var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Microphone access is required for live voice and whistle tuning. You can switch to Touch Ribbon anytime."
        case .audioHardwareUnavailable:
            return "No active audio input device was detected on this device or simulator."
        case .bluetoothUnavailable:
            return "Bluetooth is powered off or unauthorized. Use Virtual Ocarina or Touch Ribbon to continue."
        case .deviceNotConnected:
            return "No PitchCraft Ocarina peripheral is currently connected."
        case .alreadyFailed(let reason):
            return reason
        }
    }
}

/// Unified interface implemented by Microphone YIN, Touch Ribbon, Demo Replay, and ESP32 BLE Ocarina.
@MainActor
public protocol PitchInputSource: AnyObject {
    var sourceKind: InputSourceKind { get }
    var isRunning: Bool { get }
    var frames: AsyncStream<PitchFrame> { get }
    func start() async throws
    func stop()
}
