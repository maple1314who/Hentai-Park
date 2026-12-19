import SwiftUI

/// Self-contained local preview entry for Gallery.
///
/// Wires `GalleryAlbumView` and `GalleryReaderView` with local demo images and demonstrates the
/// return-to-thumbnail contract. Production integration can use the two views directly.
@MainActor
public struct GalleryDemoScreen: View {
    private let book: GalleryDemoBook
    private let tr: (String) -> String
    private let previewZoomScale: CGFloat

    @StateObject private var store: GalleryDemoImageStore
    @State private var readerStart: GalleryPageRef?
    @State private var returnTarget: GalleryPagePosition?
    @State private var lastLocation: GalleryPagePosition?
    @State private var videoNotice: GalleryVideoAttachment?

    /// `previewReaderPage`, `previewReturnPage` and `previewZoomScale` are optional local-preview
    /// hooks for opening a specific page, return state or zoom level directly. Normal hosts use
    /// the defaults and start from the album with zoom reset.
    public init(
        tr: @escaping (String) -> String = { $0 },
        previewReaderPage: GalleryPageRef? = nil,
        previewReturnPage: GalleryPageRef? = nil,
        previewZoomScale: CGFloat = 1
    ) {
        let book = GalleryDemoData.book
        let catalog = GalleryCatalog(workID: book.workID, chapters: book.chapters)
        let initialReturn: GalleryPagePosition?
        if let ref = previewReturnPage, let resolved = catalog.resolve(ref) {
            initialReturn = catalog.position(chapterIndex: resolved.chapterIndex, pageIndex: resolved.pageIndex)
        } else {
            initialReturn = nil
        }
        self.book = book
        self.tr = tr
        self.previewZoomScale = previewZoomScale
        _store = StateObject(wrappedValue: GalleryDemoImageStore(
            simulatedMissingPageID: book.simulatedMissingPageID
        ))
        _readerStart = State(initialValue: previewReaderPage)
        _returnTarget = State(initialValue: initialReturn)
    }

    public var body: some View {
        Group {
            if let start = readerStart {
                GalleryReaderView(
                    workID: book.workID,
                    title: book.title,
                    chapters: book.chapters,
                    initialPage: start,
                    initialZoomScale: previewZoomScale,
                    loader: store.loader,
                    tr: tr,
                    onLocationChange: { lastLocation = $0 },
                    onReturn: { position in
                        returnTarget = position
                        readerStart = nil
                    },
                    onOpenVideo: { videoNotice = $0 }
                )
            } else {
                GalleryAlbumView(
                    workID: book.workID,
                    title: book.title,
                    chapters: book.chapters,
                    loader: store.loader,
                    tr: tr,
                    returnTarget: returnTarget,
                    onOpenPage: { position in
                        returnTarget = nil
                        readerStart = GalleryPageRef(chapterID: position.chapterID, pageID: position.pageID)
                    },
                    onOpenVideo: { videoNotice = $0 },
                    onReturnLocated: { _ in }
                )
            }
        }
        .alert(item: $videoNotice) { video in
            Alert(
                title: Text(tr("视频")),
                message: Text(video.title),
                dismissButton: .default(Text(tr("完成")))
            )
        }
    }
}
