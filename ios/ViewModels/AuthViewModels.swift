import Combine
import Foundation

@MainActor
final class LoginViewModel: ObservableObject {
    @Published var email = ""
    @Published var password = ""
    @Published var isLoading = false

    // TODO: Inject AppContainer services through initializer.
    func submitLogin() async {
        isLoading = true
        defer { isLoading = false }
        // TODO: Validate fields and perform role-based post-login routing.
    }
}
