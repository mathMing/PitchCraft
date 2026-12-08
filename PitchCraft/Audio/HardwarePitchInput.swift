@preconcurrency import CoreBluetooth
import Foundation
import Observation
import PitchCraftCore

public struct DiscoveredOcarinaDevice: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let name: String
    public let rssi: Int

    public init(id: UUID, name: String, rssi: Int) {
        self.id = id
        self.name = name
        self.rssi = rssi
    }
}

/// CoreBluetooth + Virtual ESP32 Ocarina pitch input supporting both standard BLE MIDI (`03B80E5A-...`)
/// and PitchCraft's 8-byte breath/fingering telemetry characteristic (`50495443-...`).
@Observable
@MainActor
public final class HardwarePitchInput: NSObject, PitchInputSource {
    public let sourceKind: InputSourceKind = .bleOcarina
    public private(set) var isRunning: Bool = false
    public private(set) var bluetoothStateText: String = "Idle (Ready for Scan or Virtual Lab)"
    public private(set) var isScanning: Bool = false
    public private(set) var discoveredDevices: [DiscoveredOcarinaDevice] = []
    public private(set) var connectedDeviceName: String?
    public private(set) var latestPacket: OcarinaTelemetryPacket?
    public private(set) var latestMIDIEvent: BLEMIDIEvent?
    public private(set) var packetsDecodedCount: Int = 0
    public private(set) var lastPacketHex: String = "A5 01 00 0F 00 20 64 CE"
    public private(set) var lastDecodeError: String?

    private let streamPair = AsyncStream<PitchFrame>.makeStream(bufferingPolicy: .bufferingNewest(8))
    public var frames: AsyncStream<PitchFrame> { streamPair.stream }

    private var centralManager: CBCentralManager?
    private var peripheralsByID: [UUID: CBPeripheral] = [:]
    private var activePeripheral: CBPeripheral?
    private var startDate = Date()
    private var virtualPulseTask: Task<Void, Never>?

    // Virtual ESP32 state used when testing without physical ESP32 hardware
    public var virtualBreathPressure: UInt8 = 0
    public var virtualKeysMask: UInt8 = 0b1111
    public var virtualPitchBendRaw: Int16 = 0

    public override init() {
        super.init()
    }

    public func start() async throws {
        isRunning = true
        startDate = Date()
    }

    public func stop() {
        isRunning = false
        stopScan()
        virtualPulseTask?.cancel()
        virtualPulseTask = nil
        if let peripheral = activePeripheral {
            centralManager?.cancelPeripheralConnection(peripheral)
        }
        activePeripheral = nil
        connectedDeviceName = nil
        streamPair.continuation.yield(.unvoiced(source: .bleOcarina))
    }

    public func beginBluetoothScan() {
        if centralManager == nil {
            centralManager = CBCentralManager(delegate: self, queue: nil)
        }
        guard let central = centralManager else { return }
        if central.state == .poweredOn {
            startScanningInternal(central)
        } else {
            bluetoothStateText = "Checking Bluetooth adapter..."
        }
    }

    public func stopScan() {
        isScanning = false
        centralManager?.stopScan()
    }

    public func connect(to device: DiscoveredOcarinaDevice) {
        guard let central = centralManager, let peripheral = peripheralsByID[device.id] else { return }
        stopScan()
        activePeripheral = peripheral
        peripheral.delegate = self
        central.connect(peripheral, options: nil)
        bluetoothStateText = "Connecting to \(device.name)..."
    }

    /// Encodes virtual sensor controls using the real `BLEPacketCodec`, validates XOR checksum via `decode`,
    /// and emits a live `PitchFrame` into the game pipeline — guaranteeing 1:1 parity with physical ESP32 hardware.
    public func emitVirtualPacket(
        breath: UInt8,
        keysMask: UInt8,
        pitchBendRaw: Int16 = 0,
        batteryPercent: UInt8 = 94
    ) {
        self.virtualBreathPressure = breath
        self.virtualKeysMask = keysMask & 0x0F
        self.virtualPitchBendRaw = pitchBendRaw

        let rawPacket = OcarinaTelemetryPacket(
            breathPressure: breath,
            keysMask: keysMask,
            pitchBendRaw: pitchBendRaw,
            batteryPercent: batteryPercent
        )
        let bytes = BLEPacketCodec.encode(rawPacket)
        processIncomingTelemetryData(bytes)
    }

    public func runVirtualMelodyDemo() {
        virtualPulseTask?.cancel()
        virtualPulseTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.isRunning = true
            let pattern: [(keys: UInt8, bend: Int16)] = [
                (0b1111, 0),    // C4
                (0b1101, 0),    // D4
                (0b1011, 0),    // E4
                (0b1000, 120),  // G4 + slight expressive lip bend
                (0b0011, 0)     // C5
            ]
            for step in pattern {
                if Task.isCancelled { break }
                for _ in 0..<18 {
                    if Task.isCancelled { break }
                    self.emitVirtualPacket(breath: 92, keysMask: step.keys, pitchBendRaw: step.bend)
                    try? await Task.sleep(for: .milliseconds(35))
                }
            }
            self.emitVirtualPacket(breath: 0, keysMask: 0b1111, pitchBendRaw: 0)
        }
    }

    private func processIncomingTelemetryData(_ data: Data) {
        lastPacketHex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        do {
            let decoded = try BLEPacketCodec.decode(data)
            latestPacket = decoded
            packetsDecodedCount += 1
            lastDecodeError = nil
            let frame = BLEPacketCodec.pitchFrame(
                from: decoded,
                timestamp: Date().timeIntervalSince(startDate)
            )
            streamPair.continuation.yield(frame)
        } catch {
            lastDecodeError = error.localizedDescription
        }
    }

    private func processIncomingBLEMIDIData(_ data: Data) {
        let events = BLEPacketCodec.decodeBLEMIDIPacket(data)
        for event in events {
            latestMIDIEvent = event
            packetsDecodedCount += 1
            if event.isNoteOn {
                let amp = Double(event.velocity) / 127.0
                streamPair.continuation.yield(
                    .fromContinuousMIDI(
                        Double(event.midiNote),
                        amplitude: amp,
                        confidence: 0.99,
                        timestamp: Date().timeIntervalSince(startDate),
                        source: .bleOcarina
                    )
                )
            } else if event.isNoteOff {
                streamPair.continuation.yield(.unvoiced(timestamp: Date().timeIntervalSince(startDate), source: .bleOcarina))
            }
        }
    }

    private func startScanningInternal(_ central: CBCentralManager) {
        discoveredDevices.removeAll()
        isScanning = true
        bluetoothStateText = "Scanning for PitchCraft Ocarina / BLE MIDI..."
        let serviceUUIDs = [
            CBUUID(string: BLEPacketCodec.ocarinaServiceUUID),
            CBUUID(string: BLEPacketCodec.bleMIDIServiceUUID)
        ]
        central.scanForPeripherals(withServices: serviceUUIDs, options: [
            CBCentralManagerScanOptionAllowDuplicatesKey: false
        ])
    }
}

extension HardwarePitchInput: CBCentralManagerDelegate {
    nonisolated public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch state {
            case .poweredOn:
                self.bluetoothStateText = "Bluetooth Ready"
                if self.isScanning {
                    self.startScanningInternal(central)
                }
            case .poweredOff:
                self.bluetoothStateText = "Bluetooth Powered Off — Virtual Ocarina available"
                self.isScanning = false
            case .unauthorized:
                self.bluetoothStateText = "Bluetooth Permission Denied — Virtual Ocarina available"
                self.isScanning = false
            case .unsupported:
                self.bluetoothStateText = "BLE Unavailable on Simulator — Use Virtual Ocarina Lab"
                self.isScanning = false
            default:
                self.bluetoothStateText = "Bluetooth Initializing..."
            }
        }
    }

    nonisolated public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let id = peripheral.identifier
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "PitchCraft Ocarina"
        let rssiValue = RSSI.intValue
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.peripheralsByID[id] = peripheral
            let item = DiscoveredOcarinaDevice(id: id, name: name, rssi: rssiValue)
            if !self.discoveredDevices.contains(where: { $0.id == id }) {
                self.discoveredDevices.append(item)
            }
        }
    }

    nonisolated public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        let name = peripheral.name ?? "PitchCraft Ocarina"
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.connectedDeviceName = name
            self.bluetoothStateText = "Connected to \(name)"
            peripheral.discoverServices([
                CBUUID(string: BLEPacketCodec.ocarinaServiceUUID),
                CBUUID(string: BLEPacketCodec.bleMIDIServiceUUID)
            ])
        }
    }
}

extension HardwarePitchInput: CBPeripheralDelegate {
    nonisolated public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let services = peripheral.services else { return }
        for service in services {
            peripheral.discoverCharacteristics([
                CBUUID(string: BLEPacketCodec.ocarinaTelemetryUUID),
                CBUUID(string: BLEPacketCodec.bleMIDICharacteristicUUID)
            ], for: service)
        }
    }

    nonisolated public func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard error == nil, let characteristics = service.characteristics else { return }
        for char in characteristics {
            if char.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: char)
            }
        }
    }

    nonisolated public func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil, let data = characteristic.value else { return }
        let uuidString = characteristic.uuid.uuidString.uppercased()
        Task { @MainActor [weak self] in
            guard let self else { return }
            if uuidString == BLEPacketCodec.ocarinaTelemetryUUID.uppercased() {
                self.processIncomingTelemetryData(data)
            } else if uuidString == BLEPacketCodec.bleMIDICharacteristicUUID.uppercased() {
                self.processIncomingBLEMIDIData(data)
            }
        }
    }
}
