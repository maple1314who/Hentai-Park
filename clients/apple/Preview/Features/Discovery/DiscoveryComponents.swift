import SwiftUI

enum DiscoveryTheme {
    static let ink = Color(red: 0.11, green: 0.23, blue: 0.21)
    static let paper = Color(red: 0.96, green: 0.95, blue: 0.9)
    static let surface = Color.white
    static let muted = Color(red: 0.36, green: 0.43, blue: 0.4)
    static let line = Color(red: 0.82, green: 0.85, blue: 0.81)
    static let accent = Color(red: 0.74, green: 0.33, blue: 0.2)
    static let accentSoft = Color(red: 0.93, green: 0.88, blue: 0.8)
    static let warn = Color(red: 0.62, green: 0.22, blue: 0.18)
    static let coverPalette: [[Double]] = [
        [0.12, 0.3, 0.3, 0.32, 0.52, 0.5],
        [0.42, 0.24, 0.18, 0.78, 0.45, 0.25],
        [0.15, 0.28, 0.44, 0.35, 0.55, 0.66],
        [0.3, 0.19, 0.22, 0.12, 0.42, 0.42],
        [0.38, 0.2, 0.3, 0.58, 0.42, 0.3],
        [0.1, 0.25, 0.2, 0.28, 0.45, 0.4]
    ]

    static func gradient(for tint: Int) -> LinearGradient {
        let values = coverPalette[abs(tint) % coverPalette.count]
        let first = Color(red: values[0], green: values[1], blue: values[2])
        let second = Color(red: values[3], green: values[4], blue: values[5])
        return LinearGradient(colors: [first, second], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}


struct DiscoveryChip: View {
    let title: String
    let selected: Bool
    let identifier: String
    let action: () -> Void

    init(_ title: String, selected: Bool, identifier: String, action: @escaping () -> Void) {
        self.title = title
        self.selected = selected
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? Color.white : DiscoveryTheme.ink)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Capsule().fill(selected ? DiscoveryTheme.accent : DiscoveryTheme.surface))
                .overlay(Capsule().stroke(selected ? DiscoveryTheme.accent : DiscoveryTheme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

struct DiscoveryActionButton: View {
    let title: String
    let systemImage: String?
    let identifier: String
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, identifier: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Capsule().fill(DiscoveryTheme.accent))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

struct DiscoveryFooterButton: View {
    let title: String
    let systemImage: String?
    let identifier: String
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, identifier: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(DiscoveryTheme.accent)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Capsule().fill(DiscoveryTheme.accentSoft))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

struct DiscoveryBackButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left")
                Text(title)
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(DiscoveryTheme.accent)
            .frame(minHeight: 44)
            .padding(.trailing, 8)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("discovery-back")
    }
}

struct DiscoveryWorkCard: View {
    let work: DiscoveryWork
    let tr: (String) -> String
    let identifier: String
    let onOpen: (DiscoveryOpenRequest) -> Void

    var body: some View {
        Button {
            onOpen(DiscoveryOpenRequest(work: work))
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(DiscoveryTheme.gradient(for: work.coverTint))
                        .aspectRatio(work.kind == .image ? 0.8 : 1.7778,  contentMode: .fit)
                    Image(systemName: work.kind.symbol)
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.82))
                }
                .overlay(alignment: .topLeading) {
                    if work.isPreviewOnly {
                        Text(tr("仅预览"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.black.opacity(0.55)))
                            .padding(6)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if let duration = work.durationText {
                        Text(duration)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.55)))
                            .padding(6)
                    }
                }
                Text(work.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DiscoveryTheme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if let detail = work.detailText {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(DiscoveryTheme.muted)
                        .lineLimit(1)
                }
                if let episodes = work.episodeCount {
                    HStack(spacing: 4) {
                        Image(systemName: "rectangle.stack")
                        Text("\(episodes)")
                    }
                    .font(.caption)
                    .foregroundStyle(DiscoveryTheme.muted)
                    .accessibilityLabel("\(tr("分集")) \(episodes)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 14).fill(DiscoveryTheme.surface))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(DiscoveryTheme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts: [String] = [work.title]
        if let duration = work.durationText { parts.append(duration) }
        if let episodes = work.episodeCount { parts.append("\(tr("分集")) \(episodes)") }
        if work.isPreviewOnly { parts.append(tr("仅预览")) }
        return parts.joined(separator: ", ")
    }
}

struct DiscoveryWorkRow: View {
    let work: DiscoveryWork
    let tr: (String) -> String
    let identifier: String
    let onOpen: (DiscoveryOpenRequest) -> Void

    var body: some View {
        Button {
            onOpen(DiscoveryOpenRequest(work: work))
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(DiscoveryTheme.gradient(for: work.coverTint))
                    Image(systemName: work.kind.symbol)
                        .foregroundStyle(Color.white.opacity(0.85))
                }
                .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(work.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DiscoveryTheme.ink)
                    if let detail = work.detailText {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(DiscoveryTheme.muted)
                    }
                    if let episodes = work.episodeCount {
                        Text("\(tr("分集")) \(episodes)")
                            .font(.caption)
                            .foregroundStyle(DiscoveryTheme.muted)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(DiscoveryTheme.muted)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(DiscoveryTheme.surface))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(DiscoveryTheme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

struct DiscoveryWorkGrid: View {
    let works: [DiscoveryWork]
    let tr: (String) -> String
    let identifierPrefix: String
    let onOpen: (DiscoveryOpenRequest) -> Void

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
            ForEach(works) { work in
                DiscoveryWorkCard(
                    work: work, tr: tr,
                    identifier: "\(identifierPrefix)-\(work.siteKey)-\(work.workID)",
                    onOpen: onOpen
                )
            }
        }
    }
}

struct DiscoveryStatusRow: View {
    let systemImage: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            Text(text)
        }
        .font(.subheadline)
        .foregroundStyle(DiscoveryTheme.muted)
        .frame(maxWidth: .infinity, minHeight: 44)
    }
}
