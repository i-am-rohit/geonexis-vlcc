import Combine
import Foundation

/// Holds authenticated user + tokens. Role drives post-login navigation automatically.
@MainActor
final class AuthSession: ObservableObject {
    @Published private(set) var currentUser: UserProfile?
    @Published private(set) var accessToken: String?
    @Published private(set) var refreshToken: String?

    var isAuthenticated: Bool { currentUser != nil }

    func applyLogin(user: UserProfile, accessToken: String, refreshToken: String) {
        currentUser = user
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        TokenStorage.save(accessToken: accessToken, refreshToken: refreshToken)
    }

    func updateUser(_ user: UserProfile) {
        currentUser = user
    }

    func clear() {
        currentUser = nil
        accessToken = nil
        refreshToken = nil
        TokenStorage.clear()
    }
}

enum TokenStorage {
    private static let accessKey = "geonexis.accessToken"
    private static let refreshKey = "geonexis.refreshToken"

    static func save(accessToken: String, refreshToken: String) {
        UserDefaults.standard.set(accessToken, forKey: accessKey)
        UserDefaults.standard.set(refreshToken, forKey: refreshKey)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: accessKey)
        UserDefaults.standard.removeObject(forKey: refreshKey)
    }
}

@MainActor
final class AppContainer: ObservableObject {
    let authSession = AuthSession()
    let authService: AuthServiceProtocol
    let meetingService: MeetingServiceProtocol
    let aiService: AIServiceProtocol
    let locationService: LocationServiceProtocol
    let attendanceService: AttendanceServiceProtocol
    let managerService: ManagerServiceProtocol

    init(
        authService: AuthServiceProtocol? = nil,
        meetingService: MeetingServiceProtocol = MeetingService(),
        aiService: AIServiceProtocol = AIService(),
        locationService: LocationServiceProtocol = LocationService(),
        attendanceService: AttendanceServiceProtocol? = nil,
        managerService: ManagerServiceProtocol? = nil
    ) {
        let apiClient = APIClient()
        self.authService = authService ?? AuthService(apiClient: apiClient, authSession: authSession)
        self.meetingService = meetingService
        self.aiService = aiService
        self.locationService = locationService
        self.attendanceService = attendanceService ?? AttendanceService(apiClient: apiClient, authSession: authSession)
        self.managerService = managerService ?? ManagerTrackingService(apiClient: apiClient, authSession: authSession)
    }
}
