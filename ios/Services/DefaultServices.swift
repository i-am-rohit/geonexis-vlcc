import Foundation

final class AuthService: AuthServiceProtocol {
    private let apiClient: APIClientProtocol
    private let authSession: AuthSession

    init(apiClient: APIClientProtocol, authSession: AuthSession) {
        self.apiClient = apiClient
        self.authSession = authSession
    }

    func restoreSessionIfPossible() async -> Bool {
        guard let tokens = TokenStorage.loadTokens() else { return false }

        await MainActor.run {
            authSession.stageRestore(accessToken: tokens.access, refreshToken: tokens.refresh)
        }

        do {
            let profile: UserProfileResponse = try await apiClient.get(
                path: "auth/me",
                bearerToken: tokens.access
            )
            await applyProfile(profile, accessToken: tokens.access, refreshToken: tokens.refresh)
            return true
        } catch let error as APIClientError {
            guard case .httpError(let statusCode, _) = error, statusCode == 401 else {
                await MainActor.run { authSession.clear() }
                return false
            }
        } catch {
            await MainActor.run { authSession.clear() }
            return false
        }

        do {
            let refreshed: TokenPairResponse = try await apiClient.post(
                path: "auth/refresh",
                body: RefreshTokenRequestBody(refreshToken: tokens.refresh),
                bearerToken: nil
            )
            await MainActor.run {
                authSession.stageRestore(accessToken: refreshed.accessToken, refreshToken: refreshed.refreshToken)
                TokenStorage.save(accessToken: refreshed.accessToken, refreshToken: refreshed.refreshToken)
            }
            let profile: UserProfileResponse = try await apiClient.get(
                path: "auth/me",
                bearerToken: refreshed.accessToken
            )
            await applyProfile(profile, accessToken: refreshed.accessToken, refreshToken: refreshed.refreshToken)
            return true
        } catch {
            await MainActor.run { authSession.clear() }
            return false
        }
    }

    func login(email: String, password: String) async throws -> LoginResult {
        try await performPasswordLogin(
            body: LoginRequestBody(email: email.trimmingCharacters(in: .whitespaces), employeeId: nil, password: password)
        )
    }

    func login(employeeId: String, password: String) async throws -> LoginResult {
        try await performPasswordLogin(
            body: LoginRequestBody(
                email: nil,
                employeeId: employeeId.trimmingCharacters(in: .whitespaces),
                password: password
            )
        )
    }

    func completeExecutiveFaceLogin(
        accessToken: String,
        refreshToken: String,
        user: UserProfile,
        selfieJPEG: Data
    ) async throws -> UserProfile {
        let updated = try await (
            user.faceEnrolled
                ? verifyFaceOnServer(selfieJPEG: selfieJPEG, bearerToken: accessToken)
                : enrollFaceOnServer(selfieJPEG: selfieJPEG, bearerToken: accessToken)
        )
        let profile = updated.toUserProfile()
        // Persist avatar only on first enrollment — later logins only verify.
        return await finalizeLogin(
            profile: profile,
            accessToken: accessToken,
            refreshToken: refreshToken,
            profilePhotoJPEG: user.faceEnrolled ? nil : selfieJPEG
        )
    }

    func cancelPendingExecutiveLogin() async {
        await MainActor.run {
            authSession.clear()
        }
    }

    func loginWithFace(employeeId: String, selfieJPEG: Data) async throws -> UserProfile {
        let trimmedId = employeeId.trimmingCharacters(in: .whitespaces)
        let file = MultipartFile(filename: "face-login.jpg", mimeType: "image/jpeg", data: selfieJPEG)
        let response: LoginResponse = try await apiClient.postMultipart(
            path: "auth/face-login",
            fields: ["employee_id": trimmedId],
            fileField: "selfie",
            file: file,
            bearerToken: nil
        )

        return await finalizeLogin(
            profile: response.user.toUserProfile(),
            accessToken: response.accessToken,
            refreshToken: response.refreshToken,
            profilePhotoJPEG: nil
        )
    }

    private func performPasswordLogin(body: LoginRequestBody) async throws -> LoginResult {
        let response: LoginResponse = try await apiClient.post(
            path: "auth/login",
            body: body,
            bearerToken: nil
        )
        // Complete session for every role — face verify is only for Start/End Work.
        let completed = await finalizeLogin(response: response)
        return .completed(completed)
    }

    private func finalizeLogin(response: LoginResponse) async -> UserProfile {
        await finalizeLogin(
            profile: response.user.toUserProfile(),
            accessToken: response.accessToken,
            refreshToken: response.refreshToken
        )
    }

    private func finalizeLogin(profile: UserProfile, accessToken: String, refreshToken: String, profilePhotoJPEG: Data? = nil) async -> UserProfile {
        if let profilePhotoJPEG {
            ProfilePhotoStore.save(employeeId: profile.employeeId, jpegData: profilePhotoJPEG)
        }
        await MainActor.run {
            authSession.applyLogin(user: profile, accessToken: accessToken, refreshToken: refreshToken)
            if profile.role == .executive {
                TokenStorage.saveEmployeeId(profile.employeeId)
            }
        }
        return profile
    }

    private func applyProfile(_ response: UserProfileResponse, accessToken: String, refreshToken: String) async {
        _ = await finalizeLogin(
            profile: response.toUserProfile(),
            accessToken: accessToken,
            refreshToken: refreshToken
        )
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

    func updateProfile(fullName: String, phone: String) async throws -> UserProfile {
        let token = await MainActor.run { authSession.accessToken }
        guard let token else {
            throw APIClientError.httpError(statusCode: 401, message: "Not signed in")
        }

        let response: UserProfileResponse = try await apiClient.patch(
            path: "auth/me",
            body: UpdateMyProfileRequestBody(fullName: fullName, phone: phone),
            bearerToken: token
        )

        let profile = response.toUserProfile()
        await MainActor.run {
            authSession.updateUser(profile)
        }
        return profile
    }

    func enrollFace(selfieJPEG: Data) async throws -> UserProfile {
        let (token, faceEnrolled) = await MainActor.run {
            (authSession.accessToken, authSession.currentUser?.faceEnrolled == true)
        }
        guard let token else {
            throw APIClientError.httpError(statusCode: 401, message: "Not signed in")
        }
        if faceEnrolled {
            throw APIClientError.httpError(
                statusCode: 400,
                message: "Photo already registered for this employee ID."
            )
        }

        let response = try await enrollFaceOnServer(selfieJPEG: selfieJPEG, bearerToken: token)
        let profile = response.toUserProfile()
        ProfilePhotoStore.save(employeeId: profile.employeeId, jpegData: selfieJPEG)
        await MainActor.run {
            authSession.updateUser(profile)
        }
        return profile
    }

    func verifyFace(selfieJPEG: Data) async throws -> UserProfile {
        let token = await MainActor.run { authSession.accessToken }
        guard let token else {
            throw APIClientError.httpError(statusCode: 401, message: "Not signed in")
        }

        let response = try await verifyFaceOnServer(selfieJPEG: selfieJPEG, bearerToken: token)
        let profile = response.toUserProfile()
        await MainActor.run {
            authSession.updateUser(profile)
        }
        return profile
    }

    private func enrollFaceOnServer(selfieJPEG: Data, bearerToken: String) async throws -> UserProfileResponse {
        let file = MultipartFile(filename: "face-enrollment.jpg", mimeType: "image/jpeg", data: selfieJPEG)
        return try await apiClient.postMultipart(
            path: "auth/enroll-face",
            fields: [:],
            fileField: "selfie",
            file: file,
            bearerToken: bearerToken
        )
    }

    private func verifyFaceOnServer(selfieJPEG: Data, bearerToken: String) async throws -> UserProfileResponse {
        let file = MultipartFile(filename: "face-verify.jpg", mimeType: "image/jpeg", data: selfieJPEG)
        return try await apiClient.postMultipart(
            path: "auth/verify-face",
            fields: [:],
            fileField: "selfie",
            file: file,
            bearerToken: bearerToken
        )
    }

    func uploadProfilePhoto(photoJPEG: Data) async throws -> UserProfile {
        let token = await MainActor.run { authSession.accessToken }
        guard let token else {
            throw APIClientError.httpError(statusCode: 401, message: "Not signed in")
        }

        let file = MultipartFile(filename: "profile-photo.jpg", mimeType: "image/jpeg", data: photoJPEG)
        let response: UserProfileResponse = try await apiClient.postMultipart(
            path: "auth/me/profile-photo",
            fields: [:],
            fileField: "photo",
            file: file,
            bearerToken: token
        )

        let profile = response.toUserProfile()
        ProfilePhotoStore.save(employeeId: profile.employeeId, jpegData: photoJPEG)
        await MainActor.run {
            authSession.updateUser(profile)
        }
        return profile
    }
}

final class MeetingService: MeetingServiceProtocol {
    private let apiClient: APIClientProtocol
    private let authSession: AuthSession

    init(apiClient: APIClientProtocol, authSession: AuthSession) {
        self.apiClient = apiClient
        self.authSession = authSession
    }

    func listCustomers() async throws -> [CustomerDTO] {
        let token = try await accessToken()
        let response: APIEnvelope<[CustomerDTO]> = try await apiClient.get(
            path: "customers",
            bearerToken: token
        )
        return response.data ?? []
    }

    func createCustomer(
        name: String,
        phone: String?,
        email: String?,
        address: String?,
        city: String?,
        state: String?
    ) async throws -> CustomerDTO {
        let token = try await accessToken()
        let body = CreateCustomerRequestBody(
            name: name,
            phone: phone,
            email: email,
            address: address,
            city: city,
            state: state
        )
        let response: APIEnvelope<CustomerDTO> = try await apiClient.post(
            path: "customers",
            body: body,
            bearerToken: token
        )
        guard let data = response.data else {
            throw APIClientError.httpError(statusCode: 500, message: "Unable to create customer")
        }
        return data
    }

    func listMyMeetings(limit: Int = 20) async throws -> [MeetingDTO] {
        let token = try await accessToken()
        let response: APIEnvelope<MeetingListDTO> = try await apiClient.get(
            path: "meetings?limit=\(limit)",
            bearerToken: token
        )
        return response.data?.meetings ?? []
    }

    func startMeeting(customerID: UUID?, latitude: Double?, longitude: Double?) async throws -> MeetingDTO {
        let token = try await accessToken()
        let body = StartMeetingRequestBody(
            customerId: customerID,
            latitude: latitude,
            longitude: longitude
        )
        let response: APIEnvelope<MeetingDTO> = try await apiClient.post(
            path: "meetings",
            body: body,
            bearerToken: token
        )
        guard let data = response.data else {
            throw APIClientError.httpError(statusCode: 500, message: nil)
        }
        return data
    }

    func transcribeMeetingAudio(
        meetingID: UUID,
        audioData: Data,
        filename: String,
        mimeType: String,
        languageHint: String? = nil,
        previousText: String? = nil
    ) async throws -> TranscribeAudioResponseDTO {
        let token = try await accessToken()
        let file = MultipartFile(filename: filename, mimeType: mimeType, data: audioData)
        var fields: [String: String] = [:]
        if let languageHint, !languageHint.isEmpty {
            fields["language_hint"] = languageHint
        }
        if let previousText, !previousText.isEmpty {
            fields["previous_text"] = String(previousText.suffix(220))
        }
        let response: APIEnvelope<TranscribeAudioResponseDTO> = try await apiClient.postMultipart(
            path: "meetings/\(meetingID.uuidString.lowercased())/transcribe",
            fields: fields,
            fileField: "audio",
            file: file,
            bearerToken: token
        )
        guard let data = response.data else {
            throw APIClientError.httpError(statusCode: 500, message: "Unable to transcribe meeting audio")
        }
        return data
    }

    func completeMeeting(meetingID: UUID, transcript: String, language: String?) async throws -> MeetingDTO {
        let token = try await accessToken()
        let body = CompleteMeetingRequestBody(transcriptText: transcript, language: language)
        let response: APIEnvelope<MeetingDTO> = try await apiClient.post(
            path: "meetings/\(meetingID.uuidString.lowercased())/complete",
            body: body,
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

    func assignExecutiveToManager(managerId: UUID, executiveId: UUID) async throws {
        let token = try await accessToken()
        let _: APIEnvelope<MessageResponse> = try await apiClient.post(
            path: "manager/managers/\(managerId.uuidString.lowercased())/executives/\(executiveId.uuidString.lowercased())",
            body: EmptyRequestBody(),
            bearerToken: token
        )
    }

    func unassignExecutiveFromManager(managerId: UUID, executiveId: UUID) async throws {
        let token = try await accessToken()
        let _: APIEnvelope<MessageResponse> = try await apiClient.delete(
            path: "manager/managers/\(managerId.uuidString.lowercased())/executives/\(executiveId.uuidString.lowercased())",
            bearerToken: token
        )
    }

    func closeCheckIn(userId: UUID) async throws -> ManagerExecutiveDTO {
        let token = try await accessToken()
        let response: APIEnvelope<ManagerExecutiveDTO> = try await apiClient.post(
            path: "manager/users/\(userId.uuidString.lowercased())/close-checkin",
            body: EmptyRequestBody(),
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
