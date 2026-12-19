import Combine
import SwiftUI

struct PreviewVisit: Equatable, Identifiable {
    enum Position: Equatable {
        case playback(PlaybackResumeState)
        case reading(NovelReadingPosition)
        case gallery(GalleryPagePosition)
    }

    let content: ParkContentRef
    let title: String
    let position: Position

    var id: ParkContentRef { content }

    var request: ParkOpenRequest {
        switch position {
        case .playback(let state):
            return .init(content: content, chapterID: state.episodeID, intent: .play)
        case .reading(let position):
            return .init(content: content, chapterID: position.chapterID, intent: .read)
        case .gallery(let position):
            return .init(content: content, chapterID: position.chapterID, page: position.pageNumber, intent: .read)
        }
    }

    var actionKey: String {
        if case .playback = position { return "继续观看" }
        return "继续阅读"
    }

    func detail(tr: (String) -> String) -> String {
        switch position {
        case .playback(let state):
            let seconds = Int(state.position)
            let time = String(format: "%d:%02d", seconds / 60, seconds % 60)
            var parts: [String] = []
            if let episode = state.episodeID, Int(episode) != nil {
                parts.append(tr("第 {episode} 集").replacingOccurrences(of: "{episode}", with: episode))
            }
            parts.append(time)
            if !state.wasPlaying { parts.append(tr("已暂停")) }
            return parts.joined(separator: " · ")
        case .reading(let position):
            return position.shortLabel(tr: tr)
        case .gallery(let position):
            return position.chapterTitle + " · " + GalleryCopy.format(tr("{value0}/{value1} 页"),
                                                                   [String(position.pageNumber), String(position.pageCount)])
        }
    }

    func libraryItem(id: String?, tr: (String) -> String) -> ParkLibraryHistoryItem {
        .init(id: id ?? content.id, work: .init(content: content, title: title, sourceName: tr("本地演示")),
              progressText: detail(tr: tr), timeText: tr("本次会话"), chapterID: request.chapterID,
              page: request.page, intent: request.intent, actionKey: actionKey)
    }
}

@MainActor
final class PreviewHistory: ObservableObject {
    @Published private(set) var recent: [PreviewVisit] = []

    func playback(for content: ParkContentRef) -> PlaybackResumeState? {
        guard case .playback(let state) = visit(for: content)?.position else { return nil }
        return state
    }

    func visit(for content: ParkContentRef) -> PreviewVisit? {
        recent.first { $0.content == content }
    }

    func record(_ state: PlaybackResumeState, content: ParkContentRef, title: String) {
        guard state.workID == content.id, state.scene != .live, state.episodeID != nil,
              state.position.isFinite, state.position >= 0 else { return }
        update(.init(content: content, title: title, position: .playback(state)))
    }

    func record(_ position: GalleryPagePosition) {
        let work = PreviewGalleryEntry.work
        guard position.workID == work.workID else { return }
        update(.init(content: work.content, title: work.title, position: .gallery(position)))
    }

    func record(_ position: NovelReadingPosition, bookID: String) {
        guard let work = PreviewBooks.works.first(where: { $0.workID == bookID }) else { return }
        update(.init(content: work.content, title: work.title, position: .reading(position)))
    }

    var onUpdate: ((PreviewVisit) -> Void)?

    func remove(_ content: ParkContentRef) {
        recent.removeAll { $0.content == content }
    }

    private func update(_ visit: PreviewVisit) {
        guard recent.first != visit else { return }
        recent = [visit] + recent.filter { $0.content != visit.content }
        onUpdate?(visit)
    }
}

@MainActor
final class PreviewWindowSession: ObservableObject {
    let discovery: DiscoveryDemoEnvironment
    let discoveryCopy = DiscoveryCopy()
    let novels: NovelSessionStore
    let library: ParkLibraryStore
    let history = PreviewHistory()
    @Published private(set) var settings: ParkSettingsState
    private var appearanceChanges: AnyCancellable?

    init(tr: @escaping (String) -> String, novels: NovelSessionStore? = nil) {
        let demo = DiscoveryDemoData.makeEnvironment()
        discovery = demo
        var initial = ParkSettingsState.demo
        initial.sites = demo.sites.filter { $0.supportsSearch && $0.mediaType != .reference }.map { site in
            ParkSettingsSite(id: site.key, name: site.name, host: site.key + ".invalid",
                             capabilityKey: site.mediaType.labelKey, enabled: site.isInstalled && site.isBrowsable,
                             includedInSearch: !site.isExcludedByUser,
                             account: site.key == "rong" ? .signedIn(name: "演示读者") : .signedOut)
        }
        self.settings = initial
        self.novels = novels ?? NovelSessionStore(appearance: initial.reader.novelAppearance)
        library = ParkLibraryStore(fullSnapshot: PreviewLibraryFixtures.snapshot(tr: tr))
        self.novels.onRecord = { [weak history] id, position in history?.record(position, bookID: id) }
        history.onUpdate = { [weak library] visit in
            guard let library else { return }
            let id = library.history.first { $0.work.content == visit.content }?.id
            library.record(visit.libraryItem(id: id, tr: tr))
        }
        library.onRemoveHistory = { [weak history] content in history?.remove(content) }
        appearanceChanges = self.novels.$appearance.removeDuplicates().sink { [weak self] appearance in
            guard let self else { return }
            let reader = ParkReaderAppearance(appearance)
            if settings.reader != reader { settings.reader = reader }
        }
    }

    func apply(_ value: ParkSettingsState) {
        guard settings != value else { return }
        settings = value
        let next = value.reader.novelAppearance
        if novels.appearance != next { novels.appearance = next }
    }

    var searchSites: [DiscoverySite] {
        discovery.sites.map { original in
            var site = original
            if let row = settings.sites.first(where: { $0.id == site.key }) {
                site.isExcludedByUser = !row.searchIncludedEffectively
            }
            return site
        }
    }
}

private extension ParkReaderAppearance {
    init(_ appearance: NovelAppearance) {
        self.init()
        fontSize = Double(appearance.fontSize)
        lineSpacing = Double(appearance.lineSpacing.points)
        font = appearance.fontDesign == .monospaced ? .mono : appearance.fontDesign == .serif ? .serif : .system
        switch appearance.paper {
        case .ink: theme = .night
        case .cream: theme = .warm
        case .green: theme = .green
        case .white: theme = .paper
        }
    }

    var novelAppearance: NovelAppearance {
        var value = NovelAppearance()
        value.fontSize = CGFloat(fontSize)
        value.fontDesign = font == .mono ? .monospaced : font == .serif ? .serif : .default
        value.lineSpacing = lineSpacing <= 4 ? .compact : lineSpacing >= 16 ? .relaxed : .standard
        switch theme {
        case .paper: value.paper = .white
        case .warm: value.paper = .cream
        case .green: value.paper = .green
        case .night: value.paper = .ink
        }
        return value
    }
}

enum PreviewLibraryFixtures {
    static let video = PreviewSearchClip.sunrise.content
    static let novel = ParkContentRef(source: ParkModuleExampleItem.novelShelf.source,
                                      workID: NovelDemoData.primaryBookID, kind: .novel)

    static func snapshot(tr: (String) -> String) -> ParkLibrarySnapshot {
        let base = ParkLibraryDemoData.full
        let local = tr("本地演示")
        let bookTitle = PreviewBooks.resolve(novel)?.title
        let book = ParkLibraryWork(content: novel, title: bookTitle ?? tr("小说"), sourceName: local)
        let sunrise = ParkLibraryWork(content: video, title: PreviewSearchClip.sunrise.title, sourceName: local)
        let tide = PreviewGalleryEntry.work
        let gallery = ParkLibraryWork(content: tide.content, title: tide.title, sourceName: local)
        let samples: [ParkLibraryHistoryItem] = [
            .init(id: "history-3", work: gallery, progressText: GalleryCopy.format(tr("{value0}/{value1} 页"), ["3", "4"]),
                  timeText: local, chapterID: "ch-1", page: 3, intent: .read, actionKey: "打开"),
            .init(id: "history-2", work: book, progressText: NovelCopy.chapterOrdinal(2, tr: tr),
                  timeText: local, chapterID: "wuhai-ch2", page: nil, intent: .read, actionKey: "继续阅读"),
            .init(id: "history-1", work: sunrise, progressText: tr("第 {episode} 集").replacingOccurrences(of: "{episode}", with: "1"),
                  timeText: local, chapterID: "1", page: nil, intent: .play, actionKey: "继续观看")
        ]
        return ParkLibrarySnapshot(
            localFavorites: [book, gallery, sunrise].map { .init(work: $0, note: nil) },
            originalFavorites: base.originalFavorites, history: samples, updates: base.updates,
            subscriptionTargets: base.subscriptionTargets, recordings: base.recordings,
            offlineWorks: [
                .init(work: book, availability: bookTitle == nil ? .missing : .available, detail: tr("文字书目"), chapterID: nil, intent: .read),
                .init(work: sunrise, availability: .partial,
                      detail: tr("第 {episode} 集").replacingOccurrences(of: "{episode}", with: "1"),
                      chapterID: "1", intent: .play)
            ] + base.offlineWorks.filter { $0.availability == .missing },
            downloadTasks: base.downloadTasks)
    }
}
