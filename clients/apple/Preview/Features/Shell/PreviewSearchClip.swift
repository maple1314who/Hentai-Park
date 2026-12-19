import SwiftUI

extension DiscoveryOpenRequest {
    var parkRequest: ParkOpenRequest {
        switch (source, workID, kind) {
        case ("novel", "n-2", .novel):
            return .init(content: .init(source: ParkModuleExampleItem.novelShelf.source,
                                        workID: NovelDemoData.primaryBookID, kind: .novel), intent: .read)
        case ("gallery", "tide-line", .image):
            return .init(content: PreviewGalleryEntry.work.content, intent: .read)
        default:
            let type: ParkContentKind
            switch kind {
            case .video: type = source == "live" ? .live : .video
            case .novel: type = .novel
            case .image: type = .image
            case .reference: type = .article
            }
            return .init(content: .init(source: source, workID: workID, kind: type),
                         intent: type == .video || type == .live ? .play : .detail)
        }
    }
}

struct PreviewSearchClip {
    enum Material {
        case series, sample(String), preview(String?), unavailable, shorts, liveSample, live
    }

    let content: ParkContentRef
    let title: String
    let material: Material

    static let sunrise = Self(content: .init(source: "rong", workID: "sa-101", kind: .video), title: "山海日出", material: .series)

    private static let catalog: [Self] = [
        sunrise,
        .init(content: .init(source: "yu", workID: "sa-101", kind: .video), title: "山海日出", material: .sample("sample-tide")),
        .init(content: .init(source: "rong", workID: "sa-105", kind: .video), title: "山雾来信", material: .preview("sample-sunrise")),
        .init(content: .init(source: "rong", workID: "sa-103", kind: .video), title: "雪山列车", material: .preview(nil)),
        .init(content: .init(source: "rong", workID: "shan-102", kind: .video), title: "山间旅人", material: .unavailable),
        .init(content: .init(source: "preview-short", workID: PlaybackDemo.shortVideoWork.id, kind: .video),
              title: PlaybackDemo.shortVideoWork.title, material: .shorts),
        .init(content: .init(source: "preview-live", workID: PlaybackDemo.liveWork.id, kind: .live),
              title: PlaybackDemo.liveWork.title, material: .liveSample),
        .init(content: .init(source: "live", workID: "live-1", kind: .live), title: "山景直播", material: .live)
    ]

    static func resolve(_ content: ParkContentRef) -> Self? { catalog.first { $0.content == content } }

    static var hallItems: [ParkModuleExampleItem] {
        catalog.map { .init(content: $0.content, title: $0.title, kindKey: $0.labelKey) }
    }

    var labelKey: String {
        switch material {
        case .series: return "选集"
        case .preview: return "仅预览"
        case .unavailable: return "此影片暂无可用播放地址"
        case .shorts: return "短视频"
        case .live: return "直播"
        case .sample, .liveSample: return "本地演示"
        }
    }

    var scene: PlaybackScene {
        switch material {
        case .shorts: return .shortVideo
        case .live, .liveSample: return .live
        default: return .vod
        }
    }

    var media: PlaybackMedia {
        switch material {
        case .series:
            let episodes = [("1", "清晨", "sample-sunrise"), ("2", "潮汐", "sample-tide")].map { id, title, sample in
                let resource = PlaybackDemo.sampleURL(named: sample).map(PlaybackResource.localFile) ?? .unavailable
                // Both local lines carry the same episode, not another work's footage.
                let lines = ["A", "B"].enumerated().map { index, name in
                    PlaybackLine(id: String(index + 1), name: PlaybackText.localized("线路") + " " + name, resource: resource)
                }
                return PlaybackEpisode(id: id, title: title, lines: lines)
            }
            return PlaybackMedia(episodes: episodes)
        case .liveSample: return PlaybackDemo.live
        case .shorts: return PlaybackDemo.shortVideo
        case .live: return PlaybackMedia(episodes: [])
        case .sample(let name), .preview(.some(let name)):
            guard let url = PlaybackDemo.sampleURL(named: name) else { return PlaybackDemo.unavailable }
            return .localSample(title: name, lineName: PlaybackText.localized("本地样片"), url: url)
        case .unavailable, .preview(nil): return PlaybackDemo.unavailable
        }
    }
}

struct PreviewClipPlayer: View {
    let content: ParkContentRef
    let clip: PreviewSearchClip
    var chapterID: String? = nil
    var offlineEpisode: String? = nil
    var resume: PlaybackResumeState? = nil
    var tr: (String) -> String = PlaybackText.localized
    var onExit: ((PlaybackResumeState) -> Void)? = nil
    let back: () -> Void

    var body: some View {
        let full = clip.media
        let media = offlineEpisode.map { id in PlaybackMedia(episodes: full.episodes.filter { $0.id == id }) } ?? full
        VStack(spacing: 0) {
            if let banner {
                Text(banner).font(.caption.bold())
                    .frame(maxWidth: .infinity).padding(.vertical, 4)
                    .background(Color.black).foregroundColor(.white)
            }
            PlaybackScreen(work: .init(id: content.id, title: clip.title), media: media,
                           scene: clip.scene, resume: start(in: media), onExit: onExit, onBack: back)
        }
    }

    private var banner: String? {
        switch clip.material {
        case .preview: return tr("仅预览")
        case .live: return tr("直播间暂无可用播放地址")
        case .liveSample: return PlaybackText.localized("本地直播演示样片")
        default: return nil
        }
    }

    private func start(in media: PlaybackMedia) -> PlaybackResumeState? {
        if let resume, resume.workID == content.id, resume.scene == clip.scene,
           chapterID == nil || resume.episodeID == chapterID { return resume }
        guard let chapterID, media.episodes.contains(where: { $0.id == chapterID }) else { return nil }
        return .init(workID: content.id, scene: clip.scene, episodeID: chapterID,
                     lineID: nil, position: 0, wasPlaying: true)
    }
}
