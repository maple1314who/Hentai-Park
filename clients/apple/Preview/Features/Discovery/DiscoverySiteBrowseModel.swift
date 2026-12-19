import Combine
import Foundation

public enum DiscoveryBrowsePhase: Equatable, Sendable {
    case idle
    case loading
    case loaded([DiscoveryWork])
    case failed
}

public struct DiscoverySiteBrowseState: Equatable, Sendable {
    public var selectedCategoryID: String
    public var selectionsByCategory: [String: [String: String]]
    public var phase: DiscoveryBrowsePhase
    public var requestToken: Int

    public init(
        selectedCategoryID: String,
        selectionsByCategory: [String: [String: String]] = [:],
        phase: DiscoveryBrowsePhase = .idle,
        requestToken: Int = 0
    ) {
        self.selectedCategoryID = selectedCategoryID
        self.selectionsByCategory = selectionsByCategory
        self.phase = phase
        self.requestToken = requestToken
    }
}

/// 按站浏览的状态所有者：分类、依赖筛选、结果与请求序号都属于站点自身。
/// 不提供跨站通用分类；筛选可见性完全由站点声明。
@MainActor
public final class DiscoverySiteBrowseModel: ObservableObject {
    @Published public private(set) var selectedSiteKey: String?
    @Published public private(set) var states: [String: DiscoverySiteBrowseState] = [:]

    private let sites: [DiscoverySite]
    private let provider: any DiscoverySearchProvider
    private var tasks: [String: Task<Void, Never>] = [:]

    public init(sites: [DiscoverySite], provider: any DiscoverySearchProvider) {
        self.sites = sites
        self.provider = provider
    }

    deinit {
        tasks.values.forEach { $0.cancel() }
    }

    public func site(for key: String) -> DiscoverySite? {
        sites.first(where: { $0.key == key })
    }

    public func state(for siteKey: String) -> DiscoverySiteBrowseState? {
        states[siteKey]
    }

    public func openSite(_ site: DiscoverySite) {
        guard site.isBrowsable else { return }
        if states[site.key] == nil {
            var selections: [String: [String: String]] = [:]
            for category in site.categories {
                selections[category.id] = defaultSelections(for: category)
            }
            states[site.key] = DiscoverySiteBrowseState(
                selectedCategoryID: site.categories.first?.id ?? "",
                selectionsByCategory: selections,
                phase: .idle
            )
        }
        selectedSiteKey = site.key
        if states[site.key]?.phase == .idle {
            load(siteKey: site.key)
        }
    }

    public func closeSite() {
        selectedSiteKey = nil
    }

    public func selectCategory(siteKey: String, categoryID: String) {
        guard let site = site(for: siteKey),
              let category = site.categories.first(where: { $0.id == categoryID }),
              var state = states[siteKey] else { return }
        if state.selectedCategoryID == categoryID, state.phase != .failed {
            return
        }
        state.selectedCategoryID = categoryID
        if let saved = state.selectionsByCategory[categoryID] {
            state.selectionsByCategory[categoryID] = normalize(selections: saved, for: category)
        } else {
            state.selectionsByCategory[categoryID] = defaultSelections(for: category)
        }
        states[siteKey] = state
        load(siteKey: siteKey)
    }

    public func selectFilter(siteKey: String, filterID: String, optionID: String) {
        guard let site = site(for: siteKey),
              var state = states[siteKey],
              let category = site.categories.first(where: { $0.id == state.selectedCategoryID }),
              let filter = category.filters.first(where: { $0.id == filterID }) else { return }
        let previous = state.selectionsByCategory[category.id] ?? defaultSelections(for: category)
        let visible = filter.visibleOptions(selection: previous)
        guard visible.contains(where: { $0.id == optionID }) else { return }
        var selections = previous
        selections[filterID] = optionID
        selections = normalize(selections: selections, for: category)
        guard selections != previous else { return }
        state.selectionsByCategory[category.id] = selections
        states[siteKey] = state
        load(siteKey: siteKey)
    }

    public func resetFilters(siteKey: String) {
        guard let site = site(for: siteKey),
              var state = states[siteKey],
              let category = site.categories.first(where: { $0.id == state.selectedCategoryID }) else { return }
        let defaults = defaultSelections(for: category)
        guard state.selectionsByCategory[category.id] != defaults else { return }
        state.selectionsByCategory[category.id] = defaults
        states[siteKey] = state
        load(siteKey: siteKey)
    }

    public func retry(siteKey: String) {
        load(siteKey: siteKey)
    }

    private func defaultSelections(for category: DiscoveryCategory) -> [String: String] {
        var selections: [String: String] = [:]
        for filter in category.filters {
            selections[filter.id] = filter.defaultValue(selection: selections)
        }
        return selections
    }

    /// 按站点声明的依赖关系归一化：上级变化后，不再可见的下级选项回落到默认值。
    private func normalize(selections: [String: String], for category: DiscoveryCategory) -> [String: String] {
        guard !category.filters.isEmpty else { return [:] }
        var result: [String: String] = [:]
        for _ in 0..<max(1, category.filters.count) {
            for filter in category.filters {
                let options = filter.visibleOptions(selection: result)
                if let current = selections[filter.id],
                   options.contains(where: { $0.id == current }) {
                    result[filter.id] = current
                } else {
                    result[filter.id] = filter.defaultValue(selection: result)
                }
            }
        }
        return result
    }

    private func load(siteKey: String) {
        guard let site = site(for: siteKey),
              var state = states[siteKey] else { return }
        let selections = state.selectionsByCategory[state.selectedCategoryID] ?? [:]
        let categoryID = state.selectedCategoryID
        state.requestToken += 1
        let token = state.requestToken
        state.phase = .loading
        states[siteKey] = state
        tasks[siteKey]?.cancel()
        let provider = self.provider
        tasks[siteKey] = Task { [weak self] in
            let outcome: Result<DiscoverySearchPage, Error>
            do {
                outcome = .success(try await provider.browse(site: site, categoryID: categoryID, filters: selections, page: 1))
            } catch {
                outcome = .failure(error)
            }
            guard !Task.isCancelled else { return }
            self?.applyBrowse(outcome, siteKey: siteKey, token: token)
        }
    }

    private func applyBrowse(_ outcome: Result<DiscoverySearchPage, Error>, siteKey: String, token: Int) {
        guard var state = states[siteKey], state.requestToken == token else { return }
        switch outcome {
        case .success(let page):
            state.phase = .loaded(page.items)
        case .failure:
            state.phase = .failed
        }
        states[siteKey] = state
    }
}
