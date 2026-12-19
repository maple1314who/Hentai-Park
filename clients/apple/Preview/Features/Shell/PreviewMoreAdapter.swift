import SwiftUI

struct PreviewMoreAdapter: View {
    static let items: [ParkModuleExampleItem] = {
        func item(_ kind: ParkContentKind, _ id: String, _ title: String, _ key: String) -> ParkModuleExampleItem {
            .init(content: .init(source: "local-more", workID: id, kind: kind), title: title, kindKey: key)
        }
        let article = MoreDocument.sample(post: false)
        let post = MoreDocument.sample(post: true)
        return [
            item(.audio, "tide-audio", "潮声录音室", "音声"),
            item(.game, "lighthouse-game", "灯塔漫游", "游戏"),
            .init(content: article.owner, title: article.title, kindKey: "文章"),
            .init(content: post.owner, title: post.title, kindKey: "帖子"),
            item(.tavern, "lighthouse-chat", "守塔人", "酒馆")
        ]
    }()

    let item: ParkModuleExampleItem
    let tr: (String) -> String
    let back: () -> Void
    @State private var attachments: MoreMediaOpenRequest?

    var body: some View {
        Group {
            switch item.content.kind {
            case .audio: MoreAudioDemo(tr: tr, onBack: back)
            case .game: MoreGameDemo(tr: tr, onBack: back)
            case .article: MoreArticleDemo(tr: tr, onBack: back) { attachments = $0 }
            case .post: MorePostDemo(tr: tr, onBack: back) { attachments = $0 }
            case .tavern: MoreTavernDemo(tr: tr, onBack: back)
            default: Button(tr("返回"), action: back)
            }
        }
        .sheet(item: $attachments) { request in
            if let book = Self.gallery(for: request, tr: tr) {
                PreviewGalleryEntry(book: book, page: .init(chapterID: request.owner.workID, pageID: request.selectedID),
                                    returnsToDocument: true, tr: tr, back: { attachments = nil })
            } else {
                VStack {
                    Text(tr("暂无内容"))
                    Button(tr("返回")) { attachments = nil }
                }.padding()
            }
        }
    }

    static func gallery(for request: MoreMediaOpenRequest, tr: (String) -> String) -> GalleryDemoBook? {
        guard request.owner.source == "local-more", request.selected != nil else { return nil }
        // These two fictional documents use bundled illustrations, not resolved attachment URLs.
        let illustrations = ["field-notes-1": "03-harbor.png", "field-notes-3": "01-sunrise.png",
                             "harbour-post-1": "03-harbor.png", "harbour-post-3": "01-sunrise.png"]
        var pages: [GalleryPage] = []
        for item in request.attachments {
            let media: GalleryPageMedia
            switch item.kind {
            case .image:
                guard let file = illustrations[item.id] else { return nil }
                media = .image(.init(source: file))
            case .video:
                media = .video(.init(id: item.id, title: item.title, durationText: item.duration))
            }
            pages.append(GalleryPage(id: item.id, title: item.title, media: media))
        }
        let chapter = GalleryChapter(id: request.owner.workID, title: tr("演示数据"), pages: pages)
        return GalleryDemoBook(workID: request.owner.id, title: request.ownerTitle,
                               chapters: [chapter], simulatedMissingPageID: "")
    }
}
