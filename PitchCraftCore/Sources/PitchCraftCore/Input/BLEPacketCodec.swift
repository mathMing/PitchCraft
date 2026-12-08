import Foundation

/// Parsed 8-byte telemetry packet emitted by the ESP32-S3 PitchCraft Ocarina over BLE.
public struct OcarinaTelemetryPacket: Sendable, Equatable {
    public static let magicHeader: UInt8 = 0xA5
    public static let protocolVersion: UInt8 = 1
    public static let packetLength = 8

    public let version: UInt8
    public let breathPressure: UInt8       // 0...127
    public let keysMask: UInt8             // 4-bit finger hole mask (0...15)
    public let pitchBendRaw: Int16         // -8192...8191 centered at 0
    public let batteryPercent: UInt8       // 0...100

    public init(
        version: UInt8 = OcarinaTelemetryPacket.protocolVersion,
        breathPressure: UInt8,
        keysMask: UInt8,
        pitchBendRaw: Int16 = 0,
        batteryPercent: UInt8 = 100
    ) {
        self.version = version
        self.breathPressure = min(127, breathPressure)
        self.keysMask = keysMask & 0x0F
        self.pitchBendRaw = max(-8192, min(8191, pitchBendRaw))
        self.batteryPercent = min(100, batteryPercent)
    }

    /// Normalized breath amplitude in `0.0...1.0`.
    public var normalizedBreath: Double {
        Double(breathPressure) / 127.0
    }

    /// Pitch bend in semitones (`-2.0...+2.0`).
    public var pitchBendSemitones: Double {
        Double(pitchBendRaw) / 4096.0
    }
}

/// Standard BLE MIDI event parsed from the Apple BLE MIDI characteristic (`7772E5DB-...`).
public struct BLEMIDIEvent: Sendable, Equatable {
    public let statusByte: UInt8
    public let midiNote: UInt8
    public let velocity: UInt8

    public init(statusByte: UInt8, midiNote: UInt8, velocity: UInt8) {
        self.statusByte = statusByte
        self.midiNote = midiNote
        self.velocity = velocity
    }

    public var isNoteOn: Bool {
        (statusByte & 0xF0) == 0x90 && velocity > 0
    }

    public var isNoteOff: Bool {
        let kind = statusByte & 0xF0
        return kind == 0x80 || (kind == 0x90 && velocity == 0)
    }
}

/// Errors produced when decoding corrupted or malformed BLE payloads.
public enum BLEPacketCodecError: Error, LocalizedError, Sendable, Equatable {
    case invalidLength(expected: Int, actual: Int)
    case invalidHeader(UInt8)
    case unsupportedVersion(UInt8)
    case checksumMismatch(expected: UInt8, actual: UInt8)

    public var errorDescription: String? {
        switch self {
        case .invalidLength(let expected, let actual):
            return "Expected \(expected) bytes, received \(actual)."
        case .invalidHeader(let header):
            return String(format: "Unexpected packet header 0x%02X.", header)
        case .unsupportedVersion(let version):
            return "Unsupported telemetry protocol version \(version)."
        case .checksumMismatch(let expected, let actual):
            return String(format: "Checksum mismatch (expected 0x%02X, got 0x%02X).", expected, actual)
        }
    }
}

/// Shared binary protocol constants and codecs synchronized between iOS and `PitchCraftOcarina.ino`.
public enum BLEPacketCodec: Sendable {
    public static let bleMIDIServiceUUID = "03B80E5A-EDE8-4B33-A751-6CE34EC4C700"
    public static let bleMIDICharacteristicUUID = "7772E5DB-3868-4112-A1A9-F2669D106BF3"
    public static let ocarinaServiceUUID = "50495443-4843-5241-4654-000000000001"
    public static let ocarinaTelemetryUUID = "50495443-4843-5241-4654-000000000002"

    /// Cross-fingering table for a 4-hole English pendant ocarina in C major / chromatic extension.
    /// Bit 0 = Thumb/Hole 1 (lowest), Bit 3 = Ring/Hole 4 (highest); `1` = hole covered.
    /// Covering all 4 holes (`0b1111`) sounds C4 (MIDI 60); uncovering holes ascends step-by-step.
    public static let fourHoleFingeringMIDI: [Int] = [
        76, // 0000 -> E5
        74, // 0001 -> D5
        73, // 0010 -> C#5
        72, // 0011 -> C5
        71, // 0100 -> B4
        70, // 0101 -> A#4
        69, // 0110 -> A4
        68, // 0111 -> G#4
        67, // 1000 -> G4
        66, // 1001 -> F#4
        65, // 1010 -> F4
        64, // 1011 -> E4
        63, // 1100 -> D#4
        62, // 1101 -> D4
        61, // 1110 -> C#4
        60  // 1111 -> C4
    ]

    /// Maps a 4-bit covered-hole bitmask (`0...15`) to an integer MIDI note.
    public static func midiNote(forKeysMask keysMask: UInt8) -> Int {
        let index = Int(keysMask & 0x0F)
        return fourHoleFingeringMIDI[index]
    }

    /// Encodes a telemetry packet into the exact 8-byte wire format:
    /// `[0xA5, version, breath(0..127), keysMask(0..15), pitchBendLo, pitchBendHi, battery(0..100), xorChecksum]`
    /// where `pitchBend` is stored unsigned biased by `+8192` (`0...16383`) for clean cross-platform endianness.
    public static func encode(_ packet: OcarinaTelemetryPacket) -> Data {
        let biasedBend = UInt16(bitPattern: Int16(packet.pitchBendRaw + 8192))
        let bendLo = UInt8(biasedBend & 0xFF)
        let bendHi = UInt8((biasedBend >> 8) & 0xFF)

        var bytes: [UInt8] = [
            OcarinaTelemetryPacket.magicHeader,
            packet.version,
            min(127, packet.breathPressure),
            packet.keysMask & 0x0F,
            bendLo,
            bendHi,
            min(100, packet.batteryPercent)
        ]

        let checksum = bytes.reduce(UInt8(0), ^)
        bytes.append(checksum)
        return Data(bytes)
    }

    /// Validates and decodes an 8-byte telemetry packet.
    public static func decode(_ data: Data) throws -> OcarinaTelemetryPacket {
        guard data.count == OcarinaTelemetryPacket.packetLength else {
            throw BLEPacketCodecError.invalidLength(
                expected: OcarinaTelemetryPacket.packetLength,
                actual: data.count
            )
        }

        let bytes = [UInt8](data)
        guard bytes[0] == OcarinaTelemetryPacket.magicHeader else {
            throw BLEPacketCodecError.invalidHeader(bytes[0])
        }
        guard bytes[1] == OcarinaTelemetryPacket.protocolVersion else {
            throw BLEPacketCodecError.unsupportedVersion(bytes[1])
        }

        let expectedChecksum = bytes[0..<7].reduce(UInt8(0), ^)
        guard bytes[7] == expectedChecksum else {
            throw BLEPacketCodecError.checksumMismatch(expected: expectedChecksum, actual: bytes[7])
        }

        let biasedBend = UInt16(bytes[4]) | (UInt16(bytes[5]) << 8)
        let signedBend = Int16(clamping: Int(biasedBend) - 8192)

        return OcarinaTelemetryPacket(
            version: bytes[1],
            breathPressure: min(127, bytes[2]),
            keysMask: bytes[3] & 0x0F,
            pitchBendRaw: signedBend,
            batteryPercent: min(100, bytes[6])
        )
    }

    /// Converts a valid telemetry packet directly into a real-time `PitchFrame`.
    public static func pitchFrame(
        from packet: OcarinaTelemetryPacket,
        breathThreshold: UInt8 = 12,
        timestamp: TimeInterval = 0
    ) -> PitchFrame {
        guard packet.breathPressure >= breathThreshold else {
            return .unvoiced(
                timestamp: timestamp,
                amplitude: packet.normalizedBreath,
                source: .bleOcarina
            )
        }
        let baseMIDI = Double(midiNote(forKeysMask: packet.keysMask))
        let continuousMIDI = baseMIDI + packet.pitchBendSemitones
        return .fromContinuousMIDI(
            continuousMIDI,
            amplitude: packet.normalizedBreath,
            confidence: 0.98,
            timestamp: timestamp,
            source: .bleOcarina
        )
    }

    /// Parses simple 5-byte Apple BLE MIDI packets (`[header, timestamp, status, data1, data2]`).
    public static func decodeBLEMIDIPacket(_ data: Data) -> [BLEMIDIEvent] {
        let bytes = [UInt8](data)
        guard bytes.count >= 5 else { return [] }
        // Header byte has MSB = 1, timestamp byte has MSB = 1
        guard (bytes[0] & 0x80) != 0, (bytes[1] & 0x80) != 0 else { return [] }

        var events: [BLEMIDIEvent] = []
        var index = 2
        while index + 2 < bytes.count {
            let status = bytes[index]
            if (status & 0x80) != 0 {
                let d1 = bytes[index + 1] & 0x7F
                let d2 = bytes[index + 2] & 0x7F
                events.append(BLEMIDIEvent(statusByte: status, midiNote: d1, velocity: d2))
                index += 3
                // Optional running timestamp byte before next message
                if index < bytes.count, (bytes[index] & 0x80) != 0 {
                    index += 1
                }
            } else {
                index += 1
            }
        }
        return events
    }
}
