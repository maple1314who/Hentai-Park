import Foundation

enum PreviewKind: String, CaseIterable, Hashable {
    case video, novel, image

    var labelKey: String {
        switch self {
        case .video: return "视频"
        case .novel: return "小说"
        case .image: return "图片"
        }
    }

    var symbol: String {
        switch self {
        case .video: return "film"
        case .novel: return "book"
        case .image: return "photo"
        }
    }

    var contentKind: ParkContentKind {
        switch self {
        case .video: return .video
        case .novel: return .novel
        case .image: return .image
        }
    }
}

struct PreviewWork: Identifiable, Hashable {
    let source: String
    let workID: String
    let title: String
    let kind: PreviewKind

    var id: String { "\(source):\(workID)" }
    var content: ParkContentRef { ParkContentRef(source: source, workID: workID, kind: kind.contentKind) }
}

enum PreviewPayload {
    case video(URL?)
    case novel(String)
    case image(String)
}

// The production adapter owns core sessions; views only use stable work IDs.
protocol ContentProvider {
    func search(_ query: String) async throws -> [PreviewWork]
    func open(_ work: PreviewWork) async throws -> PreviewPayload
}

enum PreviewDemoData {
    static let works: [PreviewWork] = [
        PreviewWork(source: "demo-a", workID: "demo:v", title: "山海日出", kind: .video),
        PreviewWork(source: "demo-a", workID: "demo:n", title: "入山手记", kind: .novel),
        PreviewWork(source: "demo-b", workID: "demo:i", title: "山间星图", kind: .image),
        PreviewWork(source: "demo-b", workID: "demo:v2", title: "雾港晨曲", kind: .video),
        PreviewWork(source: "demo-a", workID: "demo:n2", title: "纸页间的风", kind: .novel),
        PreviewWork(source: "demo-b", workID: "demo:i2", title: "雨后石阶", kind: .image),
        PreviewWork(source: "demo-a", workID: "demo:v3", title: "潮声慢拍", kind: .video),
        PreviewWork(source: "demo-b", workID: "demo:n3", title: "旧灯塔来信", kind: .novel),
        PreviewWork(source: "demo-a", workID: "demo:i3", title: "檐下微光", kind: .image),
        PreviewWork(source: "demo-b", workID: "demo:v4", title: "远帆", kind: .video),
        PreviewWork(source: "demo-a", workID: "demo:n4", title: "北岸书简", kind: .novel),
        PreviewWork(source: "demo-b", workID: "demo:i4", title: "雪线以上", kind: .image)
    ]
}

struct DemoContentProvider: ContentProvider {
    let works: [PreviewWork]

    init(works: [PreviewWork] = PreviewDemoData.works) {
        self.works = works
    }

    func search(_ query: String) async throws -> [PreviewWork] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return works }
        return works.filter { $0.title.localizedCaseInsensitiveContains(term) }
    }

    func open(_ work: PreviewWork) async throws -> PreviewPayload {
        switch work.kind {
        case .video: return .video(nil)
        case .novel: return .novel("沿着小路上山，松针上的水珠落下来。走到第三个弯时，海面才从雾里显出来。")
        case .image: return .image("sparkles")
        }
    }

    func work(for content: ParkContentRef) -> PreviewWork? {
        works.first { $0.source == content.source && $0.workID == content.workID && $0.kind.contentKind == content.kind }
    }
}
