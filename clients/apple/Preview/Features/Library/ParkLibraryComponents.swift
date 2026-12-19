import SwiftUI

struct ParkLibraryBadgeSpec: Equatable {
    let text: String
    let symbol: String?
    let tone: ParkLibraryTone

    init(_ text: String, symbol: String? = nil, tone: ParkLibraryTone = .neutral) {
        self.text = text
        self.symbol = symbol
        self.tone = tone
    }
}

struct ParkLibraryBadge: View {
    let spec: ParkLibraryBadgeSpec
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 4) {
            if let symbol = spec.symbol {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .bold))
            }
            Text(spec.text)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(ParkLibraryPalette.foreground(for: spec.tone, scheme: scheme))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(ParkLibraryPalette.background(for: spec.tone, scheme: scheme)))
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct ParkLibraryCard<Content: View>: View {
    let scheme: ColorScheme
    @ViewBuilder let content: () -> Content

    init(scheme: ColorScheme, @ViewBuilder content: @escaping () -> Content) {
        self.scheme = scheme
        self.content = content
    }

    var body: some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(ParkLibraryPalette.card(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(ParkLibraryPalette.border(scheme), lineWidth: 1)
            )
    }
}

struct ParkLibraryActionButton: View {
    enum Style {
        case primary
        case secondary
        case destructive
    }

    let title: String
    let systemImage: String
    let style: Style
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var foreground: Color {
        switch style {
        case .primary: return ParkLibraryPalette.accentForeground(scheme)
        case .secondary: return ParkLibraryPalette.text(scheme)
        case .destructive: return ParkLibraryPalette.danger(scheme)
        }
    }

    private var background: Color {
        switch style {
        case .primary: return ParkLibraryPalette.accent(scheme)
        case .secondary: return ParkLibraryPalette.cardSoft(scheme)
        case .destructive: return ParkLibraryPalette.danger(scheme).opacity(scheme == .dark ? 0.18 : 0.09)
        }
    }

    private var border: Color {
        switch style {
        case .primary: return Color.clear
        case .secondary: return ParkLibraryPalette.border(scheme)
        case .destructive: return ParkLibraryPalette.danger(scheme).opacity(0.28)
        }
    }
}

/// Keeps buttons on one row at normal text sizes and stacks them for accessibility text sizes.
struct ParkLibraryActionRow<Content: View>: View {
    @Environment(\.sizeCategory) private var sizeCategory
    @ViewBuilder let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        if sizeCategory.isAccessibilityCategory {
            VStack(alignment: .leading, spacing: 8) {
                content()
            }
        } else {
            HStack(spacing: 8) {
                content()
                Spacer(minLength: 0)
            }
        }
    }
}

struct ParkLibraryWorkHeader: View {
    let work: ParkLibraryWork
    let kindLabel: String
    let badge: ParkLibraryBadgeSpec?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(ParkLibraryPalette.accent(scheme).opacity(scheme == .dark ? 0.20 : 0.10))
                Image(systemName: ParkLibraryKindStyle.symbol(for: work.content.kind))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(ParkLibraryPalette.accent(scheme))
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(work.title)
                    .font(.headline)
                    .foregroundStyle(ParkLibraryPalette.text(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 5) {
                    Text(kindLabel)
                    Text("·")
                    Text(work.sourceName)
                }
                .font(.caption)
                .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                if let badge {
                    ParkLibraryBadge(spec: badge)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct ParkLibraryGroupHeader: View {
    let symbol: String
    let title: String
    let count: Int
    let description: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(ParkLibraryPalette.accent(scheme))
                Text(title)
                    .font(.headline)
                    .foregroundStyle(ParkLibraryPalette.text(scheme))
                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ParkLibraryPalette.accent(scheme))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(ParkLibraryPalette.countBackground(scheme)))
                Spacer(minLength: 0)
            }
            Text(description)
                .font(.caption)
                .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ParkLibrarySectionNote: View {
    let text: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.caption)
                .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
            Text(text)
                .font(.caption)
                .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 2)
    }
}

struct ParkLibraryEmptyState: View {
    let symbol: String
    let title: String
    let message: String
    let restoreTitle: String?
    let restoreAction: (() -> Void)?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ParkLibraryCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(ParkLibraryPalette.accent(scheme).opacity(scheme == .dark ? 0.20 : 0.10))
                    Image(systemName: symbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(ParkLibraryPalette.accent(scheme))
                }
                .frame(width: 48, height: 48)

                Text(title)
                    .font(.headline)
                    .foregroundStyle(ParkLibraryPalette.text(scheme))
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                    .fixedSize(horizontal: false, vertical: true)

                if let restoreTitle, let restoreAction {
                    ParkLibraryActionButton(
                        title: restoreTitle,
                        systemImage: "arrow.counterclockwise",
                        style: .secondary,
                        action: restoreAction
                    )
                    .accessibilityIdentifier("park-library-restore-demo")
                }
            }
        }
        .accessibilityIdentifier("park-library-empty")
    }
}

struct ParkLibraryProgressRow: View {
    let value: Double
    let tint: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let clamped = min(max(value, 0), 1)
        let percent = Int((clamped * 100).rounded())
        HStack(spacing: 10) {
            ProgressView(value: clamped)
                .progressViewStyle(.linear)
                .tint(tint)
            Text("\(percent)%")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(ParkLibraryPalette.secondaryText(scheme))
                .frame(minWidth: 38, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(percent)%")
    }
}
