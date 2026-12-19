import SwiftUI
#if os(iOS)
import UIKit
#endif

struct PreviewRootView: View {
    private let copy: PreviewCopy
    @StateObject private var navigation = ParkNavigationState()
    @StateObject private var session: PreviewWindowSession

    init() {
        let copy = PreviewCopy()
        self.copy = copy
        _session = StateObject(wrappedValue: PreviewWindowSession(tr: copy.tr))
    }

    var body: some View {
        PreviewNavigationHost(navigation: navigation, tr: copy.tr) { area in
            PreviewAreaRoot(area: area, session: session, tr: copy.tr, open: navigation.open,
                            openOffline: { navigation.push(.offlinePreview($0)) },
                            enterHall: { navigation.push($0.route) },
                            openExample: { navigation.push(.moduleExample) })
        } destination: { route in
            PreviewRouteView(route: route, session: session, tr: copy.tr, open: navigation.open, back: navigation.pop)
        }
    }
}

enum PreviewLayout {
    static func usesSidebar(width: CGFloat) -> Bool {
        #if os(iOS)
        return UIDevice.current.userInterfaceIdiom == .pad && width >= 740
        #else
        return width >= 740
        #endif
    }
}

struct PreviewNavigationHost<Root: View, Destination: View>: View {
    @ObservedObject var navigation: ParkNavigationState
    let tr: (String) -> String
    @ViewBuilder let root: (ParkArea) -> Root
    @ViewBuilder let destination: (ParkRoute) -> Destination

    var body: some View {
        GeometryReader { bounds in
            ZStack {
                ParkRewriteShell(wide: PreviewLayout.usesSidebar(width: bounds.size.width),
                                 area: $navigation.area, tr: tr) {
                    ZStack {
                        ForEach(ParkArea.allCases, id: \.self) { area in
                            pages(for: area).previewVisible(area == navigation.area)
                        }
                    }
                }
                .previewVisible(!navigation.hidesNavigation)

                if let route = navigation.currentRoute, route.hidesNavigation {
                    page(for: route)
                }
            }
        }
    }

    private func pages(for area: ParkArea) -> some View {
        let path = navigation.path(for: area).filter { !$0.hidesNavigation }
        return ZStack {
            root(area).previewVisible(path.isEmpty)
            ForEach(path.indices, id: \.self) { index in
                page(for: path[index]).previewVisible(index == path.indices.last)
            }
        }
    }

    private func page(for route: ParkRoute) -> some View {
        destination(route)
            .id(route)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ParkShellPalette.page.ignoresSafeArea())
    }
}

private extension View {
    func previewVisible(_ visible: Bool) -> some View {
        opacity(visible ? 1 : 0)
            .allowsHitTesting(visible)
            .disabled(!visible)
            .accessibilityHidden(!visible)
    }
}

struct PreviewAreaRoot: View {
    let area: ParkArea
    @ObservedObject var session: PreviewWindowSession
    let tr: (String) -> String
    let open: (ParkOpenRequest) -> Void
    let openOffline: (ParkOpenRequest) -> Void
    let enterHall: (ParkDiscoveryHall) -> Void
    let openExample: () -> Void

    var body: some View {
        switch area {
        case .discover:
            PreviewDiscoveryHome(history: session.history, tr: tr, open: open, enter: enterHall, example: openExample)
        case .search:
            let sites = session.searchSites
            let scope = Set(sites.filter { DiscoverySearchScope.isEligible($0, mode: .all) }.map(\.key))
            DiscoveryFeatureView(sites: sites, provider: session.discovery.provider,
                                 tr: discoveryTranslator(host: tr, copy: session.discoveryCopy)) { open($0.parkRequest) }
                .id(scope)
        case .library:
            ParkLibraryView(store: session.library, tr: tr, onOpen: open, onOpenOffline: openOffline)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("park-area-library")
        case .settings:
            ParkSettingsView(settings: session.settings, onChange: session.apply, tr: tr)
        }
    }
}

struct PreviewRouteView: View {
    let route: ParkRoute
    let session: PreviewWindowSession
    let tr: (String) -> String
    let open: (ParkOpenRequest) -> Void
    let back: () -> Void

    var body: some View {
        if let hall = ParkDiscoveryHall.allCases.first(where: { $0.route == route }) {
            PreviewHallPage(hall: hall, videos: PreviewSearchClip.hallItems, tr: tr, open: open, back: back)
        } else if route == .moduleExample {
            ParkModuleExampleView(items: ParkModuleExampleItem.directory(tr: tr), onOpen: open, onBack: back, tr: tr)
        } else if let request = route.request {
            if route == .offlinePreview(request) {
                offline(request)
            } else {
                destination(request)
            }
        }
    }

    @ViewBuilder private func offline(_ request: ParkOpenRequest) -> some View {
        if session.library.offlineWorks.contains(where: { $0.work.content == request.content && $0.availability != .missing }) {
            if request.content == PreviewLibraryFixtures.novel, let book = PreviewBooks.resolve(request.content) {
                reader(book, chapter: request.chapterID)
            } else if request.content == PreviewLibraryFixtures.video, request.chapterID == "1",
                      let clip = PreviewSearchClip.resolve(request.content),
                      PlaybackDemo.sampleURL(named: "sample-sunrise") != nil {
                player(clip, request: request, offlineEpisode: "1")
            } else {
                notice("离线文件不可用，请检查存储位置后重试")
            }
        } else {
            notice("离线文件不可用，请检查存储位置后重试")
        }
    }

    @ViewBuilder private func destination(_ request: ParkOpenRequest) -> some View {
        if request.content == ParkModuleExampleItem.novelShelf {
            NovelRootView(books: NovelDemoData.books, provider: NovelDemoProvider(),
                          session: session.novels, tr: tr, onExit: back)
        } else if let book = PreviewBooks.resolve(request.content) {
            if request.intent == .read || request.chapterID != nil {
                reader(book, chapter: request.chapterID)
            } else {
                NovelBookView(book: book, provider: NovelDemoProvider(), session: session.novels, tr: tr,
                              onOpenChapter: { open(.init(content: request.content, chapterID: $0, intent: .read)) },
                              onBack: back)
            }
        } else if let clip = PreviewSearchClip.resolve(request.content) {
            player(clip, request: request)
        } else if request.content == PreviewGalleryEntry.work.content {
            gallery(request)
        } else if let item = PreviewMoreAdapter.items.first(where: { $0.content == request.content }) {
            PreviewMoreAdapter(item: item, tr: tr, back: back)
        } else {
            let reason: String = {
                switch request.content.kind {
                case .video: return "此影片暂无可用播放地址"
                case .live: return "直播间暂无可用播放地址"
                case .image, .comic: return "此图集没有可用图片"
                case .novel: return "本章暂无正文"
                default: return "暂无内容"
                }
            }()
            notice(reason)
        }
    }

    private func reader(_ book: NovelBook, chapter: String?) -> some View {
        NovelReaderView(book: book, chapterID: chapter, provider: NovelDemoProvider(),
                        session: session.novels, tr: tr, onBack: back)
    }

    private func player(_ clip: PreviewSearchClip, request: ParkOpenRequest, offlineEpisode: String? = nil) -> some View {
        PreviewClipPlayer(content: request.content, clip: clip, chapterID: request.chapterID, offlineEpisode: offlineEpisode,
                          resume: session.history.playback(for: request.content), tr: tr,
                          onExit: { session.history.record($0, content: request.content, title: clip.title) }, back: back)
    }

    @ViewBuilder private func gallery(_ request: ParkOpenRequest) -> some View {
        let saved: GalleryPagePosition? = {
            if case .gallery(let position) = session.history.visit(for: request.content)?.position { return position }
            return nil
        }()
        let explicit = PreviewGalleryEntry.page(for: request)
        if (request.page != nil || request.chapterID != nil) && explicit == nil {
            notice("图集编号无效")
        } else {
            let page = explicit ?? (request.intent == .read ? saved?.ref : nil)
            PreviewGalleryEntry(page: page, albumPosition: saved, onLocation: session.history.record,
                                tr: tr, back: back)
        }
    }

    private func notice(_ reason: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: back) {
                Label(tr("返回"), systemImage: "chevron.backward").frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("park-back")
            Text(tr("仅预览")).font(.headline)
            Text(tr(reason)).foregroundStyle(.secondary)
        }
        .padding().frame(maxWidth: 720, maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .contain).accessibilityIdentifier("park-work-detail")
    }
}

struct PreviewWorkDetailView: View {
    let work: PreviewWork
    let provider: DemoContentProvider
    let tr: (String) -> String
    let back: () -> Void

    @State private var payload: PreviewPayload?
    @State private var failed = false
    @State private var attempt = 0

    private var darkCanvas: Bool { work.kind != .novel }

    private var background: Color {
        switch work.kind {
        case .video, .image: return Color(red: 0.07, green: 0.08, blue: 0.09)
        case .novel: return Color(red: 0.96, green: 0.94, blue: 0.89)
        }
    }

    private var foreground: Color {
        darkCanvas ? Color.white : Color(red: 0.15, green: 0.17, blue: 0.16)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                Button(action: back) {
                    Label(tr("返回"), systemImage: "chevron.backward")
                        .frame(minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("park-back")
                Text(work.title).font(.largeTitle.bold())
                Text(tr(work.kind.labelKey)).font(.subheadline).opacity(0.75)
                content
                Spacer(minLength: 0)
            }
            .foregroundStyle(foreground)
            .padding()
            .frame(maxWidth: 760, maxHeight: .infinity, alignment: .topLeading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .task(id: attempt) {
            await load()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("park-work-detail")
    }

    @ViewBuilder private var content: some View {
        if failed {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("加载失败"))
                Button(tr("重试")) { failed = false; attempt += 1 }
                    .frame(minHeight: 44, alignment: .leading)
            }
        } else if let payload {
            switch payload {
            case .video:
                ZStack {
                    Color.black
                    Label(tr("此影片暂无可用播放地址"), systemImage: "film")
                        .font(.headline)
                        .foregroundStyle(.white)
                }
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.15), lineWidth: 1))
            case .novel(let text):
                ScrollView {
                    Text(text)
                        .font(.title3)
                        .lineSpacing(9)
                        .frame(maxWidth: 600, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            case .image(let symbol):
                ZStack {
                    Color.indigo
                    Image(systemName: symbol).font(.system(size: 80)).foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, minHeight: 280)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        } else {
            ProgressView().tint(foreground)
        }
    }

    @MainActor private func load() async {
        do {
            let value = try await provider.open(work)
            try Task.checkCancellation()
            payload = value
            failed = false
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
