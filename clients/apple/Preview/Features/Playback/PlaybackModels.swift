import Foundation

public struct PlaybackWork: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

public enum PlaybackScene: String, Equatable, Sendable {
    case vod
    case shortVideo
    case live
}

public enum PlaybackResource: Equatable, Sendable {
    case localFile(URL)
    case unavailable
}

public struct PlaybackLine: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let resource: PlaybackResource

    public init(id: String, name: String, resource: PlaybackResource) {
        self.id = id
        self.name = name
        self.resource = resource
    }
}

public struct PlaybackEpisode: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let lines: [PlaybackLine]

    public init(id: String, title: String, lines: [PlaybackLine]) {
        self.id = id
        self.title = title
        self.lines = lines
    }
}

public struct PlaybackMessage: Identifiable, Equatable, Sendable {
    public let id: String
    public let author: String
    public let text: String

    public init(id: String, author: String, text: String) {
        self.id = id
        self.author = author
        self.text = text
    }
}

public struct PlaybackMedia: Equatable, Sendable {
    public let episodes: [PlaybackEpisode]
    public let liveMessages: [PlaybackMessage]

    public init(episodes: [PlaybackEpisode], liveMessages: [PlaybackMessage] = []) {
        self.episodes = episodes
        self.liveMessages = liveMessages
    }

    public static func localSample(
        title: String = "本地样片",
        lineName: String = "本地样片",
        url: URL
    ) -> PlaybackMedia {
        PlaybackMedia(episodes: [
            PlaybackEpisode(id: "local", title: title, lines: [
                PlaybackLine(id: "local", name: lineName, resource: .localFile(url))
            ])
        ])
    }
}

public struct PlaybackResumeState: Equatable, Sendable {
    public let workID: String
    public let scene: PlaybackScene
    public let episodeID: String?
    public let lineID: String?
    public let position: TimeInterval
    public let wasPlaying: Bool

    public init(
        workID: String,
        scene: PlaybackScene,
        episodeID: String?,
        lineID: String?,
        position: TimeInterval,
        wasPlaying: Bool
    ) {
        self.workID = workID
        self.scene = scene
        self.episodeID = episodeID
        self.lineID = lineID
        self.position = position
        self.wasPlaying = wasPlaying
    }
}

enum PlaybackFailure: Error, Equatable {
    case noResource
    case missingFile
    case notPlayable
    case loadFailed
}

struct PlaybackSwitchNotice: Equatable {
    let targetName: String
    let failure: PlaybackFailure
    let episodeID: String
    let lineID: String
}
