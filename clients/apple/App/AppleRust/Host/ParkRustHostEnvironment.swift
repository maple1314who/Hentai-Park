import SwiftUI
import ParkCore

@MainActor
struct ParkRustHostEnvironment {
    let session: ProgressSession
    let sources: SourceLibrary?
    let locale: String
    let tr: @MainActor (String) -> String
    let incognito: @MainActor () -> Bool
}

typealias ParkRustHostBackAction = @MainActor () -> Void

@MainActor
struct ParkRustHostLegacyViews {
    let discoveryTools: @MainActor () -> AnyView
    let discoveryLinks: @MainActor (@escaping ParkRustHostBackAction) -> AnyView
    let openSite: @MainActor (InstalledSite) -> Void
    let favorites: @MainActor () -> AnyView
    let downloads: @MainActor () -> AnyView
    let search: @MainActor (@escaping ParkRustHostBackAction) -> AnyView
    let settings: @MainActor (@escaping ParkRustHostBackAction) -> AnyView
    let detail: @MainActor () -> AnyView
    let detailActive: Bool
    let leaveDetail: @MainActor () -> Void
}
