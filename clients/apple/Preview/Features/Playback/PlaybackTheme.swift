import SwiftUI

enum PlaybackTheme {
    static let background = Color(red: 0.047, green: 0.063, blue: 0.058)
    static let surface = Color(red: 0.090, green: 0.114, blue: 0.105)
    static let surfaceRaised = Color(red: 0.125, green: 0.153, blue: 0.142)
    static let border = Color.white.opacity(0.12)
    static let primaryText = Color(red: 0.953, green: 0.945, blue: 0.914)
    static let secondaryText = Color(red: 0.682, green: 0.722, blue: 0.694)
    static let accent = Color(red: 0.459, green: 0.792, blue: 0.682)
    static let accentInk = Color(red: 0.035, green: 0.110, blue: 0.090)
    static let warning = Color(red: 0.949, green: 0.706, blue: 0.361)
    static let warningSurface = Color(red: 0.176, green: 0.125, blue: 0.071)
}

enum PlaybackFormat {
    static func time(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "00:00" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }
}

enum PlaybackLayout {
    #if os(iOS)
    static var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }
    #else
    static var isPhone: Bool { false }
    #endif
}

extension View {
    func playbackIdentifier(_ identifier: String) -> some View {
        accessibilityIdentifier(identifier)
    }
}
