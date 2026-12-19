import Combine
import Foundation

/// 显式提交或切换已提交词的搜索模式时，递增 epoch 并取消旧任务；
/// 回写前同时校验 epoch、节点 attempt 与当前页，迟到结果不会混入新批次。
/// 单节点超时只把该节点记为失败，不触碰已成功的卡片。
@MainActor
public final class DiscoverySearchModel: ObservableObject {
    @Published public private(set) var cards: [DiscoverySearchCard] = []
    @Published public private(set) var footerState: DiscoverySearchFooterState = .idle
    @Published public private(set) var hasSubmitted = false
    @Published public private(set) var committedQuery = ""
    @Published public private(set) var activeMode: DiscoverySearchMode = .all
    @Published public var draftQuery = ""

    private struct NodeState {
        var busy = false
        var hasNext = false
        var failed = false
        var loadedOnce = false
        var total: Int?
        var nextPage = 1
        var pendingPage = 0
        var attempt = 0

        var canLoadMore: Bool { hasNext && !busy && !failed }
    }

    private let sites: [DiscoverySite]
    private let provider: any DiscoverySearchProvider
    private let cancelling: (any DiscoverySearchCancelling)?
    private let requestTimeout: TimeInterval
    private var epoch = 0
    private var nodeOrder: [String] = []
    private var nodes: [String: NodeState] = [:]
    private var seen: Set<DiscoveryWorkKey> = []
    private var requestTasks: [String: Task<Void, Never>] = [:]
    private var timeoutTasks: [String: Task<Void, Never>] = [:]
    private var lifecycleTask: Task<Void, Never>?

    /// - Parameter requestTimeout: 单节点单页超时。只影响该节点，不中断其它节点。
    public init(
        sites: [DiscoverySite],
        provider: any DiscoverySearchProvider,
        requestTimeout: TimeInterval = 1.5
    ) {
        self.sites = sites
        self.provider = provider
        self.cancelling = provider as? any DiscoverySearchCancelling
        self.requestTimeout = max(0.01, requestTimeout)
    }

    deinit {
        requestTasks.values.forEach { $0.cancel() }
        timeoutTasks.values.forEach { $0.cancel() }
        lifecycleTask?.cancel()
    }

    public var query: String { committedQuery }

    public var failedNodeCount: Int {
        nodes.values.filter(\.failed).count
    }

    /// 分页是独立动作：其他节点失败或仍在搜索时，健康节点也可能有下一页。
    public var canLoadMore: Bool { nodes.values.contains(where: \.canLoadMore) }

    public func selectMode(_ mode: DiscoverySearchMode) {
        guard mode != activeMode else { return }
        activeMode = mode
        if hasSubmitted { startBatch(committedQuery) }
    }

    public func submit(_ rawQuery: String) {
        submit(rawQuery, mode: activeMode)
    }

    /// 非空关键词显式提交；输入变化本身不会触发搜索。
    public func submit(_ rawQuery: String, mode: DiscoverySearchMode) {
        let text = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draftQuery = text
        activeMode = mode
        startBatch(text)
    }

    private func startBatch(_ text: String) {
        epoch += 1
        cancelTasks()
        committedQuery = text
        hasSubmitted = true
        cards = []
        seen = []
        nodes = [:]
        nodeOrder = []

        var keys = Set<String>()
        let eligible = sites.filter { site in
            DiscoverySearchScope.isEligible(site, mode: activeMode) && keys.insert(site.key).inserted
        }
        guard !eligible.isEmpty else {
            footerState = .noNodes
            return
        }

        for site in eligible {
            nodeOrder.append(site.key)
            nodes[site.key] = NodeState()
        }
        footerState = .searching
        let currentEpoch = epoch
        let cancelThenSchedule = { [weak self] in
            guard let self, self.epoch == currentEpoch else { return }
            for site in eligible {
                self.schedule(site: site, page: 1, query: text, epoch: currentEpoch)
            }
        }
        if let cancelling {
            let previous = lifecycleTask
            lifecycleTask = Task {
                await previous?.value
                guard !Task.isCancelled else { return }
                await cancelling.cancelPending()
                guard !Task.isCancelled else { return }
                cancelThenSchedule()
            }
        } else {
            cancelThenSchedule()
        }
    }

    /// 清空当前结果并取消搜索批次；退出搜索页时调用 `close()`。
    public func clear() {
        epoch += 1
        cancelTasks()
        cancelProvider()
        draftQuery = ""
        committedQuery = ""
        hasSubmitted = false
        cards = []
        seen = []
        nodes = [:]
        nodeOrder = []
        footerState = .idle
    }

    public func close() {
        clear()
    }

    /// 只重试失败节点，不清空成功结果，也不改变已有卡片顺序。
    public func retryFailed() {
        guard hasSubmitted, !committedQuery.isEmpty else { return }
        let text = committedQuery
        let currentEpoch = epoch
        var targets: [DiscoverySite] = []
        for key in nodeOrder {
            guard let node = nodes[key], node.failed, !node.busy else { continue }
            if let site = sites.first(where: { $0.key == key }) {
                targets.append(site)
            }
        }
        guard !targets.isEmpty else { return }
        for site in targets {
            let page = nodes[site.key]?.nextPage ?? 1
            schedule(site: site, page: page, query: text, epoch: currentEpoch)
        }
        updateFooter()
    }

    /// 对仍可翻页、非忙、无失败的节点调度下一页；不会为同一节点重复翻页。
    public func loadMore() {
        guard hasSubmitted, !committedQuery.isEmpty else { return }
        var loadable: [String] = []
        for key in nodeOrder {
            guard let node = nodes[key] else { continue }
            if node.canLoadMore {
                loadable.append(key)
            }
        }
        guard !loadable.isEmpty else { return }
        let text = committedQuery
        let currentEpoch = epoch
        for key in loadable {
            guard let site = sites.first(where: { $0.key == key }) else { continue }
            let page = nodes[key]?.nextPage ?? 1
            schedule(site: site, page: page, query: text, epoch: currentEpoch)
        }
        updateFooter()
    }

    private func schedule(site: DiscoverySite, page: Int, query: String, epoch: Int) {
        guard var node = nodes[site.key], !node.busy else { return }
        node.busy = true
        node.failed = false
        node.pendingPage = page
        node.attempt += 1
        nodes[site.key] = node
        let attempt = node.attempt
        let siteKey = site.key

        requestTasks[siteKey]?.cancel()
        timeoutTasks[siteKey]?.cancel()
        let provider = self.provider
        requestTasks[siteKey] = Task { [weak self] in
            let outcome: Result<DiscoverySearchPage, Error>
            do {
                outcome = .success(try await provider.search(site: site, query: query, page: page))
            } catch {
                outcome = .failure(error)
            }
            guard !Task.isCancelled else { return }
            self?.receive(outcome, siteKey: siteKey, page: page, epoch: epoch, attempt: attempt)
        }

        let timeout = requestTimeout
        timeoutTasks[siteKey] = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            } catch {
                return
            }
            self?.timedOut(siteKey: siteKey, epoch: epoch, attempt: attempt)
        }
    }

    private func receive(
        _ outcome: Result<DiscoverySearchPage, Error>,
        siteKey: String,
        page: Int,
        epoch: Int,
        attempt: Int
    ) {
        guard epoch == self.epoch,
              var node = nodes[siteKey],
              node.busy,
              node.attempt == attempt,
              node.pendingPage == page else { return }
        timeoutTasks[siteKey]?.cancel()
        timeoutTasks[siteKey] = nil
        requestTasks[siteKey] = nil
        node.busy = false

        switch outcome {
        case .success(let result):
            node.failed = false
            node.loadedOnce = true
            node.hasNext = result.hasNext
            if let total = result.total { node.total = total }
            node.nextPage = page + 1
            nodes[siteKey] = node
            var appended: [DiscoverySearchCard] = []
            for work in result.items where work.kind != .reference && (activeMode == .all || work.kind == .video) {
                let key = DiscoveryWorkKey(siteKey: siteKey, workID: work.workID)
                if seen.insert(key).inserted {
                    appended.append(DiscoverySearchCard(key: key, work: work))
                }
            }
            if !appended.isEmpty { cards.append(contentsOf: appended) }
        case .failure:
            node.failed = true
            nodes[siteKey] = node
        }
        updateFooter()
    }

    private func timedOut(siteKey: String, epoch: Int, attempt: Int) {
        guard epoch == self.epoch,
              var node = nodes[siteKey],
              node.busy,
              node.attempt == attempt else { return }
        node.busy = false
        node.failed = true
        node.attempt += 1
        nodes[siteKey] = node
        requestTasks[siteKey]?.cancel()
        requestTasks[siteKey] = nil
        timeoutTasks[siteKey] = nil
        updateFooter()
    }

    private func cancelTasks() {
        requestTasks.values.forEach { $0.cancel() }
        timeoutTasks.values.forEach { $0.cancel() }
        requestTasks.removeAll()
        timeoutTasks.removeAll()
    }

    private func cancelProvider() {
        guard let cancelling else { return }
        let previous = lifecycleTask
        lifecycleTask = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            await cancelling.cancelPending()
        }
    }

    private func updateFooter() {
        let all = nodeOrder.compactMap { nodes[$0] }
        guard !all.isEmpty else {
            footerState = .noNodes
            return
        }
        let failed = all.filter(\.failed).count
        if failed == all.count {
            footerState = cards.isEmpty ? .allFailed : .partialFailure
            return
        }
        if failed > 0 {
            footerState = .partialFailure
            return
        }
        if all.contains(where: \.busy) {
            footerState = cards.isEmpty ? .searching : .searchingWithResults
            return
        }
        if canLoadMore {
            footerState = .loadMore
        } else {
            footerState = cards.isEmpty ? .notFound : .idle
        }
    }
}
