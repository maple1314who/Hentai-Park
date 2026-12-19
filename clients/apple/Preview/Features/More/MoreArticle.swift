import SwiftUI

enum MoreBodyBlock {
    case text(String), attachment(MoreMediaAttachment)
}

struct MoreDocument {
    let owner: ParkContentRef
    let title: String
    let author: String
    let blocks: [MoreBodyBlock]

    func request(for attachment: MoreMediaAttachment) -> MoreMediaOpenRequest {
        let ordered = blocks.compactMap { block -> MoreMediaAttachment? in
            guard case let .attachment(item) = block else { return nil }
            return item
        }
        return MoreMediaOpenRequest(owner: owner, ownerTitle: title, attachments: ordered, selectedID: attachment.id)
    }

    static func sample(post: Bool) -> Self {
        let id = post ? "harbour-post" : "field-notes"
        func media(_ n: Int, _ kind: MoreMediaKind, _ title: String) -> MoreBodyBlock {
            .attachment(.init(id: "\(id)-\(n)", kind: kind, title: title, caption: nil,
                              duration: kind == .video ? "0:18" : nil, palette: n))
        }
        return Self(owner: .init(source: "local-more", workID: id, kind: post ? .post : .article),
                    title: post ? "有人认得这艘船吗？" : "北岸拍摄手记", author: post ? "舟舟" : "林溪",
                    blocks: [.text(post ? "今早在旧码头发现了一艘木船。" : "在日出前走到防波堤，岸边的桩影还连成一线。"),
                             media(1, .image, "旧码头"), .text("潮水开始上涨，远处传来了汽笛。"),
                             media(2, .video, "进港片段"), media(3, .image, "船尾的标记")])
    }
}

private struct MoreOrderedBody: View {
    let document: MoreDocument
    let tr: (String) -> String
    let open: (MoreMediaOpenRequest) -> Void

    var body: some View {
        ForEach(document.blocks.indices, id: \.self) { i in
            switch document.blocks[i] {
            case .text(let text): Text(text).lineSpacing(6).textSelection(.enabled)
            case .attachment(let item):
                Button { open(document.request(for: item)) } label: {
                    HStack {
                        Image(systemName: item.kind.symbol)
                        VStack(alignment: .leading) {
                            Text(item.title)
                            Text(tr(item.kind.labelKey)).font(.caption)
                        }
                        Spacer()
                        if let duration = item.duration { Text(duration).monospacedDigit() }
                        Image(systemName: "chevron.right")
                    }.padding().background(Color.secondary.opacity(0.1)).cornerRadius(8)
                }.buttonStyle(.plain)
            }
        }
    }
}

struct MoreArticleDemo: View {
    var document = MoreDocument.sample(post: false)
    var tr: (String) -> String = MoreLocalization.tr
    var onBack: () -> Void = {}
    let onOpen: (MoreMediaOpenRequest) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button(tr("返回"), action: onBack)
                Text(tr("文章")).font(.caption)
                Text(document.title).font(.largeTitle.bold())
                Text(document.author).foregroundStyle(.secondary)
                Divider()
                MoreOrderedBody(document: document, tr: tr, open: onOpen)
            }.frame(maxWidth: 640).padding()
        }
    }
}

struct MorePostDemo: View {
    var document = MoreDocument.sample(post: true)
    var tr: (String) -> String = MoreLocalization.tr
    var onBack: () -> Void = {}
    let onOpen: (MoreMediaOpenRequest) -> Void

    var body: some View {
        List {
            Button(tr("返回"), action: onBack)
            Section(header: Text(tr("帖子"))) {
                Label(document.author, systemImage: "person.crop.circle")
                Text(document.title).font(.title2.bold())
                MoreOrderedBody(document: document, tr: tr, open: onOpen)
            }
            Section(header: Text(tr("回复"))) { Text(tr("暂无评论")) }
        }
    }
}

private struct MoreAttachmentDemoHost: View {
    let post: Bool
    @State private var request: MoreMediaOpenRequest?
    var body: some View {
        Group {
            if post { MorePostDemo { request = $0 } }
            else { MoreArticleDemo { request = $0 } }
        }.sheet(item: $request) { value in
            VStack {
                Text(MoreLocalization.tr("请求内容")).font(.headline)
                Text(value.ownerTitle)
                Text(value.selected?.title ?? "")
                Text("\(value.selectedIndex + 1) / \(value.attachments.count)")
                Button(MoreLocalization.tr("关闭")) { request = nil }
            }.padding()
        }
    }
}

struct MoreDocumentPreviews: PreviewProvider {
    static var previews: some View {
        MoreAttachmentDemoHost(post: false).previewDisplayName("文章")
        MoreAttachmentDemoHost(post: true).previewDisplayName("帖子")
    }
}
