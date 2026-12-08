# PitchCraft ESP32-S3 Ocarina Hardware Specification

> **Standalone Hardware Companion for PitchCraft (iOS)** — Turn a \$6 ESP32-S3 board + breath sensor + 4 copper touch pads into a wireless wind synthesizer compatible with both **PitchCraft** and **Apple GarageBand / CoreMIDI**.

---

## 1. Bill of Materials (Total ≈ ¥45–¥65 RMB)

| Component | Recommended Part | Approx. Cost | Pin Connection |
| :--- | :--- | :--- | :--- |
| MCU | ESP32-S3-DevKitC-1 (or Seeed XIAO ESP32-S3) | ¥25 | USB-C / 3.7V LiPo |
| Breath Sensor | XGZP6847A Analog Pressure Sensor (0–5 kPa) or Electret Envelope | ¥14 | `GPIO1` (`ADC1_CH0`) |
| 4 Finger Pads | Copper foil / Conductive filament pads | ¥2 | `GPIO4, GPIO5, GPIO6, GPIO7` (Capacitive Touch) |
| Lip Pitch Bend | Optional 10k linear slider or FSR pressure strip | ¥5 | `GPIO2` (`ADC1_CH1`) |
| Enclosure | 3D-printed pendant ocarina shell (PLA) | ¥5 | — |

---

## 2. Dual BLE GATT Architecture

| Service / Characteristic | UUID | Purpose |
| :--- | :--- | :--- |
| **Apple BLE MIDI Service** | `03B80E5A-EDE8-4B33-A751-6CE34EC4C700` | Interoperates with GarageBand, Logic Pro, and CoreMIDI |
| BLE MIDI Characteristic | `7772E5DB-3868-4112-A1A9-F2669D106BF3` | 5-byte `[header, timestamp, status, note, velocity]` |
| **PitchCraft Ocarina Service** | `50495443-4843-5241-4654-000000000001` | High-rate breath + lip-bend telemetry |
| Telemetry Characteristic | `50495443-4843-5241-4654-000000000002` | 8-byte XOR-verified stream at 50 Hz |

---

## 3. 8-Byte Telemetry Wire Protocol (`BLEPacketCodec v1`)

Every packet is strictly **8 bytes** (`Little-Endian` for 16-bit values):

| Byte Index | Field | Type / Range | Description |
| :--- | :--- | :--- | :--- |
| `0` | `magicHeader` | `0xA5` | Frame synchronization byte |
| `1` | `version` | `0x01` | Protocol version `1` |
| `2` | `breathPressure` | `0...127` | MIDI-normalized breath intensity (`< 12` = silence gate) |
| `3` | `keysMask` | `0x00...0x0F` | Lower 4 bits: `bit0=H1 ... bit3=H4` (`1` = covered) |
| `4` | `pitchBendLo` | `UInt8` | Low byte of `UInt16(pitchBendRaw + 8192)` |
| `5` | `pitchBendHi` | `UInt8` | High byte of `UInt16(pitchBendRaw + 8192)` (`4096 = 1.0 st`) |
| `6` | `batteryPercent` | `0...100` | Remaining battery percentage |
| `7` | `xorChecksum` | `UInt8` | `bytes[0] ^ bytes[1] ^ ... ^ bytes[6]` |

---

## 4. 4-Hole Cross-Fingering Chart (`fourHoleFingeringMIDI`)

| Covered Mask (`H4 H3 H2 H1`) | MIDI Note | Pitch |
| :--- | :--- | :--- |
| `1111` (`0x0F`) | `60` | **C4** |
| `1101` (`0x0D`) | `62` | **D4** |
| `1011` (`0x0B`) | `64` | **E4** |
| `1010` (`0x0A`) | `65` | **F4** |
| `1000` (`0x08`) | `67` | **G4** |
| `0110` (`0x06`) | `69` | **A4** |
| `0100` (`0x04`) | `71` | **B4** |
| `0011` (`0x03`) | `72` | **C5** |
| `0000` (`0x00`) | `76` | **E5** |

---

## 5. Testing Without Physical Hardware

Open **Ocarina BLE Lab** directly inside **PitchCraft** on iPhone or Simulator:
1. Toggle holes `H1`–`H4`, sweep **Breath Pressure** and **Lip Pitch Bend**, or tap **Play C–G–C**.
2. Every virtual control encodes a genuine 8-byte frame through `BLEPacketCodec.encode`, passes through `BLEPacketCodec.decode` XOR validation, and prints live hex frames into the on-screen inspector while driving the real-time synthesizer and puzzle world.
