// Sources/DesignSystem/Theme.swift — Kinetic Athlete color, spacing, radius and appearance tokens.
import SwiftUI
import UIKit

enum Theme {
    // MARK: Colors

    /// Screen background.
    static let background = adaptive(light: 0xF4F2EF, dark: 0x0D0E10)
    /// Card surface.
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x17191C)
    /// Card edge in dark; clear in light, where cards use a soft shadow instead.
    static let surfaceBorder = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x24272B) : .clear
    })
    /// Progress bar and ring track.
    static let track = adaptive(light: 0xECE8E3, dark: 0x2A2E33)
    static let textPrimary = adaptive(light: 0x111214, dark: 0xFFFFFF)
    static let textSecondary = adaptive(light: 0x5F6368, dark: 0xA2A8AF)
    /// Filled buttons, bars, chart lines and badges.
    static let accent = adaptive(light: 0xFF5A1F, dark: 0xFF5A1F)
    /// Orange text on surfaces (meets 4.5:1 in both themes).
    static let accentText = adaptive(light: 0xC2410C, dark: 0xFF8A57)
    /// Gains toward the goal.
    static let positive = adaptive(light: 0x1E7A34, dark: 0x7BE08C)

    // Fixed colors used on top of photo heroes and accent fills in both themes.
    static let onAccent = Color.white
    static let heroText = Color.white
    static let accentGlow = accent.opacity(0.35)
    static let glassFill = Color.white.opacity(0.16)
    static let glassBorder = Color.white.opacity(0.25)
    static let cardShadow = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? .clear : UIColor.black.withAlphaComponent(0.06)
    })

    // Fixed colors for the body maps and their highlight masks (plan 2.15).
    /// Primary muscle highlight #FF5A1F.
    static let musclePrimary = Color(uiColor: UIColor(hex: 0xFF5A1F))
    /// Secondary muscle highlight #FFBB95.
    static let muscleSecondary = Color(uiColor: UIColor(hex: 0xFFBB95))
    /// Weekly muscle map levels: light, building, on target, above.
    static let muscleLight = Color(uiColor: UIColor(hex: 0xFFD9C7))
    static let muscleBuilding = Color(uiColor: UIColor(hex: 0xFFA67E))
    static let muscleOnTarget = Color(uiColor: UIColor(hex: 0xFF5A1F))
    static let muscleAbove = Color(uiColor: UIColor(hex: 0xC2410C))

    // Fixed colors used on the barcode scanner camera screen in both themes.
    static let scannerBackground = Color.black
    static let scannerScrim = Color.black.opacity(0.55)
    static let scannerChrome = Color.black.opacity(0.45)
    static let scannerChromeStrong = Color.black.opacity(0.6)
    static let scannerTextMuted = Color.white.opacity(0.7)
    static let scannerTextSecondary = Color.white.opacity(0.85)

    /// Dark scrim over every hero photo: 50% top, clear at 30%, 85% to the bottom.
    static let heroOverlay = LinearGradient(
        stops: [
            .init(color: .black.opacity(0.5), location: 0),
            .init(color: .black.opacity(0), location: 0.3),
            .init(color: .black.opacity(0.85), location: 1)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// Fallback hero background until photos are bundled.
    static let heroFallback = RadialGradient(
        colors: [
            Color(hex: 0x5A3A2A),
            Color(hex: 0x23201F),
            Color(hex: 0x121314)
        ],
        center: .topLeading,
        startRadius: 0,
        endRadius: 420
    )

    // MARK: Spacing

    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 28
    }

    // MARK: Radius

    enum Radius {
        static let card: CGFloat = 16
        static let cardLarge: CGFloat = 18
        static let sheet: CGFloat = 28
        static let capsule: CGFloat = 999
    }

    // MARK: Helpers

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

/// Appearance choice stored under `@AppStorage("appearance")`.
enum AppearanceSetting: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: String(localized: "System")
        case .light: String(localized: "Light")
        case .dark: String(localized: "Dark")
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }
}
