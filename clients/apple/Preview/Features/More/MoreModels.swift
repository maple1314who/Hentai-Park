import Foundation

enum MoreMediaKind: String, Hashable {
    case image, video

    var labelKey: String { self == .image ? "图片附件" : "视频附件" }
    var symbol: String { self == .image ? "photo.fill" : "video.fill" }
}

struct MoreMediaAttachment: Identifiable, Hashable {
    let id: String
    let kind: MoreMediaKind
    let title: String
    let caption: String?
    let duration: String?
    let palette: Int
}

/// Handoff payload for the image/video module. Attachments stay in body order and the
/// selected item is identified by its stable attachment ID.
struct MoreMediaOpenRequest: Identifiable, Hashable {
    let owner: ParkContentRef
    let ownerTitle: String
    let attachments: [MoreMediaAttachment]
    let selectedID: String

    var id: String { "\(owner.id):\(selectedID)" }
    var selectedIndex: Int {
        attachments.firstIndex { $0.id == selectedID } ?? 0
    }
    var selected: MoreMediaAttachment? {
        attachments.first { $0.id == selectedID }
    }
}

enum MoreDemoData {}
