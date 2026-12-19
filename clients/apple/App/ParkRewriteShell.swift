import SwiftUI

enum ParkArea: String, CaseIterable, Hashable {
    case discover = "发现", search = "搜索", library = "书库", settings = "设置"

    var titleKey: String { rawValue }

    var identifier: String {
        switch self {
        case .discover: return "discover"
        case .search: return "search"
        case .library: return "library"
        case .settings: return "settings"
        }
    }

    var symbol: String {
        switch self {
        case .discover: return "safari"
        case .search: return "magnifyingglass"
        case .library: return "books.vertical"
        case .settings: return "gearshape"
        }
    }
}

enum ParkContentKind: String, Hashable, CaseIterable {
    case video, novel, image, comic, audio, game, article, post, live, tavern
}

struct ParkContentRef: Hashable, Identifiable {
    let source: String
    let workID: String
    let kind: ParkContentKind

    var id: String { "\(kind.rawValue):\(source):\(workID)" }
}

enum ParkOpenIntent: Hashable {
    case detail, read, play
}

struct ParkOpenRequest: Hashable {
    let content: ParkContentRef
    var chapterID: String?
    var page: Int?
    var intent: ParkOpenIntent

    init(content: ParkContentRef, chapterID: String? = nil, page: Int? = nil, intent: ParkOpenIntent = .detail) {
        self.content = content
        self.chapterID = chapterID
        self.page = page
        self.intent = intent
    }
}

struct ParkRoute: Hashable, Identifiable {
    let id: String
    let request: ParkOpenRequest?
    let hidesNavigation: Bool

    init(id: String, request: ParkOpenRequest? = nil, hidesNavigation: Bool = true) {
        self.id = id
        self.request = request
        self.hidesNavigation = hidesNavigation
    }
}

final class ParkNavigationState: ObservableObject {
    @Published var area: ParkArea = .discover
    @Published private var stacks: [ParkArea: [ParkRoute]] = [:]

    var currentRoute: ParkRoute? { stacks[area]?.last }
    var currentPath: [ParkRoute] { stacks[area] ?? [] }
    var hidesNavigation: Bool { currentRoute?.hidesNavigation ?? false }

    func path(for area: ParkArea) -> [ParkRoute] { stacks[area] ?? [] }

    func push(_ route: ParkRoute) {
        stacks[area, default: []].append(route)
    }

    func open(_ request: ParkOpenRequest) {
        let suffix = request.chapterID.map { ":\($0)" } ?? ""
        let page = request.page.map { ":\($0)" } ?? ""
        let prefix: String
        switch request.intent {
        case .detail: prefix = "detail"
        case .read: prefix = "read"
        case .play: prefix = "play"
        }
        push(ParkRoute(id: "\(prefix):\(request.content.id)\(suffix)\(page)", request: request))
    }

    func pop() {
        guard var path = stacks[area], !path.isEmpty else { return }
        path.removeLast()
        stacks[area] = path
    }

    func popToRoot() {
        stacks[area] = []
    }
}

enum ParkShellPalette {
    static var page: Color {
        #if os(iOS)
        Color(uiColor: .systemBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }

    static var chrome: Color {
        #if os(iOS)
        Color(uiColor: .secondarySystemBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }
}

enum ParkDiscoveryHall: String, CaseIterable {
    case video, novel, image

    var titleKey: String {
        switch self {
        case .video: return "视频馆"
        case .novel: return "小说馆"
        case .image: return "图片馆"
        }
    }

    var symbol: String {
        switch self {
        case .video: return "film"
        case .novel: return "book"
        case .image: return "photo.on.rectangle"
        }
    }
}

struct ParkDiscoveryHome<Recent: View, More: View>: View {
    let tr: (String) -> String
    let subtitle: String?
    let enter: (ParkDiscoveryHall) -> Void
    @ViewBuilder let recent: () -> Recent
    @ViewBuilder let more: () -> More
    @ScaledMetric private var columnWidth: CGFloat = 84

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("发现")).font(.largeTitle.bold())
                    if let subtitle {
                        Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                }

                recent()

                LazyVGrid(columns: [GridItem(.adaptive(minimum: columnWidth), spacing: 10)], spacing: 10) {
                    ForEach(ParkDiscoveryHall.allCases, id: \.self) { hall in
                        Button { enter(hall) } label: {
                            VStack(spacing: 8) {
                                Image(systemName: hall.symbol).font(.title2)
                                Text(tr(hall.titleKey)).font(.headline)
                            }
                            .frame(maxWidth: .infinity, minHeight: 76)
                            .padding(.vertical, 4)
                            .background(ParkShellPalette.chrome, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("park-hall-" + hall.rawValue)
                    }
                }

                more()
            }
            .padding()
            .frame(maxWidth: 720, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("park-area-discover")
    }
}

struct ParkRewriteShell<Content: View>: View {
    let wide: Bool
    @Binding var area: ParkArea
    let tr: (String) -> String
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var colorScheme

    private var selectionColor: Color {
        colorScheme == .dark ? Color(red: 0.57, green: 0.84, blue: 0.72) : Color(red: 0.09, green: 0.35, blue: 0.25)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if wide {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 2) { buttons }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                    }
                    .frame(width: 188)
                    .background(ParkShellPalette.chrome)
                    Divider()
                }
                page
            }
            if !wide {
                Divider()
                HStack(spacing: 0) { buttons }
                    .padding(.top, 4)
                    .padding(.horizontal, 4)
                    .background(ParkShellPalette.chrome.ignoresSafeArea(edges: .bottom))
            }
        }
    }

    private var page: some View {
        content().frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var buttons: some View {
        ForEach(ParkArea.allCases, id: \.self) { item in
            Button { area = item } label: {
                tabLabel(for: item)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(item == area ? .isSelected : [])
            .accessibilityIdentifier("park-tab-\(item.identifier)")
        }
    }

    @ViewBuilder private func tabLabel(for item: ParkArea) -> some View {
        let selected = item == area
        if wide {
            HStack(spacing: 10) {
                Image(systemName: item.symbol)
                    .symbolVariant(selected ? .fill : .none)
                    .frame(width: 22)
                Text(tr(item.titleKey))
                    .font(selected ? .body.weight(.semibold) : .body)
                Spacer(minLength: 0)
            }
            .foregroundStyle(selected ? selectionColor : Color.secondary)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        } else {
            VStack(spacing: 3) {
                Image(systemName: item.symbol)
                    .symbolVariant(selected ? .fill : .none)
                    .font(.system(size: 19, weight: selected ? .semibold : .regular))
                Text(tr(item.titleKey))
                    .font(.caption2.weight(selected ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? selectionColor : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .center)
            .contentShape(Rectangle())
        }
    }
}
