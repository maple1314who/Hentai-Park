import Combine
import CoreGraphics
import Foundation
import ImageIO

public struct GalleryDemoBook: Equatable, Sendable {
    public let workID: String
    public let title: String
    public let chapters: [GalleryChapter]
    public let simulatedMissingPageID: String

    public init(workID: String, title: String, chapters: [GalleryChapter], simulatedMissingPageID: String) {
        self.workID = workID
        self.title = title
        self.chapters = chapters
        self.simulatedMissingPageID = simulatedMissingPageID
    }
}

/// Self-contained local demo data. No Rust, network or production library is involved.
public enum GalleryDemoData {
    public static let workID = "demo-tide-line"
    public static let title = "潮汐线"
    public static let simulatedMissingPageID = "p06"

    public static let imageFileNames: [String] = [
        "01-sunrise.png",
        "02-forest.png",
        "03-harbor.png",
        "04-lantern.png",
        "05-desert.png",
        "06-moon.png",
        "07-city.png",
        "08-blossom.png"
    ]

    public static let book = GalleryDemoBook(
        workID: workID,
        title: title,
        chapters: [
            GalleryChapter(
                id: "ch-1",
                title: "第一章 · 潮汐线",
                pages: [
                    GalleryPage(id: "p01", title: "日出", media: .image(GalleryImageAsset(source: "01-sunrise.png", pixelWidth: 1600, pixelHeight: 1000))),
                    GalleryPage(id: "p02", title: "林间", media: .image(GalleryImageAsset(source: "02-forest.png", pixelWidth: 1000, pixelHeight: 1500))),
                    GalleryPage(id: "p03", title: "港湾", media: .image(GalleryImageAsset(source: "03-harbor.png", pixelWidth: 1600, pixelHeight: 1000))),
                    GalleryPage(id: "p04", title: "灯笼", media: .image(GalleryImageAsset(source: "04-lantern.png", pixelWidth: 1000, pixelHeight: 1500)))
                ]
            ),
            GalleryChapter(
                id: "ch-2",
                title: "第二章 · 灯塔之后",
                pages: [
                    GalleryPage(id: "p05", title: "沙丘", media: .image(GalleryImageAsset(source: "05-desert.png", pixelWidth: 1600, pixelHeight: 1000))),
                    GalleryPage(id: "p06", title: "月夜", media: .image(GalleryImageAsset(source: "06-moon.png", pixelWidth: 1000, pixelHeight: 1500))),
                    GalleryPage(id: "p07", title: "城市", media: .image(GalleryImageAsset(source: "07-city.png", pixelWidth: 1600, pixelHeight: 1000))),
                    GalleryPage(id: "p08", title: "花枝", media: .image(GalleryImageAsset(source: "08-blossom.png", pixelWidth: 1000, pixelHeight: 1500))),
                    GalleryPage(id: "p09", title: "幕后花絮", media: .video(GalleryVideoAttachment(id: "video-01", title: "幕后花絮", durationText: "00:42")))
                ]
            )
        ],
        simulatedMissingPageID: simulatedMissingPageID
    )
}

public enum GalleryDemoImageError: Error, Equatable, Sendable {
    case unsupportedPage(String)
    case assetNotFound(String)
    case decodeFailed(String)
    case simulatedMissingImage(String)
}

/// Decodes bundled local demo images and simulates one missing page.
///
/// For the configured page, the first request of each purpose (`thumbnail` / `full`) fails;
/// the retry succeeds. This makes the local retry path reproducible without network or Rust.
public final class GalleryDemoImageStore: ObservableObject, @unchecked Sendable {
    private let bundle: Bundle
    private let simulatedMissingPageID: String
    private let lock = NSLock()
    private var failedOnceKeys: Set<String> = []
    private var cache: [String: CGImage] = [:]

    private struct DecodedImageBox: @unchecked Sendable {
        let image: CGImage
    }

    public init(bundle: Bundle = .main,
                simulatedMissingPageID: String = GalleryDemoData.simulatedMissingPageID) {
        self.bundle = bundle
        self.simulatedMissingPageID = simulatedMissingPageID
    }

    public var loader: GalleryImageLoader {
        { [weak self] request in
            guard let self else { throw GalleryDemoImageError.unsupportedPage(request.page.id) }
            return try await self.load(request)
        }
    }

    public func load(_ request: GalleryImageRequest) async throws -> CGImage {
        guard case .image(let asset) = request.page.media else {
            throw GalleryDemoImageError.unsupportedPage(request.page.id)
        }

        let failureKey = "\(request.page.id)|\(request.purpose.rawValue)"
        if request.page.id == simulatedMissingPageID, consumeFirstFailure(for: failureKey) {
            throw GalleryDemoImageError.simulatedMissingImage(request.page.id)
        }

        let cacheKey = "\(request.page.id)|\(request.purpose.rawValue)|\(request.maxPixelSize)"
        if let cached = cachedImage(for: cacheKey) {
            return cached
        }

        guard let url = assetURL(for: asset.source) else {
            throw GalleryDemoImageError.assetNotFound(asset.source)
        }

        let maxPixelSize = request.maxPixelSize
        let box = try await Task.detached(priority: .userInitiated) {
            try GalleryDemoImageStore.decodeImage(at: url, maxPixelSize: maxPixelSize)
        }.value
        try Task.checkCancellation()
        store(box.image, for: cacheKey)
        return box.image
    }

    private func consumeFirstFailure(for key: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if failedOnceKeys.contains(key) { return false }
        failedOnceKeys.insert(key)
        return true
    }

    private func cachedImage(for key: String) -> CGImage? {
        lock.lock()
        defer { lock.unlock() }
        return cache[key]
    }

    private func store(_ image: CGImage, for key: String) {
        lock.lock()
        cache[key] = image
        lock.unlock()
    }

    private func assetURL(for source: String) -> URL? {
        let filename = (source as NSString).lastPathComponent
        let base = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        let directories: [String?] = ["DemoAssets", "GalleryDemoAssets", nil]
        for directory in directories {
            if let url = bundle.url(forResource: base, withExtension: ext, subdirectory: directory) {
                return url
            }
            if let url = bundle.url(forResource: filename, withExtension: nil, subdirectory: directory) {
                return url
            }
        }
        return nil
    }

    private static func decodeImage(at url: URL, maxPixelSize: Int) throws -> DecodedImageBox {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            throw GalleryDemoImageError.decodeFailed(url.lastPathComponent)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(64, maxPixelSize)
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw GalleryDemoImageError.decodeFailed(url.lastPathComponent)
        }
        return DecodedImageBox(image: image)
    }
}
