import SwiftUI

struct AppCoordinatorView: View {
    @StateObject private var router = AppRouter()

    var body: some View {
        NavigationStack(path: $router.path) {
            LoginView(viewModel: LoginViewModel())
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .login:
                        LoginView(viewModel: LoginViewModel())
                    case .executiveHome:
                        ExecutiveHomeView()
                    case .managerDashboard:
                        ManagerDashboardView()
                    case .superAdminDashboard:
                        SuperAdminDashboardView()
                    case .customerList:
                        CustomerListView()
                    case .meeting:
                        MeetingView(viewModel: MeetingViewModel())
                    case .meetingHistory:
                        MeetingHistoryView()
                    case .profile:
                        ProfileView()
                    case .reports:
                        ReportsView()
                    }
                }
        }
        .environmentObject(router)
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
