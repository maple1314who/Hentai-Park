import SwiftUI

struct VodPlaybackView: View {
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
        _engine = StateObject(wrappedValue: PlaybackEngine(episodes: media.episodes, scene: .vod))
    }

    private var validResume: PlaybackResumeState? {
        guard let resume, resume.workID == work.id, resume.scene == .vod else { return nil }
        return resume
    }

    private var selectedLine: PlaybackLine? {
        guard let episode = engine.selectedEpisode, let lineID = engine.selectedLineID else { return nil }
        return episode.lines.first(where: { $0.id == lineID }) ?? episode.lines.first
    }

    var body: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets
            let size = CGSize(
                width: geometry.size.width + insets.leading + insets.trailing,
                height: geometry.size.height + insets.top + insets.bottom
            )
            let isPhoneLandscape = PlaybackLayout.isPhone && size.width > size.height
            let isWide = !PlaybackLayout.isPhone && size.width >= 760
            ZStack {
                PlaybackTheme.background.ignoresSafeArea()
                if isPhoneLandscape {
                    immersiveLayout(size: size, insets: insets)
                } else if isWide {
                    wideLayout(size: size, insets: insets)
                } else {
                    compactLayout(size: size, insets: insets)
                }
            }
            .frame(width: size.width, height: size.height)
            .ignoresSafeArea()
        }
        .onAppear { startIfNeeded() }
        .onDisappear { engine.shutdown() }
    }

    private func startIfNeeded() {
        guard !started else { return }
        started = true
        let state = validResume
        engine.start(
            episodeID: state?.episodeID,
            lineID: state?.lineID,
            startAt: state?.position ?? 0,
            autoplay: state?.wasPlaying ?? true,
            loops: false
        )
    }

    private func goBack() {
        if engine.isReady { onExit?(engine.makeResumeState(workID: work.id)) }
        engine.shutdown()
        onBack()
    }

    private func compactLayout(size: CGSize, insets: EdgeInsets) -> some View {
        VStack(spacing: 0) {
            stage(
                immersive: false,
                topInset: insets.top + 8,
                bottomInset: 10,
                leadingInset: 12,
                trailingInset: 12
            )
            .frame(width: size.width, height: size.width * 9 / 16)
            ScrollView {
                detailsPanel
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, max(insets.bottom, 16) + 16)
            }
            .background(PlaybackTheme.background)
        }
    }

    private func wideLayout(size: CGSize, insets: EdgeInsets) -> some View {
        let panelWidth: CGFloat = min(380, max(320, size.width * 0.34))
        let stageAreaWidth = max(240, size.width - panelWidth)
        let availableHeight = max(160, size.height - insets.top - insets.bottom - 48)
        let stageWidth = min(stageAreaWidth - 40, availableHeight * 16 / 9)
        let stageHeight = stageWidth * 9 / 16
        return HStack(spacing: 0) {
            ZStack {
                Color.black
                stage(
                    immersive: false,
                    topInset: 8,
                    bottomInset: 10,
                    leadingInset: 12,
                    trailingInset: 12
                )
                .frame(width: stageWidth, height: stageHeight)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(PlaybackTheme.border, lineWidth: 1)
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, insets.top)
            .padding(.bottom, insets.bottom)
            .padding(.leading, insets.leading)

            ScrollView {
                detailsPanel
                    .padding(.horizontal, 24)
                    .padding(.top, insets.top + 24)
                    .padding(.bottom, insets.bottom + 24)
            }
            .frame(width: panelWidth)
            .background(PlaybackTheme.background)
            .overlay(alignment: .leading) {
                Rectangle().fill(PlaybackTheme.border).frame(width: 1)
            }
        }
    }

    private func immersiveLayout(size: CGSize, insets: EdgeInsets) -> some View {
        stage(
            immersive: true,
            topInset: insets.top + 8,
            bottomInset: insets.bottom + 10,
            leadingInset: insets.leading + 12,
            trailingInset: insets.trailing + 12
        )
        .frame(width: size.width, height: size.height)
        .background(Color.black)
    }

    private func stage(
        immersive: Bool,
        topInset: CGFloat,
        bottomInset: CGFloat,
        leadingInset: CGFloat,
        trailingInset: CGFloat
    ) -> some View {
        VodStageView(
            engine: engine,
            title: work.title,
            tr: tr,
            immersive: immersive,
            topInset: topInset,
            bottomInset: bottomInset,
            leadingInset: leadingInset,
            trailingInset: trailingInset,
            onBack: goBack
        )
    }

    private var detailsPanel: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            if let notice = engine.switchNotice {
                PlaybackSwitchFailureBanner(notice: notice, tr: tr) {
                    engine.retryLastSwitch()
                }
            }
            episodeSection
            if let episode = engine.selectedEpisode, !episode.lines.isEmpty {
                lineSection(episode: episode)
            }
            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                PlaybackBadge(text: tr("点播"), systemImage: "play.rectangle.fill")
                if engine.isSwitching {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text(tr("正在切换…"))
                            .font(.caption)
                            .foregroundStyle(PlaybackTheme.secondaryText)
                    }
                    .accessibilityIdentifier("playback-switching")
                }
            }
            Text(work.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(PlaybackTheme.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("playback-title")
            Text(tr("本地样片演示 · 无 Rust 预览"))
                .font(.subheadline)
                .foregroundStyle(PlaybackTheme.secondaryText)
            if let episode = engine.selectedEpisode, let line = selectedLine {
                Text("\(engine.isUnavailable ? tr("未开始播放") : tr("当前播放")) · \(episode.title) · \(line.name)")
                    .font(.footnote)
                    .foregroundStyle(PlaybackTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("playback-current")
            }
        }
    }

    private var episodeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("选集"))
                .font(.headline)
                .foregroundStyle(PlaybackTheme.primaryText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(media.episodes) { episode in
                        PlaybackChoiceChip(
                            title: episode.title,
                            selected: engine.selectedEpisodeID == episode.id,
                            identifier: "episode-\(episode.id)"
                        ) {
                            engine.selectEpisode(episode.id)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func lineSection(episode: PlaybackEpisode) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("线路"))
                .font(.headline)
                .foregroundStyle(PlaybackTheme.primaryText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(episode.lines) { line in
                        PlaybackChoiceChip(
                            title: line.name,
                            selected: engine.selectedLineID == line.id,
                            identifier: "line-\(line.id)"
                        ) {
                            engine.selectLine(line.id)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var footer: some View {
        Label(tr("本地样片仅用于无 Rust 预览，不代表真实站点资源。"), systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(PlaybackTheme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct VodStageView: View {
    @ObservedObject var engine: PlaybackEngine
    let title: String
    let tr: (String) -> String
    let immersive: Bool
    let topInset: CGFloat
    let bottomInset: CGFloat
    let leadingInset: CGFloat
    let trailingInset: CGFloat
    let onBack: () -> Void

    @State private var controlsVisible = true
    @State private var scrubTime: TimeInterval = 0
    @State private var isScrubbing = false
    @State private var hideTask: Task<Void, Never>?

    private var showsControls: Bool {
        !immersive || controlsVisible || !engine.isPlaying
    }

    var body: some View {
        ZStack {
            Color.black
            PlaybackPlayerSurface(player: engine.player, gravity: .resizeAspect)
            if engine.isUnavailable {
                unavailableOverlay
                topBar(showTitle: false)
            } else {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { handleSurfaceTap() }
                if showsControls {
                    PlaybackVideoOverlayScrims()
                    topBar(showTitle: immersive)
                    if engine.isPreparingInitial {
                        preparingOverlay
                    } else {
                        centerOverlay
                        bottomControls
                    }
                    if immersive, let notice = engine.switchNotice {
                        PlaybackSwitchFailureBanner(notice: notice, tr: tr) {
                            engine.retryLastSwitch()
                        }
                        .frame(maxWidth: 460)
                        .padding(.top, topInset + 52)
                        .padding(.horizontal, 20)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                }
                if engine.isSwitching {
                    switchingToast
                        .padding(.top, topInset + 54)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .clipped()
        .onAppear {
            if immersive && engine.isPlaying { scheduleAutoHide() }
        }
        .onDisappear {
            cancelAutoHide()
        }
        .onChange(of: engine.isPlaying) { playing in
            guard immersive else { return }
            if playing {
                scheduleAutoHide()
            } else {
                cancelAutoHide()
                withAnimation(.easeInOut(duration: 0.15)) { controlsVisible = true }
            }
        }
        .onChange(of: engine.isSwitching) { switching in
            guard immersive else { return }
            if switching {
                cancelAutoHide()
                withAnimation(.easeInOut(duration: 0.15)) { controlsVisible = true }
            } else if engine.isPlaying {
                scheduleAutoHide()
            }
        }
        .onChange(of: engine.switchNotice) { notice in
            guard immersive else { return }
            if notice != nil {
                cancelAutoHide()
                withAnimation(.easeInOut(duration: 0.15)) { controlsVisible = true }
            }
        }
    }

    private func topBar(showTitle: Bool) -> some View {
        HStack(spacing: 10) {
            PlaybackCircleButton(
                systemImage: "chevron.backward",
                label: tr("返回"),
                identifier: "playback-back",
                action: onBack
            )
            if showTitle && !engine.isUnavailable {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if !engine.isUnavailable {
                PlaybackBadge(text: tr("点播"), systemImage: "play.rectangle.fill")
            }
        }
        .padding(.leading, leadingInset)
        .padding(.trailing, trailingInset)
        .padding(.top, topInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var unavailableOverlay: some View {
        PlaybackUnavailableContent(
            failure: engine.unavailableFailure ?? .noResource,
            tr: tr,
            onRetry: engine.unavailableFailure == .noResource ? nil : { engine.retryInitial() }
        )
        .padding(.horizontal, 24)
        .padding(.top, topInset)
        .padding(.bottom, bottomInset + 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.94))
    }

    private var preparingOverlay: some View {
        VStack(spacing: 8) {
            ProgressView()
                .tint(.white)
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
        .accessibilityIdentifier("playback-preparing")
    }

    private var switchingToast: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.mini)
                .tint(.white)
            Text(tr("正在切换…"))
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.black.opacity(0.72)))
        .accessibilityIdentifier("playback-switching")
    }

    @ViewBuilder
    private var centerOverlay: some View {
        if engine.didReachEnd {
            Button {
                engine.togglePlayPause()
            } label: {
                Label(tr("重新播放"), systemImage: "arrow.counterclockwise")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Color.black.opacity(0.62)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("playback-replay")
        } else if engine.isReady && !engine.isPlaying && !engine.isSwitching {
            PlaybackCircleButton(
                systemImage: "play.fill",
                label: tr("播放"),
                identifier: "playback-centerPlay",
                size: 60
            ) {
                engine.togglePlayPause()
            }
        }
    }

    private var bottomControls: some View {
        HStack(spacing: 10) {
            Button {
                engine.togglePlayPause()
            } label: {
                Image(systemName: playIcon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!engine.isReady || engine.isSwitching)
            .opacity(!engine.isReady || engine.isSwitching ? 0.45 : 1)
            .accessibilityLabel(playLabel)
            .accessibilityIdentifier("playback-playPause")

            Text(timeText)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityIdentifier("playback-time")

            Slider(
                value: sliderBinding,
                in: 0...max(engine.duration, 0.1),
                onEditingChanged: handleEditingChanged
            )
            .tint(PlaybackTheme.accent)
            .disabled(!engine.isReady || engine.duration <= 0 || engine.isSwitching)
            .frame(minHeight: 44)
            .accessibilityLabel(tr("进度"))
            .accessibilityIdentifier("playback-slider")
        }
        .padding(.leading, leadingInset)
        .padding(.trailing, trailingInset)
        .padding(.bottom, bottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private var playIcon: String {
        if engine.didReachEnd { return "arrow.counterclockwise" }
        return engine.isPlaying ? "pause.fill" : "play.fill"
    }

    private var playLabel: String {
        if engine.didReachEnd { return tr("重新播放") }
        return engine.isPlaying ? tr("暂停") : tr("播放")
    }

    private var timeText: String {
        let shown = isScrubbing ? scrubTime : engine.currentTime
        return "\(PlaybackFormat.time(shown)) / \(PlaybackFormat.time(engine.duration))"
    }

    private var sliderBinding: Binding<Double> {
        Binding(
            get: {
                let value = isScrubbing ? scrubTime : engine.currentTime
                return min(max(value, 0), max(engine.duration, 0.1))
            },
            set: { newValue in
                scrubTime = newValue
                if !isScrubbing {
                    engine.seek(to: newValue)
                }
            }
        )
    }

    private func handleEditingChanged(_ editing: Bool) {
        if editing {
            scrubTime = engine.currentTime
            isScrubbing = true
            cancelAutoHide()
        } else {
            isScrubbing = false
            engine.seek(to: scrubTime)
            if immersive && engine.isPlaying {
                scheduleAutoHide()
            }
        }
    }

    private func handleSurfaceTap() {
        guard immersive else { return }
        if controlsVisible {
            cancelAutoHide()
            withAnimation(.easeInOut(duration: 0.2)) { controlsVisible = false }
        } else {
            withAnimation(.easeInOut(duration: 0.2)) { controlsVisible = true }
            if engine.isPlaying { scheduleAutoHide() }
        }
    }

    private func scheduleAutoHide() {
        cancelAutoHide()
        guard immersive, engine.isPlaying, !engine.isSwitching, engine.switchNotice == nil else { return }
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled, immersive, engine.isPlaying, !engine.isSwitching, engine.switchNotice == nil else { return }
            withAnimation(.easeInOut(duration: 0.2)) { controlsVisible = false }
        }
    }

    private func cancelAutoHide() {
        hideTask?.cancel()
        hideTask = nil
    }
}
