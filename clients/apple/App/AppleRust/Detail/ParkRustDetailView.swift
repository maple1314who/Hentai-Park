import ImageIO
import ParkCore
import SwiftUI

enum ParkRustDetail {
    @MainActor
    static func page(
        _ c: ParkRustContext, _ route: ParkRustRoute, show: @escaping ParkRustShow
    ) -> AnyView {
        AnyView(ParkRustDetailScreen(context: c, route: route, show: show))
    }
}

@MainActor
struct ParkRustDetailScreen: View {
    let tr: (String) -> String
    let back: () -> Void
    let session: ProgressSession
    let sources: SourceLibrary?
    let isOffline: Bool
    @StateObject private var model: ParkRustDetailModel

    init(context: ParkRustContext, route: ParkRustRoute, show: @escaping ParkRustShow) {
        self.tr = context.tr
        self.back = context.back
        self.session = context.session
        self.sources = context.sources
        self.isOffline = route.access == .offlineOnly
        _model = StateObject(
            wrappedValue: ParkRustDetailModel(
                context: context, route: route, loader: ParkRustCoreDetailLoader(context: context),
                show: show))
    }

    var body: some View {
        Group {
            if let destination = model.destination {
                destination
            } else if let snapshot = model.snapshot {
                details(snapshot)
            } else if let failure = model.failure {
                failureView(failure)
            } else {
                loadingView
            }
        }
        .task(id: model.attempt) { await model.load() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("park-rust-detail")
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(tr("正在加载详情…")).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func failureView(_ failure: ParkRustDetailError) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: back) {
                Label(tr("返回"), systemImage: "chevron.backward")
                    .frame(minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("park-rust-detail-back")
            Text(tr(failure.messageKey))
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("park-rust-detail-error")
            Button(tr("重试")) { model.retry() }
                .accessibilityIdentifier("park-rust-detail-retry")
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func details(_ snapshot: ParkRustDetailSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button(action: back) {
                    Label(tr("返回"), systemImage: "chevron.backward")
                        .frame(minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("park-rust-detail-back")
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if isOffline {
                        Text(tr("离线作品"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Text(snapshot.title)
                        .font(.title2.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("park-rust-detail-title")
                    if let detail = snapshot.siteWork {
                        if let subtitle = detail.subtitle, !subtitle.isEmpty {
                            Text(subtitle)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let authors = detail.authors, !authors.isEmpty {
                            Text(authors.joined(separator: " · "))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        if !isOffline, let cover = detail.cover,
                           !cover.isEmpty, let library = sources {
                            ParkRustDetailCover(
                                session: session, library: library, source: routeSource,
                                address: cover, tr: tr)
                        }
                        if let description = detail.description,
                           !description.isEmpty {
                            Text(description)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Divider()
                    Text(tr("目录")).font(.headline)
                    if snapshot.chapters.isEmpty {
                        Text(tr("暂无章节")).foregroundStyle(.secondary)
                        Text(tr("站点还没有列出章节，稍后再来看看。"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(snapshot.chapters, id: \.id) { chapter in
                                Button { model.openChapter(chapter.id) } label: {
                                    HStack(spacing: 8) {
                                        Text(chapter.title.isEmpty ? chapter.id : chapter.title)
                                            .multilineTextAlignment(.leading)
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .accessibilityHidden(true)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("park-rust-detail-chapter-\(chapter.id)")
                                Divider()
                            }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var routeSource: String { model.route.request.content.source }
}

@MainActor
private struct ParkRustDetailCover: View {
    let session: ProgressSession
    let library: SourceLibrary
    let source: String
    let address: String
    let tr: (String) -> String
    @State private var image: CGImage?
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else if failed {
                Button(tr("重试")) { attempt += 1 }
            } else {
                ProgressView().frame(height: 120)
            }
        }
        .task(id: attempt) {
            failed = false
            do {
                let asset = try await session.siteImage(library, site: source, address: address)
                let decoded = try await parkRustDetailDecode(asset, maxSize: 1200)
                try Task.checkCancellation()
                image = decoded
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
        .onDisappear { image = nil }
    }
}

private func parkRustDetailDecode(_ asset: PageImage, maxSize: Int) async throws -> CGImage {
    try await Task.detached {
        try withExtendedLifetime(asset) { () throws -> CGImage in
            let url = URL(fileURLWithPath: try asset.path())
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxSize,
            ]
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            else { throw CocoaError(.fileReadCorruptFile) }
            return image
        }
    }.value
}
