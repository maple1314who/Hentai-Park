import SwiftUI
import ParkCore

/// 新 Apple 宿主的正式历史模块入口。
///
/// 每个窗口调用一次 `make`，得到只属于该窗口的进度端口、首页继续入口和书库历史区。
/// 持久进度只经过 `ProgressSession`；线路与暂停意图只留在本窗口内存中。
@MainActor
enum ParkRustHistory {
    static func make(_ session: ProgressSession, incognito: @escaping @MainActor () -> Bool) -> ParkRustHistorySlot {
        let model = ParkRustHistoryModel(session: session, incognito: incognito)
        let progress = ParkRustProgress(
            lookup: { content, chapterID in
                try await model.lookup(content, chapterID: chapterID)
            },
            record: { visit in
                try await model.record(visit)
            }
        )
        return ParkRustHistorySlot(
            progress: progress,
            homeContinue: { context in
                AnyView(ParkRustHomeContinueView(model: model, context: context))
            },
            libraryHistory: { context in
                AnyView(ParkRustLibraryHistoryView(model: model, context: context))
            }
        )
    }
}

enum ParkRustHistoryError: Error, Equatable, LocalizedError {
    case unsupportedContentKind(ParkContentKind)
    case mismatchedPosition
    case invalidChapter
    case invalidTimestamp
    case invalidVideoPosition
    case invalidNovelPosition
    case invalidGalleryPosition

    var errorDescription: String? {
        switch self {
        case .unsupportedContentKind(let kind):
            return "Unsupported history content kind: \(kind.rawValue)"
        case .mismatchedPosition:
            return "History position does not match the content kind."
        case .invalidChapter:
            return "History chapter ID is empty."
        case .invalidTimestamp:
            return "History timestamp must be positive."
        case .invalidVideoPosition:
            return "Video history position is invalid."
        case .invalidNovelPosition:
            return "Novel history position is invalid."
        case .invalidGalleryPosition:
            return "Gallery history position is invalid."
        }
    }
}

/// 存储边界换算：图库页从 1 开始，核心页索引从 0 开始；小说位置使用 UTF-16 偏移与原文长度。
enum ParkRustHistoryMapping {
    /// 正式书库中的作品媒体类型映射到新宿主内容类型。
    static func contentKind(for work: LibraryWork) -> ParkContentKind? {
        let raw = (work.media.isEmpty ? (work.itemKind ?? "") : work.media).lowercased()
        switch raw {
        case "video":
            return .video
        case "novel":
            return .novel
        case "comic":
            return .comic
        case "image", "gallery", "photo":
            return .image
        default:
            return nil
        }
    }

    static func isVideoKind(_ kind: ParkContentKind) -> Bool {
        kind == .video
    }

    static func isNovelKind(_ kind: ParkContentKind) -> Bool {
        kind == .novel
    }

    static func isGalleryKind(_ kind: ParkContentKind) -> Bool {
        kind == .image || kind == .comic
    }

    static func supports(_ kind: ParkContentKind) -> Bool {
        isVideoKind(kind) || isNovelKind(kind) || isGalleryKind(kind)
    }

    /// 校验 `ParkRustVisit` 与内容类型一致，并返回规范化后的位置。
    static func validatedPosition(for content: ParkContentRef, visit: ParkRustVisit) throws -> ParkRustPosition {
        switch visit.position {
        case .video:
            guard isVideoKind(content.kind) else { throw ParkRustHistoryError.mismatchedPosition }
        case .novel:
            guard isNovelKind(content.kind) else { throw ParkRustHistoryError.mismatchedPosition }
        case .gallery:
            guard isGalleryKind(content.kind) else { throw ParkRustHistoryError.mismatchedPosition }
        }
        guard supports(content.kind) else { throw ParkRustHistoryError.unsupportedContentKind(content.kind) }
        guard !visit.content.source.isEmpty, !visit.content.workID.isEmpty else {
            throw ParkRustHistoryError.mismatchedPosition
        }
        guard visit.content == content else { throw ParkRustHistoryError.mismatchedPosition }
        return visit.position
    }

    // MARK: - 视频

    /// 秒数按核心的整秒规则落库；非有限值、非正秒数或非法时长会被拒绝。
    static func videoPosition(
        seconds: Double,
        duration: Double?,
        key: ChapterKey,
        chapterTitle: String,
        updatedMS: Int64
    ) throws -> MediaPosition {
        guard updatedMS > 0 else { throw ParkRustHistoryError.invalidTimestamp }
        guard seconds.isFinite, seconds > 0 else { throw ParkRustHistoryError.invalidVideoPosition }
        var durationSeconds: Int64?
        if let duration {
            guard duration.isFinite, duration >= 0 else { throw ParkRustHistoryError.invalidVideoPosition }
            let floored = duration.rounded(.down)
            if floored > 0 {
                guard floored.isFinite, floored < Double(Int64.max) else {
                    throw ParkRustHistoryError.invalidVideoPosition
                }
                durationSeconds = Int64(floored)
            }
        }
        guard let storedSeconds = playbackSeconds(seconds, duration: durationSeconds) else {
            throw ParkRustHistoryError.invalidVideoPosition
        }
        return MediaPosition(
            key: key,
            chapterTitle: chapterTitle,
            seconds: storedSeconds,
            durationSeconds: durationSeconds,
            updatedMs: updatedMS
        )
    }

    /// 从核心章节进度还原视频位置；没有有效位置时返回 nil，不伪造时长或秒数。
    static func videoResume(seconds: Int64, durationSeconds: Int64) -> (seconds: Double, duration: Double?)? {
        guard seconds >= 0, durationSeconds >= 0 else { return nil }
        return (Double(seconds), durationSeconds > 0 ? Double(durationSeconds) : nil)
    }

    // MARK: - 小说

    /// 小说偏移和原文长度均为 UTF-16 码元；核心 `pageCount` 为原文长度 + 1。
    static func novelTurn(
        offset: Int,
        length: Int,
        key: ChapterKey,
        chapterTitle: String,
        updatedMS: Int64
    ) throws -> PageTurn {
        guard updatedMS > 0 else { throw ParkRustHistoryError.invalidTimestamp }
        guard length > 0, offset >= 0, offset <= length else {
            throw ParkRustHistoryError.invalidNovelPosition
        }
        guard let index = Int64(exactly: offset),
              let count = Int64(exactly: length),
              count < Int64.max
        else {
            throw ParkRustHistoryError.invalidNovelPosition
        }
        return PageTurn(
            key: key,
            historyChapterId: key.chapterId,
            chapterTitle: chapterTitle,
            pageIndex: index,
            pageCount: count + 1,
            updatedMs: updatedMS
        )
    }

    /// 从核心章节进度还原 UTF-16 偏移与原文长度；长度不兼容或越界时返回 nil。
    static func novelPosition(pageIndex: Int64, pageCount: Int64) -> (offset: Int, length: Int)? {
        guard pageCount > 1, pageIndex >= 0, pageIndex < pageCount else { return nil }
        guard let length = Int(exactly: pageCount - 1),
              let offset = Int(exactly: pageIndex),
              offset <= length
        else { return nil }
        return (offset, length)
    }

    // MARK: - 图库

    /// 图库页在端口和界面上从 1 开始，核心存储的 `pageIndex` 从 0 开始。
    static func galleryTurn(
        pageInChapter: Int,
        pageCount: Int,
        key: ChapterKey,
        chapterTitle: String,
        updatedMS: Int64
    ) throws -> PageTurn {
        guard updatedMS > 0 else { throw ParkRustHistoryError.invalidTimestamp }
        guard pageCount > 0, pageInChapter >= 1, pageInChapter <= pageCount else {
            throw ParkRustHistoryError.invalidGalleryPosition
        }
        guard let index = Int64(exactly: pageInChapter - 1),
              let count = Int64(exactly: pageCount)
        else {
            throw ParkRustHistoryError.invalidGalleryPosition
        }
        return PageTurn(
            key: key,
            historyChapterId: key.chapterId,
            chapterTitle: chapterTitle,
            pageIndex: index,
            pageCount: count,
            updatedMs: updatedMS
        )
    }

    /// 从核心章节进度还原从 1 开始的章内页与章内页数；核心索引越界时返回 nil。
    static func galleryPosition(pageIndex: Int64, pageCount: Int64) -> (pageInChapter: Int, pageCount: Int)? {
        guard pageCount > 0, pageIndex >= 0, pageIndex < pageCount else { return nil }
        guard let page = Int(exactly: pageIndex + 1), let count = Int(exactly: pageCount) else { return nil }
        return (page, count)
    }

    // MARK: - 打开请求

    /// 首页继续入口与历史行共用同一个打开请求，章节和位置完全一致。
    static func openRequest(for content: ParkContentRef, visit: ParkRustVisit) -> ParkOpenRequest {
        switch visit.position {
        case .video:
            return ParkOpenRequest(content: content, chapterID: visit.chapterID, page: nil, intent: .play)
        case .novel:
            return ParkOpenRequest(content: content, chapterID: visit.chapterID, page: nil, intent: .read)
        case .gallery(let pageInChapter, _):
            return ParkOpenRequest(content: content, chapterID: visit.chapterID, page: pageInChapter, intent: .read)
        }
    }
}
