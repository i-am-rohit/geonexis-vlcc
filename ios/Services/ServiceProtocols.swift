import Foundation

protocol AuthServiceProtocol {
    func login(email: String, password: String) async throws
    func loginWithFaceID() async throws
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
