import Foundation

struct ParkLibrarySnapshot {
    let localFavorites: [ParkLibraryFavorite]
    let originalFavorites: [ParkLibraryFavorite]
    let history: [ParkLibraryHistoryItem]
    let updates: [ParkLibrarySubscriptionUpdate]
    let subscriptionTargets: [ParkLibrarySubscriptionTarget]
    let recordings: [ParkLibraryRecording]
    let offlineWorks: [ParkLibraryOfflineWork]
    let downloadTasks: [ParkLibraryDownloadTask]

    static let empty = ParkLibrarySnapshot(
        localFavorites: [],
        originalFavorites: [],
        history: [],
        updates: [],
        subscriptionTargets: [],
        recordings: [],
        offlineWorks: [],
        downloadTasks: []
    )
}

/// In-memory demo content only. Titles and IDs reuse `PreviewDemoData` so open callbacks
/// resolve to the same demo works in the preview shell.
enum ParkLibraryDemoData {
    static func snapshot(for scenario: ParkLibraryDemoScenario) -> ParkLibrarySnapshot {
        switch scenario {
        case .full: return full
        case .empty: return .empty
        }
    }

    private static func work(
        _ source: String,
        _ workID: String,
        _ kind: ParkContentKind,
        _ title: String,
        _ sourceName: String
    ) -> ParkLibraryWork {
        ParkLibraryWork(
            content: ParkContentRef(source: source, workID: workID, kind: kind),
            title: title,
            sourceName: sourceName
        )
    }

    private static let sunrise = work("demo-a", "demo:v", .video, "山海日出", "演示站 A")
    private static let mountainNotes = work("demo-a", "demo:n", .novel, "入山手记", "演示站 A")
    private static let starMap = work("demo-b", "demo:i", .image, "山间星图", "演示站 B")
    private static let harborSong = work("demo-b", "demo:v2", .video, "雾港晨曲", "演示站 B")
    private static let pageWind = work("demo-a", "demo:n2", .novel, "纸页间的风", "演示站 A")
    private static let stoneSteps = work("demo-b", "demo:i2", .image, "雨后石阶", "演示站 B")
    private static let tideBeat = work("demo-a", "demo:v3", .video, "潮声慢拍", "演示站 A")
    private static let lighthouseLetter = work("demo-b", "demo:n3", .novel, "旧灯塔来信", "演示站 B")
    private static let eaveLight = work("demo-a", "demo:i3", .image, "檐下微光", "演示站 A")
    private static let distantSail = work("demo-b", "demo:v4", .video, "远帆", "演示站 B")
    private static let northLetters = work("demo-a", "demo:n4", .novel, "北岸书简", "演示站 A")
    private static let aboveSnowline = work("demo-b", "demo:i4", .image, "雪线以上", "演示站 B")
    private static let nightCoastLive = work("demo-live", "live:coast", .live, "海岸直播间 · 夜航", "演示站 A")

    static let full = ParkLibrarySnapshot(
        localFavorites: [
            ParkLibraryFavorite(work: harborSong, note: "已看到 12:40"),
            ParkLibraryFavorite(work: mountainNotes, note: "已读到第 2 章"),
            ParkLibraryFavorite(work: starMap, note: "相册 · 3 张")
        ],
        originalFavorites: [
            ParkLibraryFavorite(work: harborSong, note: "收藏夹 · 默认收藏夹"),
            ParkLibraryFavorite(work: pageWind, note: "收藏夹 · 连载"),
            ParkLibraryFavorite(work: distantSail, note: "收藏夹 · 旅行短片")
        ],
        history: [
            ParkLibraryHistoryItem(
                id: "history-1",
                work: sunrise,
                progressText: "12:40 / 24:00",
                timeText: "今天 20:10",
                chapterID: "demo:ep1",
                page: nil,
                intent: .play,
                actionKey: "继续"
            ),
            ParkLibraryHistoryItem(
                id: "history-2",
                work: mountainNotes,
                progressText: "第 2 章 · 62%",
                timeText: "今天 18:30",
                chapterID: "demo:ch2",
                page: nil,
                intent: .read,
                actionKey: "继续阅读"
            ),
            ParkLibraryHistoryItem(
                id: "history-3",
                work: starMap,
                progressText: "第 3 / 9 张",
                timeText: "昨天",
                chapterID: nil,
                page: 3,
                intent: .read,
                actionKey: "打开"
            ),
            ParkLibraryHistoryItem(
                id: "history-4",
                work: lighthouseLetter,
                progressText: "第 1 章 · 4%",
                timeText: "昨天",
                chapterID: "demo:ch1",
                page: nil,
                intent: .read,
                actionKey: "继续阅读"
            )
        ],
        updates: [
            ParkLibrarySubscriptionUpdate(
                id: "update-1",
                work: harborSong,
                detail: "新章节 · 第 12 话",
                timeText: "2 小时前",
                chapterID: "demo:ep12",
                intent: .play,
                isUnread: true
            ),
            ParkLibrarySubscriptionUpdate(
                id: "update-2",
                work: pageWind,
                detail: "新章节 · 第 8 章",
                timeText: "昨天",
                chapterID: "demo:ch8",
                intent: .read,
                isUnread: true
            ),
            ParkLibrarySubscriptionUpdate(
                id: "update-3",
                work: mountainNotes,
                detail: "新章节 · 第 5 章",
                timeText: "3 天前",
                chapterID: "demo:ch5",
                intent: .read,
                isUnread: false
            )
        ],
        subscriptionTargets: [
            ParkLibrarySubscriptionTarget(id: "target-1", label: "演示站 A · 连载"),
            ParkLibrarySubscriptionTarget(id: "target-2", label: "演示站 B · 旅行短片")
        ],
        recordings: [
            ParkLibraryRecording(
                id: "recording-1",
                work: nightCoastLive,
                sourceName: "演示站 A",
                isRecording: true,
                elapsedText: "00:42:10",
                volumeCount: 1
            ),
            ParkLibraryRecording(
                id: "recording-2",
                work: tideBeat,
                sourceName: "演示站 A",
                isRecording: false,
                elapsedText: "01:18:04",
                volumeCount: 3
            )
        ],
        offlineWorks: [
            ParkLibraryOfflineWork(
                work: pageWind,
                availability: .available,
                detail: "完整下载 · 第 1–4 章 · 本地 128 MB",
                chapterID: "demo:ch1",
                intent: .read
            ),
            ParkLibraryOfflineWork(
                work: tideBeat,
                availability: .available,
                detail: "完整下载 · 本地 420 MB",
                chapterID: nil,
                intent: .play
            ),
            ParkLibraryOfflineWork(
                work: mountainNotes,
                availability: .partial,
                detail: "部分下载 · 已下载第 1–2 章 / 共 5 章 · 本地 36 MB",
                chapterID: "demo:ch1",
                intent: .read
            ),
            ParkLibraryOfflineWork(
                work: lighthouseLetter,
                availability: .missing,
                detail: "文件缺失 · 本地文件不可用",
                chapterID: "demo:ch1",
                intent: .read
            )
        ],
        downloadTasks: [
            ParkLibraryDownloadTask(
                id: "task-1",
                work: sunrise,
                status: .downloading,
                progress: 0.62,
                detail: "第 2 / 3 个分卷"
            ),
            ParkLibraryDownloadTask(
                id: "task-2",
                work: mountainNotes,
                status: .paused,
                progress: 0.38,
                detail: "第 2 / 5 章"
            ),
            ParkLibraryDownloadTask(
                id: "task-3",
                work: harborSong,
                status: .failed,
                progress: 0.24,
                detail: "连接中断（演示）"
            ),
            ParkLibraryDownloadTask(
                id: "task-4",
                work: pageWind,
                status: .completed,
                progress: 1.0,
                detail: "已完成 · 可在离线作品打开"
            )
        ]
    )

    /// Kept so the demo set can be referenced from tests without re-listing titles.
    static let sampleWorks: [ParkLibraryWork] = [
        sunrise, mountainNotes, starMap, harborSong, pageWind,
        stoneSteps, tideBeat, lighthouseLetter, eaveLight,
        distantSail, northLetters, aboveSnowline, nightCoastLive
    ]
}
