import SwiftUI

/// Reader phases excluding the loaded-content case.
enum NovelReaderPhase: Equatable {
    case loading
    case empty
    case noChapters
    case failed
    case loaded(NovelChapterContent)
}

/// Floating top bar overlaid on the reading paper; it never reflows the text.
struct NovelTopToolbar: View {
    let colors: NovelPaperColors
    let tr: NovelTr
    let centerTitle: String?
    let appearanceEnabled: Bool
    let onBack: () -> Void
    let onCatalog: () -> Void
    let onAppearance: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [
                    colors.background,
                    colors.background.opacity(0.94),
                    colors.background.opacity(0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 92)
            .ignoresSafeArea(edges: .top)

            HStack(spacing: 8) {
                toolbarButton(identifier: "novel.reader.back") {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                        Text(tr("返回"))
                            .font(.subheadline.weight(.medium))
                    }
                } action: {
                    onBack()
                }

                Spacer(minLength: 6)
                if let centerTitle {
                    Text(centerTitle)
                        .font(.footnote.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundColor(colors.secondary)
                }
                Spacer(minLength: 6)

                toolbarButton(identifier: "novel.reader.catalog") {
                    HStack(spacing: 5) {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 13, weight: .semibold))
                        Text(tr("目录"))
                            .font(.footnote.weight(.medium))
                    }
                } action: {
                    onCatalog()
                }

                toolbarButton(identifier: "novel.reader.appearance") {
                    Text("Aa")
                        .font(.novelSerif(16, weight: .semibold))
                } action: {
                    onAppearance()
                }
                .disabled(!appearanceEnabled)
                .accessibilityLabel(Text(tr("阅读设置")))
            }
            .padding(.horizontal, 14)
            .frame(height: 56)
        }
    }

    private func toolbarButton<Label: View>(
        identifier: String,
        disabled: Bool = false,
        @ViewBuilder label: () -> Label,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            label()
                .foregroundColor(disabled ? colors.secondary.opacity(0.45) : colors.ink)
                .padding(.horizontal, 11)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(colors.surface.opacity(colors.isDark ? 0.86 : 0.82))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(colors.hairline, lineWidth: 0.8)
                )
        }
        .buttonStyle(NovelPressableStyle())
        .disabled(disabled)
        .accessibilityIdentifier(identifier)
    }
}

/// Bottom panel hosting the reading tools: font size, line spacing and paper.
struct NovelAppearancePanel: View {
    let appearance: NovelAppearance
    let colors: NovelPaperColors
    let tr: NovelTr
    let positionSummary: String?
    let onChange: (NovelAppearance) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(colors.hairline)
                .frame(width: 38, height: 4)
                .padding(.top, 10)

            HStack(alignment: .center) {
                Text(tr("阅读设置"))
                    .font(.novelSerif(20, weight: .semibold))
                    .foregroundColor(colors.ink)
                Spacer()
                Button {
                    onClose()
                } label: {
                    Text(tr("完成"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(colors.accent)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 44)
                }
                .buttonStyle(NovelPressableStyle())
                .accessibilityIdentifier("novel.tools.close")
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 10)

            Divider().overlay(colors.hairline)

            VStack(alignment: .leading, spacing: 20) {
                fontSizeRow
                lineSpacingRow
                paperRow
                if let positionSummary {
                    HStack(spacing: 7) {
                        Image(systemName: "bookmark.fill")
                            .font(.caption2)
                        Text(positionSummary)
                            .font(.caption.monospacedDigit())
                    }
                    .foregroundColor(colors.secondary)
                    .padding(.top, 2)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("novel.tools.position")
                    .accessibilityLabel(Text(tr("阅读位置") + "：" + positionSummary))
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: 560)
        .background(colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(colors.hairline, lineWidth: 1)
        )
        .shadow(
            color: colors.ink.opacity(colors.isDark ? 0.45 : 0.14),
            radius: 18,
            y: 6
        )
    }

    private var fontSizeRow: some View {
        HStack(spacing: 12) {
            Text(tr("字号"))
                .font(.subheadline.weight(.medium))
                .foregroundColor(colors.ink)
            Spacer()
            stepButton(
                symbol: "−",
                identifier: "novel.tools.fontDecrease",
                accessibilityTitle: tr("减小字号"),
                disabled: appearance.fontSize <= NovelAppearance.fontSizeRange.lowerBound
            ) {
                onChange(appearance.changingFontSize(by: -NovelAppearance.fontSizeStep))
            }
            Text("\(Int(appearance.fontSize))")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(colors.ink)
                .frame(minWidth: 30)
                .accessibilityIdentifier("novel.tools.fontValue")
            stepButton(
                symbol: "+",
                identifier: "novel.tools.fontIncrease",
                accessibilityTitle: tr("增大字号"),
                disabled: appearance.fontSize >= NovelAppearance.fontSizeRange.upperBound
            ) {
                onChange(appearance.changingFontSize(by: NovelAppearance.fontSizeStep))
            }
        }
    }

    private func stepButton(
        symbol: String,
        identifier: String,
        accessibilityTitle: String,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(disabled ? colors.secondary.opacity(0.4) : colors.accent)
                .frame(width: 52, height: 44)
                .background(colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(colors.hairline, lineWidth: 0.8)
                )
        }
        .buttonStyle(NovelPressableStyle())
        .disabled(disabled)
        .accessibilityLabel(Text(accessibilityTitle))
        .accessibilityIdentifier(identifier)
    }

    private var lineSpacingRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("行距"))
                .font(.subheadline.weight(.medium))
                .foregroundColor(colors.ink)
            HStack(spacing: 8) {
                ForEach(NovelLineSpacing.allCases) { item in
                    let selected = appearance.lineSpacing == item
                    Button {
                        guard !selected else { return }
                        onChange(appearance.with(lineSpacing: item))
                    } label: {
                        Text(tr(item.titleKey))
                            .font(.footnote.weight(.medium))
                            .foregroundColor(selected ? colors.background : colors.ink)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(selected ? colors.accent : colors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(selected ? Color.clear : colors.hairline, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(NovelPressableStyle())
                    .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
                    .accessibilityIdentifier("novel.tools.line.\(item.rawValue)")
                }
            }
        }
    }

    private var paperRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("纸色"))
                .font(.subheadline.weight(.medium))
                .foregroundColor(colors.ink)
            HStack(alignment: .top, spacing: 8) {
                ForEach(NovelPaperTheme.allCases) { theme in
                    let selected = appearance.paper == theme
                    Button {
                        guard !selected else { return }
                        onChange(appearance.with(paper: theme))
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(theme.colors.background)
                                    .frame(height: 46)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(
                                                selected ? colors.accent : theme.colors.hairline,
                                                lineWidth: selected ? 2.5 : 1
                                            )
                                    )
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(theme.colors.ink)
                                }
                            }
                            Text(tr(theme.titleKey))
                                .font(.caption2)
                                .foregroundColor(selected ? colors.ink : colors.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 68)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(NovelPressableStyle())
                    .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
                    .accessibilityIdentifier("novel.tools.paper.\(theme.rawValue)")
                }
            }
        }
    }
}

/// In-reader chapter directory overlay with per-chapter load states.
struct NovelChapterCatalogPanel: View {
    let book: NovelBook
    let chapters: NovelLoadState<[NovelChapterSummary]>
    let activeChapterID: String?
    let savedChapterID: String?
    let colors: NovelPaperColors
    let tr: NovelTr
    let maxHeight: CGFloat
    let onSelect: (String) -> Void
    let onRetry: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(colors.hairline)
                .frame(width: 38, height: 4)
                .padding(.top, 10)

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("章节目录"))
                        .font(.novelSerif(20, weight: .semibold))
                        .foregroundColor(colors.ink)
                    Text(book.title)
                        .font(.caption)
                        .foregroundColor(colors.secondary)
                }
                Spacer()
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(colors.ink)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(colors.surface))
                        .overlay(Circle().stroke(colors.hairline, lineWidth: 0.8))
                }
                .buttonStyle(NovelPressableStyle())
                .accessibilityLabel(Text(tr("关闭")))
                .accessibilityIdentifier("novel.catalog.close")
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)

            Divider().overlay(colors.hairline)

            scrollContent
        }
        .frame(maxWidth: 560)
        .background(colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(colors.hairline, lineWidth: 1)
        )
        .shadow(
            color: colors.ink.opacity(colors.isDark ? 0.45 : 0.14),
            radius: 18,
            y: 6
        )
    }

    @ViewBuilder
    private var scrollContent: some View {
        switch chapters {
        case .loading:
            VStack(spacing: 12) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: colors.accent))
                Text(tr("正在载入目录…"))
                    .font(.footnote)
                    .foregroundColor(colors.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 140)
        case .failed:
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 22))
                    .foregroundColor(colors.secondary)
                Text(tr("章节目录读取失败"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(colors.ink)
                Text(tr("目录暂时取不回来。可以重试，或返回作品页。"))
                    .font(.caption)
                    .foregroundColor(colors.secondary)
                    .multilineTextAlignment(.center)
                Button {
                    onRetry()
                } label: {
                    Text(tr("重试"))
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(colors.surface)
                        .foregroundColor(colors.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(colors.hairline, lineWidth: 1)
                        )
                }
                .buttonStyle(NovelPressableStyle())
                .accessibilityIdentifier("novel.catalog.retry")
            }
            .frame(maxWidth: .infinity, minHeight: 160)
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
        case .loaded(let list):
            if list.isEmpty {
                Text(tr("暂无章节"))
                    .font(.subheadline)
                    .foregroundColor(colors.secondary)
                    .frame(maxWidth: .infinity, minHeight: 140)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(list) { chapter in
                            chapterRow(chapter, isLast: chapter.id == list.last?.id)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .frame(maxHeight: maxHeight)
            }
        }
    }

    private func chapterRow(_ chapter: NovelChapterSummary, isLast: Bool) -> some View {
        let isActive = chapter.id == activeChapterID
        let isSaved = !isActive && chapter.id == savedChapterID
        return Button {
            onSelect(chapter.id)
        } label: {
            HStack(spacing: 12) {
                Text(String(format: "%02d", chapter.ordinal))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(colors.accent)
                    .frame(width: 24, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(chapter.title)
                        .font(.body.weight(.medium))
                        .foregroundColor(colors.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(NovelCopy.chapterOrdinal(chapter.ordinal, tr: tr))
                        .font(.caption)
                        .foregroundColor(colors.secondary)
                }
                Spacer(minLength: 6)
                if isActive {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundColor(colors.accent)
                        .accessibilityLabel(Text(tr("正在阅读")))
                } else if isSaved {
                    Image(systemName: "bookmark.fill")
                        .font(.caption)
                        .foregroundColor(colors.accent.opacity(0.7))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 13)
            .frame(minHeight: 56)
            .background(isActive ? colors.accent.opacity(0.10) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if !isLast {
                    Rectangle()
                        .fill(colors.hairline)
                        .frame(height: 0.8)
                }
            }
        }
        .buttonStyle(NovelPressableStyle())
        .accessibilityIdentifier("novel.catalog.chapter.\(chapter.id)")
        .accessibilityLabel(Text(chapter.displayLabel(tr: tr)))
    }
}

/// Centered state page for loading, empty, missing-catalog and failed chapters.
struct NovelReaderStateView: View {
    enum StateKind: Equatable {
        case loading
        case empty
        case noChapters
        case failed

        var icon: String {
            switch self {
            case .loading: return "hourglass"
            case .empty: return "book.closed"
            case .noChapters: return "books.vertical"
            case .failed: return "exclamationmark.triangle"
            }
        }

        var titleKey: String {
            switch self {
            case .loading: return "正在载入章节…"
            case .empty: return "本章暂无正文"
            case .noChapters: return "暂无章节"
            case .failed: return "章节读取失败"
            }
        }

        var messageKey: String? {
            switch self {
            case .loading: return nil
            case .empty: return "这一章没有正文。可以返回目录，换一章继续阅读。"
            case .noChapters: return "这本书还没有可阅读的章节。"
            case .failed: return "这一章暂时取不回来。可以重试，或返回目录换一章。"
            }
        }
    }

    let kind: StateKind
    let chapterLabel: String?
    let colors: NovelPaperColors
    let tr: NovelTr
    let onCatalog: () -> Void
    let onRetry: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            if kind == .loading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: colors.accent))
                    .scaleEffect(1.15)
            } else {
                Image(systemName: kind.icon)
                    .font(.system(size: 24))
                    .foregroundColor(colors.accent)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(colors.surface))
                    .overlay(Circle().stroke(colors.hairline, lineWidth: 1))
            }
            if let chapterLabel {
                Text(chapterLabel)
                    .font(.caption.weight(.semibold))
                    .kerning(1.3)
                    .foregroundColor(colors.secondary)
            }
            Text(tr(kind.titleKey))
                .font(.novelSerif(24, weight: .semibold))
                .foregroundColor(colors.ink)
            if let messageKey = kind.messageKey {
                Text(tr(messageKey))
                    .font(.subheadline)
                    .foregroundColor(colors.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 330)
            }
            if kind != .loading {
                VStack(spacing: 10) {
                    if kind == .empty || kind == .failed {
                        stateButton(title: tr("返回目录"), identifier: "novel.state.catalog", filled: true, action: onCatalog)
                    }
                    if kind == .failed {
                        stateButton(title: tr("重试"), identifier: "novel.state.retry", filled: false, action: onRetry)
                    }
                    stateButton(title: tr("返回作品页"), identifier: "novel.state.back", filled: false, action: onBack)
                }
                .padding(.top, 6)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, minHeight: 320)
    }

    private func stateButton(title: String, identifier: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: 320, minHeight: 46)
                .background(filled ? colors.accent : colors.surface)
                .foregroundColor(filled ? colors.background : colors.ink)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(filled ? Color.clear : colors.hairline, lineWidth: 1)
                )
        }
        .buttonStyle(NovelPressableStyle())
        .accessibilityIdentifier(identifier)
    }
}