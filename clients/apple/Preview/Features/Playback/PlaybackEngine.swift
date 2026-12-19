import AVFoundation
import Foundation

@MainActor
final class PlaybackEngine: ObservableObject {
    enum LoadState: Equatable {
        case idle
        case preparing
        case ready
        case unavailable(PlaybackFailure)
    }

    @Published private(set) var loadState: LoadState = .idle
    @Published private(set) var isReady = false
    @Published private(set) var isPlaying = false
    @Published private(set) var isSwitching = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var currentEpisodeID: String?
    @Published private(set) var currentLineID: String?
    @Published private(set) var attemptedEpisodeID: String?
    @Published private(set) var attemptedLineID: String?
    @Published private(set) var pendingTargetName: String?
    @Published private(set) var switchNotice: PlaybackSwitchNotice?
    @Published private(set) var didReachEnd = false
    @Published private(set) var isActive = false

    let player = AVPlayer()

    private let episodes: [PlaybackEpisode]
    private let scene: PlaybackScene
    private var loops = false
    private var wantsPlaying = false
    private var generation = 0
    private var switchTask: Task<Void, Never>?
    private var timeObserverToken: Any?
    private var timeControlObservation: NSKeyValueObservation?
    private var itemStatusObservation: NSKeyValueObservation?
    private var endObserver: NSObjectProtocol?
    private var savedPositions: [String: TimeInterval] = [:]
    private var lastFailedSwitch: FailedSwitch?
    private var rollback: RollbackState?
    private var isSeeking = false

    private struct PreparedMedia {
        let item: AVPlayerItem
        let duration: TimeInterval
        let url: URL
    }

    private struct FailedSwitch {
        let episodeID: String
        let lineID: String
        let targetName: String
    }

    private struct RollbackState {
        let episodeID: String
        let lineID: String
        let item: AVPlayerItem
        let duration: TimeInterval
        let time: TimeInterval
        let wasPlaying: Bool
        let failedEpisodeID: String
        let failedLineID: String
        let failedTargetName: String
    }

    init(episodes: [PlaybackEpisode], scene: PlaybackScene) {
        self.episodes = episodes
        self.scene = scene
        player.automaticallyWaitsToMinimizeStalling = false
        player.actionAtItemEnd = .pause
        installObservers()
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        timeControlObservation?.invalidate()
        itemStatusObservation?.invalidate()
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
    }

    var isUnavailable: Bool {
        if case .unavailable = loadState { return true }
        return false
    }

    var unavailableFailure: PlaybackFailure? {
        if case .unavailable(let failure) = loadState { return failure }
        return nil
    }

    var isPreparingInitial: Bool {
        loadState == .preparing
    }

    var selectedEpisode: PlaybackEpisode? {
        if let currentEpisodeID, let episode = episodes.first(where: { $0.id == currentEpisodeID }) {
            return episode
        }
        if let attemptedEpisodeID, let episode = episodes.first(where: { $0.id == attemptedEpisodeID }) {
            return episode
        }
        return episodes.first
    }

    var selectedEpisodeID: String? {
        selectedEpisode?.id
    }

    var selectedLineID: String? {
        guard let episode = selectedEpisode else { return nil }
        if let currentLineID, episode.lines.contains(where: { $0.id == currentLineID }) {
            return currentLineID
        }
        if let attemptedLineID, episode.lines.contains(where: { $0.id == attemptedLineID }) {
            return attemptedLineID
        }
        return episode.lines.first?.id
    }

    func start(
        episodeID: String? = nil,
        lineID: String? = nil,
        startAt: TimeInterval = 0,
        autoplay: Bool = true,
        loops: Bool = false
    ) {
        guard !isActive else { return }
        isActive = true
        self.loops = loops
        wantsPlaying = autoplay
        guard let episode = episodeID.flatMap({ id in episodes.first(where: { $0.id == id }) }) ?? episodes.first else {
            markInitialUnavailable(.noResource, episodeID: nil, lineID: nil)
            return
        }
        guard let line = lineID.flatMap({ id in episode.lines.first(where: { $0.id == id }) }) ?? episode.lines.first else {
            markInitialUnavailable(.noResource, episodeID: episode.id, lineID: nil)
            return
        }
        beginInitialLoad(episode: episode, line: line, startAt: startAt, autoplay: autoplay)
    }

    func selectEpisode(_ episodeID: String, autoplay: Bool? = nil) {
        guard isActive, let episode = episodes.first(where: { $0.id == episodeID }) else { return }
        if let autoplay {
            wantsPlaying = autoplay
        }
        if player.currentItem != nil {
            let lineID: String?
            if let currentLineID, episode.lines.contains(where: { $0.id == currentLineID }) {
                lineID = currentLineID
            } else {
                lineID = episode.lines.first?.id
            }
            guard let line = episode.lines.first(where: { $0.id == lineID }) ?? episode.lines.first else {
                setSwitchFailure(
                    PlaybackSwitchNotice(targetName: episode.title, failure: .noResource, episodeID: episode.id, lineID: "")
                )
                return
            }
            if episode.id == currentEpisodeID && line.id == currentLineID {
                switchNotice = nil
                lastFailedSwitch = nil
                return
            }
            beginSwitch(episode: episode, line: line)
        } else {
            guard let line = episode.lines.first else {
                markInitialUnavailable(.noResource, episodeID: episode.id, lineID: nil)
                return
            }
            beginInitialLoad(episode: episode, line: line, startAt: 0, autoplay: autoplay ?? true)
        }
    }

    func selectLine(_ lineID: String, autoplay: Bool? = nil) {
        guard isActive else { return }
        if let autoplay {
            wantsPlaying = autoplay
        }
        guard let episode = currentEpisode ?? attemptedEpisode ?? episodes.first,
              let line = episode.lines.first(where: { $0.id == lineID }) else {
            return
        }
        if player.currentItem != nil {
            if episode.id == currentEpisodeID && line.id == currentLineID {
                switchNotice = nil
                lastFailedSwitch = nil
                return
            }
            beginSwitch(episode: episode, line: line)
        } else {
            beginInitialLoad(episode: episode, line: line, startAt: 0, autoplay: autoplay ?? true)
        }
    }

    func retryInitial() {
        guard isActive else { return }
        guard let episode = attemptedEpisode ?? episodes.first else {
            markInitialUnavailable(.noResource, episodeID: nil, lineID: nil)
            return
        }
        guard let line = attemptedLineID.flatMap({ id in episode.lines.first(where: { $0.id == id }) }) ?? episode.lines.first else {
            markInitialUnavailable(.noResource, episodeID: episode.id, lineID: nil)
            return
        }
        beginInitialLoad(episode: episode, line: line, startAt: 0, autoplay: true)
    }

    func retryLastSwitch() {
        guard let failed = lastFailedSwitch,
              let episode = episodes.first(where: { $0.id == failed.episodeID }),
              let line = episode.lines.first(where: { $0.id == failed.lineID }) else {
            return
        }
        if player.currentItem != nil {
            beginSwitch(episode: episode, line: line)
        } else {
            beginInitialLoad(episode: episode, line: line, startAt: 0, autoplay: true)
        }
    }

    func togglePlayPause() {
        guard isActive, player.currentItem != nil, isReady, !isSwitching else { return }
        if isPlaying {
            wantsPlaying = false
            player.pause()
            let pausedSeconds = CMTimeGetSeconds(player.currentTime())
            if pausedSeconds.isFinite {
                let upper = duration > 0 ? duration : pausedSeconds
                currentTime = max(0, min(pausedSeconds, upper))
            }
            saveCurrentPosition()
        } else if didReachEnd {
            didReachEnd = false
            wantsPlaying = true
            currentTime = 0
            isSeeking = true
            player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isSeeking = false
                    guard self.isActive, self.player.currentItem != nil else { return }
                    if self.wantsPlaying {
                        self.player.play()
                    }
                    self.refreshPlaybackState()
                }
            }
        } else {
            wantsPlaying = true
            player.play()
        }
        refreshPlaybackState()
    }

    func seek(to seconds: TimeInterval) {
        guard isActive, player.currentItem != nil, duration > 0 else { return }
        let clamped = max(0, min(seconds, duration))
        currentTime = clamped
        isSeeking = true
        if clamped < duration - 0.05 {
            didReachEnd = false
        }
        player.seek(to: Self.time(clamped), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            Task { @MainActor [weak self] in
                guard let self, self.isActive else { return }
                self.isSeeking = false
                if finished {
                    self.currentTime = clamped
                    self.refreshPlaybackState()
                }
            }
        }
    }

    func makeResumeState(workID: String) -> PlaybackResumeState {
        PlaybackResumeState(
            workID: workID,
            scene: scene,
            episodeID: currentEpisodeID ?? attemptedEpisodeID,
            lineID: currentLineID ?? attemptedLineID,
            position: currentTime,
            wasPlaying: wantsPlaying && player.currentItem != nil && !didReachEnd
        )
    }

    func shutdown() {
        isActive = false
        generation += 1
        switchTask?.cancel()
        switchTask = nil
        saveCurrentPosition()
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        rollback = nil
        lastFailedSwitch = nil
        switchNotice = nil
        pendingTargetName = nil
        isSwitching = false
        isSeeking = false
        isReady = false
        isPlaying = false
        didReachEnd = false
        wantsPlaying = false
        currentTime = 0
        duration = 0
        currentEpisodeID = nil
        currentLineID = nil
        attemptedEpisodeID = nil
        attemptedLineID = nil
        loadState = .idle
    }

    // MARK: - Loading and switching

    private var currentEpisode: PlaybackEpisode? {
        currentEpisodeID.flatMap { id in episodes.first(where: { $0.id == id }) }
    }

    private var attemptedEpisode: PlaybackEpisode? {
        attemptedEpisodeID.flatMap { id in episodes.first(where: { $0.id == id }) }
    }

    private func beginInitialLoad(episode: PlaybackEpisode, line: PlaybackLine, startAt: TimeInterval, autoplay: Bool) {
        switchTask?.cancel()
        generation += 1
        let generation = self.generation
        attemptedEpisodeID = episode.id
        attemptedLineID = line.id
        wantsPlaying = autoplay
        loadState = .preparing
        isReady = false
        isPlaying = false
        isSwitching = false
        didReachEnd = false
        switchNotice = nil
        lastFailedSwitch = nil
        pendingTargetName = episode.title
        currentTime = 0
        duration = 0
        rollback = nil
        switchTask = Task { [weak self] in
            let result = await Self.prepare(resource: line.resource)
            guard let self else { return }
            guard !Task.isCancelled, self.generation == generation, self.isActive else { return }
            switch result {
            case .success(let prepared):
                self.commitInitial(prepared: prepared, episode: episode, line: line, startAt: startAt, play: autoplay)
            case .failure(let failure):
                self.handleInitialFailure(failure, episode: episode, line: line)
            }
        }
    }

    private func handleInitialFailure(_ failure: PlaybackFailure, episode: PlaybackEpisode, line: PlaybackLine) {
        loadState = .unavailable(failure)
        attemptedEpisodeID = episode.id
        attemptedLineID = line.id
        currentEpisodeID = nil
        currentLineID = nil
        isReady = false
        isPlaying = false
        isSwitching = false
        didReachEnd = false
        wantsPlaying = false
        pendingTargetName = nil
        switchNotice = nil
        currentTime = 0
        duration = 0
        rollback = nil
    }

    private func markInitialUnavailable(_ failure: PlaybackFailure, episodeID: String?, lineID: String?) {
        loadState = .unavailable(failure)
        attemptedEpisodeID = episodeID
        attemptedLineID = lineID
        currentEpisodeID = nil
        currentLineID = nil
        isReady = false
        isPlaying = false
        isSwitching = false
        didReachEnd = false
        wantsPlaying = false
        pendingTargetName = nil
        switchNotice = nil
        currentTime = 0
        duration = 0
        rollback = nil
    }

    private func commitInitial(prepared: PreparedMedia, episode: PlaybackEpisode, line: PlaybackLine, startAt: TimeInterval, play: Bool) {
        let clamped = Self.clampedStart(startAt, duration: prepared.duration)
        rollback = nil
        duration = prepared.duration
        currentEpisodeID = episode.id
        currentLineID = line.id
        attemptedEpisodeID = episode.id
        attemptedLineID = line.id
        loadState = .ready
        isReady = false
        isSwitching = false
        pendingTargetName = nil
        switchNotice = nil
        lastFailedSwitch = nil
        didReachEnd = false
        currentTime = clamped
        wantsPlaying = play
        observeCurrentItem(prepared.item)
        player.replaceCurrentItem(with: prepared.item)
        player.seek(to: Self.time(clamped), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self, weak item = prepared.item] _ in
            Task { @MainActor [weak self] in
                guard let self, let item, item === self.player.currentItem, self.isActive else { return }
                if self.wantsPlaying {
                    self.player.play()
                } else {
                    self.player.pause()
                }
                self.refreshPlaybackState()
            }
        }
        refreshPlaybackState()
    }

    private func beginSwitch(episode: PlaybackEpisode, line: PlaybackLine) {
        guard let oldItem = player.currentItem, let oldEpisodeID = currentEpisodeID, let oldLineID = currentLineID else {
            beginInitialLoad(episode: episode, line: line, startAt: 0, autoplay: wantsPlaying)
            return
        }
        switchTask?.cancel()
        generation += 1
        let generation = self.generation
        saveCurrentPosition()
        let sameEpisode = episode.id == oldEpisodeID
        let startAt: TimeInterval
        if sameEpisode {
            startAt = currentTime
        } else {
            startAt = savedPositions[positionKey(episodeID: episode.id, lineID: line.id)] ?? 0
        }
        let shouldPlay = wantsPlaying
        let targetName = sameEpisode ? line.name : episode.title
        isSwitching = true
        pendingTargetName = targetName
        switchNotice = nil
        switchTask = Task { [weak self] in
            let result = await Self.prepare(resource: line.resource)
            guard let self else { return }
            guard !Task.isCancelled, self.generation == generation, self.isActive else { return }
            switch result {
            case .success(let prepared):
                self.commitSwitch(
                    prepared: prepared,
                    episode: episode,
                    line: line,
                    startAt: startAt,
                    play: shouldPlay,
                    oldItem: oldItem,
                    oldEpisodeID: oldEpisodeID,
                    oldLineID: oldLineID,
                    targetName: targetName
                )
            case .failure(let failure):
                self.handleSwitchFailure(
                    failure,
                    targetName: targetName,
                    episode: episode,
                    line: line
                )
            }
        }
    }

    private func commitSwitch(
        prepared: PreparedMedia,
        episode: PlaybackEpisode,
        line: PlaybackLine,
        startAt: TimeInterval,
        play: Bool,
        oldItem: AVPlayerItem,
        oldEpisodeID: String,
        oldLineID: String,
        targetName: String
    ) {
        guard let attached = player.currentItem, attached === oldItem else { return }
        let clamped = Self.clampedStart(startAt, duration: prepared.duration)
        rollback = RollbackState(
            episodeID: oldEpisodeID,
            lineID: oldLineID,
            item: oldItem,
            duration: duration,
            time: currentTime,
            wasPlaying: wantsPlaying,
            failedEpisodeID: episode.id,
            failedLineID: line.id,
            failedTargetName: targetName
        )
        duration = prepared.duration
        currentEpisodeID = episode.id
        currentLineID = line.id
        attemptedEpisodeID = episode.id
        attemptedLineID = line.id
        loadState = .ready
        isReady = false
        isSwitching = false
        pendingTargetName = nil
        switchNotice = nil
        lastFailedSwitch = nil
        didReachEnd = false
        currentTime = clamped
        wantsPlaying = play
        observeCurrentItem(prepared.item)
        player.replaceCurrentItem(with: prepared.item)
        player.seek(to: Self.time(clamped), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self, weak item = prepared.item] _ in
            Task { @MainActor [weak self] in
                guard let self, let item, item === self.player.currentItem, self.isActive else { return }
                if self.wantsPlaying {
                    self.player.play()
                } else {
                    self.player.pause()
                }
                self.refreshPlaybackState()
            }
        }
        refreshPlaybackState()
    }

    private func handleSwitchFailure(_ failure: PlaybackFailure, targetName: String, episode: PlaybackEpisode, line: PlaybackLine) {
        isSwitching = false
        pendingTargetName = nil
        setSwitchFailure(
            PlaybackSwitchNotice(targetName: targetName, failure: failure, episodeID: episode.id, lineID: line.id)
        )
    }

    private func setSwitchFailure(_ notice: PlaybackSwitchNotice) {
        switchNotice = notice
        lastFailedSwitch = FailedSwitch(episodeID: notice.episodeID, lineID: notice.lineID, targetName: notice.targetName)
    }

    private func handleCurrentItemFailure() {
        if let rollback {
            let failedEpisodeID = rollback.failedEpisodeID
            let failedLineID = rollback.failedLineID
            let failedTargetName = rollback.failedTargetName
            let oldItem = rollback.item
            let oldDuration = rollback.duration
            let oldTime = rollback.time
            let oldPlaying = rollback.wasPlaying
            self.rollback = nil
            duration = oldDuration
            currentEpisodeID = rollback.episodeID
            currentLineID = rollback.lineID
            attemptedEpisodeID = rollback.episodeID
            attemptedLineID = rollback.lineID
            loadState = .ready
            isReady = false
            isSwitching = false
            pendingTargetName = nil
            didReachEnd = false
            currentTime = oldTime
            wantsPlaying = oldPlaying
            observeCurrentItem(oldItem)
            player.replaceCurrentItem(with: oldItem)
            player.seek(to: Self.time(oldTime), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self, weak item = oldItem] _ in
                Task { @MainActor [weak self] in
                    guard let self, let item, item === self.player.currentItem, self.isActive else { return }
                    if self.wantsPlaying {
                        self.player.play()
                    } else {
                        self.player.pause()
                    }
                    self.refreshPlaybackState()
                }
            }
            setSwitchFailure(
                PlaybackSwitchNotice(
                    targetName: failedTargetName,
                    failure: .loadFailed,
                    episodeID: failedEpisodeID,
                    lineID: failedLineID
                )
            )
            refreshPlaybackState()
            return
        }

        let episode = currentEpisode ?? attemptedEpisode
        let line = currentEpisode.flatMap { ep in currentLineID.flatMap { id in ep.lines.first(where: { $0.id == id }) } }
        loadState = .unavailable(.loadFailed)
        attemptedEpisodeID = episode?.id
        attemptedLineID = line?.id
        currentEpisodeID = nil
        currentLineID = nil
        isReady = false
        isPlaying = false
        isSwitching = false
        didReachEnd = false
        wantsPlaying = false
        pendingTargetName = nil
        switchNotice = nil
        currentTime = 0
        duration = 0
        observeCurrentItem(nil)
        player.replaceCurrentItem(with: nil)
    }

    // MARK: - AVPlayer observation

    private func installObservers() {
        let interval = CMTime(seconds: 0.2, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                self?.handlePeriodicTime(time)
            }
        }
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshPlaybackState()
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                guard let self, self.isActive else { return }
                guard let item = notification.object as? AVPlayerItem, item === self.player.currentItem else { return }
                self.handleReachedEnd()
            }
        }
    }

    private func observeCurrentItem(_ item: AVPlayerItem?) {
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
        guard let item else { return }
        itemStatusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self, weak item] _, _ in
            guard let item else { return }
            Task { @MainActor [weak self] in
                self?.handleItemStatus(item)
            }
        }
    }

    private func handleItemStatus(_ item: AVPlayerItem) {
        guard item === player.currentItem else { return }
        switch item.status {
        case .readyToPlay:
            let seconds = CMTimeGetSeconds(item.duration)
            if seconds.isFinite && seconds > 0 {
                duration = seconds
            }
            isReady = true
            refreshPlaybackState()
        case .failed:
            handleCurrentItemFailure()
        case .unknown:
            break
        @unknown default:
            break
        }
    }

    private func handlePeriodicTime(_ time: CMTime) {
        guard isActive, wantsPlaying, !isSeeking, player.currentItem != nil else { return }
        let seconds = CMTimeGetSeconds(time)
        guard seconds.isFinite else { return }
        let upper = duration > 0 ? duration : seconds
        currentTime = max(0, min(seconds, upper))
    }

    private func refreshPlaybackState() {
        let playing = player.timeControlStatus == .playing
        if isPlaying != playing {
            isPlaying = playing
        }
    }

    private func handleReachedEnd() {
        if loops {
            currentTime = 0
            didReachEnd = false
            player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.isActive, self.player.currentItem != nil else { return }
                    if self.wantsPlaying {
                        self.player.play()
                    } else {
                        self.player.pause()
                    }
                    self.refreshPlaybackState()
                }
            }
        } else {
            currentTime = duration
            didReachEnd = true
            wantsPlaying = false
            player.pause()
            refreshPlaybackState()
        }
    }

    private func saveCurrentPosition() {
        guard let currentEpisodeID, let currentLineID else { return }
        savedPositions[positionKey(episodeID: currentEpisodeID, lineID: currentLineID)] = currentTime
    }

    private func positionKey(episodeID: String, lineID: String) -> String {
        "\(episodeID)|\(lineID)"
    }

    private static func time(_ seconds: TimeInterval) -> CMTime {
        CMTime(seconds: seconds, preferredTimescale: 600)
    }

    private nonisolated static func clampedStart(_ startAt: TimeInterval, duration: TimeInterval) -> TimeInterval {
        guard startAt.isFinite, startAt > 0 else { return 0 }
        if duration > 0 && startAt >= duration - 0.25 { return 0 }
        return startAt
    }

    private nonisolated static func prepare(resource: PlaybackResource) async -> Result<PreparedMedia, PlaybackFailure> {
        switch resource {
        case .unavailable:
            return .failure(.noResource)
        case .localFile(let url):
            let path = url.path
            guard FileManager.default.fileExists(atPath: path),
                  FileManager.default.isReadableFile(atPath: path) else {
                return .failure(.missingFile)
            }
            let asset = AVURLAsset(url: url)
            do {
                let (playable, duration) = try await loadAsset(asset)
                try Task.checkCancellation()
                guard playable else { return .failure(.notPlayable) }
                let item = AVPlayerItem(asset: asset)
                return .success(PreparedMedia(item: item, duration: duration, url: url))
            } catch {
                return .failure(.loadFailed)
            }
        }
    }

    private nonisolated static func loadAsset(_ asset: AVURLAsset) async throws -> (Bool, TimeInterval) {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(Bool, TimeInterval), Error>) in
            asset.loadValuesAsynchronously(forKeys: ["playable", "duration"]) {
                var error: NSError?
                let status = asset.statusOfValue(forKey: "playable", error: &error)
                if status == .failed {
                    continuation.resume(throwing: error ?? NSError(domain: "PlaybackPreview", code: 1))
                    return
                }
                if status == .cancelled {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                let playable = asset.isPlayable
                let seconds = CMTimeGetSeconds(asset.duration)
                continuation.resume(returning: (playable, seconds.isFinite && seconds > 0 ? seconds : 0))
            }
        }
    }
}
