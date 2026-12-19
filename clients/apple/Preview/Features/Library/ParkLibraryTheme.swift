import SwiftUI

enum ParkLibraryTone {
    case neutral
    case accent
    case success
    case warning
    case danger
}

/// Paper, ink-green, and fog-green tokens shared by the library preview.
enum ParkLibraryPalette {
    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.067, green: 0.082, blue: 0.075)
            : Color(red: 0.965, green: 0.961, blue: 0.937)
    }

    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.106, green: 0.129, blue: 0.114)
            : Color(red: 1.0, green: 0.996, blue: 0.98)
    }

    static func cardSoft(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.137, green: 0.169, blue: 0.149)
            : Color(red: 0.937, green: 0.945, blue: 0.925)
    }

    static func text(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.925, green: 0.937, blue: 0.914)
            : Color(red: 0.122, green: 0.165, blue: 0.149)
    }

    static func secondaryText(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.643, green: 0.694, blue: 0.663)
            : Color(red: 0.322, green: 0.416, blue: 0.384)
    }

    static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.173, green: 0.22, blue: 0.196)
            : Color(red: 0.839, green: 0.859, blue: 0.812)
    }

    static func accent(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.749, green: 0.851, blue: 0.631)
            : Color(red: 0.098, green: 0.286, blue: 0.227)
    }

    static func accentForeground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.063, green: 0.137, blue: 0.114)
            : Color.white
    }

    static func success(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.561, green: 0.827, blue: 0.682)
            : Color(red: 0.18, green: 0.42, blue: 0.31)
    }

    static func warning(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.906, green: 0.753, blue: 0.42)
            : Color(red: 0.604, green: 0.416, blue: 0.078)
    }

    static func danger(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.941, green: 0.541, blue: 0.416)
            : Color(red: 0.702, green: 0.278, blue: 0.176)
    }

    static func track(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.169, green: 0.196, blue: 0.176)
            : Color(red: 0.894, green: 0.882, blue: 0.855)
    }

    static func countBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.165, green: 0.227, blue: 0.188)
            : Color(red: 0.894, green: 0.922, blue: 0.855)
    }

    static func foreground(for tone: ParkLibraryTone, scheme: ColorScheme) -> Color {
        switch tone {
        case .neutral: return secondaryText(scheme)
        case .accent: return accent(scheme)
        case .success: return success(scheme)
        case .warning: return warning(scheme)
        case .danger: return danger(scheme)
        }
    }

    static func background(for tone: ParkLibraryTone, scheme: ColorScheme) -> Color {
        switch tone {
        case .neutral: return cardSoft(scheme)
        case .accent, .success, .warning, .danger:
            return foreground(for: tone, scheme: scheme).opacity(scheme == .dark ? 0.18 : 0.11)
        }
    }
}
