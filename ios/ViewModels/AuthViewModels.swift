import Combine
import Foundation
import UIKit

enum LoginMode {
    case executive
    case manager
}

@MainActor
final class LoginViewModel: ObservableObject {
    @Published var mode: LoginMode = .executive
    @Published var employeeId = TokenStorage.loadEmployeeId() ?? ""
    #if DEBUG
    @Published var email = DevCredentials.adminEmail
    @Published var password = DevCredentials.adminPassword
    #else
    @Published var email = ""
    @Published var password = ""
    #endif
    @Published var showPasswordField = false
    @Published var showSelfieCamera = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var shouldAutoFaceLogin = false

    private let authService: AuthServiceProtocol

    init(authService: AuthServiceProtocol, promptFaceLogin: Bool = false) {
        self.authService = authService
        self.shouldAutoFaceLogin = promptFaceLogin && !(TokenStorage.loadEmployeeId() ?? "").isEmpty
        BackendDiscovery.shared.prewarm()
    }

    func onAppear() {
        if shouldAutoFaceLogin, mode == .executive {
            shouldAutoFaceLogin = false
            beginExecutiveSignIn()
        }
    }

    func submitLogin() {
        errorMessage = nil
        switch mode {
        case .executive:
            beginExecutiveSignIn()
        case .manager:
            Task { await submitManagerLogin() }
        }
    }

    func beginExecutiveSignIn() {
        let trimmedId = employeeId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty else {
            errorMessage = "Enter your employee ID."
            return
        }
        employeeId = trimmedId

        if showPasswordField {
            Task { await submitExecutivePasswordLogin() }
            return
        }

        #if targetEnvironment(simulator)
        errorMessage = "Face sign-in needs a physical iPhone."
        showPasswordField = true
        return
        #endif

        showSelfieCamera = true
    }

    func handleCapturedSelfie(_ image: UIImage) async {
        guard let selfieJPEG = image.jpegData(compressionQuality: 0.85) else {
            errorMessage = "Unable to process photo."
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            _ = try await authService.loginWithFace(employeeId: employeeId, selfieJPEG: selfieJPEG)
            showPasswordField = false
        } catch let error as APIClientError {
            handleLoginError(error)
            if shouldOfferPasswordFallback(for: error) {
                showPasswordField = true
                errorMessage = (errorMessage ?? "Sign in failed.") + " Enter your password for first-time setup."
            }
        } catch {
            errorMessage = "Unable to connect. Check your network and try again."
        }
    }

    private func submitExecutivePasswordLogin() async {
        guard !password.isEmpty else {
            errorMessage = "Enter your password."
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            _ = try await authService.login(employeeId: employeeId, password: password)
            showPasswordField = false
        } catch let error as APIClientError {
            handleLoginError(error)
        } catch {
            errorMessage = "Unable to connect. Check your network and try again."
        }
    }

    private func submitManagerLogin() async {
        guard !email.trimmingCharacters(in: .whitespaces).isEmpty, !password.isEmpty else {
            errorMessage = "Enter email and password."
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            _ = try await authService.login(
                email: email.trimmingCharacters(in: .whitespaces),
                password: password
            )
        } catch let error as APIClientError {
            handleLoginError(error)
        } catch {
            errorMessage = "Unable to connect. Check your network and try again."
        }
    }

    private func shouldOfferPasswordFallback(for error: APIClientError) -> Bool {
        guard case .httpError(_, let message) = error, let message else { return false }
        let lowered = message.lowercased()
        return lowered.contains("complete account setup")
            || lowered.contains("face registration required")
            || lowered.contains("registered photo missing")
    }

    private func handleLoginError(_ error: APIClientError) {
        switch error {
        case .httpError(let statusCode, let message):
            if statusCode == 401 {
                errorMessage = "Incorrect credentials"
            } else if let mapped = FaceAuthErrorMapper.message(for: error) {
                errorMessage = mapped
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
            errorMessage = "Unable to connect. Check your network and try again."
        }
    }
}
