import AppKit
import SwiftUI

/// EsyType design tokens, matching EsyType for Windows 0.11.0 ("EsyType, redesigned", owner-approved 9 Dec 2026):
/// black and white like esyai.co.uk, lit by the wave: its blue and amber mark what is on, live or counted.
/// Instrument Serif italic for titles, the system sans for text.
enum Brand {
    // The voice wave, bottom to top: blue → white → amber, the logo's colours (owner decision, 25 Nov 2026).
    // On light surfaces the white middle would vanish, so it is a mid grey there.
    static let markBlue = Color(hex: 0x27669A)
    static let markMid = Color(light: 0x8B90A0, dark: 0xFFFFFF)
    static let markAmber = Color(hex: 0xDFA164)
    static let markGradient = LinearGradient(colors: [markAmber, markMid, markBlue], startPoint: .top, endPoint: .bottom)

    // Surfaces (Windows tokens: --win, --side, --panel, --panel-2).
    static let canvas = Color(light: 0xFFFFFF, dark: 0x0B0B0C)
    static let sidebar = Color(light: 0xF4F4F6, dark: 0x0E0E10)
    static let surface = Color(light: 0xFFFFFF, dark: 0x141416)
    static let surfaceRaised = Color(light: 0xF1F1F3, dark: 0x1B1B1F)
    // Lines and text (--line, --line-2, --ink, --ink-3).
    static let hairline = Color(light: 0x15121C, dark: 0xFFFFFF, lightAlpha: 0.11, darkAlpha: 0.10)
    static let hairlineStrong = Color(light: 0x15121C, dark: 0xFFFFFF, lightAlpha: 0.22, darkAlpha: 0.22)
    static let ink = Color(light: 0x15121C, dark: 0xFFFFFF)
    static let inkSecondary = Color(light: 0x15121C, dark: 0xFFFFFF, lightAlpha: 0.74, darkAlpha: 0.76)
    static let inkTertiary = Color(light: 0x15121C, dark: 0xFFFFFF, lightAlpha: 0.64, darkAlpha: 0.62) // 4.5:1 on every surface, the see-through cards included

    // The primary button: black with white text in light, white with black text in dark (no violet since 0.5.0).
    static let accent = Color(light: 0x1D1D1F, dark: 0xF5F5F7)
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x000000)
    // What is on or selected: the wave's blue (text-safe on both themes).
    static let accentInk = Color(light: 0x27669A, dark: 0x8FB3D1)
    // A selected row or chip: a neutral glass step, not a colour.
    static let accentSoft = Color(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.06, darkAlpha: 0.09)
    // The wave laid flat, blue to amber: switches, slider fills, meters and chart bars.
    static let waveFlat = LinearGradient(colors: [Color(hex: 0x27669A), Color(hex: 0x6F9CC4), Color(hex: 0xDFA164)],
                                         startPoint: .leading, endPoint: .trailing)
    // Bars, bottom to top: blue into amber.
    static let waveBar = LinearGradient(colors: [Color(hex: 0x27669A), Color(hex: 0x4F86B5), Color(hex: 0xDFA164)],
                                        startPoint: .bottom, endPoint: .top)

    // Glass (--glass, --glass-strong, --glass-edge, --glass-hi).
    static let glass = Color(light: 0xFFFFFF, dark: 0x16161C, lightAlpha: 0.52, darkAlpha: 0.50)
    static let glassStrong = Color(light: 0xFFFFFF, dark: 0x14141A, lightAlpha: 0.72, darkAlpha: 0.70)
    static let glassEdge = Color(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.78, darkAlpha: 0.14)

    // Activity heatmap shades (--heat-0 … --heat-4).
    // Blue for light days, amber for the busiest.
    static let heat: [Color] = [Color(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.05, darkAlpha: 0.06), Color(light: 0xD4E2EE, dark: 0x1F3D5E),
                                Color(light: 0x8FB3D1, dark: 0x27669A), Color(light: 0x27669A, dark: 0x7FA6C9),
                                Color(light: 0xD0893C, dark: 0xDFA164)]

    // Meaning (--ok, --warn, --rec). Text-safe contrast in both themes.
    static let recording = Color(light: 0xDC2626, dark: 0xFB8A8A)
    static let success = Color(light: 0x15803D, dark: 0x4ADE80)
    static let warning = Color(light: 0x8A5206, dark: 0xF2B04A)
}

/// System sans for interface text (Windows uses Segoe UI), Instrument Serif italic (the website's display face) for
/// titles, and a monospaced face for keys and timers — as in the Windows design.
extension Font {
    enum BarlowWeight: String { case light = "Light", regular = "Regular", medium = "Medium", semibold = "SemiBold" }

    static func esy(_ size: CGFloat, _ weight: BarlowWeight = .regular, relativeTo style: TextStyle = .body) -> Font {
        let w: Font.Weight = switch weight {
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        }
        return .system(size: size, weight: w)
    }

    static func esyDisplay(_ size: CGFloat, relativeTo style: TextStyle = .largeTitle) -> Font {
        .custom("InstrumentSerif-Italic", size: size * 1.12, relativeTo: style) // a narrower face than Georgia
    }

    static func esyMono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    init(light: UInt32, dark: UInt32, lightAlpha: Double = 1, darkAlpha: Double = 1) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(Color(hex: isDark ? dark : light, opacity: isDark ? darkAlpha : lightAlpha))
        })
    }
}

/// The app-wide appearance setting: Follow Mac (default, like Windows' Follow device), Dark or Light.
enum Appearance: String, CaseIterable, Identifiable {
    case system, dark, light // the Windows order: Follow device, Dark, Light
    static let defaultsKey = "appearance"
    var id: Self { self }
    var title: String { self == .system ? "Follow Mac" : rawValue.capitalized }
    var symbol: String { switch self { case .system: "desktopcomputer"; case .dark: "moon"; case .light: "sun.max" } }

    @MainActor static func apply() {
        let value = Appearance(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .system
        NSApp.appearance = switch value {
        case .dark: NSAppearance(named: .darkAqua)
        case .light: NSAppearance(named: .aqua)
        case .system: nil
        }
    }
}
