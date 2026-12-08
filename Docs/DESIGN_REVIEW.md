# PitchCraft — Visual Design Review & Simulator Audit

Reviewed against the 5-Dimension SwiftUI & Game UI Rubric on **iPhone 16 Pro Simulator (iOS 18.3.1)** across Light Mode, Dark Mode, Accessibility Large Dynamic Type (`accessibility-large`), gameplay chapters, Chapter Complete Postcard, Calibration, AI Harmonic Studio, and Ocarina BLE Hardware Lab.

---

## 1. Visual Inspection Iteration Log

### Round 1 — Initial Capture Defects Found & Fixed
1. **SpriteKit Stage Blank Canvas (`04`, `05`, `06`)**: `AcousticPuzzleScene` initially had `.zero` size and `.clear` background prior to `SpriteView` mount, causing unrendered flat grey/dark frames.
   - *Fix*: Added explicit `init(size: CGSize)` with `.scaleMode = .resizeFill`, `.anchorPoint = .zero`, `isPaused = false`, opaque warm stone `backgroundColor`, concentric horizon arches, stepped plinths, and immediate orb/standing-wave placement inside `syncSimulation(...)`.
2. **Dark Hub & Accessibility Capture Timing / Routing (`02`, `03`, `07`, `08`)**: Cold starts and animated `NavigationStack` pushes captured intermediate/unsettled states.
   - *Fix*: Parsed `-launchScreen` synchronously in `PitchCraftApp.init()`, increased capture settle sleep, and drove Accessibility Dynamic Type via `xcrun simctl ui ... content_size accessibility-large`.
3. **Two-Line Button Wrapping & Snapshot Cents Drift (`05`, `09`)**: `"Auto-Play Demo"` and `"Send Packet"` wrapped onto two lines, and snapshot stepping bled prior target frames into active target cents.
   - *Fix*: Added `.lineLimit(1).minimumScaleFactor(0.82)` in `DesignTokens.swift` and fixed `PuzzleViewModel.prepareVisualInspectionSnapshot` to exit per-node locking immediately on activation before stepping the active frame.
4. **Accessibility Large Hub Truncation & Hardware Hole Sync (`03`, `09`)**: `"AI Harmony Studio"` / `"Ocarina BLE Lab"` ellipsized under `accessibility-large`, and `HardwareLabView` needed reactive sync after `.task` telemetry injection.
   - *Fix*: Used `AnyLayout(VStackLayout)` when `dynamicTypeSize.isAccessibilitySize` in `CitadelHubView.swift`, compacted `ChapterCompleteSheet.swift` spacing so primary action sits above the fold, and added `.onChange(of: packetsDecodedCount)` in `HardwareLabView.swift`.

---

## 2. Final 5-Dimension Scores (Round 2 Verified)

| Dimension | Score | Evidence Observed in Verified Screenshots |
| :--- | :---: | :--- |
| **1. Design Philosophy** | **9 / 10** | Cohesive **Warm Editorial Monument** system (`#F7F3EB` / `#171614`, Terracotta `#C85A32`, Aegean `#2A6F77`, Gold `#B07A1C`), zero emojis, zero generic neon/purple gradients. |
| **2. Visual Hierarchy** | **9 / 10** | Clear focal weight on Serif titles (`PitchCraft`, `The Resonance Gate`) + monumental SpriteKit architectural stage, cleanly separated from monospaced telemetry pills (`+4 ct`, `393 Hz`). |
| **3. Craft Quality** | **8.5 / 10** | Crisp Light & Dark appearance contrast (`01` vs `02`, `04` vs `05`), full `accessibility-large` vertical stacking with zero ellipsis (`03`), single-line buttons, clean `9:41` editorial status bars. |
| **4. Functionality** | **9 / 10** | Every control is self-explanatory (`Ribbon` / `Mic` / `Demo` / `Ocarina`, `Hear Target Bell`, `Auto-Play Demo`), instant hardware hex feedback (`A5 01 5C 08 ...` matching `H4` -> `G4`), and grounded `AcousticCoachAI` notes. |
| **5. Originality** | **9 / 10** | Signature standing-wave Canvas curves, SpriteKit stone resonators linked by acoustic light beams, procedural Chladni `HarmonicSealView` keepsakes (`06`), and live 3-voice counterpoint engine (`08`). |

---

## 3. Verified Screenshot Catalog (`/Docs/screenshots/`)

- [01_hub_light.png](screenshots/01_hub_light.png) — Citadel Hub (Light Mode)
- [02_hub_dark.png](screenshots/02_hub_dark.png) — Citadel Hub (Dark Mode)
- [03_hub_large_type.png](screenshots/03_hub_large_type.png) — Citadel Hub (Accessibility Large Dynamic Type, zero text clipping)
- [04_chapter1_resonance_gate.png](screenshots/04_chapter1_resonance_gate.png) — Chapter 1 SpriteKit Stage (Light, C4 locked, G4 resonating `+4 ct`)
- [05_chapter2_bridge_active.png](screenshots/05_chapter2_bridge_active.png) — Chapter 2 Counterweight Bridge (Dark, E4 resonating `+2 ct`, Cmaj7 counterpoint)
- [06_chapter_complete_postcard.png](screenshots/06_chapter_complete_postcard.png) — Chapter Complete Keepsake Postcard & Grounded Acoustic Coach
- [07_vocal_calibration.png](screenshots/07_vocal_calibration.png) — Guided Vocal & Instrument Range Calibration
- [08_ai_harmony_studio.png](screenshots/08_ai_harmony_studio.png) — Real-Time AI Harmonic Studio (`Cmaj7 / Imaj7`)
- [09_ocarina_hardware_lab.png](screenshots/09_ocarina_hardware_lab.png) — ESP32-S3 Ocarina BLE Lab (`G4`, `92/127`, verified 8-byte hex)
