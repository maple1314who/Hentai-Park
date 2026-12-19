import Foundation
import ParkCore

@MainActor
protocol ParkRustDetailBackend {
    func sites() async throws -> [InstalledSite]
    func siteDetail(site: String, id: String) async throws -> SiteWork
    func openSiteWork(site: InstalledSite, item: SiteWork, incognito: Bool) async throws -> LibraryWork
    func libraryWorks() async throws -> [LibraryWork]
    func lastReadChapter(source: String, work: String) async throws -> String?
}

@MainActor
final class ParkRustSessionDetailBackend: ParkRustDetailBackend {
    private let context: ParkRustContext

    init(context: ParkRustContext) {
        self.context = context
    }

    private func library() throws -> SourceLibrary {
        guard let sources = context.sources else {
            throw ParkRustDetailError.siteUnavailable
        }
        return sources
    }

    func sites() async throws -> [InstalledSite] {
        try await context.session.sites(library())
    }

    func siteDetail(site: String, id: String) async throws -> SiteWork {
        try await context.session.siteDetail(library(), site: site, id: id, preview: nil, confirmation: nil)
    }

    func openSiteWork(site: InstalledSite, item: SiteWork, incognito: Bool) async throws -> LibraryWork {
        try await context.session.openSiteWork(
            library(), site: site, item: item, incognito: incognito)
    }

    func libraryWorks() async throws -> [LibraryWork] {
        try await context.session.libraryWorks()
    }

    func lastReadChapter(source: String, work: String) async throws -> String? {
        try await context.session.lastReadChapter(source: source, work: work)
    }
}

@MainActor
struct ParkRustCoreDetailLoader: ParkRustDetailLoading {
    let backend: ParkRustDetailBackend

    init(context: ParkRustContext) {
        backend = ParkRustSessionDetailBackend(context: context)
    }

    init(backend: ParkRustDetailBackend) {
        self.backend = backend
    }

    func load(_ route: ParkRustRoute, _ context: ParkRustContext) async throws -> ParkRustDetailSnapshot {
        do {
            switch route.access {
            case .normal:
                return try await loadNormal(route, context)
            case .offlineOnly:
                return try await loadOffline(route, context)
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as ParkRustDetailError {
            throw error
        } catch {
            throw ParkRustDetailError.classify(error)
        }
    }

    private func loadNormal(
        _ route: ParkRustRoute, _ context: ParkRustContext
    ) async throws -> ParkRustDetailSnapshot {
        let ref = route.request.content
        guard !ref.source.isEmpty, !ref.workID.isEmpty else { throw ParkRustDetailError.workNotFound }
        let sites = try await backend.sites()
        guard let site = sites.first(where: { $0.key == ref.source }) else {
            throw ParkRustDetailError.siteUnavailable
        }
        let detail = try await backend.siteDetail(site: site.key, id: ref.workID)
        guard detail.id == ref.workID else {
            throw ParkRustDetailError.workNotFound
        }
        let incognito = context.incognito()
        let work = try await backend.openSiteWork(site: site, item: detail, incognito: incognito)
        guard work.source == site.key,
              work.workId == ref.workID else {
            throw ParkRustDetailError.malformed
        }
        let media = resolvedMedia(detail: detail, site: site, work: work)
        guard kindMatches(
            ref.kind, media: media, siteCategory: site.category, contentDomain: work.contentDomain,
            fallbackMedia: work.media) else {
            throw ParkRustDetailError.kindMismatch
        }
        let title = detail.title.isEmpty ? work.title : detail.title
        guard !title.isEmpty else { throw ParkRustDetailError.malformed }
        let chapters = work.chapters.map { ParkRustChapter(id: $0.id, title: $0.title) }
        guard chapters.allSatisfy({ !$0.id.isEmpty }) else { throw ParkRustDetailError.malformed }
        let resume = await resumeChapterID(
            content: ref, chapters: chapters, historyChapter: work.historyChapter, context: context,
            allowLastRead: true)
        return ParkRustDetailSnapshot(
            title: title, chapters: chapters, siteWork: detail, libraryWork: work, resumeChapterID: resume)
    }

    private func loadOffline(
        _ route: ParkRustRoute, _ context: ParkRustContext
    ) async throws -> ParkRustDetailSnapshot {
        let ref = route.request.content
        guard !ref.source.isEmpty, !ref.workID.isEmpty else {
            throw ParkRustDetailError.offlineContentUnavailable
        }
        let works = try await backend.libraryWorks()
        guard let work = works.first(where: {
            $0.source == ref.source && $0.workId == ref.workID
        }), work.downloaded, !work.invalidDownload else {
            throw ParkRustDetailError.offlineContentUnavailable
        }
        let media = resolvedOfflineMedia(work)
        guard kindMatches(
            ref.kind, media: media, siteCategory: nil, contentDomain: work.contentDomain,
            fallbackMedia: work.media) else {
            throw ParkRustDetailError.kindMismatch
        }
        let chapters = work.chapters.map { ParkRustChapter(id: $0.id, title: $0.title) }
        guard !chapters.isEmpty, chapters.allSatisfy({ !$0.id.isEmpty }), !work.title.isEmpty else {
            throw ParkRustDetailError.offlineContentUnavailable
        }
        let resume = await resumeChapterID(
            content: ref, chapters: chapters, historyChapter: work.historyChapter, context: context,
            allowLastRead: false)
        return ParkRustDetailSnapshot(
            title: work.title, chapters: chapters, siteWork: nil, libraryWork: work, resumeChapterID: resume)
    }

    private func resumeChapterID(
        content: ParkContentRef, chapters: [ParkRustChapter], historyChapter: String?,
        context: ParkRustContext, allowLastRead: Bool
    ) async -> String? {
        guard !chapters.isEmpty else { return nil }
        func valid(_ id: String?) -> String? {
            guard let id, !id.isEmpty, chapters.contains(where: { $0.id == id }) else { return nil }
            return id
        }
        if let progress = context.progress,
           let visit = try? await progress.lookup(content, nil),
           visit.content == content,
           let id = valid(visit.chapterID) {
            return id
        }
        if let id = valid(historyChapter) { return id }
        if allowLastRead,
           let saved = try? await backend.lastReadChapter(source: content.source, work: content.workID),
           let id = valid(saved) {
            return id
        }
        return nil
    }

    private func resolvedMedia(detail: SiteWork, site: InstalledSite, work: LibraryWork) -> String {
        if let explicit = clean(detail.mediaKind) { return explicit }
        if let fromWork = clean(work.media) { return fromWork }
        return clean(site.mediaType) ?? ""
    }

    private func resolvedOfflineMedia(_ work: LibraryWork) -> String {
        if let explicit = clean(work.itemKind) { return explicit }
        return clean(work.media) ?? ""
    }

    private func clean(_ value: String?) -> String? {
        guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !text.isEmpty, text != "unknown", text != "mixed" else {
            return nil
        }
        return text
    }

    private func kindMatches(
        _ requested: ParkContentKind, media: String, siteCategory: String?,
        contentDomain: String?, fallbackMedia: String
    ) -> Bool {
        var candidates = [String]()
        if let primary = clean(media) { candidates.append(primary) }
        if let fallback = clean(fallbackMedia), !candidates.contains(fallback) { candidates.append(fallback) }
        guard !candidates.isEmpty else { return true }
        let category = siteCategory?.lowercased() ?? ""
        let domain = contentDomain?.lowercased() ?? ""
        for candidate in candidates {
            switch requested {
            case .video:
                if candidate == "video" { return true }
            case .live:
                if candidate == "live" { return true }
                if candidate == "video" && (domain == "live" || category == "live") { return true }
            case .novel:
                if candidate == "novel" { return true }
            case .comic, .image:
                if candidate == "comic" { return true }
            case .audio:
                if candidate == "voice" { return true }
            case .article, .post:
                if candidate == "article" { return true }
            case .game:
                if candidate == "game" { return true }
            case .tavern:
                if candidate == "tavern" { return true }
            }
        }
        return false
    }
}
