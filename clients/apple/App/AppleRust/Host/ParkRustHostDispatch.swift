import SwiftUI
import ParkCore

@MainActor
enum ParkRustHostDispatch {
    static var activeModuleNumbers: [Int] {
        var result: [Int] = []
        #if PARK_RUST_03
        result.append(3)
        #endif
        #if PARK_RUST_04
        result.append(4)
        #endif
        #if PARK_RUST_05
        result.append(5)
        #endif
        #if PARK_RUST_06
        result.append(6)
        #endif
        #if PARK_RUST_07
        result.append(7)
        #endif
        #if PARK_RUST_08
        result.append(8)
        #endif
        return result
    }

    static func searchPage(_ context: ParkRustContext) -> AnyView? {
        #if PARK_RUST_03
        return ParkRustSearch.page(context)
        #else
        return nil
        #endif
    }

    static func detailPage(_ context: ParkRustContext, route: ParkRustRoute, show: @escaping ParkRustShow) -> AnyView? {
        #if PARK_RUST_04
        return ParkRustDetail.page(context, route, show: show)
        #else
        return nil
        #endif
    }

    static func targetPage(_ context: ParkRustContext, target: ParkRustTarget) -> AnyView? {
        switch target.route.request.content.kind {
        case .video, .live:
            #if PARK_RUST_05
            return ParkRustPlayback.page(context, target)
            #else
            return nil
            #endif
        case .novel:
            #if PARK_RUST_07
            return ParkRustNovel.page(context, target)
            #else
            return nil
            #endif
        case .image, .comic:
            #if PARK_RUST_08
            return ParkRustGallery.page(context, target)
            #else
            return nil
            #endif
        case .audio, .game, .article, .post, .tavern:
            return nil
        }
    }

    static func makeHistory(_ session: ProgressSession, incognito: @escaping @MainActor () -> Bool) -> ParkRustHistorySlot? {
        #if PARK_RUST_06
        return ParkRustHistory.make(session, incognito: incognito)
        #else
        return nil
        #endif
    }

    static func missingNotice(for kind: ParkContentKind) -> (titleKey: String, detailKey: String) {
        let detailKey = "当前构建未包含该模块，无法打开所选内容。"
        switch kind {
        case .video, .live:
            return ("播放模块未接入", detailKey)
        case .novel:
            return ("小说模块未接入", detailKey)
        case .image, .comic:
            return ("图库模块未接入", detailKey)
        case .audio, .game, .article, .post, .tavern:
            return ("此内容类型暂未接入新版界面", detailKey)
        }
    }
}
