import SwiftUI
import ParkCore

@MainActor
struct ParkRustHallPage: View {
    let hall: ParkDiscoveryHall
    let context: ParkRustContext
    let isActive: Bool
    let back: () -> Void
    let openSite: (InstalledSite) -> Void

    private enum Catalog {
        case loading, failed, loaded([InstalledSite], incomplete: Bool)
    }

    @State private var catalog: Catalog = .loading
    @State private var revision = 0

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Button(action: back) {
                    Label(context.tr("返回"), systemImage: "chevron.backward").frame(minHeight: 44)
                }
                .accessibilityIdentifier("park-hall-back")
                Text(context.tr(hall.titleKey)).font(.largeTitle.bold())
                switch catalog {
                case .loading: ProgressView()
                case .failed: retry
                case .loaded(let sites, let incomplete):
                    if incomplete { retry }
                    if sites.isEmpty && !incomplete {
                        Text(context.tr("暂无内容")).foregroundStyle(.secondary)
                    }
                    ForEach(sites) { site in
                        Button { openSite(site) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: hall.symbol).frame(width: 28)
                                Text(site.name ?? site.key).font(.headline)
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption)
                            }
                            .frame(minHeight: 60).padding(.horizontal, 12)
                            .background(ParkShellPalette.chrome, in: RoundedRectangle(cornerRadius: 9))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("park-hall-site-" + site.key)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 720, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("park-hall-page-" + hall.rawValue)
        .onReceive(NotificationCenter.default.publisher(for: .parkSiteOrderChanged)) { _ in revision += 1 }
        .task(id: "\(hall.rawValue):\(isActive):\(revision)") {
            guard isActive else { return }
            guard let library = context.sources else { catalog = .failed; return }
            do {
                let sites = try await context.session.sites(library)
                try Task.checkCancellation()
                let rows = sites.filter { $0.enabled && $0.unavailable != true && matches($0.mediaType) }
                catalog = .loaded(rows, incomplete: sites.contains { $0.enabled && $0.unavailable == true })
            } catch {
                if !Task.isCancelled { catalog = .failed }
            }
        }
    }

    private var retry: some View {
        Button(context.tr("站点加载失败，请重试")) {
            catalog = .loading
            revision += 1
        }
    }

    private func matches(_ media: String?) -> Bool {
        switch hall {
        case .video: return media == "video"
        case .novel: return media == "novel"
        case .image: return media == "comic" || media == "image" || media == "gallery"
        }
    }
}
