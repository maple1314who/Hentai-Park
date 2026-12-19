import CoreGraphics
import SwiftUI

/// Dark single-image canvas for single-image works and chapter-based manga reading.
///
/// Pages follow the exact `chapters` / `pages` array order. A failed page keeps its position,
/// shows a local retry card, and never blocks previous/next paging. Zoom and pan live in the
/// canvas; paging controls stay independent and reset zoom only after the page actually changes.
@MainActor
public struct GalleryReaderView: View {
    public let workID: String
    public let title: String
    public let chapters: [GalleryChapter]
    public let initialPage: GalleryPageRef?
    public let loader: GalleryImageLoader
    public let tr: (String) -> String
    public let onLocationChange: (GalleryPagePosition) -> Void
    public let onReturn: (GalleryPagePosition?) -> Void
    public let onOpenVideo: (GalleryVideoAttachment) -> Void

    @State private var chapterIndex: Int
    @State private var pageIndex: Int
    @State private var zoomScale: CGFloat = 1
    @State private var zoomOffset: CGSize = .zero
    @GestureState private var pinchScale: CGFloat = 1
    @GestureState private var dragOffset: CGSize = .zero
    @State private var loaded: LoadedPage?
    @State private var failedRef: GalleryPageRef?
    @State private var attempts: [GalleryPageRef: Int] = [:]

    private struct LoadedPage {
        let ref: GalleryPageRef
        let image: CGImage
    }

    public init(
        workID: String,
        title: String,
        chapters: [GalleryChapter],
        initialPage: GalleryPageRef? = nil,
        initialZoomScale: CGFloat = 1,
        loader: @escaping GalleryImageLoader,
        tr: @escaping (String) -> String = { $0 },
        onLocationChange: @escaping (GalleryPagePosition) -> Void = { _ in },
        onReturn: @escaping (GalleryPagePosition?) -> Void,
        onOpenVideo: @escaping (GalleryVideoAttachment) -> Void = { _ in }
    ) {
        self.workID = workID
        self.title = title
        self.chapters = chapters
        self.initialPage = initialPage
        self.loader = loader
        self.tr = tr
        self.onLocationChange = onLocationChange
        self.onReturn = onReturn
        self.onOpenVideo = onOpenVideo
        let catalog = GalleryCatalog(workID: workID, chapters: chapters)
        let resolved = catalog.resolve(initialPage) ?? (chapterIndex: 0, pageIndex: 0)
        _chapterIndex = State(initialValue: resolved.chapterIndex)
        _pageIndex = State(initialValue: resolved.pageIndex)
        _zoomScale = State(initialValue: min(5, max(1, initialZoomScale)))
    }

    public var body: some View {
        GeometryReader { bounds in
            let canvasSize = CGSize(width: max(1, bounds.size.width), height: max(1, bounds.size.height))
            ZStack {
                GalleryPalette.readerBackground.ignoresSafeArea()
                canvasView(canvasSize: canvasSize)
                VStack(spacing: 0) {
                    topBar
                    Spacer(minLength: 0)
                    bottomBar(canvasSize: canvasSize)
                }
            }
            .frame(width: bounds.size.width, height: bounds.size.height)
        }
        .background(GalleryPalette.readerBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task(id: loadTaskID) {
            await loadCurrentPage()
        }
        .onAppear {
            reconcileSelection(with: chapters)
            notifyLocation()
        }
        .onChange(of: currentRef) { _ in
            resetZoom()
            notifyLocation()
        }
        .onChange(of: chapters) { updated in
            reconcileSelection(with: updated)
        }
    }

    // MARK: - Derived state

    private var catalog: GalleryCatalog {
        GalleryCatalog(workID: workID, chapters: chapters)
    }

    private var currentEntry: GalleryCatalogEntry? {
        catalog.entry(chapterIndex: chapterIndex, pageIndex: pageIndex)
    }

    private var currentRef: GalleryPageRef? {
        currentEntry?.ref
    }

    private var currentPosition: GalleryPagePosition? {
        catalog.position(chapterIndex: chapterIndex, pageIndex: pageIndex)
    }

    private var currentChapter: GalleryChapter? {
        chapters.indices.contains(chapterIndex) ? chapters[chapterIndex] : nil
    }

    private var currentPageCount: Int {
        currentChapter?.pages.count ?? 0
    }

    private var currentImageAspect: CGFloat? {
        guard let loaded, loaded.ref == currentRef else { return nil }
        let width = CGFloat(loaded.image.width)
        let height = CGFloat(loaded.image.height)
        guard width > 0, height > 0 else { return nil }
        return width / height
    }

    private var effectiveScale: CGFloat {
        min(5, max(1, zoomScale * pinchScale))
    }

    private var loadTaskID: String {
        guard let ref = currentRef else { return "empty|\(chapterIndex)|\(pageIndex)" }
        return "\(ref.stableID)|\(attempts[ref, default: 0])"
    }

    private var canGoPrevious: Bool {
        catalog.previous(beforeChapter: chapterIndex, page: pageIndex) != nil
    }

    private var canGoNext: Bool {
        catalog.next(afterChapter: chapterIndex, page: pageIndex) != nil
    }

    private var counterText: String {
        GalleryCopy.format(tr("{value0}/{value1} 页"),
                           [String(currentPageCount > 0 ? pageIndex + 1 : 0), String(currentPageCount)])
    }

    private var chapterTitleText: String {
        if let currentChapter {
            return chapterDisplayTitle(currentChapter, index: chapterIndex)
        }
        return title
    }

    private var failureText: String {
        let pageText = GalleryCopy.format(tr("第 {value0} 页"), [String(pageIndex + 1)])
        return "\(pageText) · \(tr("图片加载失败"))"
    }

    // MARK: - Canvas

    @ViewBuilder
    private func canvasView(canvasSize: CGSize) -> some View {
        if let entry = currentEntry {
            switch entry.page.media {
            case .video(let video):
                videoPlaceholder(video)
                    .frame(width: canvasSize.width, height: canvasSize.height)
            case .image:
                ZStack {
                    if let loaded, loaded.ref == currentRef {
                        let aspect = currentImageAspect ?? 1
                        Image(decorative: loaded.image, scale: 1)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: canvasSize.width, height: canvasSize.height)
                            .scaleEffect(effectiveScale)
                            .offset(displayedOffset(canvasSize: canvasSize, aspect: aspect))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text(pageAccessibilityLabel(entry: entry)))
                            .accessibilityValue(Text("\(Int((effectiveScale * 100).rounded()))%"))
                            .accessibilityIdentifier("gallery.reader.image")
                    } else if let ref = currentRef, failedRef == ref {
                        pageFailureView
                    } else {
                        ProgressView()
                            .tint(GalleryPalette.readerInk)
                            .scaleEffect(1.2)
                            .accessibilityIdentifier("gallery.reader.loading")
                    }
                }
                .frame(width: canvasSize.width, height: canvasSize.height)
                .contentShape(Rectangle())
                .gesture(canvasDragGesture(canvasSize: canvasSize))
                .simultaneousGesture(canvasMagnificationGesture(canvasSize: canvasSize))
                .onTapGesture(count: 2) {
                    toggleDoubleTapZoom(canvasSize: canvasSize)
                }
            }
        } else {
            emptyState
                .frame(width: canvasSize.width, height: canvasSize.height)
        }
    }

    private var pageFailureView: some View {
        VStack(spacing: 14) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.system(size: 36, weight: .medium))
                .foregroundColor(GalleryPalette.readerSecondary)
            Text(failureText)
                .font(.subheadline.weight(.medium))
                .foregroundColor(GalleryPalette.readerInk)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("gallery.reader.error")
            Button {
                retryCurrentPage()
            } label: {
                Text(tr("重试"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(Color.black.opacity(0.86))
                    .padding(.horizontal, 22)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(GalleryPalette.readerInk))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gallery.reader.retry")
        }
        .padding(24)
        .frame(maxWidth: 300)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(GalleryPalette.readerSurface.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func videoPlaceholder(_ video: GalleryVideoAttachment) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "film")
                .font(.system(size: 42, weight: .medium))
                .foregroundColor(GalleryPalette.readerSecondary)
            Text(tr("视频"))
                .font(.caption.weight(.semibold))
                .foregroundColor(GalleryPalette.readerSecondary)
            Text(video.title.isEmpty ? tr("视频") : video.title)
                .font(.headline)
                .foregroundColor(GalleryPalette.readerInk)
                .multilineTextAlignment(.center)
            if let duration = video.durationText, !duration.isEmpty {
                Text(duration)
                    .font(.footnote.monospacedDigit())
                    .foregroundColor(GalleryPalette.readerSecondary)
            }
            Button {
                onOpenVideo(video)
            } label: {
                Label(tr("打开"), systemImage: "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(Color.black.opacity(0.86))
                    .padding(.horizontal, 22)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(GalleryPalette.readerInk))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gallery.reader.openVideo")
        }
        .padding(24)
        .frame(maxWidth: 320)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(GalleryPalette.readerSurface.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo")
                .font(.system(size: 36, weight: .medium))
                .foregroundColor(GalleryPalette.readerSecondary)
            Text(tr("这一章没有图片"))
                .font(.subheadline.weight(.medium))
                .foregroundColor(GalleryPalette.readerInk)
        }
    }

    // MARK: - Top / bottom controls

    private var topBar: some View {
        HStack(spacing: 6) {
            Button {
                onReturn(currentPosition)
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                    Text(tr("返回"))
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundColor(GalleryPalette.readerInk)
                .padding(.horizontal, 8)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gallery.reader.back")
            .accessibilityLabel(Text(tr("返回")))

            chapterMenu
            Spacer(minLength: 8)
            Text(counterText)
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundColor(GalleryPalette.readerInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(GalleryPalette.readerControlBackground))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityIdentifier("gallery.reader.counter")
        }
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.black.opacity(0.78), Color.black.opacity(0.0)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
        )
    }

    private var chapterMenu: some View {
        Menu {
            ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                Button {
                    selectChapter(index)
                } label: {
                    if index == chapterIndex && !chapter.pages.isEmpty {
                        Label(chapterDisplayTitle(chapter, index: index), systemImage: "checkmark")
                    } else {
                        Text(chapterDisplayTitle(chapter, index: index))
                    }
                }
                .disabled(chapter.pages.isEmpty)
            }
        } label: {
            HStack(spacing: 4) {
                Text(chapterTitleText)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .foregroundColor(GalleryPalette.readerInk)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(GalleryPalette.readerSecondary)
            }
            .padding(.horizontal, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .disabled(chapters.isEmpty)
        .accessibilityIdentifier("gallery.reader.chapters")
        .accessibilityLabel(Text(tr("章节目录")))
        .accessibilityValue(Text(chapterTitleText))
    }

    private func bottomBar(canvasSize: CGSize) -> some View {
        HStack(spacing: 10) {
            Button {
                goPrevious()
            } label: {
                controlIcon("chevron.left")
            }
            .buttonStyle(.plain)
            .disabled(!canGoPrevious)
            .opacity(canGoPrevious ? 1 : 0.3)
            .accessibilityLabel(Text(tr("上一页")))
            .accessibilityIdentifier("gallery.reader.previous")

            Spacer(minLength: 0)

            HStack(spacing: 2) {
                Button {
                    zoomOut(canvasSize: canvasSize)
                } label: {
                    controlIcon("minus.magnifyingglass")
                }
                .buttonStyle(.plain)
                .disabled(currentImageAspect == nil || zoomScale <= 1.001)
                .opacity(currentImageAspect != nil && zoomScale > 1.001 ? 1 : 0.3)
                .accessibilityLabel(Text(tr("缩小")))
                .accessibilityIdentifier("gallery.reader.zoomOut")

                Text("\(Int((effectiveScale * 100).rounded()))%")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(GalleryPalette.readerInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(minWidth: 46, minHeight: 44)
                    .accessibilityIdentifier("gallery.reader.zoom")

                Button {
                    zoomIn(canvasSize: canvasSize)
                } label: {
                    controlIcon("plus.magnifyingglass")
                }
                .buttonStyle(.plain)
                .disabled(currentImageAspect == nil || zoomScale >= 4.999)
                .opacity(currentImageAspect != nil && zoomScale < 4.999 ? 1 : 0.3)
                .accessibilityLabel(Text(tr("放大")))
                .accessibilityIdentifier("gallery.reader.zoomIn")

                if zoomScale > 1.001 {
                    Button {
                        resetZoom(animated: true)
                    } label: {
                        controlIcon("arrow.counterclockwise")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(tr("重置缩放")))
                    .accessibilityIdentifier("gallery.reader.zoomReset")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Capsule().fill(GalleryPalette.readerControlBackground))

            Spacer(minLength: 0)

            Button {
                goNext()
            } label: {
                controlIcon("chevron.right")
            }
            .buttonStyle(.plain)
            .disabled(!canGoNext)
            .opacity(canGoNext ? 1 : 0.3)
            .accessibilityLabel(Text(tr("下一页")))
            .accessibilityIdentifier("gallery.reader.next")
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.black.opacity(0.0), Color.black.opacity(0.78)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func controlIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(GalleryPalette.readerInk)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    // MARK: - Geometry & gestures

    private func fittedSize(canvas: CGSize, aspect: CGFloat) -> CGSize {
        guard canvas.width > 0, canvas.height > 0, aspect > 0 else { return .zero }
        if canvas.width / canvas.height > aspect {
            let height = canvas.height
            return CGSize(width: height * aspect, height: height)
        } else {
            let width = canvas.width
            return CGSize(width: width, height: width / aspect)
        }
    }

    private func clampedOffset(_ proposed: CGSize, scale: CGFloat, canvas: CGSize, aspect: CGFloat) -> CGSize {
        guard scale > 1.001, canvas.width > 0, canvas.height > 0, aspect > 0 else { return .zero }
        let fitted = fittedSize(canvas: canvas, aspect: aspect)
        let maxX = max(0, (fitted.width * scale - canvas.width) / 2)
        let maxY = max(0, (fitted.height * scale - canvas.height) / 2)
        return CGSize(width: min(maxX, max(-maxX, proposed.width)),
                      height: min(maxY, max(-maxY, proposed.height)))
    }

    private func displayedOffset(canvasSize: CGSize, aspect: CGFloat) -> CGSize {
        let proposed = CGSize(width: zoomOffset.width + dragOffset.width,
                              height: zoomOffset.height + dragOffset.height)
        return clampedOffset(proposed, scale: effectiveScale, canvas: canvasSize, aspect: aspect)
    }

    private func canvasDragGesture(canvasSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($dragOffset) { value, state, _ in
                guard effectiveScale > 1.001 else { return }
                state = value.translation
            }
            .onEnded { value in
                if effectiveScale > 1.001 {
                    let aspect = currentImageAspect ?? 1
                    let proposed = CGSize(width: zoomOffset.width + value.translation.width,
                                          height: zoomOffset.height + value.translation.height)
                    zoomOffset = clampedOffset(proposed, scale: zoomScale, canvas: canvasSize, aspect: aspect)
                } else {
                    let horizontal = value.translation.width
                    let vertical = value.translation.height
                    guard abs(horizontal) > 56, abs(horizontal) > abs(vertical) * 1.4 else { return }
                    if horizontal < 0 { goNext() } else { goPrevious() }
                }
            }
    }

    private func canvasMagnificationGesture(canvasSize: CGSize) -> some Gesture {
        MagnificationGesture()
            .updating($pinchScale) { value, state, _ in
                state = value
            }
            .onEnded { value in
                let newScale = min(5, max(1, zoomScale * value))
                zoomScale = newScale
                if newScale <= 1.001 {
                    zoomScale = 1
                    zoomOffset = .zero
                } else {
                    zoomOffset = clampedOffset(zoomOffset, scale: newScale, canvas: canvasSize,
                                               aspect: currentImageAspect ?? 1)
                }
            }
    }

    private func zoomIn(canvasSize: CGSize) {
        guard let aspect = currentImageAspect else { return }
        let newScale = min(5, zoomScale + 0.5)
        withAnimation(.easeOut(duration: 0.16)) {
            zoomScale = newScale
            zoomOffset = clampedOffset(zoomOffset, scale: newScale, canvas: canvasSize, aspect: aspect)
        }
    }

    private func zoomOut(canvasSize: CGSize) {
        guard let aspect = currentImageAspect else { return }
        let newScale = max(1, zoomScale - 0.5)
        withAnimation(.easeOut(duration: 0.16)) {
            zoomScale = newScale
            if newScale <= 1.001 {
                zoomScale = 1
                zoomOffset = .zero
            } else {
                zoomOffset = clampedOffset(zoomOffset, scale: newScale, canvas: canvasSize, aspect: aspect)
            }
        }
    }

    private func resetZoom(animated: Bool = false) {
        let updates = {
            zoomScale = 1
            zoomOffset = .zero
        }
        if animated {
            withAnimation(.easeOut(duration: 0.16)) { updates() }
        } else {
            updates()
        }
    }

    private func toggleDoubleTapZoom(canvasSize: CGSize) {
        guard let aspect = currentImageAspect else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            if zoomScale > 1.05 {
                zoomScale = 1
                zoomOffset = .zero
            } else {
                zoomScale = 2.5
                zoomOffset = clampedOffset(.zero, scale: 2.5, canvas: canvasSize, aspect: aspect)
            }
        }
    }

    // MARK: - Paging, chapters, loading

    private func goNext() {
        guard let next = catalog.next(afterChapter: chapterIndex, page: pageIndex) else { return }
        chapterIndex = next.chapterIndex
        pageIndex = next.pageIndex
    }

    private func goPrevious() {
        guard let previous = catalog.previous(beforeChapter: chapterIndex, page: pageIndex) else { return }
        chapterIndex = previous.chapterIndex
        pageIndex = previous.pageIndex
    }

    private func selectChapter(_ index: Int) {
        guard let first = catalog.firstPage(inChapter: index) else { return }
        chapterIndex = first.chapterIndex
        pageIndex = first.pageIndex
    }

    private func chapterDisplayTitle(_ chapter: GalleryChapter, index: Int) -> String {
        chapter.title.isEmpty ? "\(tr("章节")) \(index + 1)" : chapter.title
    }

    private func pageAccessibilityLabel(entry: GalleryCatalogEntry) -> String {
        let pageText = GalleryCopy.format(tr("第 {value0} 页"), [String(entry.pageIndex + 1)])
        if let title = entry.page.title, !title.isEmpty {
            return "\(title) · \(pageText)"
        }
        return pageText
    }

    private func notifyLocation() {
        if let position = currentPosition {
            onLocationChange(position)
        }
    }

    private func reconcileSelection(with updatedChapters: [GalleryChapter]) {
        let updatedCatalog = GalleryCatalog(workID: workID, chapters: updatedChapters)
        if updatedCatalog.entry(chapterIndex: chapterIndex, pageIndex: pageIndex) != nil { return }
        if let resolved = updatedCatalog.resolve(initialPage) {
            chapterIndex = resolved.chapterIndex
            pageIndex = resolved.pageIndex
        } else {
            chapterIndex = 0
            pageIndex = 0
        }
    }

    @MainActor
    private func loadCurrentPage() async {
        guard let entry = currentEntry, let ref = currentRef else {
            loaded = nil
            failedRef = nil
            return
        }
        switch entry.page.media {
        case .video:
            loaded = nil
            failedRef = nil
        case .image:
            if failedRef == ref { return }
            do {
                let image = try await loader(
                    GalleryImageRequest(workID: workID, page: entry.page, purpose: .full, maxPixelSize: 2400)
                )
                try Task.checkCancellation()
                guard currentRef == ref else { return }
                loaded = LoadedPage(ref: ref, image: image)
                failedRef = nil
            } catch {
                if Task.isCancelled { return }
                guard currentRef == ref else { return }
                loaded = nil
                failedRef = ref
            }
        }
    }

    private func retryCurrentPage() {
        guard let ref = currentRef else { return }
        if failedRef == ref { failedRef = nil }
        attempts[ref, default: 0] += 1
    }
}
