import SwiftUI

@MainActor
struct ParkRustGalleryScreen: View {
    typealias Album = (chapters: [GalleryChapter], loader: GalleryImageLoader)
    let target: ParkRustTarget
    let progress: ParkRustProgress?
    let incognito: () -> Bool
    let tr: (String) -> String
    let back: () -> Void
    let load: () async throws -> Album

    @State private var album: Album?
    @State private var failed = false
    @State private var attempt = 0
    @State private var reading: GalleryPageRef?
    @State private var selection: GalleryPagePosition?
    @State private var writeTask: Task<Void, Never>?
    @State private var writeFailed = false
    private var request: ParkOpenRequest { target.route.request }

    var body: some View {
        VStack(spacing: 0) {
            if writeFailed { Text(tr("保存失败")) }
            if let album {
                if let reading {
                    GalleryReaderView(workID: request.content.workID, title: target.title,
                                      chapters: album.chapters, initialPage: reading, loader: album.loader,
                                      tr: tr, onLocationChange: record, onReturn: { position in
                        selection = position
                        self.reading = nil
                    })
                } else {
                    GalleryAlbumView(workID: request.content.workID, title: target.title,
                                     chapters: album.chapters, loader: album.loader, tr: tr,
                                     returnTarget: selection, onOpenPage: { reading = $0.ref },
                                     onBack: { Task { await writeTask?.value; back() } })
                }
            } else {
                Button(tr("返回"), action: back)
                if failed {
                    Text(tr(target.route.access == .offlineOnly ? "离线文件不可用，请检查存储位置后重试" : "加载失败"))
                    Button(tr("重试")) { failed = false; attempt += 1 }
                } else {
                    ProgressView()
                }
            }
        }
        .task(id: attempt) { await prepare() }
    }

    private func prepare() async {
        guard album == nil else { return }
        do {
            let result = try await load()
            let catalog = GalleryCatalog(workID: request.content.workID, chapters: result.chapters)
            if request.intent == .read {
                let saved = request.page == nil && !incognito()
                    ? try await progress?.lookup(request.content, request.chapterID) : nil
                let matching = saved.flatMap { visit in
                    visit.content == request.content &&
                    result.chapters.contains(where: { $0.id == visit.chapterID && !$0.pages.isEmpty }) &&
                    (request.chapterID == nil || visit.chapterID == request.chapterID) ? visit : nil
                }
                var number = request.page
                if case let .gallery(page, _)? = matching?.position { number = number ?? page }
                let start = catalog.initial(chapterID: request.chapterID ?? matching?.chapterID, page: number)
                guard start != nil || (catalog.isEmpty && request.chapterID == nil) else {
                    throw CocoaError(.fileReadNoSuchFile)
                }
                try Task.checkCancellation()
                reading = start
            }
            try Task.checkCancellation()
            album = result
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }

    private func record(_ position: GalleryPagePosition) {
        guard let progress, !incognito() else { return }
        let visit = ParkRustVisit(content: request.content, title: target.title,
                                  chapterID: position.chapterID, chapterTitle: position.chapterTitle,
                                  position: .gallery(pageInChapter: position.pageNumber, pageCount: position.pageCount),
                                  updatedMS: Int64(Date().timeIntervalSince1970 * 1000))
        let previous = writeTask
        writeTask = Task {
            await previous?.value
            guard !incognito() else { return }
            do {
                try await progress.record(visit)
                writeFailed = false
            } catch { writeFailed = true }
        }
    }
}
