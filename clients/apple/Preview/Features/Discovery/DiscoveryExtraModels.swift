import Combine
import Foundation

@MainActor
public final class DiscoveryChartModel: ObservableObject {
    public let chartSites: [DiscoverySite]
    @Published public var selectedSiteKey: String = ""
    @Published public var selectedChartID: String = ""
    @Published public private(set) var works: [DiscoveryWork] = []
    @Published public private(set) var isLoading = false
    @Published public private(set) var failed = false

    private let provider: any DiscoverySearchProvider
    private var token = 0
    private var task: Task<Void, Never>?
    private var started = false

    public init(sites: [DiscoverySite], provider: any DiscoverySearchProvider) {
        self.chartSites = sites.filter { !$0.charts.isEmpty }
        self.provider = provider
        if let first = chartSites.first {
            selectedSiteKey = first.key
            selectedChartID = first.charts.first?.id ?? ""
        }
    }

    deinit {
        task?.cancel()
    }

    public var selectedSite: DiscoverySite? {
        chartSites.first(where: { $0.key == selectedSiteKey })
    }

    public func loadIfNeeded() {
        guard !started, !selectedSiteKey.isEmpty else { return }
        started = true
        load()
    }

    public func selectSite(_ site: DiscoverySite) {
        guard site.key != selectedSiteKey || selectedChartID.isEmpty else { return }
        selectedSiteKey = site.key
        selectedChartID = site.charts.first?.id ?? ""
        started = true
        load()
    }

    public func selectChart(_ chart: DiscoveryChart) {
        guard chart.id != selectedChartID else { return }
        selectedChartID = chart.id
        started = true
        load()
    }

    public func retry() {
        load()
    }

    private func load() {
        guard let site = selectedSite, !selectedChartID.isEmpty else { return }
        let chartID = selectedChartID
        token += 1
        let current = token
        task?.cancel()
        isLoading = true
        failed = false
        works = []
        let provider = self.provider
        task = Task { [weak self] in
            let outcome: Result<[DiscoveryWork], Error>
            do {
                outcome = .success(try await provider.chart(site: site, chartID: chartID))
            } catch {
                outcome = .failure(error)
            }
            guard !Task.isCancelled else { return }
            self?.apply(outcome, token: current)
        }
    }

    private func apply(_ outcome: Result<[DiscoveryWork], Error>, token: Int) {
        guard token == self.token else { return }
        isLoading = false
        switch outcome {
        case .success(let items):
            works = items
            failed = false
        case .failure:
            works = []
            failed = true
        }
    }
}

public struct DiscoveryReferenceSection: Identifiable, Equatable, Sendable {
    public let site: DiscoverySite
    public var works: [DiscoveryWork]
    public var busy: Bool
    public var failed: Bool
    public var loaded: Bool

    public var id: String { site.key }
}

@MainActor
public final class DiscoveryReferenceModel: ObservableObject {
    public let referenceSites: [DiscoverySite]
    @Published public private(set) var sections: [DiscoveryReferenceSection] = []
    @Published public private(set) var hasSubmitted = false
    @Published public private(set) var committedQuery = ""

    private let provider: any DiscoverySearchProvider
    private var epoch = 0
    private var tasks: [String: Task<Void, Never>] = [:]

    public init(sites: [DiscoverySite], provider: any DiscoverySearchProvider) {
        self.referenceSites = sites.filter { $0.isInstalled && $0.supportsReferenceSearch }
        self.provider = provider
    }

    deinit {
        tasks.values.forEach { $0.cancel() }
    }

    public var isSearching: Bool {
        sections.contains(where: \.busy)
    }

    public var hasResults: Bool {
        sections.contains(where: { !$0.works.isEmpty })
    }

    public var allFailed: Bool {
        !sections.isEmpty && sections.allSatisfy(\.failed)
    }

    public var isFinishedEmpty: Bool {
        hasSubmitted && !sections.isEmpty && !isSearching && !allFailed && sections.allSatisfy { $0.loaded && $0.works.isEmpty }
    }

    public func submit(_ rawQuery: String) {
        let text = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        epoch += 1
        cancelTasks()
        committedQuery = text
        hasSubmitted = true
        sections = referenceSites.map { DiscoveryReferenceSection(site: $0, works: [], busy: true, failed: false, loaded: false) }
        let currentEpoch = epoch
        for site in referenceSites {
            schedule(site: site, query: text, epoch: currentEpoch)
        }
    }

    public func clear() {
        epoch += 1
        cancelTasks()
        committedQuery = ""
        hasSubmitted = false
        sections = []
    }

    public func close() {
        clear()
    }

    public func retryFailed() {
        guard hasSubmitted, !committedQuery.isEmpty else { return }
        let query = committedQuery
        let currentEpoch = epoch
        for index in sections.indices where sections[index].failed && !sections[index].busy {
            sections[index].failed = false
            sections[index].busy = true
            schedule(site: sections[index].site, query: query, epoch: currentEpoch)
        }
    }

    private func schedule(site: DiscoverySite, query: String, epoch: Int) {
        let siteKey = site.key
        let provider = self.provider
        tasks[siteKey]?.cancel()
        tasks[siteKey] = Task { [weak self] in
            let outcome: Result<[DiscoveryWork], Error>
            do {
                outcome = .success(try await provider.searchReferences(site: site, query: query))
            } catch {
                outcome = .failure(error)
            }
            guard !Task.isCancelled else { return }
            self?.apply(outcome, siteKey: siteKey, epoch: epoch)
        }
    }

    private func apply(_ outcome: Result<[DiscoveryWork], Error>, siteKey: String, epoch: Int) {
        guard epoch == self.epoch,
              let index = sections.firstIndex(where: { $0.site.key == siteKey }) else { return }
        tasks[siteKey] = nil
        sections[index].busy = false
        sections[index].loaded = true
        switch outcome {
        case .success(let works):
            sections[index].works = works.filter { $0.kind == .reference }
            sections[index].failed = false
        case .failure:
            sections[index].failed = true
        }
    }

    private func cancelTasks() {
        tasks.values.forEach { $0.cancel() }
        tasks.removeAll()
    }
}
