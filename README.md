<div align="center">

<img src="PitchCraft/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="PitchCraft App Icon" width="120" height="120" />

# PitchCraft · 声波迷城

**Shape stone architecture with living pitch — real-time YIN acoustic puzzle, on-device AI counterpoint, and ESP32-S3 BLE ocarina companion for iOS.**

[![CI](https://github.com/mathMing/PitchCraft/actions/workflows/ci.yml/badge.svg)](https://github.com/mathMing/PitchCraft/actions/workflows/ci.yml)
![Swift 6.0](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)
![Platform iOS 18.0+](https://img.shields.io/badge/iOS-18.0%2B-1F1D1A?logo=apple)
[![License: MIT](https://img.shields.io/badge/License-MIT-2A6F77.svg)](LICENSE)

</div>

---

**PitchCraft** turns any human voice, whistle, single-finger touch glissando, or low-cost ESP32-S3 BLE wind controller into an architectural tuning key inside a sunlit acoustic citadel. Built natively in Swift 6 (`SwiftUI` + `SpriteKit` + `Accelerate/vDSP` + `AVAudioSourceNode` + `CoreHaptics` + `CoreBluetooth` + `SwiftData`), **PitchCraft** runs 100% offline on a single iPhone—while providing a seamless hardware bridge for DIY wireless instruments.

---

## Screenshots (iPhone 16 Pro · iOS 18.3 Simulator)

| Citadel Hub (Light) | Citadel Hub (Dark) | Chapter 1 · Resonance Gate | Chapter 2 · Counterweight Bridge |
| :---: | :---: | :---: | :---: |
| <img src="Docs/screenshots/01_hub_light.png" width="210" alt="Citadel Hub Light" /> | <img src="Docs/screenshots/02_hub_dark.png" width="210" alt="Citadel Hub Dark" /> | <img src="Docs/screenshots/04_chapter1_resonance_gate.png" width="210" alt="Chapter 1 Resonance Gate" /> | <img src="Docs/screenshots/05_chapter2_bridge_active.png" width="210" alt="Chapter 2 Counterweight Bridge" /> |

| Completion Postcard & Coach | AI Harmonic Studio | ESP32 Ocarina BLE Lab | Accessibility Large Type |
| :---: | :---: | :---: | :---: |
| <img src="Docs/screenshots/06_chapter_complete_postcard.png" width="210" alt="Chapter Complete Postcard" /> | <img src="Docs/screenshots/08_ai_harmony_studio.png" width="210" alt="AI Harmonic Studio" /> | <img src="Docs/screenshots/09_ocarina_hardware_lab.png" width="210" alt="Ocarina BLE Lab" /> | <img src="Docs/screenshots/03_hub_large_type.png" width="210" alt="Accessibility Large Type" /> |

---

## Core Highlights & Technical Innovations

- **Sub-4-Cent YIN Pitch Engine (`Accelerate / vDSP`)**: `YINPitchDetector` computes CMNDF + parabolic sub-sample interpolation using vectorized `vDSP_vsub`, `vDSP_svesq`, and `vDSP_rmsqv` with preallocated scratch buffers, paired with median filtering and voicing hysteresis (`PitchSmoother`).
- **Sound-Driven `SpriteKit` Architecture + `CoreHaptics`**: Every chapter translates acoustic physics—standing-wave pillar locks, interval-weighted counterweight bridges, Lydian refraction prisms, echo call-and-response spires—into synchronized stone kinematics, standing-wave Canvas visuals, and haptic resonance ticks.
- **Zero-Allocation Additive Synthesizer (`AVAudioSourceNode`)**: Lock-guarded render callback synthesizes tactile touch-ribbon tones, reference bells, and warm 3-voice accompaniment beds cleanly without audio-thread heap allocations.
- **On-Device AI Counterpoint & Guarded Coaching**:
  - `HarmonicAIEngine` generates 3-voice accompaniment in real time via voice-leading cost minimization (avoiding parallel fifths/octaves across *Warm Lydian*, *Aegean Quartal*, *Chorale Counterpoint*, and *Pentatonic Silk*).
  - `AcousticCoachAI` uses iOS 26 `FoundationModels` (`#if canImport(FoundationModels)` + `#available(iOS 26.0, *)`) when present on device, seamlessly falling back to a telemetry-grounded deterministic acoustic coach on iOS 18.
- **Universal Range Calibration & Quiet-Room Accessibility**: 3-step `VocalRangeCalibrator` transposes all five chapters to bass, baritone, alto, soprano, or whistle registers, while the **Touch Pitch Ribbon**, **Auto-Play Demo**, VoiceOver labels, and `accessibility-large` Dynamic Type stacking ensure full playability anywhere.
- **Dual-Protocol ESP32-S3 BLE Ocarina**: Speaks both **Apple BLE MIDI** (compatible with GarageBand / CoreMIDI) and PitchCraft's **8-byte XOR-verified breath/fingering telemetry protocol** (`BLEPacketCodec`), testable right inside the app via the built-in **Virtual 4-Hole Ocarina**.

---

## Architecture & Repository Layout

```mermaid
flowchart LR
    Inputs["Mic YIN / Touch Ribbon / Demo / ESP32 BLE"] --> Frames["Normalized PitchFrame (~43–60 Hz)"]
    Frames --> Sim["PuzzleSimulation (PitchCraftCore)"]
    Frames --> AI["HarmonicAIEngine (3-Voice Counterpoint)"]
    Sim --> Scene["SpriteKit Stage + CoreHaptics"]
    AI --> Synth["AVAudioSourceNode Synth"]
    Sim --> Coach["AcousticCoachAI + SwiftData"]
```

| Path | Role |
| :--- | :--- |
| [`PitchCraftCore/`](PitchCraftCore/Package.swift) | Platform-independent Swift 6 library (`DSP`, `Input`, `AI`, `Game`) + Swift Testing suite (14 tests) |
| [`PitchCraft/`](PitchCraft/App/PitchCraftApp.swift) | Native iOS 18+ app (`Audio`, `Design`, `GameScene`, `Views`, `Persistence`, `Assets.xcassets`) |
| [`PitchCraftTests/`](PitchCraftTests/PitchCraftTests.swift) | App integration tests covering SwiftData persistence, snapshots, and virtual BLE codec |
| [`Hardware/`](Hardware/HARDWARE_SPEC.md) | Dual-protocol ESP32-S3 firmware ([`PitchCraftOcarina.ino`](Hardware/ESP32_Ocarina_Firmware/PitchCraftOcarina.ino)) + BOM & wire spec |
| [`Docs/`](Docs/DESIGN_REVIEW.md) | 5-dimension visual review ([`DESIGN_REVIEW.md`](Docs/DESIGN_REVIEW.md)), screenshots, and competition drafts ([`DESIGN_AND_COMPETITION_BRIEF.md`](Docs/DESIGN_AND_COMPETITION_BRIEF.md)) |
| [`scripts/`](scripts/generate_xcodeproj.py) | Deterministic Xcode project generator, procedural AppIcon renderer, and Simulator screenshot capture |

---

## Five Citadel Chapters

| # | Chapter | Acoustic Physics & Musical Focus | Scale & Style |
| :---: | :--- | :--- | :--- |
| **01** | **The Resonance Gate** | Standing waves & 3:2 Root–Fifth pillar lock | Major Pentatonic · Chorale |
| **02** | **Counterweight Bridge** | Sustained interval pressure elevating drawbridge plates | Ionian Major · Warm Lydian |
| **03** | **The Harmonic Prism** | Refracting Lydian intervals (`Root, 3rd, #4, 5th`) through AI counterpoint | Lydian · Warm Lydian |
| **04** | **The Echo Labyrinth** | Call-and-response auditory memory across courtyard reflectors | Major Pentatonic · Pentatonic Silk |
| **05** | **The Harmonic Spire** | Octave glissando lifts uniting quartal arches | Dorian · Aegean Quartal |

---

## Quick Start & Verification

### Requirements
- **Xcode 16.2+** (or newer) with **iOS 18 SDK** & Simulator runtime
- macOS 15+ (Apple Silicon or Intel)

### Clone & Open in Xcode
```bash
git clone https://github.com/mathMing/PitchCraft.git
cd PitchCraft
open PitchCraft.xcodeproj
```

> Tip: On iOS Simulator or in a quiet room without microphone access, use the **Touch Pitch Ribbon**, tap **Auto-Play Demo** inside any chapter, or test the **Virtual 4-Hole Ocarina** in **Ocarina BLE Lab**.

### Run All Automated Tests (CLI)
```bash
# 1. Core DSP, BLE codec, AI counterpoint & chapter state-machine tests (14 tests)
swift test --package-path PitchCraftCore

# 2. Full iOS Simulator build & app integration tests (replace destination name/UDID if needed)
xcodebuild -project PitchCraft.xcodeproj \
  -scheme PitchCraft \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  test
```

---

## ESP32-S3 Hardware Companion (~¥45–¥65 BOM)

Open [`Hardware/HARDWARE_SPEC.md`](Hardware/HARDWARE_SPEC.md) for wiring diagrams, pinout (`GPIO1` breath ADC, `GPIO4–7` capacitive finger pads, `GPIO2` optional lip bend), and flash [`Hardware/ESP32_Ocarina_Firmware/PitchCraftOcarina.ino`](Hardware/ESP32_Ocarina_Firmware/PitchCraftOcarina.ino) onto an ESP32-S3 with **NimBLE-Arduino** to stream both standard Apple BLE MIDI and 50 Hz 8-byte telemetry packets (`[0xA5, 0x01, breath, keysMask, bendLo, bendHi, battery, XOR]`).

---

## Competition & Design Documentation

- **Visual Design Review (5-Dimension Rubric + Screenshot Audit)**: [`Docs/DESIGN_REVIEW.md`](Docs/DESIGN_REVIEW.md)
- **Swift Student Challenge & MAIC Submission Drafts**: [`Docs/DESIGN_AND_COMPETITION_BRIEF.md`](Docs/DESIGN_AND_COMPETITION_BRIEF.md)
- **License**: Released under the [MIT License](LICENSE).
