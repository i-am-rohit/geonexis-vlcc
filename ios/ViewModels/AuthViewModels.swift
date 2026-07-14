import Combine
import Foundation
import UIKit

@MainActor
final class LoginViewModel: ObservableObject {
    #if DEBUG
    @Published var email = DevCredentials.executiveEmail
    @Published var password = DevCredentials.executivePassword
    #else
    @Published var email = ""
    @Published var password = ""
    #endif
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let authService: AuthServiceProtocol

    init(authService: AuthServiceProtocol) {
        self.authService = authService
    }

    /// Email/password for every role — face camera is only used for Start/End Work.
    func submitLogin() {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty, !password.isEmpty else {
            errorMessage = "Enter email and password."
            return
        }

        Task { await performLogin(email: trimmedEmail) }
    }

    private func performLogin(email: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            _ = try await authService.login(email: email, password: password)
        } catch let error as APIClientError {
            handleLoginError(error)
        } catch {
            errorMessage = "Unable to connect. Check your network and try again."
        }
    }

    private func handleLoginError(_ error: APIClientError) {
        switch error {
        case .httpError(let statusCode, let message):
            if statusCode == 401 {
                errorMessage = "Incorrect credentials"
            } else if let message, !message.isEmpty {
                let lowered = message.lowercased()
                if lowered.contains("invalid credentials")
                    || lowered.contains("incorrect credentials")
                    || lowered.contains("invalid email or password")
                    || lowered.contains("employee id not found") {
                    errorMessage = "Incorrect credentials"
                } else {
                    errorMessage = message
                }
            } else {
                errorMessage = "Sign in failed. Please try again."
            }
        case .invalidRole:
            errorMessage = "Account role is not supported."
        case .decodingFailed:
            errorMessage = "Unexpected server response. Please try again."
        case .backendUnavailable, .transport:
            errorMessage = "Unable to connect. Same Wi‑Fi/hotspot as Mac? Allow Local Network for Geonexis in Settings, rebuild the app, and ensure the Mac backend is running."
        }
    }
}
