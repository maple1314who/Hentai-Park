import Foundation

public enum PlaybackDemo {
    public static let vodWork = PlaybackWork(id: "demo:vod:sunrise", title: "山间日出")

    public static var vod: PlaybackMedia {
        let sunrise = resource(named: "sample-sunrise")
        let tide = resource(named: "sample-tide")
        let missing = missingResource()
        return PlaybackMedia(episodes: [
            PlaybackEpisode(id: "1", title: "第 1 集 · 清晨", lines: [
                PlaybackLine(id: "1", name: "本地线路 A", resource: sunrise),
                PlaybackLine(id: "2", name: "本地线路 B", resource: tide),
                PlaybackLine(id: "3", name: "失效线路", resource: missing)
            ]),
            PlaybackEpisode(id: "2", title: "第 2 集 · 潮汐", lines: [
                PlaybackLine(id: "1", name: "本地线路 A", resource: tide),
                PlaybackLine(id: "2", name: "本地线路 B", resource: sunrise),
                PlaybackLine(id: "3", name: "失效线路", resource: missing)
            ]),
            PlaybackEpisode(id: "3", title: "第 3 集 · 样片缺失", lines: [
                PlaybackLine(id: "1", name: "本地线路 A", resource: missing),
                PlaybackLine(id: "3", name: "失效线路", resource: missing)
            ])
        ])
    }

    public static let shortVideoWork = PlaybackWork(id: "demo:short:scenery", title: "山野短片")

    public static var shortVideo: PlaybackMedia {
        PlaybackMedia(episodes: [
            PlaybackEpisode(id: "1", title: "晨雾", lines: [
                PlaybackLine(id: "1", name: "本地样片", resource: resource(named: "sample-sunrise"))
            ]),
            PlaybackEpisode(id: "2", title: "潮汐", lines: [
                PlaybackLine(id: "1", name: "本地样片", resource: resource(named: "sample-tide"))
            ])
        ])
    }

    public static let liveWork = PlaybackWork(id: "demo:live:coast", title: "海岸直播")

    public static var live: PlaybackMedia {
        PlaybackMedia(
            episodes: [
                PlaybackEpisode(id: "live", title: "演示直播间", lines: [
                    PlaybackLine(id: "1", name: "本地直播样片", resource: resource(named: "sample-tide"))
                ])
            ],
            liveMessages: [
                PlaybackMessage(id: "1", author: "演示观众", text: "画面很稳，像在海边。"),
                PlaybackMessage(id: "2", author: "演示观众", text: "消息区为本地演示内容。"),
                PlaybackMessage(id: "3", author: "系统提示", text: "直播演示使用本地样片循环播放。")
            ]
        )
    }

    public static let unavailableWork = PlaybackWork(id: "demo:vod:unavailable", title: "未提供样片的作品")

    public static var unavailable: PlaybackMedia {
        PlaybackMedia(episodes: [
            PlaybackEpisode(id: "1", title: "正片", lines: [
                PlaybackLine(id: "1", name: "本地线路 A", resource: .unavailable)
            ])
        ])
    }

    public static func singleSample(
        workID: String = "demo:local-sample",
        title: String,
        url: URL,
        episodeTitle: String = "本地样片",
        lineName: String = "本地样片"
    ) -> (work: PlaybackWork, media: PlaybackMedia) {
        (
            work: PlaybackWork(id: workID, title: title),
            media: PlaybackMedia.localSample(title: episodeTitle, lineName: lineName, url: url)
        )
    }

    public static func sampleURL(named name: String) -> URL? {
        let fileName = name.hasSuffix(".mp4") ? String(name.dropLast(4)) : name
        let fileManager = FileManager.default
        let bundle = Bundle.main
        var candidates: [URL] = [
            bundle.url(forResource: fileName, withExtension: "mp4", subdirectory: "PlaybackSamples"),
            bundle.url(forResource: fileName, withExtension: "mp4", subdirectory: "Samples"),
            bundle.url(forResource: fileName, withExtension: "mp4", subdirectory: "Features/Playback/Samples"),
            bundle.url(forResource: fileName, withExtension: "mp4"),
            bundle.resourceURL?.appendingPathComponent("Playback/Samples/\(fileName).mp4"),
            bundle.resourceURL?.appendingPathComponent("Features/Playback/Samples/\(fileName).mp4"),
            bundle.bundleURL.appendingPathComponent("Samples/\(fileName).mp4")
        ].compactMap { $0 }
        if let resourceURL = bundle.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("Samples/\(fileName).mp4"))
        }
        return candidates.first { fileManager.fileExists(atPath: $0.path) }
    }

    private static func resource(named name: String) -> PlaybackResource {
        guard let url = sampleURL(named: name) else { return .unavailable }
        return .localFile(url)
    }

    private static func missingResource() -> PlaybackResource {
        if let existing = sampleURL(named: "sample-sunrise") {
            return .localFile(existing.deletingLastPathComponent().appendingPathComponent("sample-missing.mp4"))
        }
        return .unavailable
    }
}
