import Foundation

final class AuthService: AuthServiceProtocol {
    private let apiClient: APIClientProtocol
    private let authSession: AuthSession

    init(apiClient: APIClientProtocol, authSession: AuthSession) {
        self.apiClient = apiClient
        self.authSession = authSession
    }

    /// Login with email/password. Role (executive/manager/admin) comes from backend login response.
    func login(email: String, password: String) async throws -> UserProfile {
        let response: LoginResponse = try await apiClient.post(
            path: "auth/login",
            body: LoginRequestBody(email: email, password: password),
            bearerToken: nil
        )

        let profile = response.user.toUserProfile()
        await MainActor.run {
            authSession.applyLogin(
                user: profile,
                accessToken: response.accessToken,
                refreshToken: response.refreshToken
            )
        }
        return profile
    }

    func logout() async {
        let tokens = await MainActor.run {
            (access: authSession.accessToken, refresh: authSession.refreshToken)
        }
        if let accessToken = tokens.access {
            let body = LogoutRequestBody(refreshToken: tokens.refresh)
            _ = try? await apiClient.post(
                path: "auth/logout",
                body: body,
                bearerToken: accessToken
            ) as MessageResponse
        }
        await MainActor.run {
            authSession.clear()
        }
    }

    func loginWithFaceID() async throws -> UserProfile {
        // TODO: Integrate LocalAuthentication + server face verification.
        throw APIClientError.httpError(statusCode: 501, message: nil)
    }

    func enrollFace(selfieJPEG: Data) async throws -> UserProfile {
        let token = await MainActor.run { authSession.accessToken }
        guard let token else {
            throw APIClientError.httpError(statusCode: 401, message: "Not signed in")
        }

        let file = MultipartFile(filename: "face-enrollment.jpg", mimeType: "image/jpeg", data: selfieJPEG)
        let response: UserProfileResponse = try await apiClient.postMultipart(
            path: "auth/enroll-face",
            fields: [:],
            fileField: "selfie",
            file: file,
            bearerToken: token
        )

        let profile = response.toUserProfile()
        await MainActor.run {
            authSession.updateUser(profile)
        }
        return profile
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

final class AttendanceService: AttendanceServiceProtocol {
    private let apiClient: APIClientProtocol
    private let authSession: AuthSession

    init(apiClient: APIClientProtocol, authSession: AuthSession) {
        self.apiClient = apiClient
        self.authSession = authSession
    }

    func getToday() async throws -> AttendanceRecord {
        let token = try await accessToken()
        let response: APIEnvelope<AttendanceTodayResponseDTO> = try await apiClient.get(
            path: "attendance/today",
            bearerToken: token
        )
        guard let data = response.data else {
            return AttendanceRecord(
                status: .notCheckedIn,
                selfieURL: nil,
                loginTime: nil,
                loginPlace: nil,
                logoutTime: nil,
                logoutPlace: nil,
                totalWorkingSeconds: nil
            )
        }
        return AttendanceRecord.from(dto: data)
    }

    func getHistory(limit: Int, fromDate: String?, toDate: String?) async throws -> [AttendanceHistoryItem] {
        let token = try await accessToken()
        var query: [String] = ["limit=\(limit)"]
        if let fromDate { query.append("from_date=\(fromDate)") }
        if let toDate { query.append("to_date=\(toDate)") }
        let path = "attendance/history?" + query.joined(separator: "&")
        let response: APIEnvelope<AttendanceHistoryResponseDTO> = try await apiClient.get(
            path: path,
            bearerToken: token
        )
        return (response.data?.records ?? []).map(AttendanceHistoryItem.from)
    }

    func checkIn(selfieJPEG: Data, latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord {
        let token = try await accessToken()
        let file = MultipartFile(filename: "selfie.jpg", mimeType: "image/jpeg", data: selfieJPEG)
        let fields = [
            "latitude": String(latitude),
            "longitude": String(longitude),
            "address": address
        ]
        let response: APIEnvelope<AttendanceTodayResponseDTO> = try await apiClient.postMultipart(
            path: "attendance/checkin",
            fields: fields,
            fileField: "selfie",
            file: file,
            bearerToken: token
        )
        guard let data = response.data else {
            throw APIClientError.httpError(statusCode: 500, message: nil)
        }
        return AttendanceRecord.from(dto: data)
    }

    func checkOut(selfieJPEG: Data, latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord {
        let token = try await accessToken()
        let file = MultipartFile(filename: "checkout-selfie.jpg", mimeType: "image/jpeg", data: selfieJPEG)
        let fields = [
            "latitude": String(latitude),
            "longitude": String(longitude),
            "address": address
        ]
        let response: APIEnvelope<AttendanceTodayResponseDTO> = try await apiClient.postMultipart(
            path: "attendance/checkout",
            fields: fields,
            fileField: "selfie",
            file: file,
            bearerToken: token
        )
        guard let data = response.data else {
            throw APIClientError.httpError(statusCode: 500, message: nil)
        }
        return AttendanceRecord.from(dto: data)
    }

    func trackLocation(latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord {
        let token = try await accessToken()
        let body = AttendanceActionRequestBody(latitude: latitude, longitude: longitude, address: address)
        let response: APIEnvelope<AttendanceTodayResponseDTO> = try await apiClient.post(
            path: "attendance/location",
            body: body,
            bearerToken: token
        )
        guard let data = response.data else {
            throw APIClientError.httpError(statusCode: 500, message: nil)
        }
        return AttendanceRecord.from(dto: data)
    }

    private func accessToken() async throws -> String {
        let token = await MainActor.run { authSession.accessToken }
        guard let token else {
            throw APIClientError.httpError(statusCode: 401, message: nil)
        }
        return token
    }
}

final class ManagerTrackingService: ManagerServiceProtocol {
    private let apiClient: APIClientProtocol
    private let authSession: AuthSession

    init(apiClient: APIClientProtocol, authSession: AuthSession) {
        self.apiClient = apiClient
        self.authSession = authSession
    }

    func listExecutives() async throws -> [ManagerExecutiveDTO] {
        let token = try await accessToken()
        let response: APIEnvelope<[ManagerExecutiveDTO]> = try await apiClient.get(
            path: "manager/executives",
            bearerToken: token
        )
        return response.data ?? []
    }

    func getUserTrack(userId: UUID, onDate: String?) async throws -> ManagerTrackDTO {
        let token = try await accessToken()
        var path = "manager/users/\(userId.uuidString.lowercased())/track"
        if let onDate, !onDate.isEmpty {
            path += "?on_date=\(onDate)"
        }
        let response: APIEnvelope<ManagerTrackDTO> = try await apiClient.get(
            path: path,
            bearerToken: token
        )
        guard let data = response.data else {
            throw APIClientError.httpError(statusCode: 500, message: nil)
        }
        return data
    }

    private func accessToken() async throws -> String {
        let token = await MainActor.run { authSession.accessToken }
        guard let token else {
            throw APIClientError.httpError(statusCode: 401, message: nil)
        }
        return token
    }
}
