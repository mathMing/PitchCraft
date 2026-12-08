import SwiftUI
import UIKit

public extension Color {
    /// Creates an sRGB color from a 24-bit hex integer (e.g. `0xF7F3EB`).
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    /// Adaptive Light/Dark color resolved dynamically through `UITraitCollection`.
    init(light: Color, dark: Color) {
        self.init(
            UIColor { traits in
                traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
            }
        )
    }

    /// Dynamic hex convenience initializer.
    init(lightHex: UInt32, darkHex: UInt32) {
        self.init(light: Color(hex: lightHex), dark: Color(hex: darkHex))
    }
}

/// Curated "Warm Editorial Monument" design system tokens for PitchCraft.
/// Follows an 8pt spacing rhythm, warm stone neutrals, and terracotta/aegean/gold semantic accents.
public enum PitchCraftTheme {
    // MARK: - Surface Palette
    public static let canvasBackground = Color(lightHex: 0xF7F3EB, darkHex: 0x171614)
    public static let cardSurface = Color(lightHex: 0xEFE8DA, darkHex: 0x22201C)
    public static let elevatedSurface = Color(lightHex: 0xFAF7F0, darkHex: 0x2C2924)
    public static let sunkenSurface = Color(lightHex: 0xE5DEC9, darkHex: 0x1B1A17)
    public static let hairlineBorder = Color(lightHex: 0xD7CEBD, darkHex: 0x3A352E)

    // MARK: - Typography Ink
    public static let inkPrimary = Color(lightHex: 0x1F1D1A, darkHex: 0xF3EFE6)
    public static let inkSecondary = Color(lightHex: 0x5C574E, darkHex: 0xB8B0A2)
    public static let inkMuted = Color(lightHex: 0x7A7368, darkHex: 0x8F877B)

    // MARK: - Semantic Acoustic Accents
    public static let terracotta = Color(lightHex: 0xC85A32, darkHex: 0xE67B52)
    public static let aegeanTeal = Color(lightHex: 0x2A6F77, darkHex: 0x52A7B0)
    public static let brassGold = Color(lightHex: 0xB07A1C, darkHex: 0xE3B454)
    public static let sageLock = Color(lightHex: 0x3A7754, darkHex: 0x64AD82)
    public static let crimsonDrift = Color(lightHex: 0xB23D32, darkHex: 0xE06D61)

    // MARK: - Spacing Grid (8pt base)
    public static let space4: CGFloat = 4
    public static let space8: CGFloat = 8
    public static let space12: CGFloat = 12
    public static let space16: CGFloat = 16
    public static let space24: CGFloat = 24
    public static let space32: CGFloat = 32

    // MARK: - Radii
    public static let radiusSmall: CGFloat = 10
    public static let radiusMedium: CGFloat = 16
    public static let radiusLarge: CGFloat = 22

    // MARK: - Typography
    public static func displaySerif(_ size: CGFloat = 30) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }

    public static func titleSerif(_ size: CGFloat = 22) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }

    public static func telemetryDigits(_ size: CGFloat = 18, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .default).monospacedDigit()
    }
}

/// Primary sculptural terracotta pill button meeting ≥ 44x44pt hit target requirements.
public struct MonumentPrimaryButtonStyle: ButtonStyle {
    public var tint: Color = PitchCraftTheme.terracotta

    public init(tint: Color = PitchCraftTheme.terracotta) {
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundStyle(Color(hex: 0xFAF7F0))
            .padding(.horizontal, PitchCraftTheme.space16)
            .frame(minHeight: 48)
            .background(
                RoundedRectangle(cornerRadius: PitchCraftTheme.radiusMedium, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.82 : 1.0))
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

/// Tactile stone outline button style for secondary actions.
public struct MonumentSecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundStyle(PitchCraftTheme.inkPrimary)
            .padding(.horizontal, PitchCraftTheme.space12)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                    .fill(configuration.isPressed ? PitchCraftTheme.sunkenSurface : PitchCraftTheme.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PitchCraftTheme.radiusSmall, style: .continuous)
                    .strokeBorder(PitchCraftTheme.hairlineBorder, lineWidth: 1)
            )
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
