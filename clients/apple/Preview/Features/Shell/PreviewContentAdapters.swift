import SwiftUI

enum PreviewBooks {
    static let works = NovelDemoData.books.map {
        PreviewWork(source: ParkModuleExampleItem.novelShelf.source, workID: $0.id, title: $0.title, kind: .novel)
    }

    static func resolve(_ content: ParkContentRef) -> NovelBook? {
        guard content.kind == .novel, content.source == ParkModuleExampleItem.novelShelf.source else { return nil }
        return NovelDemoData.books.first { $0.id == content.workID }
    }
}

struct PreviewGalleryEntry: View {
    static let work = PreviewWork(source: "preview-gallery", workID: GalleryDemoData.workID,
                                  title: GalleryDemoData.title, kind: .image)
    // With a chapter ID the page is one-based within the chapter; otherwise it is one-based in the album.
    static func page(for request: ParkOpenRequest) -> GalleryPageRef? {
        guard request.content == work.content, request.chapterID != nil || request.page != nil else { return nil }
        let catalog = GalleryCatalog(workID: work.workID, chapters: GalleryDemoData.book.chapters)
        let entries = catalog.entries.filter { request.chapterID == nil || $0.ref.chapterID == request.chapterID }
        let number = request.page ?? 1
        guard number > 0, number <= entries.count else { return nil }
        return entries[number - 1].ref
    }

    let tr: (String) -> String
    let back: () -> Void
    private let book: GalleryDemoBook
    private let returnsToDocument: Bool
    private let onLocation: (GalleryPagePosition) -> Void
    @StateObject private var images: GalleryDemoImageStore
    @State private var reading: GalleryPageRef?
    @State private var returnTarget: GalleryPagePosition?
    @State private var videoNotice: GalleryVideoAttachment?

    init(book: GalleryDemoBook = GalleryDemoData.book, page: GalleryPageRef? = nil,
         returnsToDocument: Bool = false, albumPosition: GalleryPagePosition? = nil,
         onLocation: @escaping (GalleryPagePosition) -> Void = { _ in },
         tr: @escaping (String) -> String, back: @escaping () -> Void) {
        self.tr = tr
        self.back = back
        self.book = book
        self.returnsToDocument = returnsToDocument
        self.onLocation = onLocation
        _returnTarget = State(initialValue: albumPosition)
        _reading = State(initialValue: page)
        _images = StateObject(wrappedValue: GalleryDemoImageStore(simulatedMissingPageID: book.simulatedMissingPageID))
    }

    var body: some View {
        Group {
            if let reading {
                GalleryReaderView(workID: book.workID, title: book.title, chapters: book.chapters,
                                  initialPage: reading, loader: images.loader, tr: tr,
                                  onLocationChange: onLocation,
                                  onReturn: { position in
                                      if returnsToDocument { back() }
                                      else { returnTarget = position; self.reading = nil }
                                  },
                                  onOpenVideo: { videoNotice = $0 })
            } else {
                GalleryAlbumView(workID: book.workID, title: book.title, chapters: book.chapters,
                                 loader: images.loader, tr: tr, returnTarget: returnTarget,
                                 onOpenPage: { returnTarget = nil; reading = $0.ref }, onOpenVideo: { videoNotice = $0 },
                                 onBack: back)
            }
        }
        .alert(item: $videoNotice) { video in
            Alert(title: Text(video.title), message: Text(tr("此影片暂无可用播放地址")),
                  dismissButton: .default(Text(tr("返回"))))
        }
    }
}
