import Foundation

public struct DiscoveryDemoEnvironment: Sendable {
    public let sites: [DiscoverySite]
    public let provider: any DiscoverySearchProvider

    public init(sites: [DiscoverySite], provider: any DiscoverySearchProvider) {
        self.sites = sites
        self.provider = provider
    }
}

/// 本地演示数据：多个可搜节点（快/慢/空/超时）、被排除节点、不可搜索节点、
/// 非视频节点，以及各站自己的分类、依赖筛选、榜单和资料条目。
public enum DiscoveryDemoData {
    public static func makeEnvironment() -> DiscoveryDemoEnvironment {
        DiscoveryDemoEnvironment(sites: makeSites(), provider: DiscoveryDemoProvider())
    }

    public static func makeSites() -> [DiscoverySite] {
        [
            DiscoverySite(
                key: "rong",
                name: "岚影映像",
                mediaType: .video,
                category: "anime",
                supportsSearch: true,
                isBrowsable: true,
                categories: [
                    DiscoveryCategory(
                        id: "anime",
                        title: "动画",
                        filters: [
                            DiscoveryFilter(
                                id: "region",
                                title: "地区",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "jp", title: "日本"),
                                    DiscoveryFilterOption(id: "cn", title: "中国")
                                ]
                            ),
                            DiscoveryFilter(
                                id: "genre",
                                title: "类型",
                                dependsOn: "region",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "fantasy", title: "奇幻"),
                                    DiscoveryFilterOption(id: "daily", title: "日常"),
                                    DiscoveryFilterOption(id: "guochuang", title: "国创"),
                                    DiscoveryFilterOption(id: "short", title: "短片")
                                ],
                                optionsByParentValue: [
                                    "jp": [
                                        DiscoveryFilterOption(id: "all", title: "全部"),
                                        DiscoveryFilterOption(id: "fantasy", title: "奇幻"),
                                        DiscoveryFilterOption(id: "daily", title: "日常")
                                    ],
                                    "cn": [
                                        DiscoveryFilterOption(id: "all", title: "全部"),
                                        DiscoveryFilterOption(id: "guochuang", title: "国创"),
                                        DiscoveryFilterOption(id: "short", title: "短片")
                                    ]
                                ]
                            )
                        ]
                    ),
                    DiscoveryCategory(
                        id: "short",
                        title: "短片",
                        filters: [
                            DiscoveryFilter(
                                id: "year",
                                title: "年份",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "2025", title: "2025"),
                                    DiscoveryFilterOption(id: "2024", title: "2024")
                                ]
                            )
                        ]
                    )
                ],
                charts: [
                    DiscoveryChart(id: "daily", title: "日榜"),
                    DiscoveryChart(id: "weekly", title: "周榜")
                ]
            ),
            DiscoverySite(
                key: "yu",
                name: "屿光短片",
                mediaType: .video,
                category: "shortvideo",
                supportsSearch: true,
                isBrowsable: true,
                categories: [
                    DiscoveryCategory(
                        id: "shorts",
                        title: "短片",
                        filters: [
                            DiscoveryFilter(
                                id: "length",
                                title: "时长",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "under1", title: "1 分钟内"),
                                    DiscoveryFilterOption(id: "1to5", title: "1–5 分钟")
                                ]
                            )
                        ]
                    ),
                    DiscoveryCategory(
                        id: "series",
                        title: "系列",
                        filters: [
                            DiscoveryFilter(
                                id: "status",
                                title: "状态",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "ongoing", title: "连载中"),
                                    DiscoveryFilterOption(id: "completed", title: "已完结")
                                ]
                            )
                        ]
                    )
                ],
                charts: [DiscoveryChart(id: "popular", title: "热门榜")]
            ),
            DiscoverySite(
                key: "kong",
                name: "静水录屏",
                mediaType: .video,
                category: "recording",
                supportsSearch: true,
                isBrowsable: true,
                categories: [
                    DiscoveryCategory(id: "screen", title: "录屏")
                ]
            ),
            DiscoverySite(
                key: "oldport",
                name: "旧港影像",
                mediaType: .video,
                category: "aiDrama",
                supportsSearch: true,
                isBrowsable: true,
                categories: [
                    DiscoveryCategory(
                        id: "drama",
                        title: "短剧",
                        filters: [
                            DiscoveryFilter(
                                id: "year",
                                title: "年份",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "2025", title: "2025"),
                                    DiscoveryFilterOption(id: "2024", title: "2024")
                                ]
                            )
                        ]
                    )
                ]
            ),
            DiscoverySite(
                key: "excluded",
                name: "夜航影像",
                mediaType: .video,
                category: "adult",
                supportsSearch: true,
                isBrowsable: true,
                isExcludedByUser: true,
                categories: [
                    DiscoveryCategory(
                        id: "clips",
                        title: "影像",
                        filters: [
                            DiscoveryFilter(
                                id: "type",
                                title: "类型",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "travel", title: "旅拍")
                                ]
                            )
                        ]
                    )
                ]
            ),
            DiscoverySite(
                key: "locked",
                name: "锁仓影像",
                mediaType: .video,
                category: "jav",
                supportsSearch: false,
                isBrowsable: true,
                categories: [
                    DiscoveryCategory(id: "works", title: "作品")
                ]
            ),
            DiscoverySite(
                key: "live",
                name: "实时直播",
                mediaType: .video,
                category: "live",
                supportsSearch: true,
                isBrowsable: true,
                categories: [
                    DiscoveryCategory(id: "live", title: "直播")
                ]
            ),
            DiscoverySite(
                key: "novel",
                name: "纸页书房",
                mediaType: .novel,
                category: "novel",
                supportsSearch: true,
                isBrowsable: true,
                categories: [
                    DiscoveryCategory(
                        id: "serial",
                        title: "连载",
                        filters: [
                            DiscoveryFilter(
                                id: "status",
                                title: "状态",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "ongoing", title: "连载中"),
                                    DiscoveryFilterOption(id: "completed", title: "已完结")
                                ]
                            )
                        ]
                    ),
                    DiscoveryCategory(
                        id: "essay",
                        title: "散文",
                        filters: [
                            DiscoveryFilter(
                                id: "length",
                                title: "篇幅",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "short", title: "短篇"),
                                    DiscoveryFilterOption(id: "long", title: "长篇")
                                ]
                            )
                        ]
                    )
                ],
                charts: [DiscoveryChart(id: "monthly", title: "月榜")]
            ),
            DiscoverySite(
                key: "gallery",
                name: "山海图集",
                mediaType: .image,
                category: "image",
                supportsSearch: true,
                isBrowsable: true,
                categories: [
                    DiscoveryCategory(
                        id: "nature",
                        title: "自然",
                        filters: [
                            DiscoveryFilter(
                                id: "tone",
                                title: "色调",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "cool", title: "冷色"),
                                    DiscoveryFilterOption(id: "warm", title: "暖色")
                                ]
                            )
                        ]
                    ),
                    DiscoveryCategory(
                        id: "architecture",
                        title: "建筑",
                        filters: [
                            DiscoveryFilter(
                                id: "era",
                                title: "年代",
                                defaultOptions: [
                                    DiscoveryFilterOption(id: "all", title: "全部"),
                                    DiscoveryFilterOption(id: "current", title: "当代"),
                                    DiscoveryFilterOption(id: "old", title: "旧城")
                                ]
                            )
                        ]
                    )
                ]
            ),
            DiscoverySite(
                key: "reference",
                name: "影人资料馆",
                mediaType: .reference,
                category: "metadata",
                supportsSearch: false,
                isBrowsable: false,
                supportsReferenceSearch: true
            )
        ]
    }
}

public actor DiscoveryDemoProvider: DiscoverySearchProvider {
    private struct WorkRecord: Sendable {
        let work: DiscoveryWork
        let categoryID: String
        let attributes: [String: String]
    }

    private let recordsBySite: [String: [WorkRecord]]
    private let referencesBySite: [String: [DiscoveryWork]]
    private let fastDelay: TimeInterval
    private let slowDelay: TimeInterval
    private let retryDelay: TimeInterval
    private let hangDelay: TimeInterval
    private var oldportAttempts: [String: Int] = [:]
    public private(set) var receivedSearchQueries: [String: [String]] = [:]

    public init(
        fastDelay: TimeInterval = 0.15,
        slowDelay: TimeInterval = 0.75,
        retryDelay: TimeInterval = 0.35,
        hangDelay: TimeInterval = 15
    ) {
        self.fastDelay = fastDelay
        self.slowDelay = slowDelay
        self.retryDelay = retryDelay
        self.hangDelay = hangDelay
        self.recordsBySite = Self.makeRecords()
        self.referencesBySite = Self.makeReferences()
    }

    public func search(site: DiscoverySite, query: String, page: Int) async throws -> DiscoverySearchPage {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        receivedSearchQueries[site.key, default: []].append(trimmed)
        if site.key == "oldport" {
            let previous = oldportAttempts[trimmed] ?? 0
            oldportAttempts[trimmed] = previous + 1
            if previous == 0 {
                try await sleep(hangDelay)
            } else {
                try await sleep(retryDelay)
            }
        } else if site.key == "yu" {
            try await sleep(slowDelay)
        } else if site.key == "kong" {
            try await sleep(0.1)
        } else {
            try await sleep(fastDelay)
        }
        guard page > 0 else {
            return DiscoverySearchPage(items: [], hasNext: false, total: 0)
        }
        let matched = (recordsBySite[site.key] ?? []).filter { record in
            record.work.kind == site.mediaType
                && !trimmed.isEmpty
                && record.work.title.localizedCaseInsensitiveContains(trimmed)
        }.map(\.work)
        let pageSize = site.key == "rong" ? 4 : 10
        let start = (page - 1) * pageSize
        guard start < matched.count else {
            return DiscoverySearchPage(items: [], hasNext: false, total: matched.count)
        }
        let end = min(start + pageSize, matched.count)
        var items = Array(matched[start..<end])
        if site.key == "rong", page == 2, let first = matched.first {
            items.append(first)
        }
        return DiscoverySearchPage(items: items, hasNext: end < matched.count, total: matched.count)
    }

    public func browse(site: DiscoverySite, categoryID: String, filters: [String: String], page: Int) async throws -> DiscoverySearchPage {
        try await sleep(fastDelay)
        guard page == 1 else {
            return DiscoverySearchPage(items: [], hasNext: false)
        }
        let records = (recordsBySite[site.key] ?? []).filter { record in
            record.categoryID == categoryID && record.work.kind == site.mediaType
        }
        let filtered = records.filter { record in
            for (filterID, optionID) in filters where optionID != "all" {
                if record.attributes[filterID] != optionID { return false }
            }
            return true
        }
        return DiscoverySearchPage(items: filtered.map(\.work), hasNext: false, total: filtered.count)
    }

    public func chart(site: DiscoverySite, chartID: String) async throws -> [DiscoveryWork] {
        try await sleep(fastDelay)
        guard site.charts.contains(where: { $0.id == chartID }) else {
            throw DiscoverySearchError.unavailable
        }
        let works = (recordsBySite[site.key] ?? []).map(\.work)
        switch (site.key, chartID) {
        case ("rong", "daily"):
            return Array(works.prefix(4))
        case ("rong", "weekly"):
            return Array(works.reversed().prefix(4))
        case ("yu", "popular"):
            return Array(works.prefix(4))
        case ("novel", "monthly"):
            return Array(works.prefix(3))
        default:
            return Array(works.prefix(4))
        }
    }

    public func searchReferences(site: DiscoverySite, query: String) async throws -> [DiscoveryWork] {
        try await sleep(fastDelay)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard site.supportsReferenceSearch, !trimmed.isEmpty else { return [] }
        let works = referencesBySite[site.key] ?? []
        return works.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
                || ($0.detailText ?? "").localizedCaseInsensitiveContains(trimmed)
        }
    }

    private func sleep(_ seconds: TimeInterval) async throws {
        guard seconds > 0 else { return }
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private static func makeRecords() -> [String: [WorkRecord]] {
        func rec(_ work: DiscoveryWork, _ categoryID: String, _ attributes: [String: String] = [:]) -> WorkRecord {
            WorkRecord(work: work, categoryID: categoryID, attributes: attributes)
        }
        var records: [String: [WorkRecord]] = [:]
        records["rong"] = [
            rec(DiscoveryWork(siteKey: "rong", workID: "sa-101", title: "山海日出", kind: .video, durationText: "00:12", episodeCount: 2, coverTint: 1), "anime", ["region": "cn", "genre": "guochuang", "year": "2025"]),
            rec(DiscoveryWork(siteKey: "rong", workID: "shan-102", title: "山间旅人", kind: .video, durationText: "1:42:05", episodeCount: 1, coverTint: 2), "anime", ["region": "jp", "genre": "fantasy", "year": "2024"]),
            rec(DiscoveryWork(siteKey: "rong", workID: "sa-103", title: "雪山列车", kind: .video, durationText: "46:00", episodeCount: 1, isPreviewOnly: true, coverTint: 3), "anime", ["region": "jp", "genre": "daily", "year": "2024"]),
            rec(DiscoveryWork(siteKey: "rong", workID: "shan-104", title: "山风夜话", kind: .video, durationText: "18:30", episodeCount: 6, coverTint: 4), "anime", ["region": "cn", "genre": "short", "year": "2025"]),
            rec(DiscoveryWork(siteKey: "rong", workID: "sa-105", title: "山雾来信", kind: .video, durationText: "00:12", episodeCount: 1, isPreviewOnly: true, coverTint: 0), "anime", ["region": "cn", "genre": "guochuang", "year": "2025"]),
            rec(DiscoveryWork(siteKey: "rong", workID: "sa-201", title: "雾海来信", kind: .video, durationText: "25:00", episodeCount: 1, coverTint: 0), "short", ["year": "2025"]),
            rec(DiscoveryWork(siteKey: "rong", workID: "sa-202", title: "海岸短片", kind: .video, durationText: "12:00", episodeCount: 1, coverTint: 1), "short", ["year": "2024"])
        ]
        records["yu"] = [
            rec(DiscoveryWork(siteKey: "yu", workID: "sa-101", title: "山海日出", kind: .video, durationText: "00:12", episodeCount: 1, coverTint: 4), "series", ["status": "ongoing"]),
            rec(DiscoveryWork(siteKey: "yu", workID: "shan-201", title: "山路骑行", kind: .video, durationText: "03:20", episodeCount: 1, coverTint: 5), "shorts", ["length": "1to5"]),
            rec(DiscoveryWork(siteKey: "yu", workID: "shan-202", title: "海边的那座山", kind: .video, durationText: "05:55", coverTint: 1), "shorts", ["length": "1to5"]),
            rec(DiscoveryWork(siteKey: "yu", workID: "yu-203", title: "潮汐日记", kind: .video, durationText: "04:10", episodeCount: 1, coverTint: 2), "series", ["status": "completed"]),
            rec(DiscoveryWork(siteKey: "yu", workID: "yu-204", title: "雾海清晨", kind: .video, durationText: "02:45", episodeCount: 1, coverTint: 0), "shorts", ["length": "under1"])
        ]
        records["kong"] = [
            rec(DiscoveryWork(siteKey: "kong", workID: "quiet-1", title: "夜航记录", kind: .video, durationText: "15:00", episodeCount: 1, coverTint: 3), "screen"),
            rec(DiscoveryWork(siteKey: "kong", workID: "quiet-2", title: "晨间窗口", kind: .video, durationText: "09:12", episodeCount: 1, coverTint: 2), "screen")
        ]
        records["oldport"] = [
            rec(DiscoveryWork(siteKey: "oldport", workID: "port-301", title: "山港旧事", kind: .video, durationText: "58:20", episodeCount: 4, coverTint: 3), "drama", ["year": "2025"]),
            rec(DiscoveryWork(siteKey: "oldport", workID: "port-302", title: "山雨欲来", kind: .video, durationText: "12:00", episodeCount: 1, coverTint: 2), "drama", ["year": "2024"]),
            rec(DiscoveryWork(siteKey: "oldport", workID: "port-303", title: "旧港来信", kind: .video, durationText: "40:00", episodeCount: 2, coverTint: 4), "drama", ["year": "2025"])
        ]
        records["excluded"] = [
            rec(DiscoveryWork(siteKey: "excluded", workID: "ex-1", title: "山间旅拍", kind: .video, durationText: "20:00", episodeCount: 1, coverTint: 3), "clips", ["type": "travel"]),
            rec(DiscoveryWork(siteKey: "excluded", workID: "ex-2", title: "海岸旅拍", kind: .video, durationText: "18:00", episodeCount: 1, coverTint: 1), "clips", ["type": "travel"])
        ]
        records["locked"] = [
            rec(DiscoveryWork(siteKey: "locked", workID: "lock-1", title: "山径散步", kind: .video, durationText: "30:00", episodeCount: 1, coverTint: 2), "works"),
            rec(DiscoveryWork(siteKey: "locked", workID: "lock-2", title: "城市夜行", kind: .video, durationText: "28:00", episodeCount: 1, coverTint: 4), "works")
        ]
        records["live"] = [
            rec(DiscoveryWork(siteKey: "live", workID: "live-1", title: "山景直播", kind: .video, durationText: "直播", coverTint: 5), "live")
        ]
        records["novel"] = [
            rec(DiscoveryWork(siteKey: "novel", workID: "n-1", title: "山居手记", kind: .novel, episodeCount: 24, detailText: "连载 · 已更新 24 章", coverTint: 2), "serial", ["status": "ongoing"]),
            rec(DiscoveryWork(siteKey: "novel", workID: "n-2", title: "雾海来信", kind: .novel, detailText: "林见山 · 幻想小说", coverTint: 4), "essay", ["length": "short"]),
            rec(DiscoveryWork(siteKey: "novel", workID: "n-3", title: "潮汐之间", kind: .novel, episodeCount: 18, detailText: "连载 · 已完结", coverTint: 1), "serial", ["status": "completed"]),
            rec(DiscoveryWork(siteKey: "novel", workID: "n-4", title: "白塔", kind: .novel, detailText: "散文 · 长篇", coverTint: 0), "essay", ["length": "long"])
        ]
        records["gallery"] = [
            rec(DiscoveryWork(siteKey: "gallery", workID: "tide-line", title: "潮汐线", kind: .image, coverTint: 2), "nature", ["tone": "cool"]),
            rec(DiscoveryWork(siteKey: "gallery", workID: "i-1", title: "山的轮廓", kind: .image, detailText: "自然 · 冷色", coverTint: 1), "nature", ["tone": "cool"]),
            rec(DiscoveryWork(siteKey: "gallery", workID: "i-2", title: "山间星图", kind: .image, detailText: "自然 · 冷色", coverTint: 2), "nature", ["tone": "cool"]),
            rec(DiscoveryWork(siteKey: "gallery", workID: "i-3", title: "城市切片", kind: .image, detailText: "建筑 · 旧城", coverTint: 3), "architecture", ["era": "old"]),
            rec(DiscoveryWork(siteKey: "gallery", workID: "i-4", title: "窗边暖光", kind: .image, detailText: "自然 · 暖色", coverTint: 4), "nature", ["tone": "warm"])
        ]
        return records
    }

    private static func makeReferences() -> [String: [DiscoveryWork]] {
        [
            "reference": [
                DiscoveryWork(siteKey: "reference", workID: "ref-1", title: "远山制作组", kind: .reference, detailText: "制作组 · 成立于 2012 年", coverTint: 1),
                DiscoveryWork(siteKey: "reference", workID: "ref-2", title: "山间影展", kind: .reference, detailText: "展映活动 · 每年秋季", coverTint: 2),
                DiscoveryWork(siteKey: "reference", workID: "ref-3", title: "潮声工作室", kind: .reference, detailText: "制作组 · 短片与动画", coverTint: 3),
                DiscoveryWork(siteKey: "reference", workID: "ref-4", title: "雾海动画社", kind: .reference, detailText: "制作组 · 动画与短片", coverTint: 4)
            ]
        ]
    }
}
