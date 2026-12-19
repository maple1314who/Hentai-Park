import CoreGraphics
import Foundation
import SwiftUI

/// A book shown in the text bibliography. The library never renders covers.
struct NovelBook: Identifiable, Hashable {
    let id: String
    let title: String
    let author: String
    let category: String
    let source: String
    let summary: String
    let latestChapterOrdinal: Int
    let latestChapterTitle: String
}

struct NovelChapterSummary: Identifiable, Hashable {
    let id: String
    let ordinal: Int
    let title: String
}

struct NovelParagraph: Identifiable, Hashable {
    let id: String
    let text: String
}

struct NovelChapterContent: Hashable {
    let chapterID: String
    let title: String?
    let paragraphs: [NovelParagraph]

    let restoredParagraphID: String?

    init(chapterID: String, title: String? = nil, paragraphs: [NovelParagraph], restoredParagraphID: String? = nil) {
        self.restoredParagraphID = restoredParagraphID
        self.chapterID = chapterID
        self.title = title
        self.paragraphs = paragraphs
    }
}

/// Identity-only reading anchor: chapter identity plus stable paragraph identity.
/// Pixel offsets and scroll percentages are never stored or persisted.
struct NovelAnchor: Hashable {
    let chapterID: String
    let paragraphID: String
}

/// In-memory reading position snapshot. Kept by `NovelSessionStore` only; this
/// module never reads or writes the formal library or reading progress store.
struct NovelReadingPosition: Equatable {
    let chapterID: String
    let chapterOrdinal: Int
    let chapterTitle: String
    let anchor: NovelAnchor
    let paragraphNumber: Int
    let paragraphCount: Int
}

enum NovelLoadState<Value> {
    case loading
    case loaded(Value)
    case failed
}

enum NovelContentError: Error {
    case notFound
    case unavailable
}

/// Adapter seam for the later ParkCore integration. Preview data lives in
/// `NovelDemoProvider`; a production adapter supplies chapters and paragraphs
/// using the same stable IDs.
protocol NovelContentProviding {
    func chapters(for bookID: String) async throws -> [NovelChapterSummary]
    func content(for bookID: String, chapterID: String) async throws -> NovelChapterContent
}

/// Resolves the paragraph that owns a reading line near the top of the viewport.
/// Pure value logic so anchors can be checked without a scroll view.
enum NovelAnchorResolver {
    /// Anchor passed to `ScrollViewProxy.scrollTo` when restoring a paragraph.
    /// It lands the paragraph top at roughly 18% of the viewport height.
    static let restoreUnitPoint = UnitPoint(x: 0.5, y: 0.18)

    /// The reading line is kept inside a restored paragraph regardless of its
    /// height, and below the floating reading toolbar.
    static func readingLine(viewportHeight: CGFloat) -> CGFloat {
        max(64, viewportHeight * restoreUnitPoint.y + 16)
    }

    static func resolve(frames: [String: CGRect], readingLine: CGFloat, order: [String]) -> String? {
        let items: [(index: Int, id: String, rect: CGRect)] = order.enumerated().compactMap { entry in
            guard let rect = frames[entry.element] else { return nil }
            return (entry.offset, entry.element, rect)
        }
        guard !items.isEmpty else { return nil }

        if let hit = items.first(where: { $0.rect.minY <= readingLine && readingLine < $0.rect.maxY }) {
            return hit.id
        }

        let hasStarted = items.contains(where: { $0.rect.minY <= readingLine })
        if !hasStarted {
            // Reading line is still inside the chapter heading above paragraph one.
            return items.min(by: { lhs, rhs in
                if lhs.rect.minY == rhs.rect.minY { return lhs.index < rhs.index }
                return lhs.rect.minY < rhs.rect.minY
            })?.id
        }

        return items.min(by: { lhs, rhs in
            let left = distance(lhs.rect, readingLine)
            let right = distance(rhs.rect, readingLine)
            if left == right { return lhs.index < rhs.index }
            return left < right
        })?.id
    }

    private static func distance(_ rect: CGRect, _ line: CGFloat) -> CGFloat {
        if line < rect.minY { return rect.minY - line }
        if line >= rect.maxY { return line - rect.maxY }
        return 0
    }
}
