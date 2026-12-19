import SwiftUI

/// Text-only bibliography: title, author, category and latest chapter line.
/// No covers are generated for missing artwork.
struct NovelLibraryView: View {
    let books: [NovelBook]
    @ObservedObject var session: NovelSessionStore
    let tr: NovelTr
    let onOpenBook: (NovelBook) -> Void
    let onExit: (() -> Void)?

    init(
        books: [NovelBook],
        session: NovelSessionStore,
        tr: @escaping NovelTr = { $0 },
        onOpenBook: @escaping (NovelBook) -> Void,
        onExit: (() -> Void)? = nil
    ) {
        self.books = books
        self.session = session
        self.tr = tr
        self.onOpenBook = onOpenBook
        self.onExit = onExit
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let exitAction = onExit {
                    NovelBackButton(title: tr("返回"), color: NovelCanvas.ink) {
                        exitAction()
                    }
                    .accessibilityIdentifier("novel.library.back")
                    .padding(.bottom, 12)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(NovelCanvas.accent)
                            .frame(width: 18, height: 2)
                        Text(tr("文字书目"))
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(2)
                            .foregroundColor(NovelCanvas.accent)
                    }
                    Text(tr("小说"))
                        .font(.novelSerif(38, weight: .bold))
                        .foregroundColor(NovelCanvas.ink)
                    Text(NovelCopy.text("共 {value0} 本作品", ["\(books.count)"], tr: tr))
                        .font(.footnote)
                        .foregroundColor(NovelCanvas.secondary)
                }
                .padding(.top, 4)
                .padding(.bottom, 20)

                VStack(spacing: 0) {
                    ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
                        bookRow(book, index: index)
                    }
                }

                Text(tr("演示数据 · 不写入正式阅读进度"))
                    .font(.caption2)
                    .foregroundColor(NovelCanvas.secondary)
                    .padding(.top, 24)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(NovelCanvas.background.ignoresSafeArea())
        .preferredColorScheme(.light)
    }

    private func bookRow(_ book: NovelBook, index: Int) -> some View {
        let position = session.position(for: book.id)
        let detail = position?.shortLabel(tr: tr) ?? book.latestChapterLabel(tr: tr)
        return Button {
            onOpenBook(book)
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Text(String(format: "%02d", index + 1))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(NovelCanvas.accent)
                    .frame(width: 24, alignment: .leading)
                    .padding(.top, 5)

                VStack(alignment: .leading, spacing: 6) {
                    Text(book.title)
                        .font(.novelSerif(21, weight: .semibold))
                        .foregroundColor(NovelCanvas.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        Text(book.author)
                        Text("·")
                        Text(book.category)
                    }
                    .font(.footnote)
                    .foregroundColor(NovelCanvas.secondary)

                    HStack(spacing: 5) {
                        if position != nil {
                            Image(systemName: "bookmark.fill")
                                .font(.caption2)
                        }
                        Text(detail)
                    }
                    .font(.caption)
                    .foregroundColor(position == nil ? NovelCanvas.secondary : NovelCanvas.accent)
                    .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(NovelCanvas.secondary.opacity(0.7))
                    .padding(.top, 6)
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if index + 1 < books.count {
                    Rectangle()
                        .fill(NovelCanvas.hairline)
                        .frame(height: 0.8)
                }
            }
        }
        .buttonStyle(NovelPressableStyle())
        .accessibilityIdentifier("novel.library.book.\(book.id)")
        .accessibilityLabel(Text("\(book.title)，\(book.author)，\(book.category)，\(detail)"))
    }
}

struct NovelBackButton: View {
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(.subheadline.weight(.medium))
            }
            .foregroundColor(color)
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(NovelPressableStyle())
    }
}
