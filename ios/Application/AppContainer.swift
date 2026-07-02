import Foundation

final class AppContainer: ObservableObject {
    let authService: AuthServiceProtocol
    let meetingService: MeetingServiceProtocol
    let aiService: AIServiceProtocol
    let locationService: LocationServiceProtocol

    init(
        authService: AuthServiceProtocol = AuthService(),
        meetingService: MeetingServiceProtocol = MeetingService(),
        aiService: AIServiceProtocol = AIService(),
        locationService: LocationServiceProtocol = LocationService()
    ) {
        self.authService = authService
        self.meetingService = meetingService
        self.aiService = aiService
        self.locationService = locationService
    }
}
