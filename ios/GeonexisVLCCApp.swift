import SwiftUI

@main
struct GeonexisVLCCApp: App {
    @StateObject private var appContainer = AppContainer()

    init() {
        BackendDiscovery.shared.prewarm()
    }

    var body: some Scene {
        WindowGroup {
            AppCoordinatorView()
                .environmentObject(appContainer)
                .environmentObject(appContainer.authSession)
        }
    }
}
