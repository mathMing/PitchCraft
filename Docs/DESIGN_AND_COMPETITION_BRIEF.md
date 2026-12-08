# PitchCraft / 声波迷城 — Design & Competition Submission Brief

> **Dual Competition Target**: Apple **Swift Student Challenge 2027** (App Playground / Native SwiftUI) + **中国高校计算机大赛—移动应用创新赛 (MAIC 2027)**.

---

## 1. Product Philosophy & Core Experience

**PitchCraft** turns any human voice, whistle, touch glissando, or low-cost ESP32-S3 BLE breath instrument into an architectural tuning key inside an ancient sunlit acoustic citadel. Instead of judging intonation with static spreadsheets, PitchCraft lets learners *see* standing waves stabilize stone pillars, feel counterweight bridges rise under steady intervals, refract crystal counterpoint prisms, and receive honest, telemetry-grounded coaching.

### Architectural Modules
- **`PitchCraftCore` (Local Swift 6 Package)**: Pure platform-independent DSP (`YINPitchDetector` accelerated via `Accelerate/vDSP`, `PitchSmoother`, `MusicalPitch`), Hardware Protocol (`BLEPacketCodec` 8-byte XOR-verified ocarina telemetry + Apple BLE MIDI), On-Device AI (`HarmonicAIEngine` voice-leading counterpoint + `VocalRangeCalibrator` + `AcousticCoachAI` gated for iOS 26 `FoundationModels` with deterministic iOS 18 fallback), and `PuzzleSimulation` covering 5 authored chapters.
- **`PitchCraft` (iOS 18+ Native App)**: `AVAudioEngine` + `AVAudioSourceNode` zero-allocation polyphonic synthesizer (`AcousticSynthEngine`), `SpriteKit` architectural physics world (`AcousticPuzzleScene`), `CoreHaptics` tactile resonance (`HapticResonanceEngine`), `CoreBluetooth` + Virtual Ocarina Lab (`HardwarePitchInput`), and `SwiftData` persistence (`ChapterProgressRecord`, `UserVocalProfileRecord`).

---

## 2. Swift Student Challenge 2027 — English Essay Draft (~340 words)

> *Prompt: Describe your app playground, the technologies you used, and what problem it solves for you or your community.*

Growing up learning music without expensive instruments or formal ear-training lessons, I often wondered why pitch always felt abstract—locked inside staff notation rather than felt physically. **PitchCraft** transforms an iPhone into an interactive acoustic citadel where any person's voice, whistle, or single-finger touch becomes a physical force that shapes stone architecture.

To make pitch feel tactile and immediate, I built an accelerated **YIN fundamental-frequency estimator** on top of Apple's **Accelerate (`vDSP`)** framework paired with a hysteresis smoother, achieving sub-4-cent precision from 110 Hz to 660 Hz completely offline. Because every human voice differs, **PitchCraft** begins with a guided range calibration that automatically transposes all five chapters to fit a bass, alto, or soprano register—or switches seamlessly to an expressive **Touch Pitch Ribbon** for quiet environments and accessible single-hand play.

Inside each chapter—rendered in **SpriteKit** and synchronized with **CoreHaptics** and a custom zero-allocation **`AVAudioSourceNode`** synthesizer—players unlock distinct physics laws: standing waves on tuning pillars, interval mass across counterweight bridges, Lydian refraction through harmonic prisms, and echo-labyrinth pitch memory. Meanwhile, an on-device **Harmonic AI engine** listens to the player's melody and weaves live three-voice counterpoint using voice-leading cost minimization that avoids parallel fifths. At the end of each chamber, **`AcousticCoachAI`**—architected for **Foundation Models** on Apple Intelligence devices with a deterministic acoustic telemetry synthesizer on iOS 18—delivers grounded feedback referencing exact cents drift and hold stability.

Finally, I designed an open 8-byte **CoreBluetooth** protocol (`BLEPacketCodec`) and accompanying ESP32-S3 firmware so anyone can build a \$6 wireless breath ocarina companion, complete with an interactive Virtual Ocarina simulator inside the app.

---

## 3. 中国高校计算机大赛—移动应用创新赛 (MAIC 2027) 参赛申报书模板（约 1180 字）

### 作品名称：《声波迷城（PitchCraft）》——基于端侧 YIN 声学求解与 AI 和声对位的交互式物理音律探索应用

#### 一、项目背景与痛点分析
传统音乐素养与音准训练应用多采用“节拍器 + 机械打分条”的单向纠错模式，学习者在枯燥的音分仪表盘前极易产生挫败感；同时，市面硬件智能乐器价格高昂（动辄数百上千元），使缺乏实体乐器的学生难以在零门槛条件下体验“呼吸、指法与和声物理规律”。本项目立足“**仅靠一台 iPhone 即可开箱即玩，并无缝衔接低成本开源硬件**”的理念，打造集声学解谜、实时 AI 和声伴奏与物联网吹奏控制器于一体的原生 iOS 应用。

#### 二、核心技术架构与创新点
1. **端侧实时 YIN 基频提取与音高平滑算法（Accelerate / vDSP）**：在独立 Swift 6 核心包 `PitchCraftCore` 中实现基于差分累积平均归一化（CMNDF）与抛物线插值的 YIN 算法，通过 `vDSP_vsub`、`vDSP_svesq` 与 `vDSP_rmsqv` 向量化计算及预分配缓冲区，在音频回调链路实现接近零内存分配的亚半音分（< 4 cents）基频追踪，并结合中位数滤波与滞回门限有效抑制换气噪点。
2. **声音物理化关卡与视听触多模态闭环（SpriteKit + AVAudioSourceNode + CoreHaptics）**：设计“共鸣之门、声压悬桥、和声棱镜、回声迷廊、天穹共鸣塔”五大关卡。玩家发声或滑动 Touch Pitch Ribbon 时，声波振幅与频率直接驱动石柱驻波节点、悬桥仰角与棱镜折射光束，配合无锁双缓冲区加性合成器与 CoreHaptics 渐强触觉脉冲，建立“听得见、看得清、摸得到”的物理共鸣。
3. **自适应声域移调与端侧 AI 对位作曲引擎（HarmonicAIEngine + FoundationModels 适配）**：通过 3 阶段音域校准（支持男低音至女高音及口哨音域）自动重映射关卡主音；实时运行基于声部进行代价最小化的 3 声部伴奏生成器（避免平行五八度），并在 iOS 26+ 设备通过 `#if canImport(FoundationModels)` 条件编译启用 Apple Intelligence 结构化 `@Generable` 声学教练，在 iOS 18 设备无缝降级为由实测音分误差驱动的端侧物理点评引擎。
4. **双模 CoreBluetooth 硬件扩展协议（BLE MIDI + 8 字节陶笛遥测）**：自定义含 `0xA5` 帧头与异或校验的 8 字节超低延迟协议，并同步兼容标准 Apple BLE MIDI 协议（可直连 GarageBand）。附带完整 ESP32-S3 Arduino 固件与内置虚拟四孔陶笛实验室，单机阶段即可验证完整硬件链路。

#### 三、无障碍与社会价值
应用遵循 Apple Warm Editorial Monument 极简美学，严格支持 Light/Dark 自适应主题、Dynamic Type 大字体排版、VoiceOver 语义标签与免麦克风 Touch Pitch Ribbon 触控替代方案，让听障边缘学习者、视障用户与静音环境中的学生都能平等感受声音与和声的秩序之美。

#### 四、未来硬件演进规划
第二阶段将基于项目配套的 `PitchCraftOcarina.ino` 固件与 XGZP6847A 气压传感器制作 3D 打印陶瓷质感无线陶笛外设，配合 PitchCraft App 形成“软硬一体”的低成本校园美育与创客教学套件（BOM 成本低于 60 元人民币）。
