import Foundation
import ImageIO
import ParkCore

enum GalleryChapterAssets {
    private struct Page {
        let chapter: ChapterImages
        let number: Int32
        let thumbnail: SiteThumbnail?
    }

    @MainActor
    static func load(_ context: ParkRustContext, _ target: ParkRustTarget) async throws
        -> (chapters: [GalleryChapter], loader: GalleryImageLoader) {
        let ref = target.route.request.content
        let session = context.session
        let sources = target.route.access == .normal ? context.sources : nil
        let previews = target.siteWork?.id == ref.workID && target.chapters.count == 1
            ? target.siteWork?.thumbnails ?? [] : []
        var previewAt = [Int: SiteThumbnail]()
        for (offset, preview) in previews.enumerated() {
            let index = preview.index ?? offset
            if index >= 0, previewAt[index] == nil { previewAt[index] = preview }
        }
        var chapters = [GalleryChapter]()
        var pages = [String: Page]()
        var seen = Set<String>()
        for (chapterIndex, chapter) in target.chapters.enumerated() {
            try Task.checkCancellation()
            guard seen.insert(chapter.id).inserted else { throw SiteReadError.malformed }
            let key = ChapterKey(source:ref.source, workId:ref.workID, chapterId:chapter.id)
            let images: ChapterImages
            if target.route.access == .offlineOnly {
                let cache = try FileManager.default.url(for:.cachesDirectory, in:.userDomainMask,
                                                        appropriateFor:nil, create:true)
                images = try await session.chapterImages(key, cache:cache)
            } else if let sources {
                images = try await session.comicPages(sources, key:key)
            } else {
                throw CocoaError(.fileReadNoSuchFile)
            }
            let count = Int(images.count())
            let entries = (0..<count).map { offset -> GalleryPage in
                let number = offset + 1
                let id = "\(chapterIndex):\(number)"
                pages[id] = Page(chapter:images, number:Int32(number), thumbnail:previewAt[offset])
                return GalleryPage(id:String(number), media:.image(.init(source:id)))
            }
            chapters.append(GalleryChapter(id:chapter.id, title:chapter.title, pages:entries))
        }
        let records = pages
        return (chapters, { request in
            guard request.workID == ref.workID, case let .image(asset) = request.page.media,
                  let item = records[asset.source] else { throw SiteReadError.malformed }
            try Task.checkCancellation()
            if request.purpose == .thumbnail, let sources, let thumb = item.thumbnail,
               !thumb.url.isEmpty {
                let file = try await session.siteImage(sources, site:ref.source, address:thumb.url)
                return try await decode(file, limit:request.maxPixelSize, sprite:thumb)
            }
            let file = try await session.pageImage(item.chapter, index:item.number - 1)
            return try await decode(file, limit:request.maxPixelSize, sprite:nil)
        })
    }

    private static func decode(_ file: PageImage, limit: Int, sprite: SiteThumbnail?) async throws -> CGImage {
        try await Task.detached(priority:.userInitiated) {
            try withExtendedLifetime(file) {
                let url = URL(fileURLWithPath:try file.path())
                guard let source = CGImageSourceCreateWithURL(url as CFURL,nil) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                if let sprite, let w = sprite.width, let h = sprite.height,
                   w > 0, h > 0, sprite.offsetX != nil || sprite.offsetY != nil {
                    let box = CGRect(x:sprite.offsetX ?? 0,y:sprite.offsetY ?? 0,width:w,height:h)
                    guard let image = CGImageSourceCreateImageAtIndex(source,0,nil),
                          let tile = image.cropping(to:box) else { throw CocoaError(.fileReadCorruptFile) }
                    return tile
                }
                let options = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                               kCGImageSourceCreateThumbnailWithTransform:true,
                               kCGImageSourceThumbnailMaxPixelSize:max(1,limit)] as CFDictionary
                guard let image = CGImageSourceCreateThumbnailAtIndex(source,0,options) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                return image
            }
        }.value
    }
}
