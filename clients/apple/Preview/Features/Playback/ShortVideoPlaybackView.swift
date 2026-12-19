import SwiftUI

struct ShortVideoPlaybackView: View {
    let work: PlaybackWork
    let media: PlaybackMedia
    let resume: PlaybackResumeState?
    let onExit: ((PlaybackResumeState) -> Void)?
    let onBack: () -> Void
    let tr: (String) -> String

    @StateObject private var engine: PlaybackEngine
    @State private var index = 0
    @State private var started = false
    @GestureState private var dragOffset: CGFloat = 0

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
        _engine = StateObject(wrappedValue: PlaybackEngine(episodes: media.episodes, scene: .shortVideo))
    }

    private var items: [PlaybackEpisode] { media.episodes }

    private var currentItem: PlaybackEpisode? {
        guard items.indices.contains(index) else { return nil }
        return items[index]
    }

    var body: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets
            let size = CGSize(
                width: geometry.size.width + insets.leading + insets.trailing,
                height: geometry.size.height + insets.top + insets.bottom
            )
            ZStack {
                Color.black.ignoresSafeArea()
                stage(size: size, insets: insets)
                    .offset(y: dragOffset * 0.22)
            }
            .frame(width: size.width, height: size.height)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 24)
                    .updating($dragOffset) { value, state, _ in
                        state = value.translation.height
                    }
                    .onEnded { value in
                        handleSwipe(value.translation.height)
                    }
            )
        }
        .onAppear { startIfNeeded() }
        .onDisappear { engine.shutdown() }
    }

    private func stage(size: CGSize, insets: EdgeInsets) -> some View {
        ZStack {
            PlaybackPlayerSurface(player: engine.player, gravity: .resizeAspectFill)
            if engine.isUnavailable {
                unavailableView(insets: insets)
            } else {
                PlaybackVideoOverlayScrims()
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
                            identifier: "short-centerPlay",
                            size: 64
                        ) {
                            engine.togglePlayPause()
                        }
                    }
                    topBar(insets: insets)
                    bottomBar(insets: insets)
                    if let notice = engine.switchNotice {
                        PlaybackSwitchFailureBanner(notice: notice, tr: tr) {
                            engine.retryLastSwitch()
                        }
                        .frame(maxWidth: 460)
                        .padding(.horizontal, 20)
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
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private func topBar(insets: EdgeInsets) -> some View {
        HStack(spacing: 12) {
            PlaybackCircleButton(
                systemImage: "chevron.backward",
                label: tr("返回"),
                identifier: "playback-back",
                action: goBack
            )
            Spacer(minLength: 8)
            PlaybackBadge(text: tr("短视频"), systemImage: "rectangle.portrait.fill")
            Text("\(index + 1) / \(max(items.count, 1))")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.black.opacity(0.5)))
                .accessibilityIdentifier("short-index")
        }
        .padding(.leading, insets.leading + 16)
        .padding(.trailing, insets.trailing + 16)
        .padding(.top, insets.top + 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func bottomBar(insets: EdgeInsets) -> some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                if let item = currentItem {
                    Text(item.title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("short-title")
                }
                Text(work.title)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.82))
                Text(tr("本地样片播放演示"))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.68))
                Label(tr("上下滑切换内容"), systemImage: "arrow.up.arrow.down")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.86))
                    .padding(.top, 4)
                    .accessibilityIdentifier("short-hint")
            }
            Spacer(minLength: 12)
            Button {
                engine.togglePlayPause()
            } label: {
                Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(Circle().fill(Color.black.opacity(0.55)))
                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!engine.isReady || engine.isSwitching)
            .opacity(!engine.isReady || engine.isSwitching ? 0.45 : 1)
            .accessibilityLabel(engine.isPlaying ? tr("暂停") : tr("播放"))
            .accessibilityIdentifier("playback-playPause")
        }
        .padding(.leading, insets.leading + 18)
        .padding(.trailing, insets.trailing + 18)
        .padding(.bottom, insets.bottom + 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func unavailableView(insets: EdgeInsets) -> some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.92)
            PlaybackUnavailableContent(
                failure: engine.unavailableFailure ?? .noResource,
                tr: tr,
                onRetry: engine.unavailableFailure == .noResource ? nil : { engine.retryInitial() }
            )
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            PlaybackCircleButton(
                systemImage: "chevron.backward",
                label: tr("返回"),
                identifier: "playback-back",
                action: goBack
            )
            .padding(.leading, insets.leading + 16)
            .padding(.top, insets.top + 8)
        }
    }

    private func startIfNeeded() {
        guard !started else { return }
        started = true
        if let resume, resume.workID == work.id, resume.scene == .shortVideo,
           let resumeIndex = items.firstIndex(where: { $0.id == resume.episodeID }) {
            index = resumeIndex
        }
        guard let item = currentItem else {
            engine.start(episodeID: nil, lineID: nil, startAt: 0, autoplay: true, loops: true)
            return
        }
        let saved = resume.flatMap { $0.workID == work.id && $0.scene == .shortVideo && $0.episodeID == item.id ? $0 : nil }
        engine.start(episodeID: item.id, lineID: saved?.lineID, startAt: saved?.position ?? 0,
                     autoplay: saved?.wasPlaying ?? true, loops: true)
    }

    private func handleSwipe(_ translation: CGFloat) {
        guard abs(translation) >= 60, !items.isEmpty else { return }
        let next: Int
        if translation < 0 {
            next = min(index + 1, items.count - 1)
        } else {
            next = max(index - 1, 0)
        }
        guard next != index, items.indices.contains(next) else { return }
        index = next
        if started {
            engine.selectEpisode(items[next].id, autoplay: true)
        }
    }

    private func goBack() {
        if engine.isReady { onExit?(engine.makeResumeState(workID: work.id)) }
        engine.shutdown()
        onBack()
    }
}
