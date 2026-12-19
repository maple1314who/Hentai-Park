import SwiftUI

enum NovelLineSpacing: Int, CaseIterable, Identifiable {
    case compact
    case standard
    case relaxed

    var id: Int { rawValue }

    var titleKey: String {
        switch self {
        case .compact: return "紧凑"
        case .standard: return "标准"
        case .relaxed: return "宽松"
        }
    }

    /// Extra line spacing in points applied to each paragraph's wrapped lines.
    var points: CGFloat {
        switch self {
        case .compact: return 4
        case .standard: return 8
        case .relaxed: return 16
        }
    }
}

struct NovelAppearance: Equatable {
    static let fontSizeRange: ClosedRange<CGFloat> = 14...28
    static let fontSizeStep: CGFloat = 1

    var fontSize: CGFloat = 19
    var fontDesign: Font.Design = .serif
    var lineSpacing: NovelLineSpacing = .standard
    var paper: NovelPaperTheme = .white

    func changingFontSize(by delta: CGFloat) -> NovelAppearance {
        var copy = self
        copy.fontSize = min(
            max(fontSize + delta, Self.fontSizeRange.lowerBound),
            Self.fontSizeRange.upperBound
        )
        return copy
    }

    func with(lineSpacing: NovelLineSpacing) -> NovelAppearance {
        var copy = self
        copy.lineSpacing = lineSpacing
        return copy
    }

    func with(paper: NovelPaperTheme) -> NovelAppearance {
        var copy = self
        copy.paper = paper
        return copy
    }
}

struct NovelPaperColors {
    var isDark = false
    let background: Color
    let surface: Color
    let ink: Color
    let secondary: Color
    let accent: Color
    let hairline: Color
}

enum NovelPaperTheme: String, CaseIterable, Identifiable {
    case white
    case cream
    case green
    case ink

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .white: return "白纸"
        case .cream: return "米黄"
        case .green: return "护眼绿"
        case .ink: return "夜墨"
        }
    }

    var isDark: Bool { self == .ink }

    var colors: NovelPaperColors {
        switch self {
        case .white:
            return NovelPaperColors(
                background: Color(novelHex: 0xFBFBF7),
                surface: Color(novelHex: 0xFFFFFF),
                ink: Color(novelHex: 0x222B25),
                secondary: Color(novelHex: 0x68756C),
                accent: Color(novelHex: 0x31573F),
                hairline: Color(novelHex: 0xE1E5DB)
            )
        case .cream:
            return NovelPaperColors(
                background: Color(novelHex: 0xF4ECD8),
                surface: Color(novelHex: 0xFBF5E6),
                ink: Color(novelHex: 0x2C2820),
                secondary: Color(novelHex: 0x776C59),
                accent: Color(novelHex: 0x3F5F46),
                hairline: Color(novelHex: 0xE3D7BE)
            )
        case .green:
            return NovelPaperColors(
                background: Color(novelHex: 0xDDE8D4),
                surface: Color(novelHex: 0xE9F2E2),
                ink: Color(novelHex: 0x223127),
                secondary: Color(novelHex: 0x5D715F),
                accent: Color(novelHex: 0x2F5A3F),
                hairline: Color(novelHex: 0xC9D8BF)
            )
        case .ink:
            return NovelPaperColors(isDark: true,
                background: Color(novelHex: 0x18201C),
                surface: Color(novelHex: 0x222D27),
                ink: Color(novelHex: 0xE7E8DC),
                secondary: Color(novelHex: 0x98A79C),
                accent: Color(novelHex: 0xC8D7BF),
                hairline: Color(novelHex: 0x34443B)
            )
        }
    }
}

/// Shared palette for the light bibliography and work pages.
enum NovelCanvas {
    static let background = Color(novelHex: 0xF5F2EA)
    static let surface = Color(novelHex: 0xFBFAF5)
    static let ink = Color(novelHex: 0x232E28)
    static let secondary = Color(novelHex: 0x68756C)
    static let accent = Color(novelHex: 0x31573F)
    static let accentStrong = Color(novelHex: 0x254633)
    static let onAccent = Color(novelHex: 0xF8F5EC)
    static let hairline = Color(novelHex: 0xDCE0D5)
    static let notice = Color(novelHex: 0xEDE9DC)
}

extension Color {
    init(novelHex hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// A serif face that falls back gracefully for CJK text on iOS and macOS.
extension Font {
    static func novelSerif(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

struct NovelPressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.62 : 1)
    }
}
