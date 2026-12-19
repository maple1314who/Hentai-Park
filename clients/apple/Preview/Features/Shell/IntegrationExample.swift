import SwiftUI

extension ParkRoute {
    static let moduleExample = Self(id: "example", hidesNavigation: false)

    static func offlinePreview(_ request: ParkOpenRequest) -> Self {
        Self(id: "offline-preview", request: request)
    }
}

struct ParkModuleExampleItem: Identifiable, Hashable {
    let content: ParkContentRef
    let title: String
    let kindKey: String

    var id: String { content.id }
}

extension ParkModuleExampleItem {
    static let novelShelf = ParkContentRef(source: "preview-novel", workID: "catalog", kind: .novel)

    static func directory(tr: (String) -> String) -> [Self] {
        let gallery = PreviewGalleryEntry.work
        return samples + [
            Self(content: novelShelf, title: tr("文字书目"), kindKey: "小说"),
            Self(content: gallery.content, title: gallery.title, kindKey: "相册")
        ] + PreviewMoreAdapter.items
    }

    static let samples = [Self(content: PreviewSearchClip.sunrise.content,
                               title: PreviewSearchClip.sunrise.title, kindKey: "视频")]
        + PreviewBooks.works.prefix(1).map { Self(content: $0.content, title: $0.title, kindKey: "小说") }
}

struct ParkModuleExampleView: View {
    let items: [ParkModuleExampleItem]
    let onOpen: (ParkOpenRequest) -> Void
    let onBack: () -> Void
    let tr: (String) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: onBack) {
                Label(tr("返回"), systemImage: "chevron.backward")
                    .frame(minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("park-back")

            Text(tr("模块接入示例")).font(.largeTitle.bold())
            Text(tr("演示数据")).font(.caption).foregroundStyle(.secondary)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        Button {
                            onOpen(ParkOpenRequest(content: item.content))
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: symbol(for: item.content.kind)).frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                    Text(tr(item.kindKey)).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("park-example-\(item.content.kind.rawValue)-\(item.content.workID)")
                        Divider()
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: 720, maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("park-example")
    }

    private func symbol(for kind: ParkContentKind) -> String {
        switch kind {
        case .video: return "film"
        case .novel: return "book"
        case .image: return "photo"
        case .audio: return "headphones"
        case .game: return "gamecontroller"
        case .article: return "doc.text"
        case .post: return "text.bubble"
        case .tavern: return "person.2"
        default: return "square.grid.2x2"
        }
    }
}
