import Combine
import Foundation

@MainActor
final class LoginViewModel: ObservableObject {
    @Published var email = ""
    @Published var password = ""
    @Published var isLoading = false

    private let authService: AuthServiceProtocol

    init(authService: AuthServiceProtocol) {
        self.authService = authService
    }

    /// Authenticates user; executive/manager/super-admin routing is resolved from backend role.
    func submitLogin() async {
        guard !email.trimmingCharacters(in: .whitespaces).isEmpty,
              !password.isEmpty else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            _ = try await authService.login(email: email.trimmingCharacters(in: .whitespaces), password: password)
            // AuthSession update triggers AppCoordinatorView to show the correct home screen.
        } catch {
            // TODO: Surface user-friendly error banner without changing login layout.
        }
    }
}
