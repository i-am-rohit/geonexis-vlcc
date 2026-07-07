import SwiftUI

@main
struct GeonexisVLCCApp: App {
    @StateObject private var appContainer = AppContainer()

    var body: some Scene {
        WindowGroup {
            AppCoordinatorView()
                .environmentObject(appContainer)
                .environmentObject(appContainer.authSession)
        }
    }
}
