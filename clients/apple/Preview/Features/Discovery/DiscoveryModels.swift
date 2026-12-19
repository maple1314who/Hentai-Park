import Foundation

public enum DiscoveryContentKind: String, Equatable, Sendable {
    case video
    case novel
    case image
    case reference

    public var labelKey: String {
        switch self {
        case .video: return "视频"
        case .novel: return "小说"
        case .image: return "图片"
        case .reference: return "作品资料"
        }
    }

    public var symbol: String {
        switch self {
        case .video: return "film"
        case .novel: return "book"
        case .image: return "photo"
        case .reference: return "person.text.rectangle"
        }
    }
}

/// V1 视频聚合搜索覆盖的站点域。单个 category 字段不代表视频域全集。
public enum DiscoveryVideoDomains {
    public static let all = ["anime", "aiDrama", "jav", "adult", "shortvideo", "recording"]

    public static func isVideoNode(_ site: DiscoverySite) -> Bool {
        site.mediaType == .video && all.contains(site.category)
    }
}

/// 聚合搜索范围：`all` 覆盖所有可搜内容节点；`video` 只向视频域节点发关键词。
public enum DiscoverySearchMode: String, Equatable, Sendable {
    case all
    case video
}

/// 聚合搜索参与范围：已安装、可浏览、支持普通搜索、未被用户排除。
public enum DiscoverySearchScope {
    public static func isSearchable(_ site: DiscoverySite) -> Bool {
        site.isInstalled && site.isBrowsable && site.supportsSearch && !site.isExcludedByUser
    }

    public static func isEligible(_ site: DiscoverySite, mode: DiscoverySearchMode) -> Bool {
        switch mode {
        case .all:
            return isSearchable(site) && site.mediaType != .reference
        case .video:
            return isSearchable(site) && site.isVideoNode
        }
    }
}

public struct DiscoveryFilterOption: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// 站点声明的筛选条件。`dependsOn` 不为空时，可选项随上级筛选的当前值变化。
public struct DiscoveryFilter: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let dependsOn: String?
    public let defaultOptions: [DiscoveryFilterOption]
    public let optionsByParentValue: [String: [DiscoveryFilterOption]]

    public init(
        id: String,
        title: String,
        dependsOn: String? = nil,
        defaultOptions: [DiscoveryFilterOption],
        optionsByParentValue: [String: [DiscoveryFilterOption]] = [:]
    ) {
        self.id = id
        self.title = title
        self.dependsOn = dependsOn
        self.defaultOptions = defaultOptions
        self.optionsByParentValue = optionsByParentValue
    }

    public func visibleOptions(selection: [String: String]) -> [DiscoveryFilterOption] {
        guard let parent = dependsOn,
              let parentValue = selection[parent],
              let options = optionsByParentValue[parentValue],
              !options.isEmpty else {
            return defaultOptions
        }
        return options
    }

    public func defaultValue(selection: [String: String]) -> String {
        let options = visibleOptions(selection: selection)
        return options.first(where: { $0.id == "all" })?.id ?? options.first?.id ?? ""
    }
}

public struct DiscoveryCategory: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let filters: [DiscoveryFilter]

    public init(id: String, title: String, filters: [DiscoveryFilter] = []) {
        self.id = id
        self.title = title
        self.filters = filters
    }
}

public struct DiscoveryChart: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// 演示节点能力。站点名只出现在按站浏览、榜单和资料检索中，不出现在聚合结果里。
public struct DiscoverySite: Identifiable, Equatable, Sendable {
    public var id: String { key }
    public let key: String
    public let name: String
    public let mediaType: DiscoveryContentKind
    /// 站点原始分类域，例如 anime、shortvideo、novel；不能当作统一视频分类。
    public let category: String
    public let isInstalled: Bool
    public let supportsSearch: Bool
    public let isBrowsable: Bool
    public let supportsReferenceSearch: Bool
    public var isExcludedByUser: Bool
    public let categories: [DiscoveryCategory]
    public let charts: [DiscoveryChart]

    public init(
        key: String,
        name: String,
        mediaType: DiscoveryContentKind,
        category: String,
        isInstalled: Bool = true,
        supportsSearch: Bool,
        isBrowsable: Bool,
        supportsReferenceSearch: Bool = false,
        isExcludedByUser: Bool = false,
        categories: [DiscoveryCategory] = [],
        charts: [DiscoveryChart] = []
    ) {
        self.key = key
        self.name = name
        self.mediaType = mediaType
        self.category = category
        self.isInstalled = isInstalled
        self.supportsSearch = supportsSearch
        self.isBrowsable = isBrowsable
        self.supportsReferenceSearch = supportsReferenceSearch
        self.isExcludedByUser = isExcludedByUser
        self.categories = categories
        self.charts = charts
    }

    public var participatesInSearch: Bool { DiscoverySearchScope.isSearchable(self) }
    public var isVideoNode: Bool { DiscoveryVideoDomains.isVideoNode(self) }
}

public struct DiscoveryWorkKey: Hashable, Sendable {
    public let siteKey: String
    public let workID: String

    public init(siteKey: String, workID: String) {
        self.siteKey = siteKey
        self.workID = workID
    }
}

public struct DiscoveryWork: Identifiable, Equatable, Sendable {
    public let siteKey: String
    public let workID: String
    public let title: String
    public let kind: DiscoveryContentKind
    public let durationText: String?
    public let episodeCount: Int?
    public let isPreviewOnly: Bool
    public let detailText: String?
    public let coverTint: Int

    public var id: String { "\(siteKey)|\(workID)|\(kind.rawValue)" }
    public var key: DiscoveryWorkKey { DiscoveryWorkKey(siteKey: siteKey, workID: workID) }

    public init(
        siteKey: String,
        workID: String,
        title: String,
        kind: DiscoveryContentKind,
        durationText: String? = nil,
        episodeCount: Int? = nil,
        isPreviewOnly: Bool = false,
        detailText: String? = nil,
        coverTint: Int = 0
    ) {
        self.siteKey = siteKey
        self.workID = workID
        self.title = title
        self.kind = kind
        self.durationText = durationText
        self.episodeCount = episodeCount
        self.isPreviewOnly = isPreviewOnly
        self.detailText = detailText
        self.coverTint = coverTint
    }
}

/// 点卡片时发给集成层的回调载荷：来源、作品 ID、类型。模块本身不创建播放器。
public struct DiscoveryOpenRequest: Equatable, Identifiable, Sendable {
    public let source: String
    public let workID: String
    public let kind: DiscoveryContentKind

    public var id: String { "\(source)|\(workID)|\(kind.rawValue)" }

    public init(source: String, workID: String, kind: DiscoveryContentKind) {
        self.source = source
        self.workID = workID
        self.kind = kind
    }

    public init(work: DiscoveryWork) {
        self.init(source: work.siteKey, workID: work.workID, kind: work.kind)
    }
}

public struct DiscoverySearchPage: Equatable, Sendable {
    public let items: [DiscoveryWork]
    public let hasNext: Bool
    public let total: Int?

    public init(items: [DiscoveryWork], hasNext: Bool, total: Int? = nil) {
        self.items = items
        self.hasNext = hasNext
        self.total = total
    }
}

public enum DiscoverySearchError: Error, Equatable, Sendable {
    case timedOut
    case unavailable
    case failed
}

/// 由集成层实现的适配器。聚合搜索只会把关键词交给参与范围内的节点。
public protocol DiscoverySearchProvider: Sendable {
    func search(site: DiscoverySite, query: String, page: Int) async throws -> DiscoverySearchPage
    func browse(site: DiscoverySite, categoryID: String, filters: [String: String], page: Int) async throws -> DiscoverySearchPage
    func chart(site: DiscoverySite, chartID: String) async throws -> [DiscoveryWork]
    func searchReferences(site: DiscoverySite, query: String) async throws -> [DiscoveryWork]
}

/// 可选的生命周期扩展：真实提供器在清空、关闭或开始新检索前释放底层站点请求。
public protocol DiscoverySearchCancelling: Sendable {
    func cancelPending() async
}

public struct DiscoverySearchCard: Identifiable, Equatable, Sendable {
    public let key: DiscoveryWorkKey
    public let work: DiscoveryWork

    public var id: DiscoveryWorkKey { key }

    public init(key: DiscoveryWorkKey, work: DiscoveryWork) {
        self.key = key
        self.work = work
    }
}

public enum DiscoverySearchFooterState: Equatable, Sendable {
    case idle
    case noNodes
    case searching
    case searchingWithResults
    case partialFailure
    case allFailed
    case loadMore
    case notFound
}
