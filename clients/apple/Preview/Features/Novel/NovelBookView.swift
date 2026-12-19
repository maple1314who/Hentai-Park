import SwiftUI

/// Work page: primary continue action and an async chapter directory.
struct NovelBookView: View {
    let book: NovelBook
    let provider: any NovelContentProviding
    @ObservedObject var session: NovelSessionStore
    let tr: NovelTr
    let onOpenChapter: (String?) -> Void
    let onBack: () -> Void

    @State private var chapters: NovelLoadState<[NovelChapterSummary]> = .loading
    @State private var reloadToken = 0

    init(
        book: NovelBook,
        provider: any NovelContentProviding,
        session: NovelSessionStore,
        tr: @escaping NovelTr = { $0 },
        onOpenChapter: @escaping (String?) -> Void,
        onBack: @escaping () -> Void
    ) {
        self.book = book
        self.provider = provider
        self.session = session
        self.tr = tr
        self.onOpenChapter = onOpenChapter
        self.onBack = onBack
    }

    private var position: NovelReadingPosition? {
        session.position(for: book.id)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    NovelBackButton(title: tr("返回"), color: NovelCanvas.ink) {
                        onBack()
                    }
                    .accessibilityIdentifier("novel.book.back")
                    Spacer()
                    Text(tr("作品"))
                        .font(.caption)
                        .foregroundColor(NovelCanvas.secondary)
                }
                .padding(.bottom, 18)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text(book.category)
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(1.6)
                            .foregroundColor(NovelCanvas.accent)
                        Rectangle()
                            .fill(NovelCanvas.hairline)
                            .frame(width: 12, height: 1)
                        Text(book.source)
                            .font(.caption)
                            .foregroundColor(NovelCanvas.secondary)
                    }
                    Text(book.title)
                        .font(.novelSerif(34, weight: .bold))
                        .foregroundColor(NovelCanvas.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(book.author)
                        .font(.subheadline)
                        .foregroundColor(NovelCanvas.secondary)
                }

                Text(book.summary)
                    .font(.body)
                    .lineSpacing(5)
                    .foregroundColor(NovelCanvas.ink.opacity(0.86))
                    .padding(.top, 16)
                    .padding(.bottom, 24)

                continueButton
                    .padding(.bottom, 34)

                HStack(alignment: .firstTextBaseline) {
                    Text(tr("章节目录"))
                        .font(.novelSerif(22, weight: .semibold))
                        .foregroundColor(NovelCanvas.ink)
                    Spacer()
                    if case .loaded(let list) = chapters {
                        Text(NovelCopy.text("共 {value0} 章", ["\(list.count)"], tr: tr))
                            .font(.caption)
                            .foregroundColor(NovelCanvas.secondary)
                    }
                }
                .padding(.bottom, 8)

                chapterSection
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 36)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(NovelCanvas.background.ignoresSafeArea())
        .preferredColorScheme(.light)
        .task(id: "\(book.id)-\(reloadToken)") {
            await loadChapters()
        }
    }

    private var continueButton: some View {
        Button {
            onOpenChapter(position?.chapterID)
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(position == nil ? tr("开始阅读") : tr("继续阅读"))
                        .font(.headline)
                    if let position {
                        Text(position.shortLabel(tr: tr))
                            .font(.footnote)
                            .opacity(0.88)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.right")
                    .font(.headline)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 64)
            .background(NovelCanvas.accent)
            .foregroundColor(NovelCanvas.onAccent)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(NovelPressableStyle())
        .accessibilityIdentifier("novel.book.continue")
    }

    @ViewBuilder
    private var chapterSection: some View {
        switch chapters {
        case .loading:
            HStack(spacing: 10) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: NovelCanvas.accent))
                Text(tr("正在载入目录…"))
                    .font(.footnote)
                    .foregroundColor(NovelCanvas.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 96)
        case .failed:
            VStack(alignment: .leading, spacing: 12) {
                Label(tr("章节目录读取失败"), systemImage: "exclamationmark.triangle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(NovelCanvas.ink)
                Text(tr("目录暂时取不回来。可以重试，或返回作品页。"))
                    .font(.footnote)
                    .foregroundColor(NovelCanvas.secondary)
                Button {
                    reloadToken += 1
                } label: {
                    Text(tr("重试"))
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(NovelCanvas.surface)
                        .foregroundColor(NovelCanvas.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(NovelCanvas.hairline, lineWidth: 1)
                        )
                }
                .buttonStyle(NovelPressableStyle())
                .accessibilityIdentifier("novel.book.retry")
            }
            .padding(16)
            .background(NovelCanvas.notice)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        case .loaded(let list):
            if list.isEmpty {
                Text(tr("暂无章节"))
                    .font(.subheadline)
                    .foregroundColor(NovelCanvas.secondary)
                    .frame(maxWidth: .infinity, minHeight: 72)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, chapter in
                        chapterRow(chapter, showDivider: index + 1 < list.count)
                    }
                }
            }
        }
    }

    private func chapterRow(_ chapter: NovelChapterSummary, showDivider: Bool) -> some View {
        let saved = position?.chapterID == chapter.id
        return Button {
            onOpenChapter(chapter.id)
        } label: {
            HStack(spacing: 14) {
                Text(String(format: "%02d", chapter.ordinal))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(NovelCanvas.accent)
                    .frame(width: 26, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    Text(chapter.title)
                        .font(.body.weight(.medium))
                        .foregroundColor(NovelCanvas.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(NovelCopy.chapterOrdinal(chapter.ordinal, tr: tr))
                        .font(.caption)
                        .foregroundColor(NovelCanvas.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if saved {
                    HStack(spacing: 4) {
                        Image(systemName: "bookmark.fill")
                            .font(.caption2)
                        Text(tr("上次读到"))
                            .font(.caption2)
                    }
                    .foregroundColor(NovelCanvas.accent)
                }

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(NovelCanvas.secondary.opacity(0.7))
            }
            .padding(.vertical, 14)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if showDivider {
                    Rectangle()
                        .fill(NovelCanvas.hairline)
                        .frame(height: 0.8)
                }
            }
        }
        .buttonStyle(NovelPressableStyle())
        .accessibilityIdentifier("novel.book.chapter.\(chapter.id)")
        .accessibilityLabel(Text(chapter.displayLabel(tr: tr)))
    }

    private func loadChapters() async {
        chapters = .loading
        do {
            let list = try await provider.chapters(for: book.id)
            try Task.checkCancellation()
            chapters = .loaded(list)
        } catch {
            if !Task.isCancelled {
                chapters = .failed
            }
        }
    }
}
