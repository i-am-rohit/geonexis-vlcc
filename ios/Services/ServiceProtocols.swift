import Foundation

protocol AuthServiceProtocol {
    func login(email: String, password: String) async throws -> UserProfile
    func loginWithFaceID() async throws -> UserProfile
    func enrollFace(selfieJPEG: Data) async throws -> UserProfile
    func logout() async
}

protocol MeetingServiceProtocol {
    func startMeeting(customerID: UUID) async throws
    func stopMeeting() async throws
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
}

protocol AttendanceServiceProtocol {
    func getToday() async throws -> AttendanceRecord
    func getHistory(limit: Int, fromDate: String?, toDate: String?) async throws -> [AttendanceHistoryItem]
    func checkIn(selfieJPEG: Data, latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord
    func checkOut(selfieJPEG: Data, latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord
    func trackLocation(latitude: Double, longitude: Double, address: String) async throws -> AttendanceRecord
}
