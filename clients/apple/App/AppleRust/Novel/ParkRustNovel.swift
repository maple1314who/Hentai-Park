import ParkCore
import SwiftUI

@MainActor
enum ParkRustNovel {
    static func page(_ c: ParkRustContext, _ target: ParkRustTarget) -> AnyView {
        AnyView(ParkNovelPage(context: c, target: target).id(target.route))
    }
}

struct ParkRustNovelProvider: NovelContentProviding {
    let context: ParkRustContext
    let target: ParkRustTarget

    var ref: ParkContentRef { target.route.request.content }
    var bookID: String { "\(ref.source.utf8.count):\(ref.source)\(ref.workID)" }

    func chapters(for bookID: String) async throws -> [NovelChapterSummary] {
        guard ref.kind == .novel, bookID == self.bookID else { throw NovelContentError.notFound }
        return target.chapters.enumerated().map {
            NovelChapterSummary(id: $0.element.id, ordinal: $0.offset + 1, title: $0.element.title)
        }
    }

    @MainActor
    func content(for bookID: String, chapterID: String) async throws -> NovelChapterContent {
        guard ref.kind == .novel, bookID == self.bookID,
              target.chapters.contains(where: { $0.id == chapterID }) else { throw NovelContentError.notFound }
        let key = ChapterKey(source: ref.source, workId: ref.workID, chapterId: chapterID)
        let engine = try await context.session.novelSettings().translateEngine ?? "google"
        let document: NovelDocument
        switch target.route.access {
        case .offlineOnly:
            document = try await context.session.offlineNovel(key, locale: context.locale, engine: engine)
        case .normal:
            guard let sources = context.sources else { throw NovelContentError.unavailable }
            document = try await context.session.sourceNovel(sources, key: key, locale: context.locale, engine: engine)
        }
        try Task.checkCancellation()
        let text = ParkNovelText(document.text)
        let visit = try await context.progress?.lookup(ref, chapterID)
        var restored: String?
        if let visit, visit.content == ref, visit.chapterID == chapterID,
           case .novel(let offset, _) = visit.position {
            restored = text.restore(offset)
        }
        return NovelChapterContent(chapterID: chapterID, title: document.title,
                                   paragraphs: text.rows.map { NovelParagraph(id: $0.id, text: $0.text) },
                                   restoredParagraphID: restored)
    }
}

@MainActor
private final class ParkNovelWindow: ObservableObject {
    let session = NovelSessionStore()
    private var pending: Task<Void, Never>?
    @Published var writeFailed = false

    init(context: ParkRustContext, target: ParkRustTarget) {
        let ref = target.route.request.content
        session.onRecord = { [weak self] _, position in
            guard let self, !context.incognito(), let progress = context.progress else { return }
            let parts = position.anchor.paragraphID.split(separator: ":")
            guard parts.count == 2, let offset = Int(parts[0]), let length = Int(parts[1]) else { return }
            let mark = ParkRustVisit(content: ref, title: target.title, chapterID: position.chapterID,
                                     chapterTitle: position.chapterTitle,
                                     position: .novel(sourceUTF16Offset: offset, sourceUTF16Length: length),
                                     updatedMS: Int64(Date().timeIntervalSince1970 * 1000))
            let previous = self.pending
            self.pending = Task { [weak self] in
                await previous?.value
                guard !context.incognito() else { return }
                do { try await progress.record(mark) }
                catch { self?.writeFailed = true }
            }
        }
    }
}

@MainActor
private struct ParkNovelPage: View {
    let context: ParkRustContext
    let target: ParkRustTarget
    @StateObject private var window: ParkNovelWindow
    @State private var initialChapter: String?
    @State private var ready = false

    init(context: ParkRustContext, target: ParkRustTarget) {
        self.context = context
        self.target = target
        _window = StateObject(wrappedValue: ParkNovelWindow(context: context, target: target))
    }

    var body: some View {
        let provider = ParkRustNovelProvider(context: context, target: target)
        Group {
            if ready {
                NovelReaderView(book: NovelBook(id: provider.bookID, title: target.title, author: "", category: "",
                                               source: provider.ref.source, summary: "", latestChapterOrdinal: target.chapters.count,
                                               latestChapterTitle: target.chapters.last?.title ?? ""),
                                chapterID: initialChapter, provider: provider, session: window.session,
                                tr: context.tr, onBack: context.back)
            } else {
                ProgressView()
            }
        }
        .task {
            var chapter = target.route.request.chapterID
            if chapter == nil, let visit = try? await context.progress?.lookup(provider.ref, nil),
               visit.content == provider.ref, target.chapters.contains(where: { $0.id == visit.chapterID }) {
                chapter = visit.chapterID
            }
            guard !Task.isCancelled else { return }
            initialChapter = chapter
            ready = true
        }
        .alert(context.tr("保存失败"), isPresented: $window.writeFailed) {
            Button(context.tr("确定")) {}
        }
    }
}
