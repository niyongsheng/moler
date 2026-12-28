import SwiftUI
import AppKit

/// Hex values for one appearance. `dark` is the original NASA-Punk deep-space
/// palette; `light` is the daylight mission-control variant — warm paper
/// neutrals, ink-navy text, and accents darkened to hold ≥ 4.5:1 contrast on
/// the light background.
struct BrandPalette {
    let bgNavy: String
    let bgCard: String
    let bgElevated: String
    let accentOrange: String
    let accentGold: String
    let accentRed: String
    let accentBlue: String
    let accentSky: String
    let accentGreen: String
    let lineColor: String
    let textPrimary: String
    let textDim: String
    let starColor: String
}

/// NASA-Punk design token system.
/// Centralizes colors, fonts, and metrics used throughout the app.
///
/// Every color token is a dynamic NSColor: it resolves to the dark or light
/// palette against the effective appearance, so switching `ThemeManager.mode`
/// re-themes the whole app without touching call sites.
enum Brand {

    // MARK: - Palettes

    static let darkPalette = BrandPalette(
        bgNavy:       "#0e141f", // deep space navy — primary background
        bgCard:       "#141c2b", // card/panel background
        bgElevated:   "#1a2333", // elevated surface
        accentOrange: "#e06236", // hot orange — primary accent
        accentGold:   "#d7ab61", // gold — secondary highlight
        accentRed:    "#c82337", // alert red — danger, warnings
        accentBlue:   "#2f4c79", // steel blue — calm, informational
        accentSky:    "#5b8ac7", // brighter steel blue — data-viz marks
        accentGreen:  "#4caf6d", // signal green — links, positive actions
        lineColor:    "#3b4e6b", // muted line/divider
        textPrimary:  "#e8e8e8", // off-white primary text
        textDim:      "#6d7d8c", // dim secondary text
        starColor:    "#ffffff"  // background star specks
    )

    static let lightPalette = BrandPalette(
        bgNavy:       "#edeae2", // warm paper — primary background
        bgCard:       "#f7f5ef", // card/panel background
        bgElevated:   "#fdfcf9", // elevated surface
        accentOrange: "#b34418", // burnt orange — 4.7:1 on paper
        accentGold:   "#825e1b", // dark amber — 4.9:1 on paper
        accentRed:    "#b81f31", // signal red — 5.3:1 on paper
        accentBlue:   "#2f4c79", // steel blue — 7.2:1 on paper
        accentSky:    "#38649c", // chart blue — 5.0:1 on paper
        accentGreen:  "#276e3c", // field green — 5.2:1 on paper
        lineColor:    "#98a5b5", // soft blue-gray line/divider
        textPrimary:  "#1c2532", // ink navy primary text
        textDim:      "#5a6a7a", // slate secondary text — 4.6:1 on paper
        starColor:    "#44566c"  // ink specks on paper
    )

    // MARK: - Background Colors

    /// Primary background (dark: deep space navy / light: warm paper)
    static let bgNavy       = themed(\.bgNavy)
    /// Card/panel background
    static let bgCard       = themed(\.bgCard)
    /// Elevated surface
    static let bgElevated   = themed(\.bgElevated)

    // MARK: - Accent Colors

    /// Primary accent, active elements
    static let accentOrange = themed(\.accentOrange)
    /// Secondary highlight, sub-text
    static let accentGold   = themed(\.accentGold)
    /// Danger, warnings
    static let accentRed    = themed(\.accentRed)
    /// Calm, informational
    static let accentBlue   = themed(\.accentBlue)
    /// Data-viz marks
    static let accentSky    = themed(\.accentSky)
    /// External links, positive actions
    static let accentGreen  = themed(\.accentGreen)

    // MARK: - Line & Text Colors

    /// Muted line/divider color
    static let lineColor    = themed(\.lineColor)
    /// Primary text
    static let textPrimary  = themed(\.textPrimary)
    /// Dim secondary text
    static let textDim      = themed(\.textDim)
    /// Topographic background star specks
    static let starColor    = themed(\.starColor)

    /// Dynamic color that resolves a palette slot against the effective appearance.
    private static func themed(_ key: KeyPath<BrandPalette, String>) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let palette = isDark ? darkPalette : lightPalette
            return HexRGB(hex: palette[keyPath: key]).nsColor
        })
    }

    // MARK: - Font Families

    /// Title / heading font (Jura, Bold weight)
    static let titleFont = "Jura-Bold"
    /// Body font (Jura, Medium weight)
    static let bodyFont  = "Jura-Medium"
    /// Light body font (Jura)
    static let lightFont = "Jura-Light"
    /// Monospace data font (Roboto Mono, Regular weight)
    static let monoFont  = "RobotoMono-Regular"
    /// Monospace light font
    static let monoLight = "RobotoMono-Light"

    // MARK: - Spacing

    /// Base spacing unit: 4pt
    static let unit: CGFloat = 4
    /// Standard margin: 16pt
    static let margin: CGFloat = 16
    /// Tight margin: 8pt
    static let marginTight: CGFloat = 8

    /// Serif bar width
    static let serifWidth: CGFloat = 4
}

// MARK: - Color Hex Extension

extension Color {
    /// Initialize a Color from a hex string like "#0e141f" or "0e141f".
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)

        let r, g, b, a: Double
        switch hex.count {
        case 6:
            r = Double((int >> 16) & 0xFF) / 255.0
            g = Double((int >> 8) & 0xFF) / 255.0
            b = Double(int & 0xFF) / 255.0
            a = 1.0
        case 8:
            r = Double((int >> 24) & 0xFF) / 255.0
            g = Double((int >> 16) & 0xFF) / 255.0
            b = Double((int >> 8) & 0xFF) / 255.0
            a = Double(int & 0xFF) / 255.0
        default:
            r = 0; g = 0; b = 0; a = 1
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

// MARK: - Font View Extension

extension View {
    /// Apply Jura Bold title font.
    func titleFont(_ size: CGFloat = 18) -> some View {
        self.font(.custom(Brand.titleFont, size: size))
    }

    /// Apply Jura Medium body font.
    func bodyFont(_ size: CGFloat = 14) -> some View {
        self.font(.custom(Brand.bodyFont, size: size))
    }

    /// Apply Roboto Mono data font.
    func monoFont(_ size: CGFloat = 11) -> some View {
        self.font(.custom(Brand.monoFont, size: size))
    }

    /// Apply Roboto Mono Light data font.
    func monoLightFont(_ size: CGFloat = 11) -> some View {
        self.font(.custom(Brand.monoLight, size: size))
    }
}
