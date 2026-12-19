import CoreGraphics
import SwiftUI

/// Light-canvas album grid with equal-width thumbnails.
///
/// Pages are flattened from `chapters` in their original array order. A failed thumbnail never
/// removes or moves its cell; retrying only reloads that cell. `returnTarget` scrolls to the
/// matching thumbnail and marks it selected after returning from the reader.
@MainActor
public struct GalleryAlbumView: View {
    public let workID: String
    public let title: String
    public let chapters: [GalleryChapter]
    public let loader: GalleryImageLoader
    public let tr: (String) -> String
    public let returnTarget: GalleryPagePosition?
    public let onOpenPage: (GalleryPagePosition) -> Void
    public let onOpenVideo: (GalleryVideoAttachment) -> Void
    public let onReturnLocated: (GalleryPagePosition) -> Void
    public let onBack: (() -> Void)?

    public init(
        workID: String,
        title: String,
        chapters: [GalleryChapter],
        loader: @escaping GalleryImageLoader,
        tr: @escaping (String) -> String = { $0 },
        returnTarget: GalleryPagePosition? = nil,
        onOpenPage: @escaping (GalleryPagePosition) -> Void,
        onOpenVideo: @escaping (GalleryVideoAttachment) -> Void = { _ in },
        onReturnLocated: @escaping (GalleryPagePosition) -> Void = { _ in },
        onBack: (() -> Void)? = nil
    ) {
        self.workID = workID
        self.title = title
        self.chapters = chapters
        self.loader = loader
        self.tr = tr
        self.returnTarget = returnTarget
        self.onOpenPage = onOpenPage
        self.onOpenVideo = onOpenVideo
        self.onReturnLocated = onReturnLocated
        self.onBack = onBack
    }

    public var body: some View {
        let catalog = GalleryCatalog(workID: workID, chapters: chapters)
        ZStack {
            GalleryPalette.albumBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                header(catalog: catalog)
                ScrollViewReader { proxy in
                    ScrollView {
                        if catalog.isEmpty {
                            emptyState
                        } else {
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 96, maximum: 150), spacing: 12, alignment: .top)],
                                spacing: 12
                            ) {
                                ForEach(catalog.entries, id: \.ref) { entry in
                                    if let position = catalog.position(chapterIndex: entry.chapterIndex,
                                                                       pageIndex: entry.pageIndex) {
                                        GalleryAlbumTile(
                                            position: position,
                                            page: entry.page,
                                            loader: loader,
                                            tr: tr,
                                            isHighlighted: returnTarget?.thumbnailID == position.thumbnailID,
                                            onOpen: { onOpenPage(position) },
                                            onOpenVideo: onOpenVideo
                                        )
                                        .id(position.thumbnailID)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 10)
                            .padding(.bottom, 28)
                            .frame(maxWidth: 760)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .task(id: returnTarget?.thumbnailID) {
                        guard let target = returnTarget,
                              catalog.entries.contains(where: { $0.ref.thumbnailID == target.thumbnailID }) else { return }
                        await Task.yield()
                        try? await Task.sleep(nanoseconds: 80_000_000)
                        guard !Task.isCancelled else { return }
                        proxy.scrollTo(target.thumbnailID, anchor: .center)
                        onReturnLocated(target)
                    }
                }
            }
        }
        .preferredColorScheme(.light)
    }

    private func header(catalog: GalleryCatalog) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(GalleryPalette.albumInk)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(tr("返回")))
                    .accessibilityIdentifier("gallery.album.back")
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("相册"))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(GalleryPalette.accent)
                    Text(title)
                        .font(.system(size: 27, weight: .bold, design: .serif))
                        .foregroundColor(GalleryPalette.albumInk)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 8)
                Text(GalleryCopy.format(tr("{value0} 页"), [String(catalog.entries.count)]))
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundColor(GalleryPalette.albumSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(GalleryPalette.accentWash))
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 10)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            Rectangle()
                .fill(GalleryPalette.hairline)
                .frame(height: 0.5)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 34, weight: .medium))
                .foregroundColor(GalleryPalette.albumSecondary)
            Text(tr("暂无内容"))
                .font(.subheadline.weight(.medium))
                .foregroundColor(GalleryPalette.albumSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
        .padding(.bottom, 80)
    }
}

// MARK: - Thumbnail cell

@MainActor
private struct GalleryAlbumTile: View {
    let position: GalleryPagePosition
    let page: GalleryPage
    let loader: GalleryImageLoader
    let tr: (String) -> String
    let isHighlighted: Bool
    let onOpen: () -> Void
    let onOpenVideo: (GalleryVideoAttachment) -> Void

    @State private var image: CGImage?
    @State private var failed = false
    @State private var attempt = 0

    private let cornerRadius: CGFloat = 14
    private var ref: GalleryPageRef { position.ref }

    var body: some View {
        Color.clear
            .aspectRatio(4.0 / 5.0, contentMode: .fit)
            .overlay { tileBody }
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(GalleryPalette.albumSurface)
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(alignment: .topLeading) {
                pageBadge
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(isHighlighted ? GalleryPalette.accent : GalleryPalette.hairline,
                                  lineWidth: isHighlighted ? 3 : 0.5)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .topTrailing) {
                if isHighlighted {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(GalleryPalette.accent)
                        .background(Circle().fill(Color.white).padding(3))
                        .padding(8)
                        .accessibilityHidden(true)
                }
            }
            .task(id: "\(ref.stableID)|\(attempt)") {
                await loadThumbnailIfNeeded()
            }
    }

    @ViewBuilder
    private var tileBody: some View {
        switch page.media {
        case .image:
            if let image {
                Button(action: onOpen) {
                    GeometryReader { geometry in
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .clipped()
                    }
                    .overlay(alignment: .bottom) {
                        LinearGradient(colors: [Color.clear, Color.black.opacity(0.42)],
                                       startPoint: .center, endPoint: .bottom)
                            .frame(height: 54)
                            .allowsHitTesting(false)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("gallery.album.thumb.\(ref.accessibilityKey)")
                .accessibilityLabel(Text(tileAccessibilityLabel))
                .accessibilityValue(Text(isHighlighted ? tr("当前") : ""))
                .accessibilityAddTraits(isHighlighted ? .isSelected : [])
            } else if failed {
                failureBody
            } else {
                loadingBody
            }
        case .video(let video):
            Button {
                onOpenVideo(video)
            } label: {
                ZStack {
                    LinearGradient(
                        colors: [Color(red: 0.16, green: 0.18, blue: 0.23),
                                 Color(red: 0.08, green: 0.09, blue: 0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    VStack(spacing: 8) {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundColor(GalleryPalette.readerInk.opacity(0.92))
                        Text(video.title)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(GalleryPalette.readerInk)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    VStack {
                        Spacer()
                        HStack {
                            Label(tr("视频"), systemImage: "film")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(GalleryPalette.readerInk)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.black.opacity(0.5)))
                            Spacer()
                        }
                        .padding(8)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gallery.album.video.\(ref.accessibilityKey)")
            .accessibilityLabel(Text("\(tr("视频")) · \(video.title)"))
        }
    }

    private var loadingBody: some View {
        ZStack {
            GalleryPalette.albumSurface
            ProgressView()
                .tint(GalleryPalette.accent)
                .accessibilityIdentifier("gallery.album.loading.\(ref.accessibilityKey)")
        }
    }

    private var failureBody: some View {
        VStack(spacing: 6) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(GalleryPalette.albumSecondary)
            Text(tr("图片加载失败"))
                .font(.caption2.weight(.medium))
                .foregroundColor(GalleryPalette.albumInk)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
            Button {
                failed = false
                attempt += 1
            } label: {
                Text(tr("重试"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(GalleryPalette.accent))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gallery.album.retry.\(ref.accessibilityKey)")
        }
        .padding(.horizontal, 6)
        .padding(.top, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(GalleryPalette.albumSurface)
    }

    private var pageBadge: some View {
        Text(String(format: "%02d", position.albumIndex + 1))
            .font(.caption2.weight(.bold).monospacedDigit())
            .foregroundColor(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.58)))
            .padding(8)
    }

    private var tileAccessibilityLabel: String {
        let pageText = GalleryCopy.format(tr("第 {value0} 页"), [String(position.albumIndex + 1)])
        if let title = page.title, !title.isEmpty {
            return "\(title) · \(pageText)"
        }
        return pageText
    }

    @MainActor
    private func loadThumbnailIfNeeded() async {
        guard case .image = page.media, image == nil else { return }
        do {
            let decoded = try await loader(
                GalleryImageRequest(workID: position.workID, page: page,
                                    purpose: .thumbnail, maxPixelSize: 640)
            )
            try Task.checkCancellation()
            image = decoded
            failed = false
        } catch {
            if Task.isCancelled { return }
            failed = true
        }
    }
}
