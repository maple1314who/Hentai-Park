import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Public data model

/// One image inside a gallery chapter. `source` is interpreted by `GalleryImageLoader`.
public struct GalleryImageAsset: Equatable, Hashable, Sendable {
    public let source: String
    public let pixelWidth: Int?
    public let pixelHeight: Int?

    public init(source: String, pixelWidth: Int? = nil, pixelHeight: Int? = nil) {
        self.source = source
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
    }
}

/// A mixed-attachment video. Gallery never plays it; it hands the attachment to the player module.
public struct GalleryVideoAttachment: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let durationText: String?

    public init(id: String, title: String, durationText: String? = nil) {
        self.id = id
        self.title = title
        self.durationText = durationText
    }
}

public enum GalleryPageMedia: Equatable, Hashable, Sendable {
    case image(GalleryImageAsset)
    case video(GalleryVideoAttachment)
}

/// A page inside a chapter. Page order is always the array order; Gallery never sorts pages.
public struct GalleryPage: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String?
    public let media: GalleryPageMedia

    public init(id: String, title: String? = nil, media: GalleryPageMedia) {
        self.id = id
        self.title = title
        self.media = media
    }
}

/// A chapter with its ordered pages. Empty chapters are tolerated and skipped while paging.
public struct GalleryChapter: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let pages: [GalleryPage]

    public init(id: String, title: String, pages: [GalleryPage]) {
        self.id = id
        self.title = title
        self.pages = pages
    }
}

/// Stable composite identity for a page across chapters.
public struct GalleryPageRef: Equatable, Hashable, Sendable {
    public let chapterID: String
    public let pageID: String

    public init(chapterID: String, pageID: String) {
        self.chapterID = chapterID
        self.pageID = pageID
    }

    public var stableID: String { "\(chapterID)::\(pageID)" }
    public var thumbnailID: String { "gallery-thumb-\(stableID)" }
    public var accessibilityKey: String { "\(chapterID).\(pageID)" }
}

/// Current page plus the matching album thumbnail anchor.
///
/// Reader sends this out through `onLocationChange` and `onReturn`; Album accepts it as
/// `returnTarget` and scrolls to `thumbnailID` while marking the tile as selected.
public struct GalleryPagePosition: Equatable, Sendable {
    public let workID: String
    public let chapterID: String
    public let chapterTitle: String
    public let chapterIndex: Int
    public let pageID: String
    public let pageTitle: String?
    public let pageIndex: Int
    public let pageNumber: Int
    public let pageCount: Int
    public let albumIndex: Int
    public let albumCount: Int
    public let thumbnailID: String

    public init(workID: String, chapterID: String, chapterTitle: String, chapterIndex: Int,
                pageID: String, pageTitle: String?, pageIndex: Int, pageNumber: Int, pageCount: Int,
                albumIndex: Int, albumCount: Int, thumbnailID: String) {
        self.workID = workID
        self.chapterID = chapterID
        self.chapterTitle = chapterTitle
        self.chapterIndex = chapterIndex
        self.pageID = pageID
        self.pageTitle = pageTitle
        self.pageIndex = pageIndex
        self.pageNumber = pageNumber
        self.pageCount = pageCount
        self.albumIndex = albumIndex
        self.albumCount = albumCount
        self.thumbnailID = thumbnailID
    }

    public var ref: GalleryPageRef {
        GalleryPageRef(chapterID: chapterID, pageID: pageID)
    }
}

// MARK: - Image loading contract

public struct GalleryImageRequest: Sendable {
    public enum Purpose: String, Sendable {
        case thumbnail
        case full
    }

    public let workID: String
    public let page: GalleryPage
    public let purpose: Purpose
    public let maxPixelSize: Int

    public init(workID: String, page: GalleryPage, purpose: Purpose, maxPixelSize: Int) {
        self.workID = workID
        self.page = page
        self.purpose = purpose
        self.maxPixelSize = maxPixelSize
    }
}

/// Loads and decodes one page image. The host owns caching, authorization and cancellation.
public typealias GalleryImageLoader = (GalleryImageRequest) async throws -> CGImage

// MARK: - Ordered catalog

struct GalleryCatalogEntry {
    let chapterIndex: Int
    let pageIndex: Int
    let page: GalleryPage
    let ref: GalleryPageRef
    let albumIndex: Int
}

struct GalleryCatalog {
    let workID: String
    let chapters: [GalleryChapter]
    let entries: [GalleryCatalogEntry]

    init(workID: String, chapters: [GalleryChapter]) {
        self.workID = workID
        self.chapters = chapters
        var entries: [GalleryCatalogEntry] = []
        var albumIndex = 0
        for (chapterIndex, chapter) in chapters.enumerated() {
            for (pageIndex, page) in chapter.pages.enumerated() {
                let ref = GalleryPageRef(chapterID: chapter.id, pageID: page.id)
                entries.append(GalleryCatalogEntry(chapterIndex: chapterIndex, pageIndex: pageIndex,
                                                   page: page, ref: ref, albumIndex: albumIndex))
                albumIndex += 1
            }
        }
        self.entries = entries
    }

    var isEmpty: Bool { entries.isEmpty }

    func entry(chapterIndex: Int, pageIndex: Int) -> GalleryCatalogEntry? {
        guard chapters.indices.contains(chapterIndex),
              chapters[chapterIndex].pages.indices.contains(pageIndex) else { return nil }
        let offset = chapters.prefix(chapterIndex).reduce(0) { $0 + $1.pages.count } + pageIndex
        guard entries.indices.contains(offset) else { return nil }
        return entries[offset]
    }

    func firstEntry() -> GalleryCatalogEntry? { entries.first }

    func resolve(_ ref: GalleryPageRef?) -> (chapterIndex: Int, pageIndex: Int)? {
        if let ref, let found = entries.first(where: { $0.ref == ref }) {
            return (found.chapterIndex, found.pageIndex)
        }
        return firstEntry().map { ($0.chapterIndex, $0.pageIndex) }
    }

    func firstPage(inChapter chapterIndex: Int) -> (chapterIndex: Int, pageIndex: Int)? {
        guard chapters.indices.contains(chapterIndex), !chapters[chapterIndex].pages.isEmpty else { return nil }
        return (chapterIndex, 0)
    }

    func position(chapterIndex: Int, pageIndex: Int) -> GalleryPagePosition? {
        guard let entry = entry(chapterIndex: chapterIndex, pageIndex: pageIndex) else { return nil }
        let chapter = chapters[chapterIndex]
        return GalleryPagePosition(
            workID: workID,
            chapterID: chapter.id,
            chapterTitle: chapter.title,
            chapterIndex: chapterIndex,
            pageID: entry.page.id,
            pageTitle: entry.page.title,
            pageIndex: pageIndex,
            pageNumber: pageIndex + 1,
            pageCount: chapter.pages.count,
            albumIndex: entry.albumIndex,
            albumCount: entries.count,
            thumbnailID: entry.ref.thumbnailID
        )
    }

    /// Next page in original chapter/page order. At a chapter end it enters the next non-empty chapter.
    func next(afterChapter chapterIndex: Int, page pageIndex: Int) -> (chapterIndex: Int, pageIndex: Int)? {
        guard chapters.indices.contains(chapterIndex) else { return nil }
        if pageIndex + 1 < chapters[chapterIndex].pages.count {
            return (chapterIndex, pageIndex + 1)
        }
        guard chapterIndex + 1 < chapters.count else { return nil }
        for candidate in (chapterIndex + 1)..<chapters.count where !chapters[candidate].pages.isEmpty {
            return (candidate, 0)
        }
        return nil
    }

    /// Previous page in original chapter/page order. At a chapter start it enters the previous non-empty chapter's last page.
    func previous(beforeChapter chapterIndex: Int, page pageIndex: Int) -> (chapterIndex: Int, pageIndex: Int)? {
        guard chapters.indices.contains(chapterIndex) else { return nil }
        if pageIndex > 0, pageIndex - 1 < chapters[chapterIndex].pages.count {
            return (chapterIndex, pageIndex - 1)
        }
        guard chapterIndex > 0 else { return nil }
        for candidate in stride(from: chapterIndex - 1, through: 0, by: -1)
        where !chapters[candidate].pages.isEmpty {
            return (candidate, chapters[candidate].pages.count - 1)
        }
        return nil
    }
}

// MARK: - Visual tokens & copy helpers

enum GalleryPalette {
    static let albumBackground = Color(red: 0.965, green: 0.953, blue: 0.929)
    static let albumSurface = Color(red: 0.914, green: 0.902, blue: 0.878)
    static let albumInk = Color(red: 0.122, green: 0.118, blue: 0.110)
    static let albumSecondary = Color(red: 0.384, green: 0.369, blue: 0.341)
    static let accent = Color(red: 0.133, green: 0.333, blue: 0.267)
    static let accentWash = Color(red: 0.133, green: 0.333, blue: 0.267).opacity(0.10)
    static let hairline = Color.black.opacity(0.08)

    static let readerBackground = Color(red: 0.047, green: 0.047, blue: 0.055)
    static let readerSurface = Color(red: 0.118, green: 0.122, blue: 0.137)
    static let readerInk = Color(red: 0.945, green: 0.941, blue: 0.925)
    static let readerSecondary = Color(red: 0.65, green: 0.65, blue: 0.68)
    static let readerControlBackground = Color.black.opacity(0.56)
}

enum GalleryCopy {
    static func format(_ template: String, _ values: [String]) -> String {
        var result = template
        for (index, value) in values.enumerated() {
            result = result.replacingOccurrences(of: "{value\(index)}", with: value)
        }
        return result
    }

    static func format(_ template: String, count: Int) -> String {
        template.replacingOccurrences(of: "{count}", with: String(count))
    }
}
