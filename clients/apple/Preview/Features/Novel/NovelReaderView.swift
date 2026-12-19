import SwiftUI

private struct NovelParagraphFramesKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

private final class NovelViewport {
    var frames: [String: CGRect] = [:]
    var height: CGFloat = 0

    func paragraph(in content: NovelChapterContent) -> String? {
        guard height > 0 else { return nil }
        return NovelAnchorResolver.resolve(frames: frames,
                                           readingLine: NovelAnchorResolver.readingLine(viewportHeight: height),
                                           order: content.paragraphs.map(\.id))
    }
}

private enum ScrollKind: Equatable {
    case top
    case paragraph(String)
}

private enum ScrollReason: Equatable {
    case chapterLoad
    case sessionRestore
    case appearanceChange
}

private struct NovelScrollRequest: Equatable {
    let kind: ScrollKind
    let reason: ScrollReason
}

private struct ChapterLoadKey: Hashable {
    let bookID: String
    let attempt: Int
}

private struct ContentLoadKey: Hashable {
    let bookID: String
    let chapterID: String?
    let attempt: Int
}

struct NovelReaderView: View {
    static let topMarkerID = "novel.reader.top"
    static let scrollSpace = "novel.reader.scroll"

    let book: NovelBook
    let chapterID: String?
    let provider: any NovelContentProviding
    @ObservedObject var session: NovelSessionStore
    let tr: NovelTr
    let onBack: () -> Void

    @State private var activeChapterID: String?
    @State private var chaptersState: NovelLoadState<[NovelChapterSummary]> = .loading
    @State private var phase: NovelReaderPhase = .loading
    @State private var contentAttempt = 0
    @State private var catalogAttempt = 0
    @State private var scrollTicket = 0
    @State private var scrollRequest: NovelScrollRequest?
    @State private var viewport = NovelViewport()
    @State private var currentAnchor: NovelAnchor?
    @State private var currentParagraphIndex = 0
    @State private var isRestoringAnchor = false
    @State private var showAppearance = false
    @State private var showCatalog = false
    @State private var toastText: String?
    @State private var toastTicket = 0

    init(
        book: NovelBook,
        chapterID: String? = nil,
        provider: any NovelContentProviding,
        session: NovelSessionStore,
        tr: @escaping NovelTr = { $0 },
        onBack: @escaping () -> Void
    ) {
        self.book = book
        self.chapterID = chapterID
        self.provider = provider
        self.session = session
        self.tr = tr
        self.onBack = onBack
        _activeChapterID = State(initialValue: chapterID ?? session.position(for: book.id)?.chapterID)
    }

    private var paper: NovelPaperColors { session.appearance.paper.colors }
    private var appearance: NovelAppearance { session.appearance }
    private var loadedContent: NovelChapterContent? {
        if case .loaded(let content) = phase { return content }
        return nil
    }

    var body: some View {
        GeometryReader { bounds in
            ZStack(alignment: .top) {
                paper.background.ignoresSafeArea()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            if let content = loadedContent {
                                Color.clear
                                    .frame(height: 1)
                                    .id(NovelReaderView.topMarkerID)
                                chapterHeader(content)
                                ForEach(Array(content.paragraphs.enumerated()), id: \.element.id) { index, paragraph in
                                    paragraphView(content, paragraph, index: index)
                                }
                                chapterEnd(content)
                            } else {
                                stateView
                                    .padding(.top, 72)
                                    .padding(.bottom, 64)
                                    .frame(maxWidth: 640, alignment: .leading)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .frame(maxWidth: 640, alignment: .leading)
                        .padding(.horizontal, 24)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, max(60, bounds.size.height * 0.72))
                    }
                    .coordinateSpace(name: NovelReaderView.scrollSpace)
                    .onPreferenceChange(NovelParagraphFramesKey.self) { frames in
                        viewport.frames = frames
                        viewport.height = bounds.size.height
                        handleFrames(frames, viewportHeight: bounds.size.height)
                    }
                    .task(id: scrollTicket) {
                        await performScrollRequest(proxy)
                    }
                }

                NovelTopToolbar(
                    colors: paper,
                    tr: tr,
                    centerTitle: toolbarTitle,
                    appearanceEnabled: loadedContent != nil,
                    onBack: {
                        closeOverlays()
                        onBack()
                    },
                    onCatalog: { toggleCatalog() },
                    onAppearance: { toggleAppearance() }
                )
                .zIndex(2)

                if showCatalog {
                    GeometryReader { panelBounds in
                        ZStack(alignment: .bottom) {
                            Color.black.opacity(0.28)
                                .ignoresSafeArea()
                                .onTapGesture { toggleCatalog() }
                            NovelChapterCatalogPanel(
                                book: book,
                                chapters: chaptersState,
                                activeChapterID: activeChapterID,
                                savedChapterID: savedChapterForCatalog,
                                colors: paper,
                                tr: tr,
                                maxHeight: panelBounds.size.height * 0.6,
                                onSelect: { selectChapter($0) },
                                onRetry: { catalogAttempt += 1 },
                                onClose: { toggleCatalog() }
                            )
                            .padding(.horizontal, 10)
                            .padding(.bottom, 8)
                        }
                    }
                    .transition(.opacity)
                    .zIndex(6)
                }

                if showAppearance {
                    ZStack(alignment: .bottom) {
                        Color.black.opacity(0.16)
                            .ignoresSafeArea()
                            .onTapGesture { toggleAppearance() }
                        NovelAppearancePanel(
                            appearance: appearance,
                            colors: paper,
                            tr: tr,
                            positionSummary: positionSummary,
                            onChange: { applyAppearance($0) },
                            onClose: { toggleAppearance() }
                        )
                        .padding(.horizontal, 10)
                        .padding(.bottom, 8)
                    }
                    .transition(.opacity)
                    .zIndex(6)
                }

                if let toastText {
                    toast(toastText)
                }
            }
        }
        .preferredColorScheme(paper.isDark ? .dark : .light)
        .onChange(of: chapterID) { newValue in
            if let newValue, newValue != activeChapterID {
                selectChapter(newValue)
            }
        }
        .task(id: ChapterLoadKey(bookID: book.id, attempt: catalogAttempt)) {
            await loadChapterList()
        }
        .task(id: ContentLoadKey(bookID: book.id, chapterID: activeChapterID, attempt: contentAttempt)) {
            await loadContent()
        }
    }

    // MARK: - Content

    private func chapterHeader(_ content: NovelChapterContent) -> some View {
        let summary = summary(for: content.chapterID)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(book.title)
                    .font(.system(size: 12, weight: .semibold))
                    .kerning(1.4)
                Text("·")
                    .font(.caption)
                Text(NovelCopy.chapterOrdinal(summary?.ordinal ?? 0, tr: tr))
                    .font(.system(size: 12, weight: .semibold))
                    .kerning(1.2)
            }
            .foregroundColor(paper.secondary)
            Text(content.title ?? summary?.title ?? "")
                .font(.novelSerif(32, weight: .bold))
                .foregroundColor(paper.ink)
                .fixedSize(horizontal: false, vertical: true)
            Rectangle()
                .fill(paper.accent)
                .frame(width: 40, height: 2)
                .padding(.top, 6)
        }
        .padding(.top, 72)
        .padding(.bottom, 30)
    }

    private func paragraphView(_ content: NovelChapterContent, _ paragraph: NovelParagraph, index: Int) -> some View {
        Text("　　" + paragraph.text)
            .font(.system(size: appearance.fontSize, design: appearance.fontDesign))
            .lineSpacing(appearance.lineSpacing.points)
            .foregroundColor(paper.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
            .padding(.bottom, index + 1 < content.paragraphs.count ? paragraphGap : 0)
            .background(
                GeometryReader { geometry in
                    Color.clear.preference(
                        key: NovelParagraphFramesKey.self,
                        value: [paragraph.id: geometry.frame(in: .named(NovelReaderView.scrollSpace))]
                    )
                }
            )
            .id(paragraph.id)
            .accessibilityIdentifier("novel.paragraph.\(paragraph.id)")
            .accessibilityLabel(Text(paragraph.text))
    }

    private var paragraphGap: CGFloat {
        max(12, appearance.lineSpacing.points + appearance.fontSize * 0.42)
    }

    @ViewBuilder
    private func chapterEnd(_ content: NovelChapterContent) -> some View {
        VStack(spacing: 22) {
            HStack(spacing: 12) {
                Rectangle().fill(paper.hairline).frame(height: 0.8)
                Text(tr("本章完"))
                    .font(.system(size: 11, weight: .semibold))
                    .kerning(2)
                    .foregroundColor(paper.secondary)
                Rectangle().fill(paper.hairline).frame(height: 0.8)
            }
            .padding(.top, 44)
            .padding(.horizontal, 24)

            HStack(spacing: 12) {
                if let previous = previousChapter {
                    chapterNavButton(tr("上一章"), pointsLeft: true, identifier: "novel.chapter.previous", enabled: true) {
                        selectChapter(previous.id)
                    }
                } else {
                    chapterNavButton(tr("上一章"), pointsLeft: true, identifier: "novel.chapter.previous", enabled: false) {}
                }
                if let next = nextChapter {
                    chapterNavButton(tr("下一章"), pointsLeft: false, identifier: "novel.chapter.next", enabled: true) {
                        selectChapter(next.id)
                    }
                } else {
                    chapterNavButton(tr("下一章"), pointsLeft: false, identifier: "novel.chapter.next", enabled: false) {}
                }
            }
        }
        .padding(.top, 12)
    }

    private func chapterNavButton(_ title: String, pointsLeft: Bool, identifier: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if pointsLeft {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                }
                Text(title).font(.subheadline.weight(.semibold))
                if !pointsLeft {
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                }
            }
            .foregroundColor(enabled ? paper.ink : paper.secondary.opacity(0.5))
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(paper.surface.opacity(enabled ? 1 : 0.55))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(paper.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(NovelPressableStyle())
        .disabled(!enabled)
        .accessibilityIdentifier(identifier)
    }

    private var stateView: some View {
        NovelReaderStateView(
            kind: stateKind,
            chapterLabel: stateChapterLabel,
            colors: paper,
            tr: tr,
            onCatalog: { toggleCatalog() },
            onRetry: { retryCurrent() },
            onBack: { onBack() }
        )
    }

    private var stateKind: NovelReaderStateView.StateKind {
        switch phase {
        case .loading: return .loading
        case .empty: return .empty
        case .noChapters: return .noChapters
        case .failed: return .failed
        case .loaded: return .loading
        }
    }

    private var stateChapterLabel: String? {
        guard let id = activeChapterID, let summary = summary(for: id) else { return nil }
        return summary.displayLabel(tr: tr)
    }

    private func toast(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 15))
                .foregroundColor(paper.accent)
            Text(message)
                .font(.footnote.weight(.medium))
                .foregroundColor(paper.ink)
        }
        .padding(.horizontal, 16)
        .frame(height: 40)
        .background(paper.surface)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(paper.hairline, lineWidth: 0.8))
        .shadow(color: paper.ink.opacity(paper.isDark ? 0.4 : 0.12), radius: 12, y: 4)
        .padding(.top, 66)
        .accessibilityIdentifier("novel.reader.toast")
        .transition(.opacity.combined(with: .move(edge: .top)))
        .task(id: toastTicket) {
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if !Task.isCancelled, self.toastText == message {
                withAnimation(.easeOut(duration: 0.2)) {
                    self.toastText = nil
                }
            }
        }
        .zIndex(12)
    }

    // MARK: - Derived state

    private func summary(for chapterID: String) -> NovelChapterSummary? {
        guard case .loaded(let list) = chaptersState else { return nil }
        return list.first { $0.id == chapterID }
    }

    private var chapters: [NovelChapterSummary] {
        if case .loaded(let list) = chaptersState { return list }
        return []
    }

    private var activeIndex: Int? {
        guard let id = activeChapterID else { return nil }
        return chapters.firstIndex { $0.id == id }
    }

    private var previousChapter: NovelChapterSummary? {
        guard let index = activeIndex, index > 0 else { return nil }
        return chapters[index - 1]
    }

    private var nextChapter: NovelChapterSummary? {
        guard let index = activeIndex, index + 1 < chapters.count else { return nil }
        return chapters[index + 1]
    }

    private var toolbarTitle: String? {
        guard let id = activeChapterID, let summary = summary(for: id) else { return book.title }
        return summary.displayLabel(tr: tr)
    }

    private var savedChapterForCatalog: String? {
        let saved = session.position(for: book.id)?.chapterID
        return saved == activeChapterID ? nil : saved
    }

    private var positionSummary: String? {
        guard let content = loadedContent, let anchor = currentAnchor, anchor.chapterID == content.chapterID else {
            return nil
        }
        let ordinal = summary(for: content.chapterID)?.ordinal ?? 0
        return NovelCopy.text(
            "第 {value0} 章 · 第 {value1} 段 / 共 {value2} 段",
            ["\(ordinal)", "\(currentParagraphIndex + 1)", "\(content.paragraphs.count)"],
            tr: tr
        )
    }

    // MARK: - Loading

    private func loadChapterList() async {
        chaptersState = .loading
        do {
            let list = try await provider.chapters(for: book.id)
            try Task.checkCancellation()
            chaptersState = .loaded(list)
            if activeChapterID == nil {
                let saved = session.position(for: book.id)?.chapterID
                if let saved, let match = list.first(where: { $0.id == saved }) {
                    activeChapterID = match.id
                } else if let first = list.first {
                    activeChapterID = first.id
                } else {
                    phase = .noChapters
                }
            }
        } catch {
            if Task.isCancelled { return }
            chaptersState = .failed
            if activeChapterID == nil {
                phase = .failed
            }
        }
    }

    private func ensureChapters() async {
        if case .loaded = chaptersState { return }
        guard let list = try? await provider.chapters(for: book.id) else { return }
        if !Task.isCancelled {
            chaptersState = .loaded(list)
        }
    }

    private func loadContent() async {
        guard let chapterID = activeChapterID else { return }
        phase = .loading
        currentAnchor = nil
        currentParagraphIndex = 0
        await ensureChapters()
        do {
            let content = try await provider.content(for: book.id, chapterID: chapterID)
            try Task.checkCancellation()
            guard activeChapterID == chapterID else { return }
            guard !content.paragraphs.isEmpty else {
                phase = .empty
                return
            }
            let restore = session.anchor(bookID: book.id, chapterID: chapterID).flatMap { anchor in
                content.paragraphs.contains { $0.id == anchor.paragraphID } ? anchor : nil
            }
            let anchor = restore ?? NovelAnchor(chapterID: chapterID, paragraphID: content.paragraphs[0].id)
            let index = content.paragraphs.firstIndex(where: { $0.id == anchor.paragraphID }) ?? 0
            phase = .loaded(content)
            currentAnchor = anchor
            currentParagraphIndex = index
            isRestoringAnchor = true
            recordPosition(content: content, anchor: anchor, paragraphIndex: index)
            if let restore {
                scheduleScroll(NovelScrollRequest(kind: .paragraph(restore.paragraphID), reason: .sessionRestore))
            } else {
                scheduleScroll(NovelScrollRequest(kind: .top, reason: .chapterLoad))
            }
        } catch {
            if Task.isCancelled { return }
            guard activeChapterID == chapterID else { return }
            phase = .failed
        }
    }

    private func recordPosition(content: NovelChapterContent, anchor: NovelAnchor, paragraphIndex: Int) {
        let summary = summary(for: content.chapterID)
        session.record(
            NovelReadingPosition(
                chapterID: content.chapterID,
                chapterOrdinal: summary?.ordinal ?? 0,
                chapterTitle: summary?.title ?? content.title ?? "",
                anchor: anchor,
                paragraphNumber: paragraphIndex + 1,
                paragraphCount: content.paragraphs.count
            ),
            bookID: book.id
        )
    }

    private func retryCurrent() {
        contentAttempt += 1
        if case .loaded = chaptersState {} else {
            catalogAttempt += 1
        }
    }

    // MARK: - Navigation

    private func selectChapter(_ id: String) {
        closeOverlays()
        if id == activeChapterID {
            switch phase {
            case .failed:
                contentAttempt += 1
            default:
                break
            }
            return
        }
        activeChapterID = id
        phase = .loading
        currentAnchor = nil
        currentParagraphIndex = 0
        toastText = nil
    }

    private func toggleAppearance() {
        withAnimation(.easeOut(duration: 0.2)) {
            showCatalog = false
            showAppearance.toggle()
        }
    }

    private func toggleCatalog() {
        withAnimation(.easeOut(duration: 0.2)) {
            showAppearance = false
            showCatalog.toggle()
        }
    }

    private func closeOverlays() {
        withAnimation(.easeOut(duration: 0.2)) {
            showAppearance = false
            showCatalog = false
        }
    }

    // MARK: - Anchor restoration

    private func applyAppearance(_ next: NovelAppearance) {
        guard next != session.appearance else { return }
        if let content = loadedContent {
            isRestoringAnchor = true
            session.appearance = next
            let topAnchor = NovelAnchor(chapterID: content.chapterID, paragraphID: content.paragraphs[0].id)
            let held = currentAnchor ?? topAnchor
            let targetID = content.paragraphs.contains(where: { $0.id == held.paragraphID })
                ? held.paragraphID : content.paragraphs[0].id
            scheduleScroll(NovelScrollRequest(kind: .paragraph(targetID), reason: .appearanceChange))
        } else {
            session.appearance = next
        }
    }

    private func scheduleScroll(_ request: NovelScrollRequest) {
        scrollRequest = request
        scrollTicket += 1
    }

    private func performScrollRequest(_ proxy: ScrollViewProxy) async {
        guard let request = scrollRequest else { return }
        try? await Task.sleep(nanoseconds: 70_000_000)
        guard !Task.isCancelled else { return }
        for _ in 0..<3 {
            switch request.kind {
            case .top: proxy.scrollTo(NovelReaderView.topMarkerID, anchor: .top)
            case .paragraph(let id): proxy.scrollTo(id, anchor: NovelAnchorResolver.restoreUnitPoint)
            }
            try? await Task.sleep(nanoseconds: 90_000_000)
            guard !Task.isCancelled else { return }
            guard case .paragraph(let id) = request.kind, let content = loadedContent,
                  viewport.paragraph(in: content) != id else { break }
        }
        completeScroll(request)
    }

    private func completeScroll(_ request: NovelScrollRequest) {
        guard let content = loadedContent else {
            isRestoringAnchor = false
            return
        }
        defer { isRestoringAnchor = false }
        guard let paragraphID = viewport.paragraph(in: content) else { return }
        guard let index = content.paragraphs.firstIndex(where: { $0.id == paragraphID }) else {
            isRestoringAnchor = false
            return
        }
        currentAnchor = NovelAnchor(chapterID: content.chapterID, paragraphID: paragraphID)
        currentParagraphIndex = index
        recordPosition(content: content, anchor: NovelAnchor(chapterID: content.chapterID, paragraphID: paragraphID), paragraphIndex: index)
        if case .paragraph(let target) = request.kind, target != paragraphID { return }
        switch request.reason {
        case .appearanceChange:
            showToast(NovelCopy.text("已回到原段 · 第 {value0} 段", ["\(index + 1)"], tr: tr))
        case .sessionRestore:
            showToast(NovelCopy.text("已恢复上次读到 · 第 {value0} 段", ["\(index + 1)"], tr: tr))
        case .chapterLoad:
            break
        }
        isRestoringAnchor = false
    }

    private func showToast(_ message: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            toastText = message
        }
        toastTicket += 1
    }

    private func handleFrames(_ frames: [String: CGRect], viewportHeight: CGFloat) {
        guard let content = loadedContent, !isRestoringAnchor, !showAppearance, !showCatalog else { return }
        guard let id = NovelAnchorResolver.resolve(
            frames: frames,
            readingLine: NovelAnchorResolver.readingLine(viewportHeight: viewportHeight),
            order: content.paragraphs.map(\.id)
        ) else { return }
        guard let index = content.paragraphs.firstIndex(where: { $0.id == id }) else { return }
        let anchor = NovelAnchor(chapterID: content.chapterID, paragraphID: id)
        if currentAnchor != anchor {
            currentAnchor = anchor
            currentParagraphIndex = index
            recordPosition(content: content, anchor: anchor, paragraphIndex: index)
        }
    }
}