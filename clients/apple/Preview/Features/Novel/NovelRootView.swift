import SwiftUI

/// Self-contained navigation for the novel feature. The host can instead embed
/// `NovelLibraryView`, `NovelBookView` and `NovelReaderView` directly in its own
/// navigation stack.
struct NovelRootView: View {
    private enum Route: Equatable {
        case library
        case book(NovelBook)
        case reader(NovelBook, String?)
    }

    let books: [NovelBook]
    let provider: any NovelContentProviding
    @ObservedObject var session: NovelSessionStore
    let tr: NovelTr
    let onExit: (() -> Void)?

    @State private var route: Route = .library

    init(
        books: [NovelBook],
        provider: any NovelContentProviding,
        session: NovelSessionStore,
        tr: @escaping NovelTr = { $0 },
        onExit: (() -> Void)? = nil
    ) {
        self.books = books
        self.provider = provider
        self.session = session
        self.tr = tr
        self.onExit = onExit
    }

    var body: some View {
        switch route {
        case .library:
            NovelLibraryView(
                books: books,
                session: session,
                tr: tr,
                onOpenBook: { route = .book($0) },
                onExit: onExit
            )
        case .book(let book):
            NovelBookView(
                book: book,
                provider: provider,
                session: session,
                tr: tr,
                onOpenChapter: { chapterID in route = .reader(book, chapterID) },
                onBack: { route = .library }
            )
        case .reader(let book, let chapterID):
            NovelReaderView(
                book: book,
                chapterID: chapterID,
                provider: provider,
                session: session,
                tr: tr,
                onBack: { route = .book(book) }
            )
        }
    }
}

/// Convenience entry for the Rust-free local preview. Owns the demo provider
/// and an in-memory session store; nothing is written to the formal library.
struct NovelDemoRootView: View {
    private let provider = NovelDemoProvider()
    @StateObject private var session = NovelSessionStore()
    private let tr: NovelTr
    private let onExit: () -> Void

    init(tr: @escaping NovelTr = { $0 }, onExit: @escaping () -> Void = {}) {
        self.tr = tr
        self.onExit = onExit
    }

    var body: some View {
        NovelRootView(
            books: NovelDemoData.books,
            provider: provider,
            session: session,
            tr: tr,
            onExit: onExit
        )
    }
}
