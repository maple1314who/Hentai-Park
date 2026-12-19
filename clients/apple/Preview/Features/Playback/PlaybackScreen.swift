import SwiftUI

public struct PlaybackScreen: View {
    private let work: PlaybackWork
    private let media: PlaybackMedia
    private let scene: PlaybackScene
    private let resume: PlaybackResumeState?
    private let onExit: ((PlaybackResumeState) -> Void)?
    private let onBack: () -> Void
    private let tr: (String) -> String

    public init(
        work: PlaybackWork,
        media: PlaybackMedia,
        scene: PlaybackScene = .vod,
        resume: PlaybackResumeState? = nil,
        tr: @escaping (String) -> String = PlaybackText.localized,
        onExit: ((PlaybackResumeState) -> Void)? = nil,
        onBack: @escaping () -> Void
    ) {
        self.work = work
        self.media = media
        self.scene = scene
        self.resume = resume
        self.onExit = onExit
        self.onBack = onBack
        self.tr = tr
    }

    public var body: some View {
        Group {
            switch scene {
            case .vod:
                VodPlaybackView(
                    work: work,
                    media: media,
                    resume: resume,
                    onExit: onExit,
                    onBack: onBack,
                    tr: tr
                )
            case .shortVideo:
                ShortVideoPlaybackView(
                    work: work,
                    media: media,
                    resume: resume,
                    onExit: onExit,
                    onBack: onBack,
                    tr: tr
                )
            case .live:
                LivePlaybackView(
                    work: work,
                    media: media,
                    resume: resume,
                    onExit: onExit,
                    onBack: onBack,
                    tr: tr
                )
            }
        }
        .preferredColorScheme(.dark)
        .background(PlaybackTheme.background.ignoresSafeArea())
    }
}
