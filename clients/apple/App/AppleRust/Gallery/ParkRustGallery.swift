import SwiftUI

@MainActor
enum ParkRustGallery {
    static func page(_ c: ParkRustContext, _ target: ParkRustTarget) -> AnyView {
        AnyView(ParkRustGalleryScreen(target: target, progress: c.progress, incognito: c.incognito,
                                      tr: c.tr, back: c.back, load: {
            try await GalleryChapterAssets.load(c, target)
        }).id(target.route))
    }
}
