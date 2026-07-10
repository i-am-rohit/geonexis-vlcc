import SwiftUI

struct LogoutToolbarButton: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter
    @State private var isLoggingOut = false

    var body: some View {
        Button("Logout") {
            Task { await performLogout() }
        }
        .disabled(isLoggingOut)
    }

    private func performLogout() async {
        isLoggingOut = true
        defer { isLoggingOut = false }
        await container.authService.logout()
        router.reset()
    }
}

private struct LogoutToolbarModifier: ViewModifier {
    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                LogoutToolbarButton()
            }
        }
    }
}

extension View {
    func withLogoutToolbar() -> some View {
        modifier(LogoutToolbarModifier())
    }
}
