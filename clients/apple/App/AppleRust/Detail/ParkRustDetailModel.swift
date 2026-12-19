import Foundation
import ParkCore
import SwiftUI

enum ParkRustDetailError: Error, Equatable, Hashable {
    case siteUnavailable
    case loginRequired
    case confirmationRequired
    case workNotFound
    case kindMismatch
    case chapterNotFound(String)
    case noChapters
    case offlineContentUnavailable
    case network
    case timeout
    case firewallBlocked
    case accessDenied
    case unsupported
    case malformed
    case storage
    case cancelled
    case other

    var messageKey: String {
        switch self {
        case .siteUnavailable: return "站点加载失败，请重试"
        case .loginRequired: return "这个站点需要登录后才能浏览"
        case .confirmationRequired: return "站点需要在浏览器中确认后访问"
        case .workNotFound: return "没有找到相关作品"
        case .kindMismatch: return "作品资料无效"
        case .chapterNotFound: return "章节编号无效"
        case .noChapters: return "暂无章节"
        case .offlineContentUnavailable: return "离线文件不可用，请检查存储位置后重试"
        case .network: return "网络连接失败"
        case .timeout: return "请求超时"
        case .firewallBlocked: return "站点拒绝了当前网络的访问，请更换网络或代理后重试"
        case .accessDenied: return "访问受限，请在原站检查权限"
        case .unsupported: return "此插件不支持作品资料"
        case .malformed: return "站点返回了无效结果"
        case .storage: return "无法读取文件，请重试"
        case .cancelled: return "请求已取消"
        case .other: return "站点加载失败，请重试"
        }
    }

    static func classify(_ error: Error) -> ParkRustDetailError {
        if let error = error as? ParkRustDetailError { return error }
        if error is CancellationError { return .cancelled }
        if let failure = error as? SourceFailure {
            switch failure {
            case .Network, .Connection, .Dns, .Unavailable: return .network
            case .Timeout, .ReceiveTimeout: return .timeout
            case .FirewallBlocked: return .firewallBlocked
            case .AccessDenied: return .accessDenied
            case .LoginRequired: return .loginRequired
            case .ConfirmationRequired: return .confirmationRequired
            case .NotFound: return .workNotFound
            case .Cancelled: return .cancelled
            case .Unsupported: return .unsupported
            case .Storage: return .storage
            case .Parse, .Configuration, .Limit: return .malformed
            }
        }
        if let read = error as? SiteReadError {
            switch read {
            case .confirmation: return .confirmationRequired
            case .malformed: return .malformed
            }
        }
        if let storage = error as? StorageError {
            switch storage {
            case .MissingWork: return .workNotFound
            case .UnavailableDownload, .InvalidDownload: return .offlineContentUnavailable
            case .Cancelled: return .cancelled
            case .MissingDatabase, .UnsupportedSchema, .CorruptDatabase, .PendingRecovery, .InvalidJournal,
                 .InvalidBackup, .IoFailure, .InvalidProgress, .InvalidTavernResource, .Conflict, .InvalidDictionary:
                return .storage
            }
        }
        if error is DecodingError { return .malformed }
        if let cocoa = error as? CocoaError {
            switch cocoa.code {
            case .fileReadNoSuchFile, .fileReadNoPermission, .fileReadCorruptFile, .fileReadUnknown,
                 .fileWriteNoPermission, .fileWriteOutOfSpace, .fileWriteVolumeReadOnly, .fileWriteUnknown:
                return .storage
            default: break
            }
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut: return .timeout
            case .notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost,
                 .dnsLookupFailed, .internationalRoamingOff, .dataNotAllowed, .secureConnectionFailed:
                return .network
            case .cancelled: return .cancelled
            default: break
            }
        }
        return .other
    }
}

struct ParkRustDetailSnapshot {
    let title: String
    let chapters: [ParkRustChapter]
    let siteWork: SiteWork?
    let libraryWork: LibraryWork?
    let resumeChapterID: String?
}

@MainActor
protocol ParkRustDetailLoading {
    func load(_ route: ParkRustRoute, _ context: ParkRustContext) async throws -> ParkRustDetailSnapshot
}

enum ParkRustDetailDestination {
    /// 用户从详情目录选择章节时，按内容类型决定读或播。
    static func intent(for kind: ParkContentKind) -> ParkOpenIntent? {
        switch kind {
        case .video, .live, .audio: return .play
        case .novel, .image, .comic, .article, .post: return .read
        case .game, .tavern: return nil
        }
    }

    static func route(_ route: ParkRustRoute, chapterID: String, intent: ParkOpenIntent) -> ParkRustRoute {
        let request = route.request
        return ParkRustRoute(
            request: ParkOpenRequest(
                content: request.content, chapterID: chapterID, page: request.page, intent: intent),
            access: route.access)
    }

    static func target(
        route: ParkRustRoute, chapterID: String, intent: ParkOpenIntent, snapshot: ParkRustDetailSnapshot
    ) -> ParkRustTarget {
        ParkRustTarget(
            route: Self.route(route, chapterID: chapterID, intent: intent),
            title: snapshot.title,
            chapters: snapshot.chapters,
            siteWork: snapshot.siteWork,
            libraryWork: snapshot.libraryWork)
    }
}

@MainActor
final class ParkRustDetailModel: ObservableObject {
    @Published private(set) var snapshot: ParkRustDetailSnapshot?
    @Published private(set) var failure: ParkRustDetailError?
    @Published private(set) var destination: AnyView?
    @Published private(set) var loading = false
    @Published private(set) var attempt = 0

    let route: ParkRustRoute
    private let context: ParkRustContext
    private let loader: ParkRustDetailLoading
    private let show: ParkRustShow
    private var generation = 0

    init(
        context: ParkRustContext, route: ParkRustRoute, loader: ParkRustDetailLoading,
        show: @escaping ParkRustShow
    ) {
        self.context = context
        self.route = route
        self.loader = loader
        self.show = show
    }

    func load() async {
        guard !loading, destination == nil, snapshot == nil, failure == nil else { return }
        loading = true
        let current = generation
        do {
            let resolved = try await loader.load(route, context)
            try Task.checkCancellation()
            guard current == generation else { return }
            loading = false
            accept(resolved)
        } catch {
            guard current == generation else { return }
            loading = false
            if error is CancellationError || Task.isCancelled { return }
            failure = ParkRustDetailError.classify(error)
        }
    }

    func retry() {
        generation += 1
        snapshot = nil
        failure = nil
        destination = nil
        loading = false
        attempt += 1
    }

    func openChapter(_ chapterID: String) {
        guard failure == nil, let snapshot else { return }
        guard snapshot.chapters.contains(where: { $0.id == chapterID }) else {
            self.snapshot = nil
            failure = .chapterNotFound(chapterID)
            return
        }
        guard let intent = ParkRustDetailDestination.intent(for: route.request.content.kind) else {
            self.snapshot = nil
            failure = .unsupported
            return
        }
        deliver(snapshot: snapshot, chapterID: chapterID, intent: intent)
    }

    private func accept(_ resolved: ParkRustDetailSnapshot) {
        let request = route.request
        if request.intent == .detail {
            if let explicit = request.chapterID,
               !resolved.chapters.contains(where: { $0.id == explicit }) {
                failure = .chapterNotFound(explicit)
                return
            }
            snapshot = resolved
            return
        }
        if let explicit = request.chapterID {
            guard resolved.chapters.contains(where: { $0.id == explicit }) else {
                failure = .chapterNotFound(explicit)
                return
            }
            snapshot = resolved
            deliver(snapshot: resolved, chapterID: explicit, intent: request.intent)
            return
        }
        guard let first = resolved.chapters.first else {
            failure = .noChapters
            return
        }
        let resumed = resolved.resumeChapterID.flatMap { id in
            resolved.chapters.contains(where: { $0.id == id }) ? id : nil
        }
        snapshot = resolved
        deliver(snapshot: resolved, chapterID: resumed ?? first.id, intent: request.intent)
    }

    private func deliver(snapshot: ParkRustDetailSnapshot, chapterID: String, intent: ParkOpenIntent) {
        let target = ParkRustDetailDestination.target(
            route: route, chapterID: chapterID, intent: intent, snapshot: snapshot)
        destination = show(target)
    }
}
