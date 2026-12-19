import SwiftUI

struct PlaybackBadge: View {
    let text: String
    let systemImage: String
    var tint: Color = PlaybackTheme.accent

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.black.opacity(0.45)))
            .overlay(Capsule().fill(tint.opacity(0.16)))
            .overlay(Capsule().stroke(tint.opacity(0.38), lineWidth: 1))
    }
}

struct PlaybackChoiceChip: View {
    let title: String
    let selected: Bool
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? PlaybackTheme.accentInk : PlaybackTheme.primaryText)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(selected ? PlaybackTheme.accent : PlaybackTheme.surfaceRaised)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(selected ? Color.clear : PlaybackTheme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct PlaybackSwitchFailureBanner: View {
    let notice: PlaybackSwitchNotice
    let tr: (String) -> String
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(PlaybackTheme.warning)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("切换失败，已保留当前画面"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PlaybackTheme.primaryText)
                        .accessibilityIdentifier("playback-error-title")
                    Text(tr("无法播放所选分集或线路。当前画面和进度保持不变。"))
                        .font(.footnote)
                        .foregroundStyle(PlaybackTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button(action: onRetry) {
                Label(tr("重试"), systemImage: "arrow.clockwise")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PlaybackTheme.warning)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("playback-retry")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(PlaybackTheme.warningSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(PlaybackTheme.warning.opacity(0.35), lineWidth: 1)
        )
    }
}

struct PlaybackUnavailableContent: View {
    let failure: PlaybackFailure
    let tr: (String) -> String
    let onRetry: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: failure == .noResource ? "video.slash" : "exclamationmark.triangle")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(failure == .noResource ? PlaybackTheme.secondaryText : PlaybackTheme.warning)
            Text(title)
                .font(.headline)
                .foregroundStyle(PlaybackTheme.primaryText)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("playback-unavailable")
            Text(detail)
                .font(.footnote)
                .foregroundStyle(PlaybackTheme.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let onRetry, failure != .noResource {
                Button(action: onRetry) {
                    Label(tr("重试"), systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PlaybackTheme.accent)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(PlaybackTheme.surfaceRaised)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("playback-retry")
            }
        }
    }

    private var title: String {
        failure == .noResource ? tr("无可播资源") : tr("播放失败")
    }

    private var detail: String {
        switch failure {
        case .noResource:
            return tr("当前没有可用的本地样片，未开始播放。")
        case .missingFile:
            return tr("本地样片缺失或无法读取。")
        case .notPlayable:
            return tr("本地样片无法解码播放。")
        case .loadFailed:
            return tr("本地样片加载失败。")
        }
    }
}

struct PlaybackVideoOverlayScrims: View {
    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Color.black.opacity(0.62), Color.black.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 108)
            Spacer(minLength: 0)
            LinearGradient(
                colors: [Color.black.opacity(0), Color.black.opacity(0.76)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 132)
        }
        .allowsHitTesting(false)
    }
}

struct PlaybackCircleButton: View {
    let systemImage: String
    let label: String
    let identifier: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(Circle().fill(Color.black.opacity(0.52)))
                .overlay(Circle().stroke(Color.white.opacity(0.16), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}
