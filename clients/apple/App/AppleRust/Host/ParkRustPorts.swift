import SwiftUI
import ParkCore

enum ParkRustAccess: Hashable { case normal, offlineOnly }

struct ParkRustRoute: Hashable {
    let request: ParkOpenRequest
    let access: ParkRustAccess
}

struct ParkRustChapter: Hashable {
    let id: String
    let title: String
}

struct ParkRustTarget {
    let route: ParkRustRoute
    let title: String
    let chapters: [ParkRustChapter]
    let siteWork: SiteWork?
    let libraryWork: LibraryWork?
}

enum ParkRustPosition: Equatable {
    case video(seconds: Double, duration: Double?, lineID: String?, wasPlaying: Bool?)
    case novel(sourceUTF16Offset: Int, sourceUTF16Length: Int)
    case gallery(pageInChapter: Int, pageCount: Int)
}

struct ParkRustVisit: Equatable {
    let content: ParkContentRef
    let title: String
    let chapterID: String
    let chapterTitle: String
    let position: ParkRustPosition
    let updatedMS: Int64
}

@MainActor
struct ParkRustProgress {
    let lookup: @MainActor (ParkContentRef, String?) async throws -> ParkRustVisit?
    let record: @MainActor (ParkRustVisit) async throws -> Void
}

@MainActor
struct ParkRustContext {
    let session: ProgressSession
    let sources: SourceLibrary?
    let locale: String
    let tr: @MainActor (String) -> String
    let incognito: @MainActor () -> Bool
    let progress: ParkRustProgress?
    let open: @MainActor (ParkRustRoute) -> Void
    let back: @MainActor () -> Void
}

typealias ParkRustShow = @MainActor (ParkRustTarget) -> AnyView

@MainActor
struct ParkRustHistorySlot {
    let progress: ParkRustProgress
    let homeContinue: @MainActor (ParkRustContext) -> AnyView
    let libraryHistory: @MainActor (ParkRustContext) -> AnyView
}
