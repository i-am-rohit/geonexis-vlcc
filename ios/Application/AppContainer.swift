import Combine
import Foundation

/// Holds authenticated user + tokens. Role drives post-login navigation automatically.
@MainActor
final class AuthSession: ObservableObject {
    @Published private(set) var currentUser: UserProfile?
    @Published private(set) var accessToken: String?
    @Published private(set) var refreshToken: String?

    var isAuthenticated: Bool { currentUser != nil }

    func stageRestore(accessToken: String, refreshToken: String) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
    }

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
    private static let employeeIdKey = "geonexis.employeeId"

    static func save(accessToken: String, refreshToken: String) {
        UserDefaults.standard.set(accessToken, forKey: accessKey)
        UserDefaults.standard.set(refreshToken, forKey: refreshKey)
    }

    static func saveEmployeeId(_ employeeId: String) {
        UserDefaults.standard.set(employeeId, forKey: employeeIdKey)
    }

    static func loadEmployeeId() -> String? {
        UserDefaults.standard.string(forKey: employeeIdKey)
    }

    static func loadTokens() -> (access: String, refresh: String)? {
        guard let access = UserDefaults.standard.string(forKey: accessKey),
              let refresh = UserDefaults.standard.string(forKey: refreshKey) else {
            return nil
        }
        return (access, refresh)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: accessKey)
        UserDefaults.standard.removeObject(forKey: refreshKey)
    }

    static func clearAll() {
        clear()
        UserDefaults.standard.removeObject(forKey: employeeIdKey)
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
        meetingService: MeetingServiceProtocol? = nil,
        aiService: AIServiceProtocol = AIService(),
        locationService: LocationServiceProtocol = LocationService(),
        attendanceService: AttendanceServiceProtocol? = nil,
        managerService: ManagerServiceProtocol? = nil
    ) {
        let apiClient = APIClient()
        self.authService = authService ?? AuthService(apiClient: apiClient, authSession: authSession)
        self.meetingService = meetingService ?? MeetingService(apiClient: apiClient, authSession: authSession)
        self.aiService = aiService
        self.locationService = locationService
        self.attendanceService = attendanceService ?? AttendanceService(apiClient: apiClient, authSession: authSession)
        self.managerService = managerService ?? ManagerTrackingService(apiClient: apiClient, authSession: authSession)
    }
}
