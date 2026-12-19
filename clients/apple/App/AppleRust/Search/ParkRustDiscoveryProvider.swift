import Foundation
import ParkCore

enum ParkRustDiscoveryError: Error {
    case unavailable
    case failed
}

/// 把正式内核的单站搜索接到演示搜索协议上。
/// 每个站点独立持有一个 AggregateSearch：范围来自 ParkCore、游标与取消由它负责；
/// 逐站任务和 epoch 仍在 DiscoverySearchModel，失败节点不会挡住别的节点翻页。
actor ParkRustDiscoveryProvider: DiscoverySearchProvider, DiscoverySearchCancelling {
    private enum LaneOutcome: Sendable {
        case page(DiscoverySearchPage)
        case failed
        case cancelled
    }

    private struct Waiter {
        let page: Int
        let continuation: AsyncStream<LaneOutcome>.Continuation
    }

    private struct Lane {
        let site: DiscoverySite
        let query: String
        let generation: Int
        let batch: AggregateSearch
        var started = false
        var currentPage = 0
        var itemsCount = 0
        var pages: [Int: DiscoverySearchPage] = [:]
        var requestedPage: Int?
        var waiters: [UUID: Waiter] = [:]
        var consumer: Task<Void, Never>?
    }

    private let session: ProgressSession
    private let library: SourceLibrary
    private let excluded: Set<String>
    private var lanes: [String: Lane] = [:]
    private var generation = 0

    init(session: ProgressSession, library: SourceLibrary, excluded: Set<String>) {
        self.session = session
        self.library = library
        self.excluded = excluded
    }

    func search(site: DiscoverySite, query: String, page: Int) async throws -> DiscoverySearchPage {
        try Task.checkCancellation()
        let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty, page > 0 else {
            throw ParkRustDiscoveryError.unavailable
        }
        guard !excluded.contains(site.key) else { throw ParkRustDiscoveryError.unavailable }

        if let lane = lanes[site.key] {
            if lane.query != word || page == 1 {
                await resetLane(site.key)
            } else if let cached = lane.pages[page] {
                return cached
            } else if page < lane.currentPage || page > lane.currentPage + 1 {
                throw ParkRustDiscoveryError.failed
            }
        } else if page > 1 {
            throw ParkRustDiscoveryError.failed
        }

        var lane: Lane
        if let existing = lanes[site.key], existing.query == word, page > 1 {
            lane = existing
        } else {
            let scope = try await session.searchScope(library, preferred: site.key)
            try Task.checkCancellation()
            guard scope.sites.contains(where: { $0.key == site.key }) else {
                throw ParkRustDiscoveryError.unavailable
            }
            if let existing = lanes[site.key], existing.query == word, page > 1 {
                lane = existing
            } else {
                if lanes[site.key] != nil { await resetLane(site.key) }
                generation += 1
                let batch = AggregateSearch(
                    session: session,
                    library: library,
                    keyword: word,
                    scope: scope
                )
                let currentGeneration = generation
                var fresh = Lane(site: site, query: word, generation: currentGeneration, batch: batch)
                fresh.consumer = Task { [weak self] in
                    await self?.consume(siteKey: site.key, generation: currentGeneration, batch: batch, site: site)
                }
                lanes[site.key] = fresh
                lane = fresh
            }
        }
        guard lane.query == word else { throw ParkRustDiscoveryError.failed }
        if page > lane.currentPage, let previous = lane.pages[lane.currentPage], !previous.hasNext {
            throw ParkRustDiscoveryError.unavailable
        }

        let waiterID = UUID()
        let (stream, continuation) = AsyncStream<LaneOutcome>.makeStream(bufferingPolicy: .unbounded)
        lane.waiters[waiterID] = Waiter(page: page, continuation: continuation)
        lanes[site.key] = lane
        let laneGeneration = lane.generation

        if page == 1 && lane.currentPage == 0 && !lane.started {
            lane.started = true
            lane.requestedPage = 1
            lanes[site.key] = lane
            await batch(of: lane).start()
        } else if page == lane.currentPage + 1 && lane.requestedPage == nil {
            lane.requestedPage = page
            lanes[site.key] = lane
            await batch(of: lane).more(site: site.key)
        } else if page <= lane.currentPage, let cached = lane.pages[page] {
            lane.waiters.removeValue(forKey: waiterID)
            lanes[site.key] = lane
            continuation.yield(.page(cached))
            continuation.finish()
        }
        guard lanes[site.key]?.generation == laneGeneration else { throw CancellationError() }

        do {
            return try await withTaskCancellationHandler {
                for await outcome in stream {
                    try Task.checkCancellation()
                    switch outcome {
                    case .page(let value): return value
                    case .failed: throw ParkRustDiscoveryError.failed
                    case .cancelled: throw CancellationError()
                    }
                }
                throw CancellationError()
            } onCancel: {
                Task { await self.cancelWaiter(siteKey: site.key, id: waiterID) }
            }
        } catch {
            await cancelWaiter(siteKey: site.key, id: waiterID)
            throw error
        }
    }

    func browse(site: DiscoverySite, categoryID: String, filters: [String: String], page: Int) async throws -> DiscoverySearchPage {
        throw ParkRustDiscoveryError.unavailable
    }

    func chart(site: DiscoverySite, chartID: String) async throws -> [DiscoveryWork] {
        throw ParkRustDiscoveryError.unavailable
    }

    func searchReferences(site: DiscoverySite, query: String) async throws -> [DiscoveryWork] {
        throw ParkRustDiscoveryError.unavailable
    }

    func cancelPending() async {
        let active = lanes
        lanes.removeAll()
        for (key, lane) in active {
            finishAllWaiters(of: lane, with: .cancelled)
            lane.consumer?.cancel()
            await lane.batch.close()
            _ = key
        }
    }

    private func batch(of lane: Lane) -> AggregateSearch { lane.batch }

    private func consume(siteKey: String, generation: Int, batch: AggregateSearch, site: DiscoverySite) async {
        for await snapshot in batch.updates {
            guard !Task.isCancelled else { return }
            guard let row = snapshot.first(where: { $0.id == siteKey }),
                  var lane = lanes[siteKey], lane.generation == generation else { continue }
            guard !row.busy else { continue }

            if let error = row.error {
                _ = error
                lane.requestedPage = nil
                lanes[siteKey] = lane
                failWaiters(siteKey: siteKey, generation: generation)
                continue
            }
            guard row.page > lane.currentPage else { continue }

            let added = Array(row.items.dropFirst(lane.itemsCount))
            lane.itemsCount = row.items.count
            let result = DiscoverySearchPage(
                items: added.map { mapWork($0, site: site) },
                hasNext: row.hasNext,
                total: row.total
            )
            lane.pages[row.page] = result
            lane.currentPage = row.page
            lane.requestedPage = nil
            lanes[siteKey] = lane
            resumeReadyWaiters(siteKey: siteKey, generation: generation)
        }

        guard var lane = lanes[siteKey], lane.generation == generation else { return }
        finishAllWaiters(of: lane, with: .cancelled)
        lane.waiters = [:]
        lane.requestedPage = nil
        lanes[siteKey] = lane
    }

    private func resumeReadyWaiters(siteKey: String, generation: Int) {
        guard var lane = lanes[siteKey], lane.generation == generation else { return }
        for (id, waiter) in lane.waiters where lane.pages[waiter.page] != nil {
            guard let result = lane.pages[waiter.page] else { continue }
            lane.waiters.removeValue(forKey: id)
            waiter.continuation.yield(.page(result))
            waiter.continuation.finish()
        }
        lanes[siteKey] = lane
    }

    private func failWaiters(siteKey: String, generation: Int) {
        guard var lane = lanes[siteKey], lane.generation == generation else { return }
        let requested = lane.requestedPage
        let current = lane.currentPage
        let waiting = lane.waiters.filter { id, waiter in
            if let requested { return waiter.page == requested }
            return waiter.page > current
        }
        for (id, waiter) in waiting {
            lane.waiters.removeValue(forKey: id)
            waiter.continuation.yield(.failed)
            waiter.continuation.finish()
        }
        lanes[siteKey] = lane
    }

    private func finishAllWaiters(of lane: Lane, with outcome: LaneOutcome) {
        for waiter in lane.waiters.values {
            waiter.continuation.yield(outcome)
            waiter.continuation.finish()
        }
    }

    private func cancelWaiter(siteKey: String, id: UUID) async {
        guard var lane = lanes[siteKey], let waiter = lane.waiters.removeValue(forKey: id) else { return }
        lanes[siteKey] = lane
        waiter.continuation.yield(.cancelled)
        waiter.continuation.finish()
        if lane.currentPage == 0, lane.waiters.isEmpty {
            let currentGeneration = lane.generation
            Task { await self.abortFirstPage(siteKey: siteKey, generation: currentGeneration) }
        }
    }

    private func abortFirstPage(siteKey: String, generation: Int) async {
        guard let lane = lanes[siteKey], lane.generation == generation,
              lane.currentPage == 0, lane.waiters.isEmpty else { return }
        await resetLane(siteKey)
    }

    private func resetLane(_ siteKey: String) async {
        guard let lane = lanes.removeValue(forKey: siteKey) else { return }
        finishAllWaiters(of: lane, with: .cancelled)
        lane.consumer?.cancel()
        await lane.batch.close()
    }

    private func mapWork(_ work: SiteWork, site: DiscoverySite) -> DiscoveryWork {
        let detail = work.authors?.joined(separator: " · ")
        return DiscoveryWork(
            siteKey: site.key,
            workID: work.id,
            title: work.title,
            kind: site.mediaType,
            durationText: work.duration,
            episodeCount: work.chapters?.count,
            isPreviewOnly: work.onlyPreviews,
            detailText: detail?.isEmpty == true ? work.subtitle : (detail ?? work.subtitle),
            coverTint: tint(siteKey: site.key, workID: work.id)
        )
    }

    private func tint(siteKey: String, workID: String) -> Int {
        var total = 0
        for scalar in (siteKey + "|" + workID).unicodeScalars {
            total = total &* 31 &+ Int(scalar.value)
        }
        return total & 0x7fff_ffff % 6
    }
}
