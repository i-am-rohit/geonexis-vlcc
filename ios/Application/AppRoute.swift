import Foundation

enum AppRoute: Hashable {
    case login
    case executiveHome
    case executiveStartWork
    case executiveMyAttendance
    case executiveMeetings
    case executiveDailyTasks
    case executiveDailySummary
    case executiveNotifications
    case executiveHelpSupport
    case managerDashboard
    case superAdminDashboard
    case managerExecutiveTrack(UUID)
    case customerList
    case meeting
    case meetingHistory
    case profile
    case reports
}

extension UserRole {
    var displayName: String {
        switch self {
        case .executive: return "Executive"
        case .manager: return "Manager"
        case .superAdmin: return "Super Admin"
        }
    }

    /// Resolved automatically after login from backend `/me` — never selected on login UI.
    var homeRoute: AppRoute {
        switch self {
        case .executive: return .executiveHome
        case .manager: return .managerDashboard
        case .superAdmin: return .superAdminDashboard
        }
    }
}
