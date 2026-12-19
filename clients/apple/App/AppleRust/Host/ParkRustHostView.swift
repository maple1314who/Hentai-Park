import SwiftUI
import ParkCore
#if os(iOS)
import UIKit
#endif

private extension View {
    func parkRustHostVisible(_ visible: Bool) -> some View {
        opacity(visible ? 1 : 0)
            .allowsHitTesting(visible)
            .disabled(!visible)
            .accessibilityHidden(!visible)
    }
}

private enum ParkRustHostLayout {
    static func usesSidebar(width: CGFloat, textSize: ContentSizeCategory) -> Bool {
        let fitsColumns = width > (textSize.isAccessibilityCategory ? 1024 : 740)
        #if os(iOS)
        return UIDevice.current.userInterfaceIdiom == .pad && fitsColumns
        #else
        return fitsColumns
        #endif
    }
}

private enum ParkRustDiscoveryLocation {
    case home, hall(ParkDiscoveryHall), tools
}

private enum ParkRustHostLibraryTab: Hashable {
    case history, favorites, downloads
}

@MainActor
struct ParkRustHostContainer: View {
    let environment: ParkRustHostEnvironment
    let legacy: ParkRustHostLegacyViews
    @StateObject private var holder = ParkRustHostHolder()

    var body: some View {
        Group {
            if let host = holder.host {
                ParkRustHostView(host: host, legacy: legacy)
                    .id(host.sessionID)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { holder.attach(environment: environment) }
        .onChange(of: ObjectIdentifier(environment.session)) { _ in holder.attach(environment: environment) }
    }
}

@MainActor
struct ParkRustHostView: View {
    @ObservedObject var host: ParkRustHostModel
    let legacy: ParkRustHostLegacyViews
    @State private var discoveryLocation: ParkRustDiscoveryLocation = .home
    @Environment(\.scenePhase) private var scenePhase
    @State private var libraryTab: ParkRustHostLibraryTab
    @Environment(\.sizeCategory) private var textSize

    init(host: ParkRustHostModel, legacy: ParkRustHostLegacyViews) {
        self.host = host
        self.legacy = legacy
        self._libraryTab = State(initialValue: host.hasHistorySlot ? .history : .favorites)
    }

    var body: some View {
        GeometryReader { geometry in
            let wide = ParkRustHostLayout.usesSidebar(width: geometry.size.width, textSize: textSize)
            ZStack {
                ParkRewriteShell(wide: wide, area: $host.area, tr: { host.translate($0) }) {
                    ZStack {
                        ForEach(ParkArea.allCases, id: \.self) { area in
                            rootPage(for: area)
                                .parkRustHostVisible(area == host.area)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .parkRustHostVisible(!host.hidesNavigation && !legacy.detailActive)

                if let entry = host.currentEntry {
                    routePage(entry)
                        .id(entry.id)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(ParkShellPalette.page.ignoresSafeArea())
                }

                if legacy.detailActive {
                    legacy.detail()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(ParkShellPalette.page.ignoresSafeArea())
                }
            }
        }
    }

    @ViewBuilder
    private func rootPage(for area: ParkArea) -> some View {
        switch area {
        case .discover:
            switch discoveryLocation {
            case .home:
                ParkDiscoveryHome(tr: host.translate, subtitle: nil, enter: { discoveryLocation = .hall($0) }) {
                    host.homeContinueView()
                } more: {
                    legacy.discoveryLinks { discoveryLocation = .tools }
                }
            case .hall(let hall):
                ParkRustHallPage(hall: hall, context: host.context,
                                 isActive: scenePhase == .active && host.area == .discover && !host.hidesNavigation && !legacy.detailActive,
                                 back: { discoveryLocation = .home }, openSite: legacy.openSite)
            case .tools:
                VStack(alignment: .leading, spacing: 0) {
                    Button { discoveryLocation = .home } label: {
                        Label(host.translate("返回"), systemImage: "chevron.backward").frame(minHeight: 44)
                    }
                    .padding(.horizontal)
                    .accessibilityIdentifier("park-discovery-tools-back")
                    legacy.discoveryTools()
                }
            }
        case .search:
            Group {
                if let page = host.searchView() {
                    page
                } else {
                    legacy.search({ host.selectArea(.discover) })
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("park-area-search")
        case .library:
            libraryPage
        case .settings:
            legacy.settings({ host.selectArea(.discover) })
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("park-area-settings")
        }
    }

    private var libraryPage: some View {
        VStack(spacing: 0) {
            Picker(host.translate("书库"), selection: $libraryTab) {
                if host.hasHistorySlot {
                    Text(host.translate("历史")).tag(ParkRustHostLibraryTab.history)
                }
                Text(host.translate("收藏")).tag(ParkRustHostLibraryTab.favorites)
                Text(host.translate("下载")).tag(ParkRustHostLibraryTab.downloads)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            ZStack {
                if let history = host.libraryHistoryView() {
                    history.parkRustHostVisible(libraryTab == .history)
                }
                legacy.favorites().parkRustHostVisible(libraryTab == .favorites)
                legacy.downloads().parkRustHostVisible(libraryTab == .downloads)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("park-area-library")
    }

    @ViewBuilder
    private func routePage(_ entry: ParkRustHostRouteEntry) -> some View {
        if let page = host.detailView(for: entry) {
            page
        } else {
            ParkRustHostNotice(
                titleKey: "作品详情模块未接入",
                detailKey: "当前构建未包含该模块，无法打开所选内容。",
                tr: { host.translate($0) },
                back: { host.back() }
            )
        }
    }
}

@MainActor
struct ParkRustHostNotice: View {
    let titleKey: String
    let detailKey: String
    let tr: (String) -> String
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: back) {
                Label(tr("返回"), systemImage: "chevron.backward")
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("park-back")
            Text(tr(titleKey)).font(.headline)
            Text(tr(detailKey)).foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: 720, maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("park-rust-notice")
    }
}
