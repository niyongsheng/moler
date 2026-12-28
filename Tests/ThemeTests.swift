import XCTest
@testable import Moler
import SwiftUI
import AppKit

final class ThemeTests: XCTestCase {

    private var savedAppearance: NSAppearance?

    override func setUp() {
        super.setUp()
        savedAppearance = NSApp.appearance
    }

    override func tearDown() {
        NSApp.appearance = savedAppearance
        super.tearDown()
    }

    // MARK: - Mode parsing & persistence

    func testModeRawValues() {
        XCTAssertEqual(AppThemeMode(rawValue: "dark"), .dark)
        XCTAssertEqual(AppThemeMode(rawValue: "light"), .light)
        XCTAssertEqual(AppThemeMode(rawValue: "system"), .system)
        XCTAssertNil(AppThemeMode(rawValue: "bogus"))
        XCTAssertEqual(AppThemeMode.allCases.count, 3)
    }

    func testModeDefaultsToDarkAndPersists() {
        let suite = "moler.tests.theme.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        // No stored value → dark, preserving the original NASA-Punk look.
        let manager = ThemeManager(defaults: defaults)
        XCTAssertEqual(manager.mode, .dark)

        manager.mode = .light
        XCTAssertEqual(defaults.string(forKey: "moler.theme"), "light")

        let reloaded = ThemeManager(defaults: defaults)
        XCTAssertEqual(reloaded.mode, .light)

        reloaded.mode = .system
        XCTAssertEqual(defaults.string(forKey: "moler.theme"), "system")

        let reloadedAgain = ThemeManager(defaults: defaults)
        XCTAssertEqual(reloadedAgain.mode, .system)
    }

    func testInvalidStoredModeFallsBackToDark() {
        let suite = "moler.tests.theme.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("sepia", forKey: "moler.theme")
        XCTAssertEqual(ThemeManager(defaults: defaults).mode, .dark)
    }

    func testApplySetsAppAppearance() {
        let suite = "moler.tests.theme.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let manager = ThemeManager(defaults: defaults)

        manager.mode = .light
        XCTAssertEqual(NSApp.appearance?.name, .aqua)
        XCTAssertFalse(manager.isDark)

        manager.mode = .dark
        XCTAssertEqual(NSApp.appearance?.name, .darkAqua)
        XCTAssertTrue(manager.isDark)

        manager.mode = .system
        XCTAssertNil(NSApp.appearance)
    }

    // MARK: - Dynamic token resolution

    /// Resolve a SwiftUI color to sRGB components under a specific appearance.
    private func rgb(_ color: Color, under appearance: NSAppearance) -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        appearance.performAsCurrentDrawingAppearance {
            // Catalog (dynamic) colors must be resolved to a concrete color
            // space under the target appearance before reading components.
            // Use exact sRGB — calibratedRGB is the legacy gamma-1.8 space.
            let resolved = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(color)
            resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        }
        return (r, g, b)
    }

    func testBackgroundTokenResolvesPerAppearance() {
        let dark = rgb(Brand.bgNavy, under: NSAppearance(named: .darkAqua)!)
        let light = rgb(Brand.bgNavy, under: NSAppearance(named: .aqua)!)

        XCTAssertEqual(dark.r, CGFloat(0x0e) / 255, accuracy: 0.01)
        XCTAssertEqual(dark.g, CGFloat(0x14) / 255, accuracy: 0.01)
        XCTAssertEqual(dark.b, CGFloat(0x1f) / 255, accuracy: 0.01)

        XCTAssertEqual(light.r, CGFloat(0xed) / 255, accuracy: 0.01)
        XCTAssertEqual(light.g, CGFloat(0xea) / 255, accuracy: 0.01)
        XCTAssertEqual(light.b, CGFloat(0xe2) / 255, accuracy: 0.01)
    }

    func testTextTokenResolvesPerAppearance() {
        let dark = rgb(Brand.textPrimary, under: NSAppearance(named: .darkAqua)!)
        let light = rgb(Brand.textPrimary, under: NSAppearance(named: .aqua)!)

        XCTAssertEqual(dark.r, CGFloat(0xe8) / 255, accuracy: 0.01)
        XCTAssertEqual(light.r, CGFloat(0x1c) / 255, accuracy: 0.01)
        XCTAssertEqual(light.g, CGFloat(0x25) / 255, accuracy: 0.01)
        XCTAssertEqual(light.b, CGFloat(0x32) / 255, accuracy: 0.01)
    }

    func testAccentTokenResolvesPerAppearance() {
        let dark = rgb(Brand.accentOrange, under: NSAppearance(named: .darkAqua)!)
        let light = rgb(Brand.accentOrange, under: NSAppearance(named: .aqua)!)

        XCTAssertEqual(dark.r, CGFloat(0xe0) / 255, accuracy: 0.01)
        XCTAssertEqual(light.r, CGFloat(0xb3) / 255, accuracy: 0.01)
    }

    // MARK: - Light palette contrast (WCAG AA)

    func testLightPaletteTextContrastOnBackground() {
        let bg = HexRGB(hex: Brand.lightPalette.bgNavy)
        let tokens: [(name: String, hex: String)] = [
            ("textPrimary",  Brand.lightPalette.textPrimary),
            ("textDim",      Brand.lightPalette.textDim),
            ("accentOrange", Brand.lightPalette.accentOrange),
            ("accentGold",   Brand.lightPalette.accentGold),
            ("accentRed",    Brand.lightPalette.accentRed),
            ("accentBlue",   Brand.lightPalette.accentBlue),
            ("accentSky",    Brand.lightPalette.accentSky),
            ("accentGreen",  Brand.lightPalette.accentGreen),
        ]
        for token in tokens {
            let ratio = HexRGB(hex: token.hex).contrastRatio(against: bg)
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(token.name) fails AA on light bgNavy: \(ratio)")
        }
    }

    func testLightPaletteTextContrastOnElevatedSurfaces() {
        // Cards and elevated surfaces are lighter than the base background,
        // so every text token must clear AA there too.
        for surface in [Brand.lightPalette.bgCard, Brand.lightPalette.bgElevated] {
            let bg = HexRGB(hex: surface)
            for hex in [Brand.lightPalette.textPrimary, Brand.lightPalette.textDim,
                        Brand.lightPalette.accentOrange, Brand.lightPalette.accentGold,
                        Brand.lightPalette.accentRed, Brand.lightPalette.accentSky,
                        Brand.lightPalette.accentGreen] {
                XCTAssertGreaterThanOrEqual(HexRGB(hex: hex).contrastRatio(against: bg), 4.5)
            }
        }
    }

    func testWhiteExecuteButtonLabelOnLightAccent() {
        // Clean/Purge execute buttons keep white labels on the orange fill.
        let ratio = HexRGB(hex: "#ffffff").contrastRatio(against: HexRGB(hex: Brand.lightPalette.accentOrange))
        XCTAssertGreaterThanOrEqual(ratio, 4.5)
    }

    // MARK: - Dark palette regression

    func testDarkPaletteKeepsOriginalValues() {
        XCTAssertEqual(Brand.darkPalette.bgNavy, "#0e141f")
        XCTAssertEqual(Brand.darkPalette.bgCard, "#141c2b")
        XCTAssertEqual(Brand.darkPalette.bgElevated, "#1a2333")
        XCTAssertEqual(Brand.darkPalette.accentOrange, "#e06236")
        XCTAssertEqual(Brand.darkPalette.accentGold, "#d7ab61")
        XCTAssertEqual(Brand.darkPalette.accentRed, "#c82337")
        XCTAssertEqual(Brand.darkPalette.accentBlue, "#2f4c79")
        XCTAssertEqual(Brand.darkPalette.accentSky, "#5b8ac7")
        XCTAssertEqual(Brand.darkPalette.accentGreen, "#4caf6d")
        XCTAssertEqual(Brand.darkPalette.lineColor, "#3b4e6b")
        XCTAssertEqual(Brand.darkPalette.textPrimary, "#e8e8e8")
        XCTAssertEqual(Brand.darkPalette.textDim, "#6d7d8c")
    }

    // MARK: - HexRGB math

    func testLuminanceExtremesAndContrast() {
        let black = HexRGB(hex: "#000000")
        let white = HexRGB(hex: "#ffffff")
        XCTAssertEqual(black.luminance, 0, accuracy: 0.0001)
        XCTAssertEqual(white.luminance, 1, accuracy: 0.0001)
        XCTAssertEqual(white.contrastRatio(against: black), 21, accuracy: 0.001)
        XCTAssertEqual(black.contrastRatio(against: black), 1, accuracy: 0.001)
    }

    func testHexRGBInvalidFallsBackToBlack() {
        let c = HexRGB(hex: "xyz")
        XCTAssertEqual(c.r, 0)
        XCTAssertEqual(c.g, 0)
        XCTAssertEqual(c.b, 0)
    }
}