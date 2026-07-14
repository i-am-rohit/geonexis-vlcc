import SwiftUI

struct AppCoordinatorView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var authSession: AuthSession
    @StateObject private var router = AppRouter()
    @State private var isBootstrapping = true

    var body: some View {
        NavigationStack(path: $router.path) {
            rootView
                .navigationDestination(for: AppRoute.self) { route in
                    destination(for: route)
                }
        }
        .environmentObject(router)
        .task {
            _ = await container.authService.restoreSessionIfPossible()
            isBootstrapping = false
        }
    }

    /// After login, shows role-specific home automatically. Login screen has no role selector.
    @ViewBuilder
    private var rootView: some View {
        if isBootstrapping {
            ProgressView("Loading...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let user = authSession.currentUser {
            if user.role == .executive && user.needsProfileSetup {
                ExecutiveOnboardingView()
            } else {
                destination(for: user.role.homeRoute)
            }
        } else {
            LoginView(
                viewModel: LoginViewModel(authService: container.authService)
            )
        }
    }

    @ViewBuilder
    private func destination(for route: AppRoute) -> some View {
        switch route {
        case .login:
            LoginView(
                viewModel: LoginViewModel(authService: container.authService)
            )
        case .executiveHome:
            ExecutiveHomeView()
        case .executiveStartWork:
            ExecutiveStartWorkView(attendanceService: container.attendanceService)
        case .executiveMyAttendance:
            ExecutiveMyAttendanceView()
        case .executiveMeetings:
            ExecutiveMeetingsView()
        case .executiveDailyTasks:
            ExecutiveDailyTasksView()
        case .executiveDailySummary:
            ExecutiveDailySummaryView()
        case .executiveNotifications:
            ExecutiveNotificationsView()
        case .executiveHelpSupport:
            ExecutiveHelpSupportView()
        case .managerDashboard:
            ManagerDashboardView()
        case .managerExecutiveTrack(let executiveId):
            ManagerExecutiveTrackView(executiveId: executiveId)
        case .superAdminDashboard:
            ManagerDashboardView()
        case .customerList:
            CustomerListView()
        case .meeting:
            MeetingSessionView(meetingService: container.meetingService)
        case .meetingHistory:
            MeetingHistoryView()
        case .profile:
            ProfileView()
        case .reports:
            ReportsView()
        }
    }
}

final class AppRouter: ObservableObject {
    @Published var path: [AppRoute] = []

    func push(_ route: AppRoute) {
        path.append(route)
    }

    func reset() {
        path = []
    }
}
