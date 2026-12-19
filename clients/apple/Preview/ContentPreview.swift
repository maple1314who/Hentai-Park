import SwiftUI

@main struct ContentPreviewApp: App {
    var body: some Scene {
        WindowGroup {
            PreviewRootView()
                #if os(macOS)
                .frame(minWidth: 400, minHeight: 540)
                #endif
        }
    }
}
