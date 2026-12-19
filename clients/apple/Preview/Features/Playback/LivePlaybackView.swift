import SwiftUI

struct LivePlaybackView: View {
    let work: PlaybackWork
    let media: PlaybackMedia
    let resume: PlaybackResumeState?
    let onExit: ((PlaybackResumeState) -> Void)?
    let onBack: () -> Void
    let tr: (String) -> String

    @StateObject private var engine: PlaybackEngine
    @State private var started = false

    init(
        work: PlaybackWork,
        media: PlaybackMedia,
        resume: PlaybackResumeState?,
        onExit: ((PlaybackResumeState) -> Void)?,
        onBack: @escaping () -> Void,
        tr: @escaping (String) -> String
    ) {
        self.work = work
        self.media = media
        self.resume = resume
        self.onExit = onExit
        self.onBack = onBack
        self.tr = tr
        _engine = StateObject(wrappedValue: PlaybackEngine(episodes: media.episodes, scene: .live))
    }

    private var liveEpisode: PlaybackEpisode? { media.episodes.first }

    var body: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets
            let size = CGSize(
                width: geometry.size.width + insets.leading + insets.trailing,
                height: geometry.size.height + insets.top + insets.bottom
            )
            let isLandscape = size.width > size.height
            ZStack {
                PlaybackTheme.background.ignoresSafeArea()
                if isLandscape {
                    let panelWidth = min(330, max(250, size.width * 0.34))
                    HStack(spacing: 0) {
                        stage(insets: insets, bottomInset: insets.bottom + 12)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        messagePanel(insets: insets, isSidePanel: true)
                            .frame(width: panelWidth)
                    }
                } else {
                    VStack(spacing: 0) {
                        stage(insets: insets, bottomInset: 12)
                            .frame(width: size.width, height: size.width * 9 / 16)
                        messagePanel(insets: insets, isSidePanel: false)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .frame(width: size.width, height: size.height)
            .ignoresSafeArea()
        }
        .onAppear { startIfNeeded() }
        .onDisappear { engine.shutdown() }
    }

    private func stage(insets: EdgeInsets, bottomInset: CGFloat) -> some View {
        ZStack {
            Color.black
            PlaybackPlayerSurface(player: engine.player, gravity: .resizeAspectFill)
            if engine.isUnavailable {
                PlaybackUnavailableContent(
                    failure: engine.unavailableFailure ?? .noResource,
                    tr: tr,
                    onRetry: engine.unavailableFailure == .noResource ? nil : { engine.retryInitial() }
                )
                .padding(.horizontal, 24)
                .padding(.top, insets.top + 8)
                .padding(.bottom, insets.bottom + 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.94))
                topBar(insets: insets)
            } else {
                PlaybackVideoOverlayScrims()
                topBar(insets: insets)
                if engine.isPreparingInitial {
                    VStack(spacing: 8) {
                        ProgressView().tint(.white)
                        Text(tr("正在准备"))
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.black.opacity(0.55))
                    )
                } else {
                    if engine.isReady && !engine.isPlaying && !engine.isSwitching {
                        PlaybackCircleButton(
                            systemImage: "play.fill",
                            label: tr("播放"),
                            identifier: "live-centerPlay",
                            size: 60
                        ) {
                            engine.togglePlayPause()
                        }
                    }
                    bottomBar(insets: insets, bottomInset: bottomInset)
                }
                if engine.isSwitching {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.mini).tint(.white)
                        Text(tr("正在切换…"))
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.black.opacity(0.72)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, insets.top + 60)
                }
            }
        }
        .clipped()
    }

    private func topBar(insets: EdgeInsets) -> some View {
        HStack(spacing: 10) {
            PlaybackCircleButton(
                systemImage: "chevron.backward",
                label: tr("返回"),
                identifier: "playback-back",
                action: goBack
            )
            if !engine.isUnavailable {
                PlaybackBadge(
                    text: tr("直播"),
                    systemImage: "dot.radiowaves.left.and.right",
                    tint: PlaybackTheme.warning
                )
                .accessibilityIdentifier("live-badge")
                Text(work.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
        }
        .padding(.leading, insets.leading + 14)
        .padding(.trailing, insets.trailing + 14)
        .padding(.top, insets.top + 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func bottomBar(insets: EdgeInsets, bottomInset: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Button {
                engine.togglePlayPause()
            } label: {
                Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Color.black.opacity(0.55)))
                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!engine.isReady || engine.isSwitching)
            .opacity(!engine.isReady || engine.isSwitching ? 0.45 : 1)
            .accessibilityLabel(engine.isPlaying ? tr("暂停") : tr("播放"))
            .accessibilityIdentifier("playback-playPause")

            VStack(alignment: .leading, spacing: 3) {
                Text(engine.isPlaying ? tr("直播中") : tr("已暂停"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("live-state")
                Text(tr("本地样片循环播放，不显示点播进度"))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, insets.leading + 14)
        .padding(.trailing, insets.trailing + 14)
        .padding(.bottom, bottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func messagePanel(insets: EdgeInsets, isSidePanel: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(tr("消息区"))
                    .font(.headline)
                    .foregroundStyle(PlaybackTheme.primaryText)
                    .accessibilityIdentifier("live-messages-title")
                Spacer(minLength: 8)
                Text(tr("演示消息"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(PlaybackTheme.secondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(PlaybackTheme.surfaceRaised))
            }
            Text(tr("消息区为本地演示内容"))
                .font(.footnote)
                .foregroundStyle(PlaybackTheme.secondaryText)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(media.liveMessages) { message in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(message.author)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(PlaybackTheme.accent)
                            Text(message.text)
                                .font(.subheadline)
                                .foregroundStyle(PlaybackTheme.primaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(PlaybackTheme.surfaceRaised)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(PlaybackTheme.border, lineWidth: 1)
                        )
                    }
                }
            }
            Spacer(minLength: 0)
            if !engine.isUnavailable && liveEpisode != nil {
                Label(tr("本地样片循环播放，不显示点播进度"), systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(PlaybackTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, isSidePanel ? 18 : 20)
        .padding(.trailing, (isSidePanel ? insets.trailing : insets.trailing) + 20)
        .padding(.top, (isSidePanel ? insets.top : 0) + 18)
        .padding(.bottom, insets.bottom + 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(PlaybackTheme.surface)
        .overlay(alignment: isSidePanel ? .leading : .top) {
            Rectangle()
                .fill(PlaybackTheme.border)
                .frame(width: isSidePanel ? 1 : nil, height: isSidePanel ? nil : 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("live-messages")
    }

    private func startIfNeeded() {
        guard !started else { return }
        started = true
        guard let episode = liveEpisode else {
            engine.start(episodeID: nil, lineID: nil, startAt: 0, autoplay: true, loops: true)
            return
        }
        engine.start(
            episodeID: episode.id,
            lineID: episode.lines.first?.id,
            startAt: 0,
            autoplay: true,
            loops: true
        )
    }

    private func goBack() {
        let state = engine.makeResumeState(workID: work.id)
        engine.shutdown()
        onExit?(state)
        onBack()
    }
}
