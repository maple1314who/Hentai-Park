import SwiftUI

/// 发现与搜索的对外入口视图：聚合搜索、按站浏览、榜单、资料检索。
/// 接收站点能力与演示/真实提供器；点击作品时只发出打开回调，不创建播放器。
public struct DiscoveryFeatureView: View {
    public enum Tab: String, CaseIterable, Sendable {
        case search
        case browse
        case charts
        case reference
    }

    @StateObject private var searchModel: DiscoverySearchModel
    @StateObject private var browseModel: DiscoverySiteBrowseModel
    @StateObject private var chartModel: DiscoveryChartModel
    @StateObject private var referenceModel: DiscoveryReferenceModel
    private let sites: [DiscoverySite]
    private let tr: (String) -> String
    private let onOpen: (DiscoveryOpenRequest) -> Void
    @State private var tab: Tab = .search

    public init(
        sites: [DiscoverySite],
        provider: any DiscoverySearchProvider,
        requestTimeout: TimeInterval = 1.5,
        tr: @escaping (String) -> String,
        onOpen: @escaping (DiscoveryOpenRequest) -> Void
    ) {
        self.sites = sites
        self.tr = tr
        self.onOpen = onOpen
        _searchModel = StateObject(wrappedValue: DiscoverySearchModel(sites: sites, provider: provider, requestTimeout: requestTimeout))
        _browseModel = StateObject(wrappedValue: DiscoverySiteBrowseModel(sites: sites, provider: provider))
        _chartModel = StateObject(wrappedValue: DiscoveryChartModel(sites: sites, provider: provider))
        _referenceModel = StateObject(wrappedValue: DiscoveryReferenceModel(sites: sites, provider: provider))
    }

    public init(
        demo: DiscoveryDemoEnvironment,
        requestTimeout: TimeInterval = 1.5,
        tr: @escaping (String) -> String,
        onOpen: @escaping (DiscoveryOpenRequest) -> Void
    ) {
        self.init(sites: demo.sites, provider: demo.provider, requestTimeout: requestTimeout, tr: tr, onOpen: onOpen)
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            tabBar
            Divider().overlay(DiscoveryTheme.line)
            Group {
                switch tab {
                case .search:
                    DiscoverySearchView(model: searchModel, tr: tr, onOpen: onOpen)
                case .browse:
                    DiscoveryBrowseView(model: browseModel, sites: sites, tr: tr, onOpen: onOpen)
                case .charts:
                    DiscoveryChartView(model: chartModel, tr: tr, onOpen: onOpen)
                case .reference:
                    DiscoveryReferenceView(model: referenceModel, tr: tr, onOpen: onOpen)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background(DiscoveryTheme.paper.ignoresSafeArea())
        .onDisappear { referenceModel.close() }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(tr("发现"))
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(DiscoveryTheme.ink)
            Spacer()
            Text(tr("演示数据"))
                .font(.caption.weight(.medium))
                .foregroundStyle(DiscoveryTheme.accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(DiscoveryTheme.accentSoft))
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                tabChip(.search, title: tr("跨站搜索"), identifier: "discovery-tab-search")
                tabChip(.browse, title: tr("按站浏览"), identifier: "discovery-tab-browse")
                tabChip(.charts, title: tr("榜单"), identifier: "discovery-tab-charts")
                tabChip(.reference, title: tr("资料检索"), identifier: "discovery-tab-reference")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
    }

    private func tabChip(_ value: Tab, title: String, identifier: String) -> some View {
        DiscoveryChip(title, selected: tab == value, identifier: identifier) {
            tab = value
        }
    }
}
