import Foundation
import SwiftUI
import ParkCore

struct ParkRustWindowKey: Hashable {
    let content: ParkContentRef
    let chapterID: String
}

/// 只属于当前窗口的视频播放意图；核心持久层没有线路和暂停字段。
struct ParkRustVideoOverlay: Equatable {
    let lineID: String?
    let wasPlaying: Bool?
    let updatedMS: Int64
}

struct ParkRustHistoryRow: Identifiable, Equatable {
    let content: ParkContentRef
    let title: String
    let sourceName: String
    let visit: ParkRustVisit
    let request: ParkOpenRequest

    var id: String { content.id }

    var isVideo: Bool {
        if case .video = visit.position { return true }
        return false
    }

    var actionKey: String { isVideo ? "继续观看" : "继续阅读" }

    var actionSymbol: String { isVideo ? "play.fill" : "arrow.right" }

    @MainActor
    func progressText(tr: @MainActor (String) -> String) -> String {
        switch visit.position {
        case .video(let seconds, _, _, let wasPlaying):
            var parts: [String] = []
            if !visit.chapterTitle.isEmpty {
                if let episode = Int(visit.chapterID),
                   String(episode) == visit.chapterID {
                    parts.append(tr("第 {episode} 集").replacingOccurrences(of: "{episode}", with: visit.chapterID))
                } else {
                    parts.append(visit.chapterTitle)
                }
            }
            parts.append(Self.clock(seconds))
            if wasPlaying == false { parts.append(tr("已暂停")) }
            return parts.joined(separator: " · ")
        case .novel:
            return visit.chapterTitle.isEmpty ? visit.chapterID : visit.chapterTitle
        case .gallery(let pageInChapter, let pageCount):
            let label = visit.chapterTitle.isEmpty ? visit.chapterID : visit.chapterTitle
            let pages = tr("{value0}/{value1} 页")
                .replacingOccurrences(of: "{value0}", with: String(pageInChapter))
                .replacingOccurrences(of: "{value1}", with: String(pageCount))
            return label.isEmpty ? pages : label + " · " + pages
        }
    }

    func timeText(locale: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: locale.isEmpty ? Locale.current.identifier : locale)
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: Date(timeIntervalSince1970: Double(visit.updatedMS) / 1000))
    }

    static func clock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remainder = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, remainder)
            : String(format: "%d:%02d", minutes, remainder)
    }
}

@MainActor
final class ParkRustHistoryModel: ObservableObject {
    let session: ProgressSession
    let incognito: @MainActor () -> Bool

    @Published private(set) var rows: [ParkRustHistoryRow] = []
    @Published private(set) var loading: Bool = false
    @Published private(set) var loadFailed: Bool = false
    @Published private(set) var lastWriteFailed: Bool = false

    private var overlay: [ParkRustWindowKey: ParkRustVideoOverlay] = [:]
    private var refreshGeneration: Int = 0

    init(session: ProgressSession, incognito: @escaping @MainActor () -> Bool) {
        self.session = session
        self.incognito = incognito
    }

    var latestRow: ParkRustHistoryRow? { rows.first }

    func route(for row: ParkRustHistoryRow) -> ParkRustRoute {
        ParkRustRoute(request: row.request, access: .normal)
    }

    func open(_ row: ParkRustHistoryRow, using context: ParkRustContext) {
        context.open(route(for: row))
    }

    func clearWriteFailure() {
        lastWriteFailed = false
    }

    // MARK: - 查询

    func lookup(_ content: ParkContentRef, chapterID: String?) async throws -> ParkRustVisit? {
        let works = try await session.libraryWorks()
        let positions = try await session.historyPositionsByWork()
        return try await lookup(content, chapterID: chapterID, works: works, positions: positions)
    }

    private func lookup(
        _ content: ParkContentRef,
        chapterID: String?,
        works: [LibraryWork],
        positions: [LibraryWorkID: HistoryPosition]
    ) async throws -> ParkRustVisit? {
        guard ParkRustHistoryMapping.supports(content.kind) else { return nil }
        guard let work = works.first(where: { $0.source == content.source && $0.workId == content.workID }) else {
            return nil
        }
        return try await resolve(content, work: work, positions: positions, chapterID: chapterID)
    }

    private func resolve(
        _ content: ParkContentRef,
        work: LibraryWork,
        positions: [LibraryWorkID: HistoryPosition],
        chapterID: String?
    ) async throws -> ParkRustVisit? {
        guard ParkRustHistoryMapping.supports(content.kind) else { return nil }
        let position = positions[work.libraryID]
        let requested = chapterID?.trimmingCharacters(in: .whitespacesAndNewlines)
        let chapter: String?
        if let requested, !requested.isEmpty {
            chapter = requested
        } else {
            chapter = try await recentChapter(for: work, content: content)
        }
        guard let chapter, !chapter.isEmpty else { return nil }
        let key = ChapterKey(source: content.source, workId: content.workID, chapterId: chapter)
        guard let progress = try await session.read(key) else { return nil }
        guard let (resume, updatedMS) = resumePosition(for: content, progress: progress, chapterID: chapter) else { return nil }
        return ParkRustVisit(
            content: content,
            title: work.title.isEmpty ? content.workID : work.title,
            chapterID: chapter,
            chapterTitle: chapterTitle(for: work, chapter: chapter, position: position),
            position: resume,
            updatedMS: updatedMS
        )
    }

    private func recentChapter(for work: LibraryWork, content: ParkContentRef) async throws -> String? {
        if let chapter = work.historyChapter, !chapter.isEmpty { return chapter }
        // 旧数据的 history 行可能缺少 chapter_id；只在真实章节进度里挑最新一条。
        var best: (chapter: String, stamp: Int64)?
        for chapter in work.chapters where !chapter.id.isEmpty && chapter.id != "_" {
            let key = ChapterKey(source: content.source, workId: content.workID, chapterId: chapter.id)
            guard let progress = try await session.read(key) else { continue }
            let stamp = max(progress.pageUpdatedMs ?? -1, progress.positionUpdatedMs ?? -1)
            guard stamp > 0 else { continue }
            if best == nil || stamp > (best?.stamp ?? -1) {
                best = (chapter.id, stamp)
            }
        }
        return best?.chapter
    }

    private func resumePosition(
        for content: ParkContentRef,
        progress: ChapterProgress,
        chapterID: String
    ) -> (ParkRustPosition, Int64)? {
        switch content.kind {
        case .video:
            guard let updatedMS = progress.positionUpdatedMs,
                  let resume = ParkRustHistoryMapping.videoResume(seconds: progress.positionSeconds, durationSeconds: progress.durationSeconds) else {
                return nil
            }
            let key = ParkRustWindowKey(content: content, chapterID: chapterID)
            let activeOverlay = overlay[key]?.updatedMS == updatedMS ? overlay[key] : nil
            return (
                .video(
                    seconds: resume.seconds,
                    duration: resume.duration,
                    lineID: activeOverlay?.lineID,
                    wasPlaying: activeOverlay?.wasPlaying
                ),
                updatedMS
            )
        case .novel:
            guard let updatedMS = progress.pageUpdatedMs,
                  let value = ParkRustHistoryMapping.novelPosition(pageIndex: progress.pageIndex, pageCount: progress.pageCount) else {
                return nil
            }
            return (.novel(sourceUTF16Offset: value.offset, sourceUTF16Length: value.length), updatedMS)
        case .image, .comic:
            guard let updatedMS = progress.pageUpdatedMs,
                  let value = ParkRustHistoryMapping.galleryPosition(pageIndex: progress.pageIndex, pageCount: progress.pageCount) else {
                return nil
            }
            return (.gallery(pageInChapter: value.pageInChapter, pageCount: value.pageCount), updatedMS)
        default:
            return nil
        }
    }

    private func chapterTitle(
        for work: LibraryWork,
        chapter: String,
        position: HistoryPosition?
    ) -> String {
        if let title = work.chapters.first(where: { $0.id == chapter })?.title, !title.isEmpty {
            return title
        }
        if chapter == work.historyChapter,
           let title = position?.chapterTitle,
           !title.isEmpty {
            return title
        }
        return chapter
    }

    // MARK: - 写入

    func record(_ visit: ParkRustVisit) async throws {
        if incognito() { return }
        do {
            try await performRecord(visit)
            lastWriteFailed = false
            await refreshAfterWrite()
        } catch {
            lastWriteFailed = true
            throw error
        }
    }

    private func performRecord(_ visit: ParkRustVisit) async throws {
        let position = try ParkRustHistoryMapping.validatedPosition(for: visit.content, visit: visit)
        let chapter = visit.chapterID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !chapter.isEmpty else { throw ParkRustHistoryError.invalidChapter }
        guard visit.updatedMS > 0 else { throw ParkRustHistoryError.invalidTimestamp }
        let key = ChapterKey(source: visit.content.source, workId: visit.content.workID, chapterId: chapter)
        let title = visit.chapterTitle.isEmpty ? chapter : visit.chapterTitle
        switch position {
        case .video(let seconds, let duration, let lineID, let wasPlaying):
            let value = try ParkRustHistoryMapping.videoPosition(
                seconds: seconds,
                duration: duration,
                key: key,
                chapterTitle: title,
                updatedMS: visit.updatedMS
            )
            let saved = try await session.savePosition(value)
            let stamp = saved.positionUpdatedMs ?? visit.updatedMS
            overlay[ParkRustWindowKey(content: visit.content, chapterID: chapter)] = ParkRustVideoOverlay(
                lineID: lineID,
                wasPlaying: wasPlaying,
                updatedMS: stamp
            )
        case .novel(let offset, let length):
            let turn = try ParkRustHistoryMapping.novelTurn(
                offset: offset,
                length: length,
                key: key,
                chapterTitle: title,
                updatedMS: visit.updatedMS
            )
            _ = try await session.turnPage(turn)
        case .gallery(let pageInChapter, let pageCount):
            let turn = try ParkRustHistoryMapping.galleryTurn(
                pageInChapter: pageInChapter,
                pageCount: pageCount,
                key: key,
                chapterTitle: title,
                updatedMS: visit.updatedMS
            )
            _ = try await session.turnPage(turn)
        }
    }

    private func refreshAfterWrite() async {
        await refresh()
        NotificationCenter.default.post(name: .parkHistoryChanged, object: nil)
    }

    // MARK: - 历史列表

    func refresh() async {
        refreshGeneration &+= 1
        let generation = refreshGeneration
        loading = true
        do {
            let works = try await session.libraryWorks()
            let positions = try await session.historyPositionsByWork()
            var built: [ParkRustHistoryRow] = []
            var seen = Set<String>()
            for work in works {
                guard work.historyMs != nil || positions[work.libraryID] != nil else { continue }
                guard let kind = ParkRustHistoryMapping.contentKind(for: work) else { continue }
                let content = ParkContentRef(source: work.source, workID: work.workId, kind: kind)
                guard seen.insert(content.id).inserted else { continue }
                guard let visit = try await resolve(content, work: work, positions: positions, chapterID: nil) else { continue }
                built.append(
                    ParkRustHistoryRow(
                        content: content,
                        title: work.title.isEmpty ? content.workID : work.title,
                        sourceName: work.source,
                        visit: visit,
                        request: ParkRustHistoryMapping.openRequest(for: content, visit: visit)
                    )
                )
            }
            built.sort { lhs, rhs in
                if lhs.visit.updatedMS != rhs.visit.updatedMS { return lhs.visit.updatedMS > rhs.visit.updatedMS }
                if lhs.title != rhs.title { return lhs.title < rhs.title }
                if lhs.sourceName != rhs.sourceName { return lhs.sourceName < rhs.sourceName }
                return lhs.content.workID < rhs.content.workID
            }
            guard generation == refreshGeneration else { return }
            rows = built
            loadFailed = false
            loading = false
        } catch {
            guard generation == refreshGeneration else { return }
            loading = false
            if !Task.isCancelled { loadFailed = true }
        }
    }
}
