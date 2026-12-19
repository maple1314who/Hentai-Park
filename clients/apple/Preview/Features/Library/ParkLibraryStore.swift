import Combine
import Foundation

/// In-memory library state for the preview module.
///
/// This store never reads or writes the real library, download directory, accounts,
/// user defaults, or the network. Every mutation stays in memory until the process exits
/// or `apply(_:)` replaces the snapshot.
@MainActor
final class ParkLibraryStore: ObservableObject {
    @Published private(set) var localFavorites: [ParkLibraryFavorite]
    @Published private(set) var originalFavorites: [ParkLibraryFavorite]
    @Published private(set) var history: [ParkLibraryHistoryItem]
    @Published private(set) var updates: [ParkLibrarySubscriptionUpdate]
    @Published private(set) var subscriptionTargets: [ParkLibrarySubscriptionTarget]
    @Published private(set) var recordings: [ParkLibraryRecording]
    @Published private(set) var offlineWorks: [ParkLibraryOfflineWork]
    @Published private(set) var downloadTasks: [ParkLibraryDownloadTask]
    @Published private(set) var scenario: ParkLibraryDemoScenario

    private let fullSnapshot: ParkLibrarySnapshot

    init(scenario: ParkLibraryDemoScenario = .full, fullSnapshot: ParkLibrarySnapshot = ParkLibraryDemoData.full) {
        self.fullSnapshot = fullSnapshot
        let snapshot = scenario == .full ? fullSnapshot : .empty
        localFavorites = snapshot.localFavorites
        originalFavorites = snapshot.originalFavorites
        history = snapshot.history
        updates = snapshot.updates
        subscriptionTargets = snapshot.subscriptionTargets
        recordings = snapshot.recordings
        offlineWorks = snapshot.offlineWorks
        downloadTasks = snapshot.downloadTasks
        self.scenario = scenario
    }

    // MARK: - Derived state

    var unreadUpdateCount: Int {
        updates.filter(\.isUnread).count
    }

    var updatedWorkCount: Int {
        Set(updates.map(\.work.id)).count
    }

    var availableOfflineCount: Int {
        offlineWorks.filter { $0.availability != .missing }.count
    }

    var missingOfflineCount: Int {
        offlineWorks.filter { $0.availability == .missing }.count
    }

    func count(for section: ParkLibrarySection) -> Int {
        switch section {
        case .favorites: return localFavorites.count + originalFavorites.count
        case .history: return history.count
        case .updates: return updates.count
        case .recordings: return recordings.count
        case .offline: return offlineWorks.count
        case .downloads: return downloadTasks.count
        }
    }

    // MARK: - Demo scenarios

    /// Replaces all in-memory collections with the selected demo snapshot.
    func apply(_ scenario: ParkLibraryDemoScenario) {
        let snapshot = scenario == .full ? fullSnapshot : .empty
        localFavorites = snapshot.localFavorites
        originalFavorites = snapshot.originalFavorites
        history = snapshot.history
        updates = snapshot.updates
        subscriptionTargets = snapshot.subscriptionTargets
        recordings = snapshot.recordings
        offlineWorks = snapshot.offlineWorks
        downloadTasks = snapshot.downloadTasks
        self.scenario = scenario
    }

    // MARK: - Favorites

    /// Removes only the local favorite record. Original-site favorites and downloads are untouched.
    func removeLocalFavorite(id: String) {
        localFavorites.removeAll { $0.id == id }
    }

    // MARK: - History

    func record(_ item: ParkLibraryHistoryItem) {
        history = [item] + history.filter { $0.work.content != item.work.content }
    }

    var onRemoveHistory: ((ParkContentRef) -> Void)?

    func removeHistory(id: String) {
        if let item = history.first(where: { $0.id == id }) { onRemoveHistory?(item.work.content) }
        history.removeAll { $0.id == id }
    }

    // MARK: - Subscription updates

    func markUpdateRead(id: String) {
        guard let index = updates.firstIndex(where: { $0.id == id }) else { return }
        var next = updates
        next[index].isUnread = false
        updates = next
    }

    func markAllUpdatesRead() {
        var next = updates
        for index in next.indices {
            next[index].isUnread = false
        }
        updates = next
    }

    // MARK: - Recordings

    func stopRecording(id: String) {
        guard let index = recordings.firstIndex(where: { $0.id == id }), recordings[index].isRecording else { return }
        var next = recordings
        next[index].isRecording = false
        next[index].volumeCount = max(1, next[index].volumeCount)
        recordings = next
    }

    func deleteRecording(id: String) {
        recordings.removeAll { $0.id == id }
    }

    // MARK: - Offline works

    /// Resolves how an offline row should open. Missing files never produce an online request.
    func offlineDecision(id: String) -> ParkLibraryOpenDecision {
        guard let item = offlineWorks.first(where: { $0.id == id }) else { return .missingFile }
        if item.availability == .missing {
            return .missingFile
        }
        guard let request = item.openRequest else {
            return .missingFile
        }
        return .openOffline(request)
    }

    /// Deletes the offline record and its matching completed task record.
    /// Other tasks and favorites are untouched.
    func deleteOffline(id: String) {
        guard let item = offlineWorks.first(where: { $0.id == id }) else { return }
        offlineWorks.removeAll { $0.id == id }
        downloadTasks.removeAll { $0.work.id == item.work.id && $0.status == .completed }
    }

    /// Explicit user action for a missing file: enqueue a new download task.
    /// It does not remove the missing record and does not open anything online by itself.
    @discardableResult
    func redownloadOffline(id: String) -> Bool {
        guard let item = offlineWorks.first(where: { $0.id == id }) else { return false }
        if let failedIndex = downloadTasks.firstIndex(where: { $0.work.id == item.work.id && $0.status == .failed }) {
            var next = downloadTasks
            next[failedIndex].status = .downloading
            next[failedIndex].progress = 0
            next[failedIndex].detail = nil
            downloadTasks = next
            return true
        }
        let alreadyQueued = downloadTasks.contains { task in
            task.work.id == item.work.id && task.status != .failed
        }
        guard !alreadyQueued else { return false }
        let task = ParkLibraryDownloadTask(
            id: "task-redownload-\(item.work.id)",
            work: item.work,
            status: .downloading,
            progress: 0,
            detail: nil
        )
        downloadTasks.insert(task, at: 0)
        return true
    }

    // MARK: - Download tasks

    func pauseTask(id: String) {
        guard let index = downloadTasks.firstIndex(where: { $0.id == id }),
              downloadTasks[index].status == .downloading else { return }
        var next = downloadTasks
        next[index].status = .paused
        downloadTasks = next
    }

    func resumeTask(id: String) {
        guard let index = downloadTasks.firstIndex(where: { $0.id == id }),
              downloadTasks[index].status == .paused else { return }
        var next = downloadTasks
        next[index].status = .downloading
        downloadTasks = next
    }

    func retryTask(id: String) {
        guard let index = downloadTasks.firstIndex(where: { $0.id == id }),
              downloadTasks[index].status == .failed else { return }
        var next = downloadTasks
        next[index].status = .downloading
        next[index].progress = 0
        next[index].detail = nil
        downloadTasks = next
    }

    /// Removes only the task record. Completed offline works stay available.
    func removeTask(id: String) {
        downloadTasks.removeAll { $0.id == id }
    }

    // MARK: - Confirmed destructive actions

    /// Applies a destructive action only after the confirmation dialog is accepted.
    /// Cancelling the dialog never calls this method, so records stay unchanged.
    func apply(_ action: ParkLibraryPendingAction) {
        switch action {
        case .removeLocalFavorite(let id, _):
            removeLocalFavorite(id: id)
        case .removeHistory(let id, _):
            removeHistory(id: id)
        case .deleteRecording(let id, _):
            deleteRecording(id: id)
        case .deleteOffline(let id, _):
            deleteOffline(id: id)
        case .removeTask(let id, _):
            removeTask(id: id)
        }
    }
}
