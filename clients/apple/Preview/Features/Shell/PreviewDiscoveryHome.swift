import SwiftUI

extension ParkDiscoveryHall {
    var route: ParkRoute { ParkRoute(id: "hall-" + rawValue, hidesNavigation: false) }
}

struct PreviewDiscoveryHome: View {
    @ObservedObject var history: PreviewHistory
    let tr: (String) -> String
    let open: (ParkOpenRequest) -> Void
    let enter: (ParkDiscoveryHall) -> Void
    let example: () -> Void

    var body: some View {
        ParkDiscoveryHome(tr: tr, subtitle: tr("本地演示"), enter: enter) {
            if let latest = history.recent.first {
                Button { open(latest.request) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(tr(latest.actionKey), systemImage: "arrow.uturn.forward")
                            .font(.headline)
                        Text(latest.title).font(.title2.bold())
                        Text(latest.detail(tr: tr)).font(.subheadline)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding().foregroundStyle(.white)
                    .background(Color(red: 0.12, green: 0.33, blue: 0.25),
                                in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("park-continue")
            }
        } more: {
            VStack(alignment: .leading, spacing: 0) {
                Text(tr("更多")).font(.headline).padding(.bottom, 8)
                ForEach(PreviewMoreAdapter.items) { item in
                    Button { open(.init(content: item.content)) } label: {
                        HStack {
                            Label(tr(item.kindKey), systemImage: ParkLibraryKindStyle.symbol(for: item.content.kind))
                            Spacer()
                            Text(item.title).foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("park-more-" + item.content.workID)
                    Divider()
                }
            }

            Button(action: example) {
                Label(tr("模块接入示例"), systemImage: "puzzlepiece.extension").font(.footnote)
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("park-integration-example")
        }
    }
}

struct PreviewHallPage: View {
    let hall: ParkDiscoveryHall
    let videos: [ParkModuleExampleItem]
    let tr: (String) -> String
    let open: (ParkOpenRequest) -> Void
    let back: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: back) {
                    Label(tr("返回"), systemImage: "chevron.backward").frame(minHeight: 44)
                }
                .accessibilityIdentifier("park-hall-back")
                Text(tr(hall.titleKey)).font(.largeTitle.bold())
                switch hall {
                case .video:
                    ForEach(videos) { item in
                        row(item.title, detail: tr(item.kindKey), content: item.content, intent: .play)
                    }
                case .novel:
                    ForEach(PreviewBooks.works) { work in
                        if let book = PreviewBooks.resolve(work.content) {
                            row(book.title, detail: book.author + " · " + book.latestChapterLabel(tr: tr),
                                content: work.content)
                        }
                    }
                case .image:
                    let gallery = PreviewGalleryEntry.work
                    Button { open(.init(content: gallery.content)) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            if let cover = GalleryDemoData.imageFileNames.first {
                                Image(decorative: "DemoAssets/" + cover)
                                    .resizable().scaledToFill()
                                    .frame(width: 160, height: 204).clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            Text(gallery.title).font(.headline)
                            Text(tr("相册")).font(.caption).foregroundStyle(.secondary)
                        }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("park-work-" + gallery.id)
                }
            }
            .padding()
            .frame(maxWidth: 720, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    private func row(_ title: String, detail: String, content: ParkContentRef,
                     intent: ParkOpenIntent = .detail) -> some View {
        Button { open(.init(content: content, intent: intent)) } label: {
            HStack(spacing: 12) {
                Image(systemName: hall.symbol).frame(width: 28)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption)
            }
            .frame(minHeight: 60).padding(.horizontal, 12)
            .background(ParkShellPalette.chrome, in: RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("park-work-\(content.source):\(content.workID)")
    }
}
