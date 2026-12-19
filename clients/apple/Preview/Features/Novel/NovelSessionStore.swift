import Combine
import Foundation

/// Session-scoped, in-memory only. This is deliberately not backed by
/// UserDefaults, files or the formal library database: wiring the real reading
/// progress contract belongs to the later ParkCore adapter task.
@MainActor
final class NovelSessionStore: ObservableObject {
    @Published var appearance: NovelAppearance
    @Published private(set) var positions: [String: NovelReadingPosition]

    init(appearance: NovelAppearance = NovelAppearance()) {
        self.appearance = appearance
        self.positions = [:]
    }

    func position(for bookID: String) -> NovelReadingPosition? {
        positions[bookID]
    }

    private var bookmarks: [String: [String: NovelAnchor]] = [:]

    func anchor(bookID: String, chapterID: String) -> NovelAnchor? {
        bookmarks[bookID]?[chapterID]
    }

    var onRecord: ((String, NovelReadingPosition) -> Void)?

    func record(_ position: NovelReadingPosition, bookID: String) {
        bookmarks[bookID, default: [:]][position.chapterID] = position.anchor
        positions[bookID] = position
        onRecord?(bookID, position)
    }

    /// Updates only the paragraph anchor of an already recorded chapter so a
    /// late scroll callback can never invent a new chapter position.
    func recordAnchor(_ anchor: NovelAnchor, bookID: String, paragraphNumber: Int, paragraphCount: Int) {
        guard let existing = positions[bookID], existing.chapterID == anchor.chapterID else { return }
        record(NovelReadingPosition(
            chapterID: existing.chapterID,
            chapterOrdinal: existing.chapterOrdinal,
            chapterTitle: existing.chapterTitle,
            anchor: anchor,
            paragraphNumber: paragraphNumber,
            paragraphCount: paragraphCount
        ), bookID: bookID)
    }
}
