import Combine
import Foundation
import Network

@MainActor
final class LoginViewModel: ObservableObject {
    #if DEBUG
    /// Default admin manager for portal testing. Switch to executive for field attendance flows.
    @Published var email = DevCredentials.adminEmail
    @Published var password = DevCredentials.adminPassword
    #else
    @Published var email = ""
    @Published var password = ""
    #endif
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var apiHostHint = BackendDiscovery.shared.lastResolvedBaseURL?.absoluteString ?? "Finding backend…"

    private let authService: AuthServiceProtocol
    private var localNetworkBrowser: NWBrowser?

    init(authService: AuthServiceProtocol) {
        self.authService = authService
        warmLocalNetworkPermission()
        BackendDiscovery.shared.prewarm()
        Task { await refreshBackendHint() }
    }

    /// Triggers iOS Local Network permission prompt (required for Bonjour discovery).
    func warmLocalNetworkPermission() {
        let browser = NWBrowser(
            for: .bonjour(type: APIEndpoints.bonjourServiceType, domain: "local."),
            using: .tcp
        )
        browser.stateUpdateHandler = { _ in }
        browser.start(queue: .main)
        localNetworkBrowser = browser
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.localNetworkBrowser?.cancel()
            self?.localNetworkBrowser = nil
        }
    }

    func refreshBackendHint() async {
        if let cached = BackendDiscovery.shared.lastResolvedBaseURL {
            apiHostHint = cached.absoluteString
        }
        if let url = try? await BackendDiscovery.shared.baseURL() {
            apiHostHint = url.absoluteString
        } else if apiHostHint == "Finding backend…" {
            apiHostHint = "Backend not found on local network"
        }
    }

    /// Authenticates user; executive/manager/super-admin routing is resolved from backend role.
    func submitLogin() async {
        guard !email.trimmingCharacters(in: .whitespaces).isEmpty,
              !password.isEmpty else {
            errorMessage = "Enter email and password."
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        warmLocalNetworkPermission()

        if let cached = BackendDiscovery.shared.lastResolvedBaseURL {
            apiHostHint = cached.absoluteString
        }

        do {
            _ = try await authService.login(email: email.trimmingCharacters(in: .whitespaces), password: password)
            if let url = BackendDiscovery.shared.lastResolvedBaseURL {
                apiHostHint = url.absoluteString
            }
            Task { await refreshBackendHint() }
        } catch let error as APIClientError {
            switch error {
            case .httpError(let statusCode, let message):
                if statusCode == 401 {
                    errorMessage = "Incorrect credentials"
                } else if let message, !message.isEmpty {
                    let lowered = message.lowercased()
                    if lowered.contains("invalid credentials")
                        || lowered.contains("incorrect credentials")
                        || lowered.contains("invalid email or password") {
                        errorMessage = "Incorrect credentials"
                    } else {
                        errorMessage = message
                    }
                } else {
                    errorMessage = "Sign in failed (HTTP \(statusCode)) via \(apiHostHint)."
                }
            case .invalidRole:
                errorMessage = "Account role is not supported."
            case .decodingFailed(let detail):
                errorMessage = detail
            case .backendUnavailable(let detail):
                errorMessage = "\(detail) Start the backend on your Mac and use the same Wi‑Fi."
            case .transport(let detail):
                errorMessage = "Cannot reach \(apiHostHint). \(detail) Allow Local Network for Geonexis and use the same Wi‑Fi as Mac."
            }
        } catch {
            errorMessage = "Cannot reach \(apiHostHint). Allow Local Network, rebuild, then retry."
        }
    }
}
