import SwiftUI

public struct DiscoveryBrowseView: View {
    @ObservedObject private var model: DiscoverySiteBrowseModel
    private let sites: [DiscoverySite]
    private let tr: (String) -> String
    private let onOpen: (DiscoveryOpenRequest) -> Void

    public init(
        model: DiscoverySiteBrowseModel,
        sites: [DiscoverySite],
        tr: @escaping (String) -> String,
        onOpen: @escaping (DiscoveryOpenRequest) -> Void
    ) {
        self.model = model
        self.sites = sites
        self.tr = tr
        self.onOpen = onOpen
    }

    public var body: some View {
        if let key = model.selectedSiteKey,
           let site = sites.first(where: { $0.key == key }) {
            siteDetail(site)
        } else {
            siteList
        }
    }

    private var siteList: some View {
        let browsable = sites.filter(\.isBrowsable)
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("按站点自己的分类与筛选浏览"))
                    .font(.subheadline)
                    .foregroundStyle(DiscoveryTheme.muted)
                if browsable.isEmpty {
                    DiscoveryStatusRow(systemImage: "tray", text: tr("没有可浏览的站点"))
                } else {
                    ForEach(browsable) { site in
                        Button {
                            model.openSite(site)
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10).fill(DiscoveryTheme.gradient(for: site.key.count))
                                    Image(systemName: site.mediaType.symbol)
                                        .foregroundStyle(Color.white.opacity(0.85))
                                }
                                .frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(site.name)
                                        .font(.headline)
                                        .foregroundStyle(DiscoveryTheme.ink)
                                    Text(tr(site.mediaType.labelKey))
                                        .font(.caption)
                                        .foregroundStyle(DiscoveryTheme.muted)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(DiscoveryTheme.muted)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 14).fill(DiscoveryTheme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(DiscoveryTheme.line, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("discovery-site-\(site.key)")
                    }
                }
            }
            .padding(16)
        }
    }

    private func siteDetail(_ site: DiscoverySite) -> some View {
        let state = model.state(for: site.key)
        let categoryID = state?.selectedCategoryID ?? ""
        let category = site.categories.first(where: { $0.id == categoryID })
        let selections = state?.selectionsByCategory[categoryID] ?? [:]
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    DiscoveryBackButton(title: tr("返回")) {
                        model.closeSite()
                    }
                    Text(site.name)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(DiscoveryTheme.ink)
                    Spacer()
                    Text(tr(site.mediaType.labelKey))
                        .font(.caption)
                        .foregroundStyle(DiscoveryTheme.muted)
                }
                if !site.categories.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(site.categories) { categoryItem in
                                DiscoveryChip(
                                    categoryItem.title,
                                    selected: categoryItem.id == categoryID,
                                    identifier: "discovery-category-\(categoryItem.id)"
                                ) {
                                    model.selectCategory(siteKey: site.key, categoryID: categoryItem.id)
                                }
                            }
                        }
                    }
                }
                if let category = category, !category.filters.isEmpty {
                    filterSection(site: site, category: category, selections: selections)
                }
                resultsSection(site: site, state: state)
            }
            .padding(16)
        }
    }

    private func filterSection(site: DiscoverySite, category: DiscoveryCategory, selections: [String: String]) -> some View {
        let hasActive = category.filters.contains { filter in
            let current = selections[filter.id] ?? ""
            return !current.isEmpty && current != "all"
        }
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(tr("筛选"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DiscoveryTheme.muted)
                Spacer()
                if hasActive {
                    Button {
                        model.resetFilters(siteKey: site.key)
                    } label: {
                        Text(tr("重置筛选"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DiscoveryTheme.accent)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("discovery-reset-filters")
                }
            }
            ForEach(category.filters) { filter in
                VStack(alignment: .leading, spacing: 4) {
                    Text(filter.title)
                        .font(.caption)
                        .foregroundStyle(DiscoveryTheme.muted)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(filter.visibleOptions(selection: selections)) { option in
                                let selected = (selections[filter.id] ?? "all") == option.id
                                DiscoveryChip(
                                    option.title,
                                    selected: selected,
                                    identifier: "discovery-filter-\(filter.id)-\(option.id)"
                                ) {
                                    model.selectFilter(siteKey: site.key, filterID: filter.id, optionID: option.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func resultsSection(site: DiscoverySite, state: DiscoverySiteBrowseState?) -> some View {
        switch state?.phase ?? .idle {
        case .idle, .loading:
            HStack {
                ProgressView()
                Spacer()
            }
            .frame(minHeight: 44)
        case .failed:
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("加载失败"))
                    .font(.subheadline)
                    .foregroundStyle(DiscoveryTheme.muted)
                DiscoveryFooterButton(
                    tr("重试"),
                    systemImage: "arrow.clockwise",
                    identifier: "discovery-browse-retry"
                ) {
                    model.retry(siteKey: site.key)
                }
            }
        case .loaded(let works):
            if works.isEmpty {
                DiscoveryStatusRow(systemImage: "tray", text: tr("换个关键词或筛选条件试试"))
            } else if site.mediaType == .novel {
                LazyVStack(spacing: 8) {
                    ForEach(works) { work in
                        DiscoveryWorkRow(
                            work: work,
                            tr: tr,
                            identifier: "discovery-browse-hit-\(work.siteKey)-\(work.workID)",
                            onOpen: onOpen
                        )
                    }
                }
            } else {
                DiscoveryWorkGrid(
                    works: works,
                    tr: tr,
                    identifierPrefix: "discovery-browse-hit",
                    onOpen: onOpen
                )
            }
        }
    }
}
