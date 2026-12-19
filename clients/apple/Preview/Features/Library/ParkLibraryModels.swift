import Foundation

/// Sections of the library area. Each section keeps a separate data source and state.
enum ParkLibrarySection: String, CaseIterable, Identifiable {
    case favorites
    case history
    case updates
    case recordings
    case offline
    case downloads

    var id: String { rawValue }
    var identifier: String { rawValue }

    var titleKey: String {
        switch self {
        case .favorites: return "收藏"
        case .history: return "历史"
        case .updates: return "订阅更新"
        case .recordings: return "录制"
        case .offline: return "离线作品"
        case .downloads: return "下载任务"
        }
    }

    var symbol: String {
        switch self {
        case .favorites: return "heart"
        case .history: return "clock.arrow.circlepath"
        case .updates: return "bell"
        case .recordings: return "record.circle"
        case .offline: return "arrow.down.circle"
        case .downloads: return "square.and.arrow.down"
        }
    }
}

struct ParkLibraryWork: Identifiable, Hashable {
    let content: ParkContentRef
    let title: String
    let sourceName: String

    var id: String { content.id }
}

enum ParkLibraryKindStyle {
    static func symbol(for kind: ParkContentKind) -> String {
        switch kind {
        case .video: return "film"
        case .novel: return "book"
        case .image: return "photo"
        case .comic: return "book.closed"
        case .audio: return "headphones"
        case .game: return "gamecontroller"
        case .article: return "doc.text"
        case .post: return "text.bubble"
        case .live: return "dot.radiowaves.left.and.right"
        case .tavern: return "person.2"
        }
    }

    static func labelKey(for kind: ParkContentKind) -> String {
        switch kind {
        case .video: return "视频"
        case .novel: return "小说"
        case .image: return "图片"
        case .comic: return "漫画"
        case .audio: return "音声"
        case .game: return "游戏"
        case .article: return "文章"
        case .post: return "帖子"
        case .live: return "直播"
        case .tavern: return "酒馆"
        }
    }

    static func offlineActionKey(for kind: ParkContentKind) -> String {
        switch kind {
        case .video, .live: return "离线播放"
        case .novel, .comic, .image, .article: return "离线阅读"
        default: return "打开"
        }
    }

    static func offlineActionSymbol(for kind: ParkContentKind) -> String {
        switch kind {
        case .video, .live: return "play.fill"
        case .novel, .comic: return "book"
        case .image: return "photo"
        default: return "arrow.up.right.square"
        }
    }
}

/// A favorite stored on this device. Independent from `ParkLibraryFavorite` entries kept by a site account.
struct ParkLibraryFavorite: Identifiable, Hashable {
    let work: ParkLibraryWork
    let note: String?

    var id: String { work.id }
}

struct ParkLibraryHistoryItem: Identifiable, Hashable {
    let id: String
    let work: ParkLibraryWork
    let progressText: String
    let timeText: String
    let chapterID: String?
    let page: Int?
    let intent: ParkOpenIntent
    let actionKey: String

    var openRequest: ParkOpenRequest {
        ParkOpenRequest(content: work.content, chapterID: chapterID, page: page, intent: intent)
    }
}

struct ParkLibrarySubscriptionUpdate: Identifiable, Hashable {
    let id: String
    let work: ParkLibraryWork
    let detail: String
    let timeText: String
    let chapterID: String?
    let intent: ParkOpenIntent
    var isUnread: Bool

    var openRequest: ParkOpenRequest {
        ParkOpenRequest(content: work.content, chapterID: chapterID, intent: intent)
    }
}

struct ParkLibrarySubscriptionTarget: Identifiable, Hashable {
    let id: String
    let label: String
}

struct ParkLibraryRecording: Identifiable, Hashable {
    let id: String
    let work: ParkLibraryWork
    let sourceName: String
    var isRecording: Bool
    var elapsedText: String
    var volumeCount: Int

    /// A recording that is still being captured is not a playable item yet.
    var playRequest: ParkOpenRequest? {
        guard !isRecording else { return nil }
        return ParkOpenRequest(content: work.content, intent: .play)
    }
}

enum ParkLibraryOfflineAvailability: String, Hashable {
    case available
    case partial
    case missing

    var badgeKey: String {
        switch self {
        case .available: return "可离线打开"
        case .partial: return "部分下载"
        case .missing: return "文件缺失"
        }
    }

    var symbol: String {
        switch self {
        case .available: return "checkmark.circle.fill"
        case .partial: return "circle.lefthalf.filled"
        case .missing: return "exclamationmark.triangle.fill"
        }
    }
}

struct ParkLibraryOfflineWork: Identifiable, Hashable {
    let work: ParkLibraryWork
    let availability: ParkLibraryOfflineAvailability
    let detail: String
    let chapterID: String?
    let intent: ParkOpenIntent

    var id: String { work.id }

    /// Missing local files have no open request: they must never fall back to an online open.
    var openRequest: ParkOpenRequest? {
        guard availability != .missing else { return nil }
        return ParkOpenRequest(content: work.content, chapterID: chapterID, intent: intent)
    }
}

enum ParkLibraryDownloadStatus: String, Hashable {
    case downloading
    case paused
    case waiting
    case failed
    case completed

    var labelKey: String {
        switch self {
        case .downloading: return "下载中"
        case .paused: return "已暂停"
        case .waiting: return "等待中"
        case .failed: return "下载失败"
        case .completed: return "已完成"
        }
    }

    var symbol: String {
        switch self {
        case .downloading: return "arrow.down.circle.fill"
        case .paused: return "pause.circle.fill"
        case .waiting: return "clock.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .completed: return "checkmark.circle.fill"
        }
    }
}

struct ParkLibraryDownloadTask: Identifiable, Hashable {
    let id: String
    let work: ParkLibraryWork
    var status: ParkLibraryDownloadStatus
    var progress: Double
    var detail: String?

    var clampedProgress: Double {
        min(max(progress, 0), 1)
    }
}

enum ParkLibraryOpenDecision: Equatable {
    case openOnline(ParkOpenRequest)
    case openOffline(ParkOpenRequest)
    case missingFile
}

enum ParkLibraryDemoScenario: String, CaseIterable, Identifiable {
    case full
    case empty

    var id: String { rawValue }
    var identifier: String { rawValue }

    var titleKey: String {
        switch self {
        case .full: return "完整演示"
        case .empty: return "空书库"
        }
    }
}

enum ParkLibraryPendingAction: Identifiable, Equatable {
    case removeLocalFavorite(id: String, title: String)
    case removeHistory(id: String, title: String)
    case deleteRecording(id: String, title: String)
    case deleteOffline(id: String, title: String)
    case removeTask(id: String, title: String)

    var id: String {
        switch self {
        case .removeLocalFavorite(let id, _): return "removeLocalFavorite-\(id)"
        case .removeHistory(let id, _): return "removeHistory-\(id)"
        case .deleteRecording(let id, _): return "deleteRecording-\(id)"
        case .deleteOffline(let id, _): return "deleteOffline-\(id)"
        case .removeTask(let id, _): return "removeTask-\(id)"
        }
    }

    var workTitle: String {
        switch self {
        case .removeLocalFavorite(_, let title),
             .removeHistory(_, let title),
             .deleteRecording(_, let title),
             .deleteOffline(_, let title),
             .removeTask(_, let title):
            return title
        }
    }

    var titleKey: String {
        switch self {
        case .removeLocalFavorite: return "移除本地收藏？"
        case .removeHistory: return "移除记录"
        case .deleteRecording: return "删除这次录制及其全部文件？"
        case .deleteOffline: return "删除离线文件？"
        case .removeTask: return "移除下载任务？"
        }
    }

    var messageKey: String {
        switch self {
        case .removeLocalFavorite: return "仅移除本地收藏，不会取消原站收藏或删除下载文件。"
        case .removeHistory: return "从继续阅读与历史中移除，章节的已读状态会保留。"
        case .deleteRecording: return "仅删除这次录制及全部分卷，取消不会改变记录。"
        case .deleteOffline: return "将移除离线作品和本地文件记录，不会取消收藏。"
        case .removeTask: return "仅移除任务记录，已下载的文件会保留。"
        }
    }

    var confirmKey: String {
        switch self {
        case .removeLocalFavorite, .removeTask: return "移除"
        case .removeHistory: return "移除记录"
        case .deleteRecording, .deleteOffline: return "删除"
        }
    }
}

enum ParkLibraryAlert: Identifiable, Equatable {
    case confirm(ParkLibraryPendingAction)
    case missingFile(workTitle: String)

    var id: String {
        switch self {
        case .confirm(let action): return "confirm-\(action.id)"
        case .missingFile(let title): return "missing-\(title)"
        }
    }

    var titleKey: String {
        switch self {
        case .confirm(let action): return action.titleKey
        case .missingFile: return "无法打开离线文件"
        }
    }

    var messageKey: String {
        switch self {
        case .confirm(let action): return action.messageKey
        case .missingFile: return "离线文件不可用，请检查存储位置后重试"
        }
    }

    var detailTitle: String? {
        switch self {
        case .confirm(let action): return action.workTitle
        case .missingFile(let title): return title
        }
    }
}
