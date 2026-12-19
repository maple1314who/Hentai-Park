import SwiftUI
import ParkCore

/// 03 号入口：正式宿主把新「搜索」栏接到这里。
/// 只从 ParkRustContext 取内核、站点库、语言、打开与返回能力，不碰壳层或其它会话文件。
@MainActor
enum ParkRustSearch {
    static func page(_ c: ParkRustContext) -> AnyView {
        AnyView(ParkRustSearchPage(context: c))
    }
}

enum ParkRustSearchMapping {
    /// 演示搜索模型只有四类内容；真实站点的其它可搜内容留在「全部」混排，不进入「搜视频」。
    static func discoveryKind(for site: InstalledSite) -> DiscoveryContentKind {
        switch site.mediaType {
        case "video": return .video
        case "novel": return .novel
        case "comic", "image", "gallery": return .image
        default: return .image
        }
    }

    static func discoverySite(_ site: InstalledSite, excluded: Bool) -> DiscoverySite {
        DiscoverySite(
            key: site.key,
            name: site.name ?? site.key,
            mediaType: discoveryKind(for: site),
            category: site.category ?? "",
            isInstalled: true,
            supportsSearch: site.search == true,
            isBrowsable: site.isBrowsableSite,
            supportsReferenceSearch: false,
            isExcludedByUser: excluded,
            categories: [],
            charts: []
        )
    }

    /// 打开身份取来源插件真实类型，不用标题或展示图标兜底。
    static func parkKind(for site: InstalledSite) -> ParkContentKind {
        switch site.mediaType {
        case "video": return site.category == "live" ? .live : .video
        case "comic": return .comic
        case "novel": return .novel
        case "image", "gallery": return .image
        case "voice": return .audio
        case "game": return .game
        case "article": return .article
        case "post": return .post
        case "tavern": return .tavern
        default: return .article
        }
    }

    static func fallbackKind(for kind: DiscoveryContentKind) -> ParkContentKind {
        switch kind {
        case .video: return .video
        case .novel: return .novel
        case .image: return .image
        case .reference: return .article
        }
    }

    static func route(for request: DiscoveryOpenRequest, kind: ParkContentKind) -> ParkRustRoute {
        ParkRustRoute(
            request: ParkOpenRequest(
                content: ParkContentRef(source: request.source, workID: request.workID, kind: kind),
                intent: .detail
            ),
            access: .normal
        )
    }
}

@MainActor
final class ParkRustSearchController: ObservableObject {
    enum Phase: Equatable { case loading, failed, ready }

    /// 真实站点请求不用演示工程的 1.5 秒演示超时。
    static let requestTimeout: TimeInterval = 30

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var loadToken = 0
    private(set) var searchModel: DiscoverySearchModel?

    private let session: ProgressSession
    private let sources: SourceLibrary?
    private let open: @MainActor (ParkRustRoute) -> Void
    private var parkKinds: [String: ParkContentKind] = [:]
    private var provider: ParkRustDiscoveryProvider?

    init(context: ParkRustContext) {
        self.session = context.session
        self.sources = context.sources
        self.open = context.open
    }

    func load() async {
        guard phase == .loading else { return }
        guard let library = sources else {
            phase = .failed
            return
        }
        do {
            let scope = try await session.searchScope(library)
            try Task.checkCancellation()
            var sites: [DiscoverySite] = []
            var kinds: [String: ParkContentKind] = [:]
            for site in scope.sites {
                sites.append(ParkRustSearchMapping.discoverySite(site, excluded: scope.excluded.contains(site.key)))
                kinds[site.key] = ParkRustSearchMapping.parkKind(for: site)
            }
            let searchProvider = ParkRustDiscoveryProvider(
                session: session,
                library: library,
                excluded: scope.excluded
            )
            let model = DiscoverySearchModel(
                sites: sites,
                provider: searchProvider,
                requestTimeout: Self.requestTimeout
            )
            guard !Task.isCancelled else { return }
            provider = searchProvider
            parkKinds = kinds
            searchModel = model
            phase = .ready
        } catch {
            if !Task.isCancelled { phase = .failed }
        }
    }

    func retry() {
        phase = .loading
        searchModel = nil
        provider = nil
        parkKinds = [:]
        loadToken += 1
    }

    func openCard(_ request: DiscoveryOpenRequest) {
        let kind = parkKinds[request.source] ?? ParkRustSearchMapping.fallbackKind(for: request.kind)
        open(ParkRustSearchMapping.route(for: request, kind: kind))
    }
}

@MainActor
struct ParkRustSearchPage: View {
    @StateObject private var controller: ParkRustSearchController
    private let tr: (String) -> String
    private let searchTr: (String) -> String

    init(context: ParkRustContext) {
        _controller = StateObject(wrappedValue: ParkRustSearchController(context: context))
        self.tr = context.tr
        let copy = DiscoveryCopy(language: context.locale)
        self.searchTr = discoveryTranslator(host: context.tr, copy: copy)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("搜索"))
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(DiscoveryTheme.ink)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 4)
            Divider().overlay(DiscoveryTheme.line)
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(DiscoveryTheme.paper.ignoresSafeArea())
        .task(id: controller.loadToken) { await controller.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch controller.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed:
            VStack(spacing: 12) {
                DiscoveryStatusRow(
                    systemImage: "exclamationmark.triangle",
                    text: tr("站点加载失败，请重试")
                )
                DiscoveryFooterButton(tr("重试"), systemImage: "arrow.clockwise", identifier: "park-rust-search-retry") {
                    controller.retry()
                }
            }
            .padding(16)
        case .ready:
            if let model = controller.searchModel {
                DiscoverySearchView(
                    model: model,
                    showsDemoKeywords: false,
                    tr: searchTr
                ) { controller.openCard($0) }
            }
        }
    }
}
