import AVFoundation
import SwiftUI
import ParkCore

@MainActor
final class RustVodModel: ObservableObject {
    let context: ParkRustContext
    let target: ParkRustTarget
    let player = AVPlayer()
    @Published private(set) var chapterID: String?
    @Published private(set) var lineID: String?
    @Published private(set) var lines: [VideoLine] = []
    @Published private(set) var message: String?
    @Published private(set) var playing = false
    @Published private(set) var seconds = 0.0
    @Published private(set) var duration = 0.0
    @Published private(set) var ready = false
    @Published private(set) var saveFailed = false
    private var lease: PlaybackSession?
    private var choices: VideoLines?
    private var job: Task<Void, Never>?
    private var writes: Task<Void, Never>?
    private var generation = 0
    private var active = false
    private var stamp: Int64 = 0
    private var content: ParkContentRef { target.route.request.content }
    var lineIDs: [String] { lines.indices.map { "\($0):\(lines[$0].label)" } }
    func lineName(_ id: String) -> String { lineIDs.firstIndex(of: id).map { lines[$0].label } ?? id }

    init(context: ParkRustContext, target: ParkRustTarget) {
        self.context = context
        self.target = target
    }

    func start() {
        guard !active else { return }
        active = true
        chapterID = nil
        lineID = nil
        lines = []
        open(target.route.request.chapterID)
    }

    func selectChapter(_ id: String) { open(id, resume: message != nil) }
    func selectLine(_ id: String) {
        guard lineIDs.contains(id), let chapterID else { return }
        open(chapterID, requestedLine: id)
    }

    private func detach() {
        generation += 1
        job?.cancel()
        job = nil
        player.pause()
        player.currentItem?.cancelPendingSeeks()
        player.replaceCurrentItem(with: nil)
        lease?.revoke()
        lease = nil
        ready = false
    }

    private func open(_ requested: String?, requestedLine: String? = nil, resume: Bool = false) {
        guard active else { return }
        let same = requested != nil && chapterID == requested
        let kept = same ? choices : nil
        let offset = same ? (ready ? player.currentTime().seconds : seconds) : 0
        let intent = resume || (same ? playing : true)
        let oldLine = same ? lineID : nil
        checkpoint()
        detach()
        chapterID = requested
        choices = kept
        if !same { lines = []; lineID = nil }
        message = nil
        seconds = offset.isFinite ? max(0, offset) : 0
        duration = 0
        playing = intent
        let ticket = generation
        job = Task {
            do {
                guard content.kind == .video, target.route.request.intent == .play else { throw SiteReadError.malformed }
                let visit = same || context.incognito() ? nil : try await context.progress?.lookup(content, requested)
                try Task.checkCancellation()
                let history = visit.flatMap { v in
                    v.content == content && (requested == nil || requested == v.chapterID) &&
                    target.chapters.contains(where: { $0.id == v.chapterID }) ? v : nil
                }
                guard let id = requested ?? history?.chapterID ?? target.chapters.first?.id,
                      target.chapters.contains(where: { $0.id == id }) else { throw SiteReadError.malformed }
                chapterID = id
                var wanted = requestedLine ?? oldLine
                if let history, case let .video(s, _, line, play) = history.position {
                    seconds = s.isFinite ? max(0,s) : 0
                    wanted = line
                    playing = play ?? true
                }
                let key = ChapterKey(source: content.source, workId: content.workID, chapterId: id)
                let route: PlaybackSession
                switch target.route.access {
                case .offlineOnly:
                    guard playing else { return }
                    route = try await context.session.offlineVideo(key)
                case .normal:
                    guard let library = context.sources else { throw SiteReadError.malformed }
                    let list: VideoLines
                    if let kept { list = kept } else { list = try await context.session.videoChoices(library, key: key) }
                    try Task.checkCancellation()
                    choices = list
                    lines = list.options()
                    guard !lines.isEmpty, list.webPlayback() == nil else { throw SiteReadError.malformed }
                    let i = wanted.flatMap { lineIDs.firstIndex(of: $0) } ?? lines.firstIndex(where: { $0.preferred }) ?? 0
                    lineID = lineIDs[i]
                    if !playing { return }
                    route = try await context.session.stream(list, index: Int32(i))
                }
                guard ticket == generation, !Task.isCancelled, playing else { route.revoke(); return }
                lease = route
                guard let url = URL(string: route.localUrl()), url.scheme == "http", url.host == "127.0.0.1" else { throw SiteReadError.malformed }
                let policy: AVAssetReferenceRestrictions = url.pathExtension == "m3u8" ? [.forbidCrossSiteReference,.forbidRemoteReferenceToLocal,.forbidLocalReferenceToRemote] : .forbidAll
                let asset = AVURLAsset(url: url, options: [AVURLAssetReferenceRestrictionsKey: policy.rawValue])
                let item = AVPlayerItem(asset: asset)
                player.replaceCurrentItem(with: item)
                while item.status == .unknown { try await Task.sleep(nanoseconds: 50_000_000) }
                try Task.checkCancellation()
                guard item.status == .readyToPlay else { throw SiteReadError.malformed }
                duration = item.duration.seconds.isFinite ? item.duration.seconds : 0
                if seconds > 0 {
                    let t = CMTime(seconds: duration > 0 ? min(duration, seconds) : seconds, preferredTimescale: 600)
                    let landed = await player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
                    try Task.checkCancellation()
                    guard landed else { throw SiteReadError.malformed }
                }
                ready = true
                player.play()
                var ticks = 0
                while true {
                    try await Task.sleep(nanoseconds: 250_000_000)
                    guard item.status != .failed else { try route.checkStream(); throw SiteReadError.malformed }
                    let now = player.currentTime().seconds
                    if now.isFinite { seconds = max(0,now) }
                    if duration > 0 && seconds >= duration - 0.05 && player.rate == 0 { toggle(); return }
                    ticks += 1
                    if ticks % 16 == 0 { checkpoint() }
                }
            } catch {
                guard ticket == generation, !Task.isCancelled else { return }
                detach()
                playing = false
                message = error is PlaybackPageError || (error as? SourceFailure) == .ConfirmationRequired ? "站点需要在浏览器中确认后访问" : "媒体播放失败"
            }
        }
    }

    func toggle() {
        if playing && ready {
            playing = false
            checkpoint()
            detach()
        } else if !playing { open(chapterID, resume: true) }
    }

    func seek(_ value: Double) {
        guard ready, value.isFinite else { return }
        player.seek(to: CMTime(seconds: min(duration,max(0,value)), preferredTimescale: 600))
    }

    private func checkpoint() {
        guard ready, !context.incognito(), let port = context.progress,
              let chapter = target.chapters.first(where: { $0.id == chapterID }) else { return }
        let time = player.currentTime().seconds
        guard time.isFinite else { return }
        seconds = max(0,time)
        stamp = max(stamp + 1, Int64(Date().timeIntervalSince1970 * 1000))
        let event = ParkRustVisit(content: content, title: target.title, chapterID: chapter.id, chapterTitle: chapter.title,
            position: .video(seconds: seconds, duration: duration > 0 ? duration : nil, lineID: lineID, wasPlaying: playing), updatedMS: stamp)
        let previous = writes
        writes = Task {
            await previous?.value
            guard !context.incognito() else { return }
            do { try await port.record(event); saveFailed = false } catch { saveFailed = true }
        }
    }

    func stop() {
        guard active else { return }
        checkpoint()
        active = false
        detach()
        choices = nil
        playing = false
    }

    func back() {
        guard active else { return }
        stop()
        let pending = writes
        Task { await pending?.value; context.back() }
    }
}
