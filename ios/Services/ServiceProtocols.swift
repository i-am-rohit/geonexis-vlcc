import Foundation

enum LoginResult {
    case completed(UserProfile)
    case executivePendingFace(accessToken: String, refreshToken: String, user: UserProfile)
}

protocol AuthServiceProtocol {
    func restoreSessionIfPossible() async -> Bool
    func login(email: String, password: String) async throws -> LoginResult
    func login(employeeId: String, password: String) async throws -> LoginResult
    func completeExecutiveFaceLogin(
        accessToken: String,
        refreshToken: String,
        user: UserProfile,
        selfieJPEG: Data
    ) async throws -> UserProfile
    func cancelPendingExecutiveLogin() async
    func loginWithFace(employeeId: String, selfieJPEG: Data) async throws -> UserProfile
    func updateProfile(fullName: String, phone: String) async throws -> UserProfile
    func enrollFace(selfieJPEG: Data) async throws -> UserProfile
    func verifyFace(selfieJPEG: Data) async throws -> UserProfile
    func uploadProfilePhoto(photoJPEG: Data) async throws -> UserProfile
    func logout() async
}

protocol MeetingServiceProtocol {
    func listCustomers() async throws -> [CustomerDTO]
    func createCustomer(
        name: String,
        phone: String?,
        email: String?,
        address: String?,
        city: String?,
        state: String?
    ) async throws -> CustomerDTO
    func listMyMeetings(limit: Int) async throws -> [MeetingDTO]
    func startMeeting(customerID: UUID?, latitude: Double?, longitude: Double?) async throws -> MeetingDTO
    func transcribeMeetingAudio(
        meetingID: UUID,
        audioData: Data,
        filename: String,
        mimeType: String,
        languageHint: String?,
        previousText: String?
    ) async throws -> TranscribeAudioResponseDTO
    func completeMeeting(meetingID: UUID, transcript: String, language: String?) async throws -> MeetingDTO
}

protocol AIServiceProtocol {
    func generateSummary(for meetingID: UUID) async throws
}

protocol LocationServiceProtocol {
    func checkIn() async throws
    func checkOut() async throws
}

protocol ManagerServiceProtocol {
    func listExecutives() async throws -> [ManagerExecutiveDTO]
    func getUserTrack(userId: UUID, onDate: String?) async throws -> ManagerTrackDTO
    func assignExecutiveToManager(managerId: UUID, executiveId: UUID) async throws
    func unassignExecutiveFromManager(managerId: UUID, executiveId: UUID) async throws
    func closeCheckIn(userId: UUID) async throws -> ManagerExecutiveDTO
}

protocol AttendanceServiceProtocol {
    func getToday() async throws -> AttendanceRecord
    func getHistory(limit: Int, fromDate: String?, toDate: String?) async throws -> [AttendanceHistoryItem]
    func checkIn(selfieJPEG: Data, latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord
    func checkOut(selfieJPEG: Data, latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord
    func trackLocation(latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord
}
