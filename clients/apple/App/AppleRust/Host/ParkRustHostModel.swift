import SwiftUI
import ParkCore

@MainActor
struct ParkRustHostRouteEntry: Identifiable {
    let id: Int
    let route: ParkRustRoute
    var hidesNavigation: Bool { true }
}

@MainActor
final class ParkRustHostModel: ObservableObject {
    let session: ProgressSession
    let sessionID: ObjectIdentifier
    let historySlot: ParkRustHistorySlot?

    @Published var area: ParkArea = .discover
    @Published private var stacks: [ParkArea: [ParkRustHostRouteEntry]] = [:]

    private let environment: ParkRustHostEnvironment
    private var nextRouteID = 0
    private var searchCache: AnyView?
    private var didBuildSearch = false
    private var homeContinueCache: AnyView?
    private var didBuildHomeContinue = false
    private var libraryHistoryCache: AnyView?
    private var didBuildLibraryHistory = false
    private var detailCache: [Int: AnyView] = [:]

    private(set) lazy var context: ParkRustContext = {
        ParkRustContext(
            session: session,
            sources: environment.sources,
            locale: environment.locale,
            tr: environment.tr,
            incognito: environment.incognito,
            progress: historySlot?.progress,
            open: { [weak self] route in self?.open(route) },
            back: { [weak self] in self?.back() }
        )
    }()

    init(environment: ParkRustHostEnvironment) {
        self.environment = environment
        self.session = environment.session
        self.sessionID = ObjectIdentifier(environment.session)
        self.historySlot = ParkRustHostDispatch.makeHistory(environment.session, incognito: environment.incognito)
    }

    var hasHistorySlot: Bool { historySlot != nil }

    var currentEntry: ParkRustHostRouteEntry? { stacks[area]?.last }

    var hidesNavigation: Bool { currentEntry != nil }

    func path(for area: ParkArea) -> [ParkRustHostRouteEntry] {
        stacks[area] ?? []
    }

    func translate(_ key: String) -> String {
        environment.tr(key)
    }

    func incognito() -> Bool {
        environment.incognito()
    }

    func selectArea(_ newArea: ParkArea) {
        area = newArea
    }

    func open(_ route: ParkRustRoute) {
        push(route)
    }

    func push(_ route: ParkRustRoute) {
        nextRouteID += 1
        let entry = ParkRustHostRouteEntry(id: nextRouteID, route: route)
        stacks[area, default: []].append(entry)
    }

    func back() {
        guard var entries = stacks[area], !entries.isEmpty else { return }
        let removed = entries.removeLast()
        detailCache.removeValue(forKey: removed.id)
        stacks[area] = entries
    }

    func searchView() -> AnyView? {
        if !didBuildSearch {
            didBuildSearch = true
            searchCache = ParkRustHostDispatch.searchPage(context)
        }
        return searchCache
    }

    func homeContinueView() -> AnyView? {
        guard let historySlot else { return nil }
        if !didBuildHomeContinue {
            didBuildHomeContinue = true
            homeContinueCache = historySlot.homeContinue(context)
        }
        return homeContinueCache
    }

    func libraryHistoryView() -> AnyView? {
        guard let historySlot else { return nil }
        if !didBuildLibraryHistory {
            didBuildLibraryHistory = true
            libraryHistoryCache = historySlot.libraryHistory(context)
        }
        return libraryHistoryCache
    }

    func detailView(for entry: ParkRustHostRouteEntry) -> AnyView? {
        if let cached = detailCache[entry.id] { return cached }
        let show: ParkRustShow = { [weak self] target in
            guard let self else { return AnyView(EmptyView()) }
            return self.show(target)
        }
        guard let view = ParkRustHostDispatch.detailPage(context, route: entry.route, show: show) else { return nil }
        detailCache[entry.id] = view
        return view
    }

    func show(_ target: ParkRustTarget) -> AnyView {
        if let page = ParkRustHostDispatch.targetPage(context, target: target) {
            return page
        }
        let keys = ParkRustHostDispatch.missingNotice(for: target.route.request.content.kind)
        return AnyView(ParkRustHostNotice(
            titleKey: keys.titleKey,
            detailKey: keys.detailKey,
            tr: { [weak self] key in self?.translate(key) ?? key },
            back: { [weak self] in self?.back() }
        ))
    }
}

@MainActor
final class ParkRustHostHolder: ObservableObject {
    private(set) var host: ParkRustHostModel?

    func attach(environment: ParkRustHostEnvironment) {
        let sessionID = ObjectIdentifier(environment.session)
        if let host, host.sessionID == sessionID { return }
        host = ParkRustHostModel(environment: environment)
        objectWillChange.send()
    }
}
