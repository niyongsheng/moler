import AppKit
import SwiftUI

extension Notification.Name {
    /// Posted after the resolved app appearance changes (mode switch or system
    /// appearance change while following the system). SceneKit scenes observe
    /// this to swap additive blending for alpha blending on light backgrounds.
    static let molerThemeChanged = Notification.Name("com.moler.themeChanged")
}

/// User-selectable appearance mode, persisted in UserDefaults.
enum AppThemeMode: String, CaseIterable, Identifiable {
    case dark
    case light
    case system

    var id: String { rawValue }
}

/// Owns the appearance mode and drives `NSApp.appearance`. SwiftUI views pick
/// the change up automatically: every Brand token is a dynamic NSColor that
/// resolves against the effective appearance, and hosting views propagate the
/// window appearance into the SwiftUI environment.
final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    private static let defaultsKey = "moler.theme"
    private let defaults: UserDefaults

    @Published var mode: AppThemeMode {
        didSet {
            defaults.set(mode.rawValue, forKey: Self.defaultsKey)
            apply()
        }
    }

    /// Whether the resolved appearance is dark right now.
    var isDark: Bool {
        switch mode {
        case .dark:   return true
        case .light:  return false
        case .system: return NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.string(forKey: Self.defaultsKey) ?? ""
        mode = AppThemeMode(rawValue: raw) ?? .dark

        // While following the system, a macOS appearance flip must reach the
        // SceneKit scenes too — AppKit handles the SwiftUI side on its own.
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.mode == .system else { return }
            self.objectWillChange.send()
            NotificationCenter.default.post(name: .molerThemeChanged, object: nil)
        }
    }

    /// Applies the mode to AppKit and notifies manual observers. Call once at
    /// launch before any window is created; `mode` changes call it themselves.
    func apply() {
        switch mode {
        case .dark:   NSApp.appearance = NSAppearance(named: .darkAqua)
        case .light:  NSApp.appearance = NSAppearance(named: .aqua)
        case .system: NSApp.appearance = nil
        }
        NotificationCenter.default.post(name: .molerThemeChanged, object: nil)
    }
}

// MARK: - Hex RGB

/// Plain sRGB components parsed from a hex string. Shared by the dynamic
/// Brand tokens and the palette contrast tests.
struct HexRGB {
    let r: Double
    let g: Double
    let b: Double

    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        if cleaned.count == 6 {
            r = Double((int >> 16) & 0xFF) / 255.0
            g = Double((int >> 8) & 0xFF) / 255.0
            b = Double(int & 0xFF) / 255.0
        } else {
            r = 0; g = 0; b = 0
        }
    }

    var nsColor: NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
    }

    /// WCAG relative luminance.
    var luminance: Double {
        func linear(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// WCAG contrast ratio against another color (1…21).
    func contrastRatio(against other: HexRGB) -> Double {
        let l1 = max(luminance, other.luminance)
        let l2 = min(luminance, other.luminance)
        return (l1 + 0.05) / (l2 + 0.05)
    }
}