import Foundation

final class AuthService: AuthServiceProtocol {
    private let apiClient: APIClientProtocol
    private let authSession: AuthSession

    init(apiClient: APIClientProtocol, authSession: AuthSession) {
        self.apiClient = apiClient
        self.authSession = authSession
    }

    /// Login with email/password. Role (executive/manager/admin) comes from backend `/me` — not chosen on UI.
    func login(email: String, password: String) async throws -> UserProfile {
        let tokens: TokenPairResponse = try await apiClient.post(
            path: "auth/login",
            body: LoginRequestBody(email: email, password: password),
            bearerToken: nil
        )

        let profileResponse: UserProfileResponse = try await apiClient.get(
            path: "auth/me",
            bearerToken: tokens.accessToken
        )

        let profile = profileResponse.toUserProfile()
        await MainActor.run {
            authSession.applyLogin(
                user: profile,
                accessToken: tokens.accessToken,
                refreshToken: tokens.refreshToken
            )
        }
        return profile
    }

    func loginWithFaceID() async throws -> UserProfile {
        // TODO: Integrate LocalAuthentication + server face verification.
        throw APIClientError.httpError(statusCode: 501)
    }
}

final class MeetingService: MeetingServiceProtocol {
    func startMeeting(customerID: UUID) async throws {
        // TODO: Start websocket stream and live STT pipeline.
    }

    func stopMeeting() async throws {
        // TODO: Stop stream, fetch final summary + action items.
    }
}

final class AIService: AIServiceProtocol {
    func generateSummary(for meetingID: UUID) async throws {
        // TODO: Call backend summary endpoint (Ollama + translation flow).
    }
}

final class LocationService: LocationServiceProtocol {
    func checkIn() async throws {
        // TODO: Integrate Apple Maps + geofence policy checks.
    }

    func checkOut() async throws {
        // TODO: Persist secure checkout event with timestamp and coordinates.
    }
}
