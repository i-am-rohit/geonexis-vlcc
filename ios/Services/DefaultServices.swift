import Foundation

final class AuthService: AuthServiceProtocol {
    func login(email: String, password: String) async throws {
        // TODO: Integrate JWT auth endpoint and secure keychain token storage.
    }

    func loginWithFaceID() async throws {
        // TODO: Integrate LocalAuthentication + server face verification.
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
